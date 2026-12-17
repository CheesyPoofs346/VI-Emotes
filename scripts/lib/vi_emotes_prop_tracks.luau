-- Original prop socket motion, stored in the source hand's canonical frame.
-- Target calibration is supplied by the native pose plugin for each ped.
local M={}
local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local digits={}
for i=1,#alphabet do digits[string.byte(alphabet,i)]=i-1 end
local function finite(x)return type(x)=="number" and x==x and math.abs(x)<1e30 end
local function unit(q)
    local n=0
    for i=1,4 do assert(finite(q[i]),"Invalid prop quaternion");n+=q[i]*q[i] end
    assert(n>1e-12,"Zero prop quaternion");n=math.sqrt(n)
    return {q[1]/n,q[2]/n,q[3]/n,q[4]/n}
end
local function multiply(a,b)
    local x,y,z,w=unpack(a);local X,Y,Z,W=unpack(b)
    return {w*X+x*W+y*Z-z*Y,w*Y-x*Z+y*W+z*X,w*Z+x*Y-y*X+z*W,w*W-x*X-y*Y-z*Z}
end
local function rotate(q,v)
    local x,y,z,w=unpack(q);local X,Y,Z=unpack(v)
    local a,b,c=2*(y*Z-z*Y),2*(z*X-x*Z),2*(x*Y-y*X)
    return {X+w*a+y*c-z*b,Y+w*b+z*a-x*c,Z+w*c+x*b-y*a}
end
local function slerp(a,b,t)
    local dot=0;for i=1,4 do dot+=a[i]*b[i] end
    if dot<0 then b={-b[1],-b[2],-b[3],-b[4]};dot=-dot end
    local x,y=1-t,t
    if dot<.9995 then
        local angle=math.acos(math.clamp(dot,-1,1));local divisor=math.sin(angle)
        x,y=math.sin((1-t)*angle)/divisor,math.sin(t*angle)/divisor
    end
    return unit({a[1]*x+b[1]*y,a[2]*x+b[2]*y,a[3]*x+b[3]*y,a[4]*x+b[4]*y})
end
function M.decode(source)
    assert(source.fps==30 and type(source.frames)=="number" and source.frames%1==0 and source.frames>0 and source.frames<=100000,"Invalid prop track header")
    local text=source.data
    local size=source.frames*28
    assert(type(text)=="string" and #text==4*math.ceil(size/3) and not text:find("[^A-Za-z0-9+/=]"),"Invalid prop track encoding")
    local result=buffer.create(size);local offset=0
    for i=1,#text,4 do
        local a,b,c,d=string.byte(text,i,i+3)
        assert(digits[a] and digits[b],"Invalid base64 group")
        local word=digits[a]*262144+digits[b]*4096+(digits[c]or 0)*64+(digits[d]or 0)
        for _,shift in ipairs({16,8,0})do
            if offset<size then buffer.writeu8(result,offset,bit32.band(bit32.rshift(word,shift),255));offset+=1 end
        end
    end
    for frame=0,source.frames-1 do
        for i=0,6 do assert(finite(buffer.readf32(result,frame*28+i*4)),"Non-finite prop pose")end
        local squared=0;for i=3,6 do local x=buffer.readf32(result,frame*28+i*4);squared+=x*x end
        assert(math.abs(squared-1)<.001,"Unnormalized prop pose")
    end
    return {fps=source.fps,frames=source.frames,tag=source.tag,bytes=result}
end
local function frame(track,index)
    local base=index*28
    return {buffer.readf32(track.bytes,base),buffer.readf32(track.bytes,base+4),buffer.readf32(track.bytes,base+8)},
        {buffer.readf32(track.bytes,base+12),buffer.readf32(track.bytes,base+16),buffer.readf32(track.bytes,base+20),buffer.readf32(track.bytes,base+24)}
end
local function lerp(a,b,t)return {a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t}end
function M.sample(track,clock,elapsed)
    assert(track.frames==clock.frames and track.fps==clock.fps,"Prop and ped clips differ")
    assert(finite(elapsed)and finite(clock.loop_start)and clock.loop_start>=0 and clock.loop_start<track.frames,"Invalid prop phase")
    local f=math.max(0,elapsed*track.fps);local n=track.frames;local start=clock.loop_start
    if clock.loop and f>=n then f=start+(f-start)%(n-start)elseif not clock.loop then f=math.min(f,n-1)end
    local blend=0;local window=math.min(math.max(0,clock.loop_blend or 0),n-start)
    if clock.loop and window>0 and f>=start and f-start>n-start-window then
        local u=math.clamp((f-(n-window))/window,0,1);blend=u*u*(3-2*u);f=math.min(f,n-1)
    end
    local first=math.min(n-1,math.floor(f));local last=if first+1<n then first+1 elseif clock.loop and blend==0 then start else first
    local p,q=frame(track,first);local P,Q=frame(track,last)
    p,q=lerp(p,P,f-math.floor(f)),slerp(q,Q,f-math.floor(f))
    if blend>0 then P,Q=frame(track,start);p,q=lerp(p,P,blend),slerp(q,Q,blend)end
    return p,q
end
function M.attach(position,rotation,fix,scale)
    assert(finite(scale)and scale>0 and scale<5,"Invalid prop offset scale")
    fix=unit(fix);local inverse={-fix[1],-fix[2],-fix[3],fix[4]}
    local p=rotate(inverse,position)
    return {p[1]*scale,p[2]*scale,p[3]*scale},unit(multiply(inverse,rotation))
end
function M.euler_zxy(q)
    local x,y,z,w=unpack(unit(q))
    local s=math.clamp(2*(y*z+w*x),-1,1)
    if math.abs(s)<.9999999 then return math.asin(s),math.atan2(-2*(x*z-w*y),1-2*(x*x+y*y)),math.atan2(-2*(x*y-w*z),1-2*(x*x+z*z))end
    return math.asin(s),0,math.atan2(2*(x*y+w*z),1-2*(y*y+z*z))
end
M.multiply,M.rotate=multiply,rotate
return M

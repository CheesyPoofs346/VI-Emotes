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
-- Long tracks decode once in bounded pieces, shared by the player and guests.
local pending={}
local cache={}
function M.request(name,source)
    if cache[name]then assert(not cache[name].error,cache[name].error);return cache[name]end
    if not pending[name]then
        assert(source.fps==30 and type(source.frames)=="number"and source.frames%1==0 and source.frames>0 and source.frames<=100000,"Invalid prop track header")
        local size=source.frames*28
        assert(type(source.data)=="string"and #source.data==4*math.ceil(size/3)and not source.data:find("[^A-Za-z0-9+/=]"),"Invalid prop track encoding")
        pending[name]={source=source,bytes=buffer.create(size),group=1,offset=0,frame=0}
    end
    return nil
end
function M.cached(name)return cache[name]end
function M.advance()
    local name,job=next(pending)
    if not job then return end
    local text=job.source.data;local size=buffer.len(job.bytes)
    local ok,err=pcall(function()
        if job.group<=#text then
            local last=math.min(#text,job.group+4*256-1)
            for i=job.group,last,4 do
                local a,b,c,d=string.byte(text,i,i+3)
                assert(digits[a]and digits[b],"Invalid base64 group")
                local word=digits[a]*262144+digits[b]*4096+(digits[c]or 0)*64+(digits[d]or 0)
                for shift=16,0,-8 do
                    if job.offset<size then buffer.writeu8(job.bytes,job.offset,bit32.band(bit32.rshift(word,shift),255));job.offset+=1 end
                end
            end
            job.group=last+1
        else
            local last=math.min(job.source.frames-1,job.frame+63)
            for frame=job.frame,last do
                local squared=0
                for i=0,6 do
                    local x=buffer.readf32(job.bytes,frame*28+i*4);assert(finite(x),"Non-finite prop pose")
                    if i>=3 then squared+=x*x end
                end
                assert(math.abs(squared-1)<.001,"Unnormalized prop pose")
            end
            job.frame=last+1
            if job.frame==job.source.frames then
                cache[name]={fps=30,frames=job.source.frames,tag=job.source.tag,bytes=job.bytes};pending[name]=nil
            end
        end
    end)
    if not ok then pending[name]=nil;cache[name]={error=tostring(err)}end
end
local function frame(track,index)
    local base=index*28
    return {buffer.readf32(track.bytes,base),buffer.readf32(track.bytes,base+4),buffer.readf32(track.bytes,base+8)},
        {buffer.readf32(track.bytes,base+12),buffer.readf32(track.bytes,base+16),buffer.readf32(track.bytes,base+20),buffer.readf32(track.bytes,base+24)}
end
local function lerp(a,b,t)return {a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t}end
-- Moving originals omit their intro. Rebase their actual clock into the
-- unchanged full helper track instead of dropping references while walking.
function M.reference(track,msg,moving)
    local r={}
    for _,name in ipairs({"qx","qy","qz","qw","elapsed","rate","scale","fps","frames","loop_start","loop_blend"})do
        local value=tonumber(msg[name])
        if not finite(value)or math.abs(value)>1e20 then return nil end
        r[name]=value
    end
    if r.fps~=track.fps or r.frames%1~=0 or r.frames<=0 or r.loop_start%1~=0 or r.loop_start<0 or r.loop_start>=r.frames
        or r.elapsed<0 or r.rate<=0 or r.rate>4 or r.scale<=0 or r.scale>=5 or r.loop_blend<0 then return nil end
    local offset=if moving then track.frames-r.frames else 0
    if offset<0 or r.frames+offset~=track.frames then return nil end
    r.frames+=offset;r.loop_start+=offset;r.elapsed+=offset/r.fps
    r.loop=msg.loop=="1"
    r.prop_contact=msg.prop_contact=="1"
    r.clip=msg.clip
    return r
end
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
local function subtract(a,b)return {a[1]-b[1],a[2]-b[2],a[3]-b[3]}end
local function direction(v)
    local n=math.sqrt(v[1]^2+v[2]^2+v[3]^2)
    if n<.00001 then return nil end
    return {v[1]/n,v[2]/n,v[3]/n}
end
local function cross(a,b)return {a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]}end
local function basis_quaternion(x,y,z)
    local m={{x[1],y[1],z[1]},{x[2],y[2],z[2]},{x[3],y[3],z[3]}}
    local tr=m[1][1]+m[2][2]+m[3][3]
    if tr>0 then
        local s=math.sqrt(tr+1)*2
        return unit({(m[3][2]-m[2][3])/s,(m[1][3]-m[3][1])/s,(m[2][1]-m[1][2])/s,s/4})
    end
    local i=1;if m[2][2]>m[i][i]then i=2 end;if m[3][3]>m[i][i]then i=3 end
    local j=i%3+1;local k=j%3+1;local s=math.sqrt(1+m[i][i]-m[j][j]-m[k][k])*2
    local q={0,0,0,0};q[i]=s/4;q[j]=(m[j][i]+m[i][j])/s;q[k]=(m[k][i]+m[i][k])/s;q[4]=(m[k][j]-m[j][k])/s
    return unit(q)
end
-- A rigid held branch follows the actual thumb and curled fingers, rather
-- than the source character's root-space arm spacing or skeleton axes.
function M.grip(st,call,hash)
    local side=st.def.grip.side
    assert(side=="l"or side=="r","Invalid grip hand")
    local got,model=call("ENTITY::GET_ENTITY_MODEL","h->u64",st.ped)
    if not got then return nil end
    if model~=st.grip_model then st.grip_model=model;st.grip_bones=nil end
    if not st.grip_bones then
        local prefix="SKEL_"..string.upper(side).."_"
        local bones={};local seen={}
        for _,name in ipairs({"Hand","Finger11","Finger41","Finger22","Finger32","Finger02"})do
            local ok,index=call("PED::GET_PED_BONE_INDEX","h,u32->i32",st.ped,hash(prefix..name))
            if not ok or type(index)~="number"or index<=0 or seen[index] then return nil end
            bones[name]=index;seen[index]=true
        end
        st.grip_bones=bones
    end
    local points={}
    for name,index in pairs(st.grip_bones)do
        local ok,x,y,z=call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE","h,i32->v3",st.ped,index)
        if not ok or not finite(x)or not finite(y)or not finite(z)then return nil end
        local good,a,b,c=call("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",st.ped,x,y,z)
        if not good or not finite(a)or not finite(b)or not finite(c)then return nil end
        points[name]={a,b,c}
    end
    local z=direction(subtract(points.Finger11,points.Finger41));if not z then return nil end
    local forward={};local center={}
    for i=1,3 do
        forward[i]=(points.Finger11[i]+points.Finger41[i])*.5-points.Hand[i]
        center[i]=points.Finger02[i]*.5+(points.Finger22[i]+points.Finger32[i])*.25
    end
    local y=direction(cross(z,forward));if not y then return nil end
    local x=direction(cross(y,z));if not x then return nil end
    local grip=st.def.grip
    local twist=grip.twist_degrees or 0;local offset=grip.shaft_offset or 0
    assert(finite(twist)and math.abs(twist)<=180 and finite(offset)and math.abs(offset)<=.25,"Invalid grip adjustment")
    for i=1,3 do center[i]+=z[i]*offset end
    local half=math.rad(twist)*.5
    return center,unit(multiply(basis_quaternion(x,y,z),{0,0,math.sin(half),math.cos(half)}))
end
-- Rebase source-authored motion onto the matching live finger frame. Distances
-- stay in model metres: scaling the grip-to-rim vector would change hoop fit.
function M.contact(st,call,hash,elapsed)
    local origin,basis=M.grip(st,call,hash)
    if not origin then return nil end
    local position,rotation=M.sample(st.motion,st.reference,elapsed)
    local offset=rotate(basis,position)
    return {origin[1]+offset[1],origin[2]+offset[2],origin[3]+offset[3]},unit(multiply(basis,rotation))
end
function M.euler_zxy(q)
    local x,y,z,w=unpack(unit(q))
    local s=math.clamp(2*(y*z+w*x),-1,1)
    if math.abs(s)<.9999999 then return math.asin(s),math.atan2(-2*(x*z-w*y),1-2*(x*x+y*y)),math.atan2(-2*(x*y-w*z),1-2*(x*x+z*z))end
    return math.asin(s),0,math.atan2(2*(x*y+w*z),1-2*(y*y+z*z))
end
M.multiply,M.rotate=multiply,rotate
return M

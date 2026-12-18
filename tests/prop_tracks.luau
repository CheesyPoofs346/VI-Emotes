local fs=require("@lune/fs")
local luau=require("@lune/luau")
local M=luau.load(fs.readFile("scripts/lib/vi_emotes_prop_tracks.luau"),{injectGlobals=true})()
local passed=0
local function test(name,fn)fn();passed+=1;print("PASS "..name)end
local function close(a,b)assert(math.abs(a-b)<1e-5,`{a} != {b}`)end
local identity={0,0,0,1}
local data="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACAPwAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgD8AAIBAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIA/"
local track=M.decode({fps=30,frames=3,tag=1,data=data})
test("binary socket samples preserve source frame timing",function()
    local p,q=M.sample(track,{fps=30,frames=3,loop_start=0,loop=false},.5/30)
    close(p[1],1);close(q[4],1)
    p=M.sample(track,{fps=30,frames=3,loop_start=0,loop=false},100);close(p[1],4)
end)
test("loop returns to its intro boundary and shares the ped seam",function()
    local clock={fps=30,frames=3,loop_start=1,loop=true,loop_blend=0}
    local p=M.sample(track,clock,3/30);close(p[1],2)
    clock.loop_blend=1;p=M.sample(track,clock,2.5/30);close(p[1],3)
end)
test("source motion is preserved through different target hand conventions",function()
    local sourcePosition={.2,-.4,.7}
    local sourceRotation={0,math.sin(.2),0,math.cos(.2)}
    for _,angle in ipairs({0,.8,math.pi,-1.7})do
        local fix={0,0,math.sin(angle/2),math.cos(angle/2)}
        local p,q=M.attach(sourcePosition,sourceRotation,fix,1.1)
        p=M.rotate(fix,p);q=M.multiply(fix,q)
        for i=1,3 do close(p[i],sourcePosition[i]*1.1)end
        for i=1,4 do close(q[i],sourceRotation[i])end
    end
end)
test("rotation-order-2 Euler angles reconstruct full three-axis rotations",function()
    for _,angles in ipairs({{.3,.7,-.4},{-1.2,.8,2.5},{math.pi/2,.4,.6},{-math.pi/2,.4,-.7}})do
        local x,y,z=unpack(angles)
        local q=M.multiply(M.multiply({0,0,math.sin(z/2),math.cos(z/2)},{math.sin(x/2),0,0,math.cos(x/2)}),{0,math.sin(y/2),0,math.cos(y/2)})
        local X,Y,Z=M.euler_zxy(q)
        local back=M.multiply(M.multiply({0,0,math.sin(Z/2),math.cos(Z/2)},{math.sin(X/2),0,0,math.cos(X/2)}),{0,math.sin(Y/2),0,math.cos(Y/2)})
        local dot=0;for i=1,4 do dot+=q[i]*back[i]end;close(math.abs(dot),1)
    end
end)
test("malformed tracks and mismatched clip clocks are rejected",function()
    assert(not pcall(M.decode,{fps=30,frames=3,data="broken"}))
    assert(not pcall(M.sample,track,{fps=30,frames=4,loop_start=0},0))
    assert(not pcall(M.attach,{0,0,0},identity,identity,0/0))
end)

test("all original traversal prop clocks keep the same pose through moving aliases",function()
    for _,pair in ipairs({{328,71},{255,30},{247,15},{308,22},{230,16},{224,0}})do
        local frames,intro=unpack(pair)
        local msg={qx=0,qy=0,qz=0,qw=1,elapsed=.7,rate=1,scale=1,fps=30,frames=frames-intro,loop_start=0,loop_blend=4,loop="1"}
        local clock=M.reference({frames=frames,fps=30},msg,true)
        assert(clock and clock.frames==frames and clock.loop_start==intro and clock.loop)
        close(clock.elapsed,.7+intro/30)
        close((clock.elapsed*30-intro)%(frames-intro),21)
        if intro>0 then assert(M.reference({frames=frames,fps=30},msg,false)==nil)end
    end
end)

test("shared traversal clips retain their intro and malformed references are ignored",function()
    local msg={qx=0,qy=0,qz=0,qw=1,elapsed=1.5,rate=1,scale=1,fps=30,frames=658,loop_start=329,loop_blend=4,loop="1"}
    local clock=M.reference({frames=658,fps=30},msg,false)
    assert(clock and clock.loop_start==329);close(clock.elapsed,1.5)
    assert(M.reference({frames=300,fps=30},msg,true)==nil)
    for _,field in ipairs({"elapsed","rate","scale","frames","fps","loop_start","loop_blend"})do
        local old=msg[field];msg[field]=0/0
        assert(M.reference({frames=658,fps=30},msg,true)==nil);msg[field]=old
    end
    msg.frames=657.5;assert(M.reference({frames=658,fps=30},msg,true)==nil)
end)
test("long native tracks decode across bounded ticks and share the cached result",function()
    local source=luau.load(fs.readFile("scripts/lib/vi_prop_2262c5a71671.luau"),{injectGlobals=true})()
    assert(source.frames==658)
    assert(M.request("news-camera",source)==nil)
    assert(M.request("news-camera",source)==nil)
    local ticks=0
    while not M.cached("news-camera")do M.advance();ticks+=1;assert(ticks<1000)end
    assert(ticks>20,"Long track must be split across ticks")
    local result=M.cached("news-camera");local expected=M.decode(source)
    assert(buffer.tostring(result.bytes)==buffer.tostring(expected.bytes))
    assert(M.request("news-camera",source)==result,"Guests must reuse decoded tracks")
end)
print(passed.." prop motion checks passed.")

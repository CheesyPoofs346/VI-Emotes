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
print(passed.." prop motion checks passed.")

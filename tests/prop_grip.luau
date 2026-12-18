local fs=require("@lune/fs")
local luau=require("@lune/luau")
local m=luau.load(fs.readFile("scripts/lib/vi_emotes_prop_tracks.luau"),{injectGlobals=true})()
local function close(a,b)assert(math.abs(a-b)<1e-5,`{a} != {b}`)end
local passed=0
local function test(name,fn)fn();passed+=1;print("PASS "..name)end
local cloud={Hand={0,-.1,0},Finger11={0,0,.03},Finger41={0,0,-.03},Finger22={.02,.01,.01},Finger32={.02,.01,-.01},Finger02={-.02,.01,0}}
local function fixture(side,q,translation,scale,missing)
    local ids={};local reverse={};local lookups=0;local model="model"
    local function call(name,_,...)
        local a={...}
        if name=="ENTITY::GET_ENTITY_MODEL"then return true,model end
        if name=="PED::GET_PED_BONE_INDEX"then
            lookups+=1;local short=a[2]:sub(#("SKEL_"..side.."_")+1)
            if short==missing then return true,-1 end
            if not ids[short]then ids[short]=lookups;reverse[lookups]=short end
            return true,ids[short]
        elseif name=="ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE"then
            local localPoint=cloud[reverse[a[2]]];local p=m.rotate(q,{localPoint[1]*scale,localPoint[2]*scale,localPoint[3]*scale})
            return true,p[1]+translation[1],p[2]+translation[2],p[3]+translation[3]
        elseif name=="ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS"then
            return true,a[2]-translation[1],a[3]-translation[2],a[4]-translation[3]
        end
        error(name)
    end
    return {ped="owned-ped",def={grip={side=side:lower()}}},call,function()return lookups end,function(value)model=value end
end
test("both forks sit between the actual thumb and curled fingers",function()
    for _,side in ipairs({"L","R"})do
        local st,call=fixture(side,{0,0,0,1},{120,-30,5},1)
        local p,q=m.grip(st,call,function(n)return n end)
        close(p[1],0);close(p[2],.01);close(p[3],0)
        local axis=m.rotate(q,{0,0,1});close(axis[1],0);close(axis[2],0);close(axis[3],1)
    end
end)
test("turning, three-axis hand rotation and different proportions preserve the grip",function()
    local quaternions={{1,0,0,0},{0,1,0,0},{0,0,1,0},m.multiply({0,0,math.sin(.8),math.cos(.8)},{math.sin(.45),0,0,math.cos(.45)})}
    for _,q in ipairs(quaternions)do for _,scale in ipairs({.7,1,1.5})do
        local st,call=fixture("R",q,{1000,20,-2},scale)
        local p,rotation=m.grip(st,call,function(n)return n end)
        local expected=m.rotate(q,{0,.01*scale,0});for i=1,3 do close(p[i],expected[i])end
        local axis=m.rotate(rotation,{0,0,1});expected=m.rotate(q,{0,0,1})
        for i=1,3 do close(axis[i],expected[i])end
    end end
end)
test("each actor caches its own bone indices without repeated lookup",function()
    local st,call,count=fixture("L",{0,0,0,1},{0,0,0},1)
    assert(m.grip(st,call,function(n)return n end));local first=count()
    assert(first==6);assert(m.grip(st,call,function(n)return n end));assert(count()==first)
end)
test("missing fingers and degenerate hand frames cannot attach at a bogus origin",function()
    local st,call=fixture("L",{0,0,0,1},{0,0,0},1,"Finger02")
    assert(m.grip(st,call,function(n)return n end)==nil and not st.grip_bones)
    st,call=fixture("R",{0,0,0,1},{0,0,0},0)
    assert(m.grip(st,call,function(n)return n end)==nil)
end)
test("switching character models invalidates cached finger indices",function()
    local st,call,count,setModel=fixture("R",{0,0,0,1},{0,0,0},1)
    assert(m.grip(st,call,function(n)return n end));assert(count()==6)
    setModel("another-model")
    assert(m.grip(st,call,function(n)return n end));assert(count()==12)
end)
test("a quarter turn changes the fork face while keeping its shaft and grip",function()
    local st,call=fixture("R",{0,0,0,1},{0,0,0},1)
    local base,rotation=m.grip(st,call,function(n)return n end)
    st.def.grip.twist_degrees=90;st.def.grip.shaft_offset=-.015
    local p,q=m.grip(st,call,function(n)return n end)
    local oldZ=m.rotate(rotation,{0,0,1});local newZ=m.rotate(q,{0,0,1})
    local oldY=m.rotate(rotation,{0,1,0});local newX=m.rotate(q,{1,0,0})
    for i=1,3 do close(oldZ[i],newZ[i]);close(oldY[i],newX[i]);close(p[i],base[i]-.015*oldZ[i])end
end)
test("source contact motion retains hoop radius across actor proportions",function()
    local radius=.47157565
    local bytes=buffer.create(56)
    for frame=0,1 do
        buffer.writef32(bytes,frame*28,radius)
        buffer.writef32(bytes,frame*28+24,1)
    end
    for _,scale in ipairs({.7,1,1.5})do
        local st,call=fixture("R",{0,0,math.sin(.4),math.cos(.4)},{100,20,5},scale)
        st.motion={fps=30,frames=2,bytes=bytes}
        st.reference={fps=30,frames=2,loop_start=0,loop=false,scale=scale}
        local origin=m.grip(st,call,function(n)return n end)
        local p=m.contact(st,call,function(n)return n end,0)
        close(math.sqrt((p[1]-origin[1])^2+(p[2]-origin[2])^2+(p[3]-origin[3])^2),radius)
    end
end)
test("source contact cannot attach with missing target fingers",function()
    local st,call=fixture("R",{0,0,0,1},{0,0,0},1,"Finger02")
    assert(m.contact(st,call,function(n)return n end,0)==nil)
end)
print(passed.." live-finger grip checks passed")

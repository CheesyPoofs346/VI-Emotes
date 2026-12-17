-- Real prop-engine functions with a fake world; no game, files or assets changed.
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local Tracks=luau.load(fs.readFile("scripts/lib/vi_emotes_prop_tracks.luau"),{injectGlobals=true})()
local source=fs.readFile("scripts/vi_emotes.luau")
luau.compile(source)
local first=assert(source:find("type PropDef =",1,true))
local last=assert(source:find("-- NPC sync",first,true))
local chunk=source:sub(first,last-1).."\nreturn {start=prop_start,stop=prop_stop,stop_all=prop_stop_all,tick=prop_tick,states=ped_props,defs=PROP_DEFS,count=prop_guest_count,ready=function(v)prop_tracks_ready=v end,reply=prop_accept_reference}"
local passed=0
local function check(name,fn) fn(); passed+=1; print("PASS "..name) end
local function fixture()
    local f={world={},creates=0,deleted={},attached=0,validModel=true,delay=false,bones=true,requests={}}
    local function handle(n) return string.format("obj%013d",n) end
    local function coords(h)
        local o=f.world[h]
        if o then return o.x,o.y,o.z end
        return 0,0,1
    end
    local env={TAG="test ",exists=function(h) return f.world[h]~=nil or h:sub(1,3)=="ped" end,
        coords=coords,is_game_paused=function() return f.paused==true end,
        PropTracks=Tracks,hex_handle=function(h)return string.rep("0",32-#h)..h end,
        require=function(name)
            assert(name=="vi_emotes_prop_baller")
            return {fps=30,frames=3,tag=1,data="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACAPwAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgD8AAIBAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIA/"}
        end,
        vise={joaat=function(n) return n end,mm3_64=function(n) return n end,log=function() end,
            events={emit=function(_,msg)table.insert(f.requests,msg)end},
            native={handle_valid=function(h) return type(h)=="string" and #h==16 end}},
    }
    env.call=function(name,sig,...)
        local a={...}
        if name=="STREAMING::IS_MODEL_VALID" then return true,f.validModel
        elseif name=="VISE::_CREATE_OBJECT" then
            f.creates+=1
            if not f.delay then f.world[handle(f.creates)]={model=a[1],x=a[2],y=a[3],z=a[4]} end
            return true,1
        elseif name=="OBJECT::GET_CLOSEST_OBJECT_OF_TYPE" then
            local best,dist=nil,math.huge
            for h,o in pairs(f.world) do
                local d=(o.x-a[1])^2+(o.y-a[2])^2+(o.z-a[3])^2
                if o.model==a[5] and d<=a[4]^2 and d<dist then best,dist=h,d end
            end
            return true,best
        elseif name=="ENTITY::GET_ENTITY_MODEL" then return true,f.world[a[1]] and f.world[a[1]].model or "pedmodel"
        elseif name=="PED::GET_PED_BONE_INDEX" then return true,if f.bones then 1 else -1
        elseif name=="ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE" then return true,0,0,0
        elseif name=="OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY" then f.world[a[1]].z=0; return true,true
        elseif name=="ENTITY::ATTACH_ENTITY_TO_ENTITY" then f.attached+=1; f.last_attachment=a; return true
        elseif name=="OBJECT::DELETE_OBJECT" then
            local h=buffer.readstring(a[1],0,16); f.deleted[h]=true; f.world[h]=nil; return true
        end
        return true,false
    end
    f.engine=luau.load(chunk,{environment=env,injectGlobals=true})()
    function f:advance(seconds) for _=1,math.ceil(seconds/.05) do self.engine.tick(.05) end end
    return f
end
check("expanded catalog Office Chariot creates and cleans a chair",function()
    local f=fixture(); f.engine.start("ped1",{id="fn_office_chariot_32e8126a"},true)
    f:advance(.1); assert(f.attached>0); f.engine.stop_all(); assert(next(f.engine.states)==nil); assert(next(f.world)==nil)
end)
check("repeated sync does not duplicate an existing prop",function()
    local f=fixture(); local e={id="officechariot"}
    f.engine.start("ped1",e,true); f:advance(.1); f.engine.start("ped1",e,true); f:advance(.1); assert(f.creates==1)
end)
check("changing to a prop-free dance releases all props",function()
    local f=fixture(); f.engine.start("ped1",{id="officechariot"},true); f:advance(.1)
    f.engine.start("ped1",{id="floss"},true); assert(next(f.world)==nil)
end)
check("multiple same-model props have independent ownership and cleanup",function()
    local f=fixture(); f.engine.defs.multi={table.clone(f.engine.defs.officechariot),table.clone(f.engine.defs.officechariot)}
    f.engine.start("ped1",{id="multi"},true); f:advance(.1)
    assert(f.creates==2); assert(f.attached>=2); f.engine.stop("ped1"); assert(next(f.world)==nil)
end)
check("a required missing hand bone cannot attach to the root",function()
    local f=fixture(); f.bones=false; local def=table.clone(f.engine.defs.officechariot);def.bone="SKEL_R_Hand"
    f.engine.defs.hand=def; f.engine.start("ped1",{id="hand"},true); assert(f.creates==0)
end)
check("ambient objects are never adopted or deleted",function()
    local f=fixture(); local ambient=string.rep("z",16)
    f.world[ambient]={model="prop_am_chair_office_01a",x=0,y=0,z=1.25}; f.delay=true
    f.engine.start("ped1",{id="officechariot"},true); f:advance(.1); assert(f.attached==0)
    f.engine.stop_all(); f:advance(2); assert(f.world[ambient]); assert(not f.deleted[ambient])
end)
check("guest budget counts NPCs, not their individual prop slots",function()
    local f=fixture(); f.engine.defs.multi={table.clone(f.engine.defs.officechariot),table.clone(f.engine.defs.officechariot)}
    for i=1,12 do f.engine.start("ped"..i,{id="multi"},false) end
    assert(f.engine.count()==12); assert(f.creates==24)
    f.engine.start("ped13",{id="multi"},false); assert(f.creates==24)
    f.engine.start("pedplayer",{id="multi"},true); assert(f.creates==26)
end)
check("animated props wait for the matching ped and clip calibration",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";d.bone="SKEL_R_Hand";d.ground_align=false;d.track_hips=false
    f.engine.defs.motion=d
    f.engine.start("ped1",{id="motion"},true);assert(next(f.engine.states)==nil)
    f.engine.ready(true);f.engine.start("ped1",{id="motion"},true)
    assert(f.creates==0 and #f.requests==1)
    local reply={ped=string.rep("0",28).."ped1",clip="other",tag="1",qx="0",qy="0",qz="0",qw="1",elapsed="0",rate="1",scale="1",fps="30",frames="3",loop_start="0",loop_blend="0",loop="1"}
    f.engine.reply(reply);f:advance(.01);assert(f.creates==0)
    reply.clip="motion";f.engine.reply(reply);f:advance(.1)
    assert(f.creates==1 and f.attached>0)
    local count=f.attached;f.paused=true;f:advance(.5);assert(f.attached==count)
    f.paused=false;f:advance(.05);assert(f.attached>count)
    f.engine.stop_all();assert(next(f.world)==nil)
end)
check("late model registration automatically resumes the pending prop",function()
    local f=fixture();f.validModel=false
    f.engine.start("ped1",{id="officechariot"},true);f:advance(.5)
    assert(f.creates==0 and next(f.engine.states)~=nil)
    f.validModel=true;f:advance(.4)
    assert(f.creates==1 and f.attached>0)
end)
check("cancelling a pending model prevents late spawns",function()
    local f=fixture();f.validModel=false
    f.engine.start("ped1",{id="officechariot"},true);f:advance(.1);f.engine.stop_all()
    f.validModel=true;f:advance(1)
    assert(f.creates==0 and next(f.engine.states)==nil)
end)
check("a model timeout can recover when the dance is selected again",function()
    local f=fixture();f.validModel=false
    f.engine.start("ped1",{id="officechariot"},true);f:advance(21)
    local _,state=next(f.engine.states);assert(state.stage=="failed" and f.creates==0)
    f.validModel=true;f.engine.start("ped1",{id="officechariot"},true);f:advance(.2)
    assert(f.creates==1 and f.attached>0)
end)
print(`{passed} prop lifecycle tests passed.`)

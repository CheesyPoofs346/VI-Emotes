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
    local f={world={},creates=0,deleted={},attached=0,processed=0,validModel=true,delay=false,bones=true,requests={}}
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
            f.creates+=1;f.last_dynamic=a[5]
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
        elseif name=="ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND"then return true,1.25
        elseif name=="PED::GET_PED_BONE_INDEX" then return true,if f.bones then 1 else -1
        elseif name=="ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE" then return true,0,0,0
        elseif name=="OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY" then f.world[a[1]].z=0; return true,true
        elseif name=="OBJECT::_SET_OBJECT_SCALE"then assert(sig=="h,f32->");f.world[a[1]].scale=a[2];return true
        elseif name=="ENTITY::ATTACH_ENTITY_TO_ENTITY" then f.attached+=1; f.last_attachment=a;f.world[a[1]].parent=a[2];f.local_drift=nil;return true
        elseif name=="ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS"then
            local p=f.last_attachment;local d=f.local_drift or {0,0,0}
            return true,(p and p[4]or 0)+d[1],(p and p[5]or 0)+d[2],(p and p[6]or 0)+d[3]
        elseif name=="ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY"then return true,f.world[a[1]].parent==a[2]
        elseif name=="ENTITY::PROCESS_ENTITY_ATTACHMENTS"then assert(sig=="h->"and a[1]:sub(1,3)=="ped");f.processed+=1;return true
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
    f:advance(.1); assert(f.attached>0 and f.last_dynamic==false); f.engine.stop_all(); assert(next(f.engine.states)==nil); assert(next(f.world)==nil)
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
check("native props finish queued decoding before requesting the body calibration",function()
    local f=fixture();Tracks.native={ready=function()return true end,update=function()end,release=function()end}
    local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";d.native_anim={dict="test",clip="test",duration=.1};d.bone="SKEL_R_Hand";d.ground_align=false;d.track_hips=false
    f.engine.defs.native=d;f.engine.ready(true);f.engine.start("ped1",{id="native"},true)
    local _,state=next(f.engine.states);assert(state.stage=="loading_motion"and f.creates==0 and #f.requests==0)
    f:advance(.3);assert(state.motion and #f.requests>0 and f.creates==0)
    f.engine.reply({ped=string.rep("0",28).."ped1",clip="native",tag="1",qx="0",qy="0",qz="0",qw="1",elapsed="0",rate="1",scale="1",fps="30",frames="3",loop_start="0",loop_blend="0",loop="1"})
    f:advance(.2);assert(f.creates==1 and f.attached>0 and f.last_dynamic==true);f.engine.stop_all();assert(next(f.world)==nil)
end)
check("uniform source scale applies only to the owned spawned object",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot);d.scale=.4;f.engine.defs.small=d
    f.engine.start("ped1",{id="small"},true);f:advance(.2)
    local _,obj=next(f.world);assert(obj and obj.scale==.4);f.engine.stop_all();assert(next(f.world)==nil)
end)
check("root-space vehicles follow the actor ground frame without hand scale or rotation",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";d.root_space=true;d.bone=nil;d.ground_align=false;d.track_hips=false
    f.engine.defs.rootcar=d;f.engine.ready(true);f.engine.start("ped1",{id="rootcar"},true)
    f.engine.reply({ped=string.rep("0",28).."ped1",clip="rootcar",tag="1",qx="0",qy="0",qz="1",qw="0",elapsed="0",rate="1",scale="2",fps="30",frames="3",loop_start="0",loop_blend="0",loop="1"})
    f.engine.tick(.05);f.engine.tick(.025);assert(f.last_attachment[3]==-1)
    assert(math.abs(f.last_attachment[6]+1.25)<1e-6,"Actor root must follow the measured ground offset")
    assert(math.abs(f.last_attachment[4]-3)<1e-6,"Hand retarget scale/rotation must not move the vehicle")
    f.engine.stop_all();assert(next(f.world)==nil)
end)
check("traversal props accept and rebase the original moving clip clock",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";d.bone="SKEL_R_Hand";d.ground_align=false;d.track_hips=false
    d.move_clip="motion_move";d.clock_offset=1;f.engine.defs.motion=d
    f.engine.ready(true);f.engine.start("ped1",{id="motion"},true)
    assert(#f.requests==2 and f.requests[1].clip=="motion"and f.requests[2].clip=="motion_move")
    f.engine.reply({ped=string.rep("0",28).."ped1",clip="motion_move",tag="1",qx="0",qy="0",qz="0",qw="1",elapsed=".5",rate="1",scale="1",fps="30",frames="2",loop_start="0",loop_blend="0",loop="1"})
    local state=f.engine.states["ped1:1"];assert(state.reference.frames==3 and state.reference.loop_start==1 and math.abs(state.reference.elapsed-(.5+1/30))<1e-6)
    f:advance(.1);assert(f.creates==1 and f.attached>0)
end)
check("walking prop aliases come from the emote without per-prop special cases",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";d.bone="SKEL_R_Hand";d.ground_align=false;d.track_hips=false
    f.engine.defs.walker=d;f.engine.ready(true)
    f.engine.start("ped1",{id="walker",walk=true,move_pose="walker_loop"},true)
    assert(#f.requests==2 and f.requests[2].clip=="walker_loop")
    local reply={ped=string.rep("0",28).."ped1",clip="walker_loop",tag="1",qx="0",qy="0",qz="0",qw="1",elapsed=".5",rate="1",scale="1",fps="30",frames="2",loop_start="0",loop_blend="0",loop="1"}
    f.engine.reply(reply);f:advance(.1)
    local state=f.engine.states["ped1:1"];assert(state.reference.loop_start==1 and f.attached>0)
    reply.clip="walker";reply.frames="3";reply.loop_start="1";reply.elapsed=".6"
    f.engine.reply(reply);assert(state.reference.loop_start==1 and state.reference.elapsed==.6)
    f.engine.stop_all();assert(next(f.world)==nil)
end)
check("a traversal emote using the same clip requests one reference",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";f.engine.defs.same=d;f.engine.ready(true)
    f.engine.start("ped1",{id="same",walk=true,move_pose="same"},true)
    assert(#f.requests==1 and f.requests[1].clip=="same")
end)
check("independent finger grips bypass source root offsets and character scale",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";d.grip={side="r"};d.bone=nil;d.ground_align=false;d.track_hips=false
    f.engine.defs.held=d;f.engine.ready(true)
    local original=Tracks.grip;local samples=0
    Tracks.grip=function(st)
        assert(st.ped=="ped1"and st.def.grip.side=="r");samples+=1
        return {.1,.2,.3},{0,0,0,1}
    end
    f.engine.start("ped1",{id="held"},true)
    f.engine.reply({ped=string.rep("0",28).."ped1",clip="held",tag="1",qx="0",qy="0",qz="1",qw="0",elapsed="0",rate="1",scale="2",fps="30",frames="3",loop_start="0",loop_blend="0",loop="1"})
    f:advance(.2)
    assert(samples>0 and f.last_dynamic==false and f.last_attachment[3]==-1)
    for i,value in ipairs({.1,.2,.3})do assert(math.abs(f.last_attachment[i+3]-value)<1e-6)end
    f.engine.stop_all();assert(next(f.world)==nil);Tracks.grip=original
end)
check("source finger contact uses the sampled motion instead of a rigid grip",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";d.grip={side="r",source_motion=true};d.bone=nil;d.ground_align=false;d.track_hips=false
    f.engine.defs.contact=d;f.engine.ready(true)
    local original=Tracks.grip;Tracks.grip=function()return {.1,.2,.3},{0,0,0,1}end
    f.engine.start("ped1",{id="contact"},true)
    f.engine.reply({ped=string.rep("0",28).."ped1",clip="contact",tag="1",qx="0",qy="0",qz="1",qw="0",elapsed="0",rate="1",scale="2",fps="30",frames="3",loop_start="0",loop_blend="0",loop="1"})
    f.engine.tick(.05);f.engine.tick(.025)
    assert(f.last_attachment[3]==-1 and f.last_attachment[4]>.1,"Original motion must compose with the live grip")
    assert(math.abs(f.last_attachment[5]-.2)<1e-6 and math.abs(f.last_attachment[6]-.3)<1e-6)
    f.engine.stop_all();Tracks.grip=original
end)
check("static vehicle links persist while native clips update and detached links recover",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";d.root_space=true;d.bone=nil;d.ground_align=false;d.track_hips=false
    d.native_anim={dict="test",clip="test",duration=.1}
    local previous=Tracks.native;local updates=0
    Tracks.native={ready=function()return true end,update=function()updates+=1 end,release=function()end}
    f.engine.defs.stable=d;f.engine.ready(true);f.engine.start("ped1",{id="stable"},true);f:advance(.3)
    local state=f.engine.states["ped1:1"];assert(state.motion)
    for frame=1,2 do buffer.copy(state.motion.bytes,frame*28,state.motion.bytes,0,28)end
    f.engine.reply({ped=string.rep("0",28).."ped1",clip="stable",tag="1",qx="0",qy="0",qz="0",qw="1",elapsed="0",rate="1",scale="1",fps="30",frames="3",loop_start="0",loop_blend="0",loop="1"})
    f:advance(1);assert(f.attached==1 and updates>10,"A retained link must not stop native animation updates")
    assert(f.processed>=updates,"Moving links must resolve against the current posed skeleton without recreating them")
    f.world[state.obj].parent=nil;f:advance(.6);assert(f.attached==2,"A broken link must reattach")
    f.local_drift={-5.6,-4.4,0};f:advance(.05)
    assert(f.attached==3 and f.world[state.obj].parent=="ped1","A bound native mover must recover its actual local offset")
    f:advance(.2);assert(f.attached==3,"Correcting native mover drift must retain the healthy link afterwards")
    f.engine.stop_all();Tracks.native=previous
end)
check("native startup resolves the parent first and repairs a detached link within the same tick",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion="vi_emotes_prop_baller";d.root_space=true;d.bone=nil;d.ground_align=false;d.track_hips=false
    d.native_anim={dict="test",clip="test",duration=.1}
    local previous=Tracks.native;local updates=0
    Tracks.native={ready=function()return true end,release=function()end,update=function(st)
        updates+=1
        assert(f.processed>=updates,"The parent must resolve before native startup reads its transform")
        assert(f.world[st.obj].parent=="ped1")
        f.world[st.obj].parent=nil
        return true
    end}
    f.engine.defs.startup=d;f.engine.ready(true);f.engine.start("ped1",{id="startup"},true);f:advance(.3)
    f.engine.reply({ped=string.rep("0",28).."ped1",clip="startup",tag="1",qx="0",qy="0",qz="0",qw="1",elapsed="0",rate="1",scale="1",fps="30",frames="3",loop_start="0",loop_blend="0",loop="1"})
    f:advance(.15)
    local st=f.engine.states["ped1:1"]
    assert(updates>0 and f.world[st.obj].parent=="ped1","Startup detachment must recover immediately")
    assert(f.processed>=2*updates,"Repaired links must also resolve before the tick ends")
    f.engine.stop_all();Tracks.native=previous
end)
check("static props resolve every frame while retaining healthy links",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion=nil;d.track_hips=false;d.ground_align=false;f.engine.defs.static=d
    f.engine.start("ped1",{id="static"},true);f:advance(.1)
    local links,resolved=f.attached,f.processed
    f:advance(.6)
    assert(f.attached==links,"A healthy static link must remain intact")
    assert(f.processed==resolved+24,"Every static prop tick must resolve its parent before and after upkeep")
    local st=f.engine.states["ped1:1"]
    f.world[st.obj].parent=nil;f:advance(.6)
    assert(f.attached==links+1 and f.world[st.obj].parent=="ped1","Detached static props must recover")
    f.engine.stop_all()
end)
check("unchanged hip offsets still resolve the current posed skeleton",function()
    local f=fixture();f.engine.start("ped1",{id="officechariot"},true);f:advance(.1)
    local links,resolved=f.attached,f.processed
    f:advance(.3)
    assert(f.attached==links and f.processed==resolved+12,"An unchanged hip offset must not skip parent resolution")
    f.engine.stop_all()
end)
check("static attachment upkeep pauses and resumes with the game",function()
    local f=fixture();local d=table.clone(f.engine.defs.officechariot)
    d.motion=nil;d.track_hips=false;d.ground_align=false;f.engine.defs.static=d
    f.engine.start("ped1",{id="static"},true);f:advance(.1)
    local resolved=f.processed;f.paused=true;f:advance(.3)
    assert(f.processed==resolved)
    f.paused=false;f:advance(.1);assert(f.processed==resolved+4)
    f.engine.stop_all()
end)
print(`{passed} prop lifecycle tests passed.`)

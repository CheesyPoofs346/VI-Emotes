local fs=require("@lune/fs")
local luau=require("@lune/luau")
local Clock=luau.load(fs.readFile("scripts/lib/vi_emotes_fx_clock.luau"),{injectGlobals=true})()
local Catalog=luau.load(fs.readFile("scripts/lib/vi_emotes_fx_catalog.luau"),{injectGlobals=true})()
local passed=0
local function check(name,f)f();passed+=1;print("PASS "..name)end
check("source events retain exact durations, offsets and hand sockets",function()
 local a=Catalog.fn_advanced_math_1c6b5ec9
 assert(#a.events==8 and a.events[1].socket=="lowerarm_twist_01_l")
 assert(a.events[3].time==.626618 and a.events[3].offset[3]==1.75)
 local b=Catalog.fn_grand_salute_4cfa4b40
 assert(#b.events==1 and b.events[1].time==1.3490615)
end)
check("source root height uses a measured actor frame without a hardcoded model height",function()
 assert(Clock.root_height(.87)and Clock.root_height(1.15))
 assert(not Clock.root_height(0/0)and not Clock.root_height(-1)and not Clock.root_height(nil))
end)
check("body intro and second montage section use the same notify timeline",function()
 local r={elapsed=12,rate=1,fps=30,frames=619,loop_start=309,loop=true}
 local t,s=Clock.phase(r,0,Catalog.fn_grand_salute_4cfa4b40.sections)
 assert(s==2 and math.abs(t-1.7)<.00001)
 t,s=Clock.phase(r,12,Catalog.fn_grand_salute_4cfa4b40.sections)
 assert(s==2 and t>=0 and t<10.3)
end)
check("rates and actual clip loops drive repeat events without wall clock drift",function()
 local r={elapsed=6.7,rate=2,fps=30,frames=204,loop_start=0,loop=true}
 local t=Clock.phase(r,.1,Catalog.fn_advanced_math_1c6b5ec9.sections)
 assert(math.abs(t-.1)<.00001)
 local e={time=.1,duration=.5}
 assert(Clock.active(e,.1)and not Clock.active(e,.6)and not Clock.active(e,.099))
 assert(Clock.alpha(e,.1)==0 and Clock.alpha(e,.35)==1)
end)
check("invalid native clocks cannot cause invalid sizes or unbounded rates",function()
 for _,rate in {0,-1,5,0/0}do
  assert(not Clock.reference({elapsed="0",rate=rate,fps="30",frames="204",loop_start="0"}))
 end
 assert(Clock.reference({elapsed="1",rate="1",fps="30",frames="204",loop_start="0",loop="1"}).loop)
end)
check("world sprites respect camera direction, distance and resolution",function()
 local c={position={0,0,0},pitch=0,yaw=0,roll=0,fov=90}
 local x,y,s=Clock.project(c,{0,2,0},1920,1080,.4)
 assert(math.abs(x-960)<.001 and math.abs(y-540)<.001 and math.abs(s-108)<.001)
 assert(not Clock.project(c,{0,-2,0},1920,1080,.4))
 local _,_,near=Clock.project(c,{0,1,0},1920,1080,.4);assert(math.abs(near-s*2)<.001)
 c.yaw=90;x,y=Clock.project(c,{-2,0,0},1920,1080,.4)
 assert(math.abs(x-960)<.001 and math.abs(y-540)<.001)
end)
local function runtime()
 local ticks,huds,events={},{},{}
 local logs,images,natives={},0,{}
 local anchors={}
 local in_tick=false
 local mock={events={},ui={},native={}}
 mock.events.on=function(n,f)events[n]=f end
 mock.events.emit=function(n,m)if events[n]then events[n](m)end end
 mock.on_tick=function(f)table.insert(ticks,f)end
 mock.ui.on_hud=function(f)table.insert(huds,f)end
 mock.ui.viewport_size=function()return 1920,1080 end
 mock.ui.draw_image=function()images+=1;return true end
 mock.native.handle_valid=function()return true end
 mock.joaat=function(n)return n end
 mock.native.call=function(n,...)
  assert(in_tick,"Native call outside script tick: "..n)
  table.insert(natives,n)
  if n=="PLAYER::PLAYER_PED_ID"then return string.rep(string.char(1),16)end
  if n=="ENTITY::GET_ENTITY_MODEL"then return 1 end
  if n=="ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND"then return 1.05 end
  if n=="PED::GET_PED_BONE_INDEX"then return 2 end
  if n=="ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE"then return 0,2,0 end
  if n=="ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS"then return 0,2,0 end
  if n=="ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS"then
   local a={...};table.insert(anchors,{a[3],a[4],a[5]});return 0,2,a[5]
  end
  if n=="ENTITY::IS_ENTITY_OCCLUDED"then return false end
  if n=="CAMERA::GET_FINAL_RENDERED_CAM_COORD"then return 0,0,0 end
  if n=="CAMERA::GET_FINAL_RENDERED_CAM_ROT"then return 0,0,0 end
  if n=="CAMERA::GET_FINAL_RENDERED_CAM_FOV"then return 90 end
  if n=="GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD"then
   local args={...};buffer.writef32(args[5],0,.6);buffer.writef32(args[6],0,.4);return true
  end
  if n=="STREAMING::HAS_NAMED_PTFX_ASSET_LOADED"then return true end
  return 0
 end
 mock.log=function(m)table.insert(logs,m)end;mock.on_unload=function()end
 luau.load(fs.readFile("scripts/vi_emotes_fx.luau"),{environment={vise=mock,require=function(n)return if n=="vi_emotes_fx_clock"then Clock else Catalog end},injectGlobals=true})()
 local ped=string.rep("01",16)
 local function play(id)mock.events.emit("vi_emotes:pose",{cmd="play",clip=id,ped=ped})end
 local function reference(id,time)
  mock.events.emit("vi_emotes:pose_status",{cmd="prop_reference",ped=ped,clip=id,tag="2167660057",elapsed=tostring(time),rate="1",fps="30",frames="619",loop_start="0",loop="1"})
 end
 local function tick()in_tick=true;for _,f in ticks do f(.016)end;in_tick=false;for _,f in huds do f()end end
 return {play=play,reference=reference,tick=tick,events=mock.events,images=function()return images end,natives=natives,ped=ped,anchors=anchors}
end
check("live lifecycle draws only after native readiness and stops on unrelated dances",function()
 local r=runtime();local id="fn_advanced_math_1c6b5ec9"
 r.play(id);r.tick();assert(r.images()==0)
 r.reference(id,1);r.tick();assert(r.images()>0)
 r.play("other");local n=r.images();r.tick();assert(r.images()==n)
 r.reference(id,1);r.tick();assert(r.images()==n,"Stale reference revived stopped effects")
end)
check("pause and explicit stop clear visible glyphs immediately",function()
 local r=runtime();local id="fn_advanced_math_1c6b5ec9";r.play(id);r.reference(id,1);r.tick()
 local n=r.images();r.events.emit("vi_emotes:pose_status",{cmd="paused",value="1"});r.tick();assert(r.images()==n)
 r.events.emit("vi_emotes:pose_status",{cmd="paused",value="0"});r.tick();assert(r.images()>n)
 r.events.emit("vi_emotes:pose",{cmd="stop",ped=r.ped});n=r.images();r.tick();assert(r.images()==n)
end)
check("math notify offsets originate at the measured foot plane instead of the capsule centre",function()
 local r=runtime();local id="fn_advanced_math_1c6b5ec9";r.play(id);r.reference(id,1);r.tick()
 assert(#r.anchors>0)
 assert(math.abs(r.anchors[1][3]-(1.75-1.05))<.00001,"Source notify height was applied above the character twice")
end)
check("rejected fireworks reconstruction cannot silently return as source playback",function()
 local r=runtime();local id="fn_grand_salute_4cfa4b40";r.play(id);r.reference(id,2)
 for _=1,8 do r.tick()end
 local n=0;for _,name in r.natives do if name=="GRAPHICS::_TRIGGER_PARTICLE_FX_NON_LOOPED_AT_COORD"then n+=1 end end
 assert(n==0 and r.images()==0,"Source port is pending; do not substitute invented native bursts or radial dots")
end)
check("original VM samples carry blue source color, size curves and per-renderer pivots",function()
 local event=Catalog.fn_advanced_math_1c6b5ec9.events[5]
 assert(event.kind=="divide"and #event.source_emitters==3)
 local pivots={}
 for _,emitter in event.source_emitters do
  local row=Clock.source_sample(emitter,emitter.lifetime*.5)
  assert(row and row[6]==0 and row[8]>row[7]and row[7]>0)
  assert(row[4]>0 and row[5]>0)
  if emitter.glyph=="dot"then table.insert(pivots,emitter.pivot[2])end
  assert(Clock.source_sample(emitter,emitter.lifetime)==nil)
 end
 assert(#pivots==2 and math.abs(pivots[1]-pivots[2])>.7)
end)
check("billboard size stays positive independent of camera bearing",function()
 assert(Clock.pixels(2,90,1080,.4)>0)
 assert(not Clock.pixels(0,90,1080,.4))
 assert(not Clock.pixels(2,0/0,1080,.4))
 assert(math.abs(Clock.pixels(2,90,1080,.4)-Clock.pixels(4,90,1080,.4)*2)<.001)
end)
check("read-only probes discover already playing effects after hot reload",function()
 local r=runtime();local id="fn_advanced_math_1c6b5ec9"
 r.tick();assert(r.images()==0)
 r.reference(id,1);r.tick();assert(r.images()>0)
 r.events.emit("vi_emotes:pose",{cmd="stop",ped=r.ped})
 local n=r.images();r.reference(id,1);r.tick();assert(r.images()==n)
end)
print("Passed "..passed.." effects checks")

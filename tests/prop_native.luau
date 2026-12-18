local fs=require("@lune/fs")
local luau=require("@lune/luau")
local function module()return luau.load(fs.readFile("scripts/lib/vi_emotes_prop_native.luau"),{injectGlobals=true})()end
local passed=0
local function check(name,fn)fn();passed+=1;print("PASS "..name)end
check("native packet supplies a nonempty normalized clip range and positive blend deltas",function()
    local p=module().packet(11,22,1.25,.4,true)
    assert(buffer.len(p)==0x90 and buffer.readu32(p,8)==11 and buffer.readu32(p,12)==22)
    assert(math.abs(buffer.readf32(p,0x18)-1.25)<1e-6 and buffer.readi32(p,0x1c)==0)
    assert(math.abs(buffer.readf32(p,0x10)-.4)<1e-6 and buffer.readf32(p,0x14)==1)
    assert(buffer.readf32(p,0x10)<buffer.readf32(p,0x14))
    assert(buffer.readf32(p,0x20)==8 and buffer.readf32(p,0x24)==8 and buffer.readf32(p,0x50)==-1)
    assert(buffer.readi32(p,0x28)==-1 and buffer.readu32(p,0x40)==0x80)
    assert(buffer.readu32(p,0x38)==0x101 and buffer.readu32(p,0x3c)==0)
    assert(buffer.readu8(p,0x88)==1,"Private banks must not wait on an absent logical clip-set definition")
    assert(not pcall(module().packet,1,2,0/0,0,true))
    for _,phase in {-1,0,.5,1,2}do
        local q=module().packet(1,2,1,phase,true)
        assert(buffer.readf32(q,0x10)>=0 and buffer.readf32(q,0x10)<buffer.readf32(q,0x14)and buffer.readf32(q,0x14)<=1)
    end
end)
local function state()
    return {obj="object",model_name="van",def={native_anim={dict="dict",clip="clip",duration=329/30}},reference={elapsed=0,rate=1,fps=30,frames=658,loop_start=329,loop=true},reference_at=0}
end
check("dictionary ownership stays live until the last prop releases it",function()
    local m=module();local a,b=state(),state();local requests,releases=0,0
    local function call(n)
        if n=="STREAMING::REQUEST_ANIM_DICT"then requests+=1
        elseif n=="STREAMING::REMOVE_ANIM_DICT"then releases+=1
        elseif n=="STREAMING::HAS_ANIM_DICT_LOADED"then return true,true end
        return true,nil
    end
    assert(m.ready(a,call,function()return 1 end));assert(m.ready(b,call,function()return 1 end));assert(requests==1)
    m.release(a,call);assert(releases==0);m.release(b,call);assert(releases==1)
end)
check("body loop phase drives the source prop phase",function()
    local m=module();local s=state();local p=m.phase(s,329/30);assert(p<1e-6)
    p=m.phase(s,658/30+.5);assert(math.abs(p-.5/(329/30))<1e-6)
end)
check("native play is confirmed by the game query and rate changes preserve phase",function()
    local m=module();local s=state();local calls,logs=0,0;local last
    local function call(n,sig,...)
        if n=="STREAMING::HAS_ANIM_DICT_LOADED"or n=="ENTITY::IS_ENTITY_PLAYING_ANIM"then return true,true end
        if n=="TASK::PLAY_ENTITY_SCRIPTED_ANIM"then assert(sig=="h,buf->","VISE accepts buffers through buf, not ptr");calls+=1;local a={...};last=a[2]end
        return true,nil
    end
    m.update(s,call,function(n)return if n=="dict"then 1 else 2 end,0,function()logs+=1 end)
    assert(calls==1 and logs==1 and s.anim_verified)
    m.update(s,call,function()return 1 end,.1,function()logs+=1 end);assert(calls==1 and logs==1)
    s.reference.rate=1.5;m.update(s,call,function()return 1 end,.2,function()logs+=1 end)
    assert(calls==2 and math.abs(buffer.readf32(last,0x18)-1.5)<1e-6)
    m.release(s,call)
end)
check("a rejected native play stops retrying",function()
    local m=module();local s=state();local count=0
    local function call(n)
        if n=="STREAMING::HAS_ANIM_DICT_LOADED"then return true,true end
        if n=="TASK::PLAY_ENTITY_SCRIPTED_ANIM"then count+=1;return false,nil end
        return true,nil
    end
    m.update(s,call,function()return 1 end,0,function()end);m.update(s,call,function()return 1 end,1,function()end)
    assert(count==1 and s.anim_failed);m.release(s,call)
end)
check("timed sections preload unique banks and switch at the source boundary",function()
    local m=module();local s=state();s.reference.frames=600;s.reference.loop_start=0
    s.def.native_anim={dict="a",clip="c",duration=2,sections={{dict="a",clip="c",duration=2,time=1,length=2,loop=false},{dict="b",clip="d",duration=3,time=3,length=3,loop=true}}}
    local requested,removed,plays={},{},{}
    local function call(n,sig,...)
        local a={...}
        if n=="STREAMING::HAS_ANIM_DICT_LOADED"or n=="ENTITY::IS_ENTITY_PLAYING_ANIM"then return true,true end
        if n=="STREAMING::REQUEST_ANIM_DICT"then requested[a[1]]=true end
        if n=="STREAMING::REMOVE_ANIM_DICT"then removed[a[1]]=true end
        if n=="TASK::PLAY_ENTITY_SCRIPTED_ANIM"then table.insert(plays,a[2])end
        return true,nil
    end
    local function hash(n)return ({a=1,b=2,c=3,d=4})[n]end
    m.update(s,call,hash,0,function()end);assert(#plays==0 and requested[1]and requested[2])
    m.update(s,call,hash,1,function()end);assert(#plays==1 and buffer.readu32(plays[1],8)==1 and buffer.readu32(plays[1],0x38)==0x102)
    m.update(s,call,hash,3.5,function()end);assert(#plays==2 and buffer.readu32(plays[2],8)==2 and math.abs(buffer.readf32(plays[2],0x10)-1/6)<1e-5)
    m.update(s,call,hash,20.5,function()end);assert(#plays==2,"Wait before the next intro section")
    m.update(s,call,hash,21,function()end);assert(#plays==3 and buffer.readu32(plays[3],8)==1)
    m.release(s,call);assert(removed[1]and removed[2])
end)
check("a failed section does not prevent the following source clip",function()
    local m=module();local s=state();s.def.native_anim.sections={{dict="one",clip="c",duration=2,time=0},{dict="two",clip="d",duration=2,time=2}};local plays=0
    local function call(n)
        if n=="STREAMING::HAS_ANIM_DICT_LOADED"then return true,true end
        if n=="TASK::PLAY_ENTITY_SCRIPTED_ANIM"then plays+=1;return plays>1,nil end
        return true,false
    end
    local function hash(n)return if n=="one"then 1 else 2 end
    m.update(s,call,hash,0,function()end);assert(s.anim_failed)
    m.update(s,call,hash,2,function()end);assert(plays==2 and not s.anim_failed)
    m.release(s,call)
end)
check("single-clip loop phase keeps advancing beyond its source section length",function()
    local m=module();local s=state();s.def.native_anim.duration=1;s.def.native_anim.length=1
    local phase=m.phase(s,1.25);assert(math.abs(phase-.25)<1e-6)
end)
check("absolute source clips can omit the stock task mode without losing required defaults",function()
    local m=module()
    for _,loop in {true,false}do
        local p=m.packet(11,22,1,.2,loop,true)
        assert(buffer.readu32(p,0x38)==(if loop then 1 else 2))
        assert(buffer.readi32(p,0x28)==-1 and buffer.readf32(p,0x50)==-1 and buffer.readu8(p,0x88)==1)
    end
end)
check("walking clip transitions restart the prop at the current source phase",function()
    local m=module();local s=state();s.reference.clip="standing";local plays={}
    local function call(n,_,...)
        if n=="STREAMING::HAS_ANIM_DICT_LOADED"or n=="ENTITY::IS_ENTITY_PLAYING_ANIM"then return true,true end
        if n=="TASK::PLAY_ENTITY_SCRIPTED_ANIM"then table.insert(plays,({...})[2])end
        return true,nil
    end
    m.update(s,call,function()return 1 end,0,function()end)
    s.reference.clip="moving";s.reference.elapsed=2;s.reference_at=.1
    m.update(s,call,function()return 1 end,.1,function()end)
    assert(#plays==2 and math.abs(buffer.readf32(plays[2],0x10)-2/s.def.native_anim.duration)<1e-6)
end)
check("measured source phase drift is corrected with a bounded restart",function()
    local m=module();local s=state();local plays=0;local actual=0
    local function call(n)
        if n=="STREAMING::HAS_ANIM_DICT_LOADED"or n=="ENTITY::IS_ENTITY_PLAYING_ANIM"then return true,true end
        if n=="ENTITY::GET_ENTITY_ANIM_CURRENT_TIME"then return true,actual end
        if n=="TASK::PLAY_ENTITY_SCRIPTED_ANIM"then plays+=1 end
        return true,nil
    end
    m.update(s,call,function()return 1 end,0,function()end);assert(plays==1)
    m.update(s,call,function()return 1 end,.5,function()end);assert(plays==2)
    m.update(s,call,function()return 1 end,.8,function()end);assert(plays==2)
    actual=1.6/s.def.native_anim.duration
    m.update(s,call,function()return 1 end,1.6,function()end);assert(plays==2,"A synchronized prop must not restart")
end)
check("a startup at nonzero phase cannot seek twice using the preceding task's clock",function()
    local m=module();local s=state();s.reference.elapsed=2;local plays=0
    local function call(n)
        if n=="STREAMING::HAS_ANIM_DICT_LOADED"or n=="ENTITY::IS_ENTITY_PLAYING_ANIM"then return true,true end
        if n=="ENTITY::GET_ENTITY_ANIM_CURRENT_TIME"then return true,0 end
        if n=="TASK::PLAY_ENTITY_SCRIPTED_ANIM"then plays+=1 end
        return true,nil
    end
    assert(m.update(s,call,function()return 1 end,0,function()end)==true)
    assert(plays==1,"A stale phase reading must not enqueue a duplicate startup")
    m.release(s,call)
end)
print(tostring(passed).." native prop animation tests passed")

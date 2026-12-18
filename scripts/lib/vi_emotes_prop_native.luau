-- Native prop clip playback; banks are private to the imported prop catalog.
local M={}
local refs={}
local function finite(x)return type(x)=="number"and x==x and math.abs(x)<1e30 end
function M.packet(dict,clip,rate,phase,loop,absolute)
    assert(finite(rate)and rate>0 and rate<=4 and finite(phase),"Invalid native prop phase")
    local p=buffer.create(0x90)
    buffer.writeu32(p,0x08,dict);buffer.writeu32(p,0x0c,clip)
    -- Clip range, not blend deltas: the native node defaults to [0,1].
    -- An equal 16/16 range rejects the clip during task initialization.
    buffer.writef32(p,0x10,math.clamp(phase,0,.999999));buffer.writef32(p,0x14,1)
    buffer.writef32(p,0x18,rate);buffer.writei32(p,0x1c,0)
    buffer.writef32(p,0x20,8);buffer.writef32(p,0x24,8)
    -- Unspecified values and common flags captured from bound stock requests.
    buffer.writei32(p,0x28,-1);buffer.writef32(p,0x50,-1)
    local flags=if loop then 1 else 2
    if not absolute then flags+=0x100 end
    buffer.writeu32(p,0x38,flags)
    buffer.writeu32(p,0x40,0x80)
    -- Constructor inverts this byte into task+0x118. Zero there selects
    -- the single streaming-bank startup path instead of a logical clip set.
    buffer.writeu8(p,0x88,1)
    return p
end
function M.ready(st,call,hash)
    local def=st.def.native_anim
    if not def then return true end
    if not st.anim_banks then
        st.anim_banks={}
        for _,section in def.sections or {def} do
            local dict=hash(section.dict)
            if not st.anim_banks[dict] then
                local count=refs[dict]or 0
                if count==0 then call("STREAMING::REQUEST_ANIM_DICT","u32->",dict)end
                refs[dict]=count+1;st.anim_banks[dict]=true
            end
        end
        st.anim_dict=hash(def.dict);st.anim_clip=hash(def.clip)
    end
    for dict in st.anim_banks do
        local ok,loaded=call("STREAMING::HAS_ANIM_DICT_LOADED","u32->b",dict)
        if not ok or loaded~=true then return false end
    end
    return true
end
function M.phase(st,now)
    local r=st.reference;local def=st.def.native_anim
    if not r or not def then return nil end
    local elapsed=r.elapsed+math.max(0,now-(st.reference_at or now))*r.rate
    local f=math.max(0,elapsed*r.fps)
    if r.loop and f>=r.frames then f=r.loop_start+(f-r.loop_start)%(r.frames-r.loop_start)
    elseif not r.loop then f=math.min(f,r.frames-1)end
    local time=f/r.fps;local index=1
    if def.sections then
        for i,section in def.sections do
            if time>=section.time then index=i else break end
        end
        def=def.sections[index]
    end
    local t=math.max(0,time-(def.time or 0));local loop=if st.def.native_anim.sections then def.loop==true else r.loop
    if st.def.native_anim.sections and def.length then t=math.min(t,def.length)end
    if loop then t=t%def.duration else t=math.min(t,def.duration)end
    return math.clamp(t/def.duration,0,.999999),r.rate,loop,def,index,time
end
function M.update(st,call,hash,now,log)
    if not st.obj or not M.ready(st,call,hash)then return end
    local phase,rate,loop,def,index,time=M.phase(st,now)
    if not phase then return end
    if st.def.native_anim.sections and time<(def.time or 0) then
        if st.anim_started then call("ENTITY::STOP_ENTITY_ANIM","h,u32,u32,f32->",st.obj,st.anim_clip,st.anim_dict,16)end
        st.anim_started=nil;st.anim_time=time
        return
    end
    local changed=st.anim_section~=index or (st.anim_time and time<st.anim_time-.01)
        or st.anim_reference_clip~=st.reference.clip
    if changed then st.anim_started=nil;st.anim_failed=nil;st.anim_retries=nil;st.anim_checked=nil end
    st.anim_section=index;st.anim_time=time;st.anim_reference_clip=st.reference.clip
    if st.anim_failed then return end
    st.anim_dict=hash(def.dict);st.anim_clip=hash(def.clip)
    local started=false
    if not st.anim_started or (st.anim_rate and math.abs(st.anim_rate-rate)>.001)then
        local packet=M.packet(st.anim_dict,st.anim_clip,rate,phase,loop,st.def.native_anim.absolute==true)
        local ok,err=call("TASK::PLAY_ENTITY_SCRIPTED_ANIM","h,buf->",st.obj,packet)
        st.anim_started=now;st.anim_rate=rate;st.anim_verified=false
        if not ok then st.anim_failed=true;log("prop animation call failed: "..(st.model_name or "?")..": "..tostring(err));return end
        started=true
    end
    if now-(st.anim_checked or -10)<.25 then return started end
    st.anim_checked=now
    local ok,playing=call("ENTITY::IS_ENTITY_PLAYING_ANIM","h,u32,u32,i32->b",st.obj,st.anim_dict,st.anim_clip,1)
    if ok and playing then
        if not st.anim_verified then st.anim_verified=true;log("prop animation playing: "..(st.model_name or "?"))end
        local measured,actual=call("ENTITY::GET_ENTITY_ANIM_CURRENT_TIME","h,u32,u32->f32",st.obj,st.anim_dict,st.anim_clip)
        -- A newly queued task may still report the preceding task's phase.
        -- Give this startup its own tick instead of enqueueing it twice.
        if not started and measured and finite(actual)and actual>=0 and actual<=1 then
            local error=math.abs(actual-phase)
            if loop then error=math.min(error,1-error)end
            -- Seek through the verified start-range packet: this build has no
            -- SET_ENTITY_ANIM_CURRENT_TIME native. Ignore normal frame latency.
            if error*def.duration>3/st.reference.fps and now-(st.anim_corrected or -10)>=1 then
                local packet=M.packet(st.anim_dict,st.anim_clip,rate,phase,loop,st.def.native_anim.absolute==true)
                local corrected=call("TASK::PLAY_ENTITY_SCRIPTED_ANIM","h,buf->",st.obj,packet)
                if corrected then
                    st.anim_corrected=now;st.anim_started=now;started=true
                    st.anim_corrections=(st.anim_corrections or 0)+1
                    if st.anim_corrections<=4 then
                        log(string.format("prop source-clock correction: %s clip=%s drift=%.4fs count=%d",
                            st.model_name or "?",st.reference.clip or "?",error*def.duration,st.anim_corrections))
                    end
                end
            end
        end
    elseif now-st.anim_started>2 then
        if (st.anim_retries or 0)<1 then st.anim_retries=(st.anim_retries or 0)+1;st.anim_started=nil
        else st.anim_failed=true;log("prop animation did not start: "..(st.model_name or "?"))end
    end
    return started
end
function M.release(st,call)
    if not st.anim_banks then return end
    for dict in st.anim_banks do
        local count=math.max(0,(refs[dict]or 1)-1)
        if count==0 then refs[dict]=nil;call("STREAMING::REMOVE_ANIM_DICT","u32->",dict)
        else refs[dict]=count end
    end
    st.anim_banks=nil;st.anim_dict=nil;st.anim_clip=nil;st.anim_started=nil;st.anim_verified=nil
    st.anim_section=nil;st.anim_time=nil;st.anim_failed=nil;st.anim_retries=nil
    st.anim_reference_clip=nil;st.anim_corrected=nil;st.anim_corrections=nil
end
return M

-- VI Emotes for VISE (GTA VI 1.0.2.1)
--
-- A port of the RDR2 "Emote Wheel" mod: a Fortnite-style wheel of 8 emotes per page, the
-- RDR2 mod's own 115 emotes (their real body animations, played by the vi-emotes-pose.asi
-- plugin), their intro + loop music, walking emotes, and NPC sync: the people around you
-- dance your emote with you, in time, and keep dancing when you walk away.
--
--   B (hold)            open the wheel, release B to play the highlighted emote
--   B (tap)             stop the emote, or play the last one again
--   In the wheel        1-8 pick a slot, 0 clears it (release = nothing happens),
--                       MOUSE WHEEL, COMMA / PERIOD or PAGE UP / PAGE DOWN change page,
--                       the mouse (with vise-mnk mouse look) or the right stick aims
--   Controller          hold D-pad LEFT to open the wheel, right stick aims,
--                       LB / RB (L1 / R1) change page, B (Circle) cancels, Y (Triangle) toggles NPC sync,
--                       release D-pad LEFT to play; tap D-pad LEFT stops / repeats last emote
--   Y                   NPC sync: people nearby dance your emote with you; Y again stops them
--   W during a walking emote (marked "W" in the wheel) walks while you dance;
--   any other move (A, S, D, SPACE) ends the emote.
--
-- Keys avoid VODKA's own keyboard bindings and vise-mnk (I/J/K/L turn the camera there).
-- VISE menu: Insert > Extensions & Custom Menus > VI Emotes.
-- Emotes: scripts/lib/vi_emotes_rdr.luau (made by rdr_to_vian.py). Media: scripts/vi_emotes/rdr/.
-- Body animations: scripts/vi_emotes/poses/*.vian + plugins/vi-emotes-pose.asi. Without the
-- plugin (or if it cannot pose a ped) each emote falls back to a GTA dance.

local RDR = require("vi_emotes_rdr")
local has_list, OLD_LIST = pcall(require, "vi_emotes_list")
local has_fn, FN_LIST = pcall(require, "vi_emotes_fortnite")

local has_bridge, MenuBridge = pcall(require, "menu_bridge")
if not has_bridge then
    MenuBridge = nil
end

local TAG = "[VI Emotes] "
local SLOTS = 8
local HOLD_OPEN_S = 0.18
local UI_DIR = "vi_emotes/ui/"
local RDR_DIR = "vi_emotes/rdr/"
local FN_DIR = "vi_emotes/fortnite/"
local MUSIC_DIR = "vi_emotes/music/"
local SETTINGS_VERSION = 5
local MUSIC_GAIN = 0.55       -- overall music level (the menu volume multiplies this)
local WALK_SPEED = 1.4        -- metres a second of GTA's walk (move rate 1)
local DEFAULT_DANCE = 0xAF92DD46 -- stand_dance_techno_high: stand-in when there is no body animation

-- ---------------------------------------------------------------------------
-- Settings (saved in scripts/.data/vi_emotes.json)
-- ---------------------------------------------------------------------------

local DEFAULTS = {
    version = SETTINGS_VERSION,
    wheel_key = "B",
    sync_key = "Y",
    pad_button = "DPAD_LEFT",
    use_pose = true,         -- the RDR2 body animations (vi-emotes-pose plugin)
    party_auto = false,      -- people nearby join in by themselves when you dance
    sync_radius = 500,       -- metres (full streaming radius)
    sync_max = 500,          -- people at most (full rendered crowd)
    cancel_on_move = true,
    music = true,            -- play the emote's music
    music_volume = 1.0,      -- 0.25 .. 2
    ui_sounds = true,        -- wheel tick / open / play sounds
    slow_wheel = true,       -- slow motion while the wheel is open (like the RDR2 mod)
    extra_pages = false,     -- also the GTA dances and the Fortnite-track pages of the first versions
}

local settings = {}
for k, v in pairs(DEFAULTS) do
    settings[k] = v
end

local function load_settings()
    local ok, saved = pcall(vise.storage.get, "settings")
    if ok and type(saved) == "table" then
        local version = tonumber(saved.version) or 1
        for k, v in pairs(saved) do
            if DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) and k ~= "version" then
                settings[k] = v
            end
        end
        if version < 2 then
            -- version 1 used J / P, which VODKA and vise-mnk already use
            settings.wheel_key = DEFAULTS.wheel_key
        end
        if version < 3 then
            -- version 3 is the RDR2 port: sync key and NPC sync numbers of the RDR2 mod
            if type(saved.party_key) == "string" and saved.party_key ~= "P" and saved.party_key ~= "J" then
                settings.sync_key = saved.party_key
            end
        end
        if version < 5 then
            -- version 5 raises NPC sync radius and crowd limit to full CPed pool
            settings.sync_radius = DEFAULTS.sync_radius
            settings.sync_max = DEFAULTS.sync_max
        end
    end
    settings.sync_radius = math.clamp(math.floor(settings.sync_radius), 10, 500)
    settings.sync_max = math.clamp(math.floor(settings.sync_max), 1, 500)
    settings.music_volume = math.clamp(settings.music_volume, 0.25, 2.0)
end

local function save_settings()
    settings.version = SETTINGS_VERSION
    pcall(vise.storage.set, "settings", settings)
end

load_settings()
save_settings()

-- ---------------------------------------------------------------------------
-- Catalog
-- ---------------------------------------------------------------------------

local function hash_of(value): number?
    if type(value) == "number" then
        return value
    end
    if type(value) ~= "string" or value == "" then
        return nil
    end
    if string.sub(value, 1, 2) == "0x" or string.sub(value, 1, 2) == "0X" then
        return tonumber(string.sub(value, 3), 16)
    end
    return vise.joaat(value)
end

local function slug(text: string): string
    local s = string.lower(text)
    s = string.gsub(s, "[^%w]+", "_")
    s = string.gsub(s, "^_+", "")
    s = string.gsub(s, "_+$", "")
    return s
end

-- GTA dances: the stand-in for an RDR2 emote with the same name on the Fortnite page,
-- or one of the dances by turns
local fallback_by_name = {}
local fallback_dances = {}
local function collect_dances(list)
    for _, cat in ipairs(list) do
        for _, e in ipairs(cat.emotes or {}) do
            local h = hash_of(e.hash or e.scenario)
            if h then
                local key = slug(tostring(e.label or ""))
                if fallback_by_name[key] == nil then
                    fallback_by_name[key] = h
                end
                if cat.party == true and #fallback_dances < 24 then
                    table.insert(fallback_dances, h)
                end
            end
        end
    end
end
if has_fn and type(FN_LIST) == "table" then
    collect_dances(FN_LIST)
end
if has_list and type(OLD_LIST) == "table" then
    collect_dances(OLD_LIST)
end

local rdr_emotes = {}
for i, e in ipairs(RDR) do
    local label = tostring(e.label or e.id)
    local id = tostring(e.id)
    table.insert(rdr_emotes, {
        label = label,
        id = id,
        kind = "rdr",
        pose = id,
        party = true,
        loop = e.loops ~= false,
        intro_s = tonumber(e.intro_s) or 0,
        loop_s = tonumber(e.loop_s) or 0,
        walk = e.move == true,
        walk_speed = tonumber(e.move_speed) or 0,
        forward_only = e.forward_only ~= false,
        intro_wav = if e.intro_wav then RDR_DIR .. id .. "/intro.wav" else nil,
        loop_wav = if e.loop_wav then RDR_DIR .. id .. "/loop.wav" else nil,
        icon = RDR_DIR .. id .. "/icon.png",
        hash = fallback_by_name[slug(label)]
            or (if #fallback_dances > 0 then fallback_dances[(i - 1) % #fallback_dances + 1] else DEFAULT_DANCE),
    })
end

local function scenario_emotes(list)
    local out = {}
    for _, cat in ipairs(list) do
        local cat_emotes = {}
        for _, e in ipairs(cat.emotes or {}) do
            local label = tostring(e.label or e.scenario or "?")
            local h = hash_of(e.hash or e.scenario)
            if h then
                table.insert(cat_emotes, {
                    label = label,
                    id = tostring(e.id or e.scenario or slug(label)),
                    kind = "scenario",
                    hash = h,
                    party = if e.party ~= nil then e.party == true else cat.party == true,
                    loop = e.loop ~= false,
                    music = e.music,
                })
            end
        end
        table.insert(out, { title = string.upper(tostring(cat.label)), emotes = cat_emotes })
    end
    return out
end

local all_emotes = {}
local pages = {}        -- { title, emotes }

local function add_pages(title: string, list)
    local count = math.max(1, math.ceil(#list / SLOTS))
    for p = 1, count do
        local slice = {}
        for i = (p - 1) * SLOTS + 1, math.min(p * SLOTS, #list) do
            table.insert(slice, list[i])
            table.insert(all_emotes, list[i])
        end
        if #slice > 0 then
            table.insert(pages, { title = title, emotes = slice })
        end
    end
end

local function build_pages()
    all_emotes = {}
    pages = {}
    add_pages("EMOTE", rdr_emotes)
    if settings.extra_pages then
        for _, list in ipairs({ if has_fn then FN_LIST else nil, if has_list then OLD_LIST else nil }) do
            if type(list) == "table" then
                for _, cat in ipairs(scenario_emotes(list)) do
                    add_pages(cat.title, cat.emotes)
                end
            end
        end
    end
end

build_pages()
vise.log(TAG .. `{#all_emotes} emotes in {#pages} wheel pages`)

-- ---------------------------------------------------------------------------
-- Shared state (tick handlers write, the HUD reads)
-- ---------------------------------------------------------------------------

local ui = {
    wheel_open = false,
    page = 1,
    slot = nil :: number?,
    toast = "",
    toast_t = 0.0,
    playing = nil :: string?,
    walking = false,
    sync_count = 0,
    music_on = false,
}

local jobs = {}             -- queued work for the worker tick
local current = nil         -- emote the player is doing
local current_posed = false -- ... with its RDR2 body animation (false: a GTA dance)
local current_t = 0.0       -- seconds since it started
local last_emote = nil
local walking = false       -- walking emote: the walking version plays

local guests = {}           -- [handle] = { posed = bool }
local guest_list = {}       -- same handles, in order
local sync_emote = nil      -- what the guests dance
local sync_on = false       -- NPC sync (Y): guests keep dancing after you stop

local function toast(text: string)
    ui.toast = text
    ui.toast_t = 2.5
end

local function enqueue(job)
    if #jobs < 512 then
        table.insert(jobs, job)
    end
end

local function ui_sound(name: string)
    if settings.ui_sounds then
        -- the Fortnite wheel's own nav / play sounds when present, ours otherwise
        local ok, played = pcall(vise.audio.play, FN_DIR .. name .. ".wav")
        if not ok or played == false then
            pcall(vise.audio.play, UI_DIR .. name .. ".wav")
        end
    end
end

-- ---------------------------------------------------------------------------
-- Natives (script tick only)
-- ---------------------------------------------------------------------------

local function call(name: string, sig: string, ...)
    return pcall(vise.native.call, name, sig, ...)
end

local function player_ped(): string?
    local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if ok and vise.native.handle_valid(ped) then
        return ped
    end
    return nil
end

local function exists(h: string): boolean
    local ok, r = call("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
    return ok and r == true
end

local function coords(h: string): (number?, number?, number?)
    local ok, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    if ok then
        return x, y, z
    end
    return nil, nil, nil
end

local function heading(h: string): number
    local ok, r = call("ENTITY::GET_ENTITY_HEADING", "h->f32", h)
    if ok and type(r) == "number" and r == r then
        return r
    end
    return 0.0
end

local function flag(name: string, h: string): boolean
    local ok, r = call(name, "h->b", h)
    return ok and r == true
end

local function health(h: string): number?
    local ok, r = call("ENTITY::GET_ENTITY_HEALTH", "h->i32", h)
    if ok and type(r) == "number" then
        return r
    end
    return nil
end

local function in_vehicle(h: string): boolean
    local ok, r = call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", h, false, false, false)
    return ok and r == true
end

local function can_emote(h: string): boolean
    return exists(h)
        and not flag("ENTITY::IS_ENTITY_DEAD", h)
        and not in_vehicle(h)
        and not flag("PED::IS_PED_RAGDOLL", h)
        and not flag("PED::IS_PED_FALLING", h)
        and not flag("PED::IS_PED_SWIMMING", h)
        and not flag("ENTITY::IS_ENTITY_IN_AIR", h)
        and not flag("PED::IS_PED_CLIMBING", h)
        and not flag("PED::_IS_PED_CLIMBING_LADDER", h)
end

-- Levels out any residual pitch/roll tilt (e.g. from lying on a beach towel/lounger or leaning)
local function level_upright(h: string)
    local ok, rx, ry = call("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", h, 2)
    if ok and type(rx) == "number" and type(ry) == "number" and (math.abs(rx) > 0.08 or math.abs(ry) > 0.08) then
        call("ENTITY::SET_ENTITY_HEADING", "h,f32->", h, heading(h))
    end
end

-- Disables post-pose Arm IK and Head/Camera Look-At IK while a posed emote is playing
-- so rotating the camera cannot hijack or twist the character's arms and head.
local function set_ik_enabled(h: string, on: boolean)
    call("PED::SET_PED_CAN_ARM_IK", "h,b->", h, on)
    call("PED::SET_PED_CAN_HEAD_IK", "h,b->", h, on)
    call("PED::SET_PED_CAN_USE_AUTO_CONVERSATION_LOOKAT", "h,b->", h, on)
    if not on then
        call("TASK::TASK_CLEAR_LOOK_AT", "h->", h)
    end
end

-- what ends the player's emote besides can_emote: fighting, shooting, jumping, climbing
local function busy(h: string): boolean
    return flag("PED::IS_PED_IN_MELEE_COMBAT", h)
        or flag("PED::IS_PED_SHOOTING", h)
        or flag("PED::IS_PED_JUMPING", h)
        or flag("PED::IS_PED_CLIMBING", h)
end

local function start_scenario(ped: string, hash: number): boolean
    local ok = call(
        "TASK::TASK_START_SCENARIO_IN_PLACE_HASH",
        "h,u32,i32,b,u32,f32,b->",
        ped, hash, -1, true, 0, heading(ped), false
    )
    return ok
end

local function clear_tasks(ped: string, immediate: boolean)
    if immediate then
        call("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
    else
        call("TASK::CLEAR_PED_TASKS", "h,b,b->", ped, false, false)
    end
end

local walk_mbr: number? = nil
local walk_rate_ov = 1.0

local function move_blend_for_speed(ped: string, speed: number): number
    local target = if speed > 0.05 then speed else WALK_SPEED
    local ok, mbr = call("PED::_PED_GET_MOVE_BLEND_RATIO_FOR_SPEED", "h,f32->f32", ped, target)
    if ok and type(mbr) == "number" and mbr == mbr and mbr > 0.05 and mbr <= 3.0 then
        return math.clamp(mbr, 1.0, 2.65)
    end
    return math.clamp(target / WALK_SPEED, 1.0, 2.60)
end

local function clear_walk(ped: string)
    call("PED::_CLEAR_PED_MAX_MOVE_BLEND_RATIO", "h->", ped)
    call("PED::_CLEAR_PED_MOVE_RATE_OVERRIDE", "h->", ped)
    call("PED::SET_PED_MOVE_RATE_OVERRIDE", "h,f32->", ped, 1.0)
    walk_mbr = nil
    walk_rate_ov = 1.0
end

local function prime_walk(ped: string, target_speed: number)
    local spd = if target_speed > 0.05 then target_speed else WALK_SPEED
    if spd <= WALK_SPEED then
        -- Keep full walk gait (1.0) so RAGE's step-up and slope locomotion stays smooth on
        -- uneven surfaces, and scale ground pace once via a constant move rate override.
        walk_mbr = 1.0
        walk_rate_ov = math.clamp(spd / WALK_SPEED, 0.45, 1.0)
    else
        -- Above walk speed: let RAGE's exact blend ratio set the jog pace with neutral 1.0 rate
        -- so ground speed matches the emote without double-scaling or speeding up the dance.
        walk_mbr = move_blend_for_speed(ped, spd)
        walk_rate_ov = 1.0
    end
    call("PED::SET_PED_MAX_MOVE_BLEND_RATIO", "h,f32->", ped, walk_mbr :: number)
    call("PED::SET_PED_MOVE_RATE_OVERRIDE", "h,f32->", ped, walk_rate_ov)
end

local function time_scale(v: number)
    call("MISC::SET_TIME_SCALE", "f32->", v)
end

-- GET_PED_NEARBY_PEDS writes a pointer to a managed script array:
-- +0x10 element count, +0x28 the 16-byte entity handles.
local function nearby_peds(ped: string): { string }
    local out = {}
    local cell = buffer.create(64)
    local ok = call("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", ped, cell, -1)
    if not ok then
        return out
    end
    local lo = buffer.readu32(cell, 0)
    local hi = buffer.readu32(cell, 4)
    local addr = hi * 4294967296 + lo
    if addr < 0x10000 then
        return out
    end
    local header = vise.memory.read(addr, 0x30)
    if not header then
        return out
    end
    local count = buffer.readu32(header, 0x10)
    if buffer.readu32(header, 0x14) ~= 0 or count == 0 or count > 512 then
        return out
    end
    local items = vise.memory.read(addr + 0x28, count * 16)
    if not items then
        return out
    end
    for i = 0, count - 1 do
        local h = buffer.readstring(items, i * 16, 16)
        if vise.native.handle_valid(h) then
            table.insert(out, h)
        end
    end
    return out
end

-- ---------------------------------------------------------------------------
-- Body animations: the vi-emotes-pose.asi plugin
-- ---------------------------------------------------------------------------

local pose = {
    ready = false,          -- the plugin answered
    hello_t = 0.0,
    hellos = 0,
}

local function hex_handle(h: string): string
    return (string.gsub(h, ".", function(c)
        return string.format("%02x", string.byte(c))
    end))
end

local function pose_usable(emote): boolean
    return emote ~= nil and emote.pose ~= nil and settings.use_pose and pose.ready
end

local function pose_play(ped: string, clip: string, opts: { [string]: string }?)
    if #ped ~= 16 then
        return
    end
    local msg = { cmd = "play", clip = clip, ped = hex_handle(ped) }
    if opts then
        for k, v in pairs(opts) do
            msg[k] = v
        end
    end
    pcall(vise.events.emit, "vi_emotes:pose", msg)
end

local function pose_stop(ped: string?)
    if ped and #ped == 16 then
        pcall(vise.events.emit, "vi_emotes:pose", { cmd = "stop", ped = hex_handle(ped) })
    elseif not ped then
        pcall(vise.events.emit, "vi_emotes:pose", { cmd = "stop" })
    end
end

local function tick_walk(ped: string, emote, is_walking: boolean)
    local spd = if emote.walk_speed and emote.walk_speed > 0.05 then emote.walk_speed else WALK_SPEED
    if not walk_mbr then
        prime_walk(ped, spd)
    end
    call("PED::SET_PED_MAX_MOVE_BLEND_RATIO", "h,f32->", ped, walk_mbr :: number)
    if is_walking then
        -- Constant move rate keeps slopes/stairs/sand smooth; clip playback stays 1.0x (on beat).
        call("PED::SET_PED_MOVE_RATE_OVERRIDE", "h,f32->", ped, walk_rate_ov)
    end
end

-- ---------------------------------------------------------------------------
-- Music: intro once, then the loop, heard from where the player (or the party) is
-- ---------------------------------------------------------------------------

local music = {
    id = nil :: number?,
    path = nil :: string?,  -- playing now
    next = nil :: string?,  -- after it ends (the loop)
    emote = nil,
    anchor = nil :: { number }?, -- a fixed place (NPC sync after you left) instead of the player
}
local missing_music = {}    -- [path] = true when play_at refused the file

local function music_paths(emote): { string }
    if emote.kind == "rdr" then
        local out = {}
        if emote.intro_wav then
            table.insert(out, emote.intro_wav)
        end
        if emote.loop_wav then
            table.insert(out, emote.loop_wav)
        end
        return out
    end
    if type(emote.music) == "string" and emote.music ~= "" then
        return { emote.music }
    end
    local paths = { MUSIC_DIR .. emote.id .. ".opus", MUSIC_DIR .. emote.id .. ".wav" }
    if emote.party then
        table.insert(paths, MUSIC_DIR .. "_ballo.opus")
        table.insert(paths, MUSIC_DIR .. "_ballo.wav")
    end
    return paths
end

local function music_stop()
    if music.id then
        pcall(vise.audio.stop, music.id)
    end
    music.id = nil
    music.path = nil
    music.next = nil
    music.emote = nil
    music.anchor = nil
    ui.music_on = false
end

local function music_play(path: string, x: number, y: number, z: number): boolean
    if missing_music[path] then
        return false
    end
    local ok, id = pcall(vise.audio.play_at, path, x, y, z + 0.8,
        { near = 4, far = 45, volume = settings.music_volume * MUSIC_GAIN })
    if ok and id then
        music.id = id
        music.path = path
        ui.music_on = true
        vise.log(TAG .. "music: " .. path)
        return true
    end
    missing_music[path] = true
    return false
end

local function music_start(emote, x: number, y: number, z: number)
    music_stop()
    if not settings.music then
        return
    end
    music.emote = emote
    local paths = music_paths(emote)
    if emote.kind == "rdr" then
        -- intro, then the loop over and over (the loop alone when there is no intro)
        if emote.intro_wav and emote.loop_wav then
            if music_play(emote.intro_wav, x, y, z) then
                music.next = emote.loop_wav
                return
            end
        end
        local loop = emote.loop_wav or emote.intro_wav
        if loop and music_play(loop, x, y, z) then
            music.next = loop
        end
        return
    end
    for _, path in ipairs(paths) do
        if music_play(path, x, y, z) then
            music.next = path
            return
        end
    end
end

local function music_tick(ped: string?)
    local okc, cx, cy, cz = call("CAMERA::GET_FINAL_RENDERED_CAM_COORD", "->v3")
    local okr, _, _, ch = call("CAMERA::GET_FINAL_RENDERED_CAM_ROT", "i32->v3", 2)
    if okc and okr then
        pcall(vise.audio.listener, cx, cy, cz, ch)
    end
    if not music.emote then
        return
    end
    local x, y, z
    if music.anchor then
        x, y, z = music.anchor[1], music.anchor[2], music.anchor[3]
    elseif ped then
        x, y, z = coords(ped)
    end
    if not x then
        return
    end
    local ok, still = false, false
    if music.id then
        ok, still = pcall(vise.audio.playing, music.id)
    end
    if ok and still then
        pcall(vise.audio.move, music.id, x, y :: number, (z :: number) + 0.8)
    elseif music.next then
        -- the intro (or the loop) ended: the loop again
        local nxt = music.next :: string
        music.id = nil
        if not music_play(nxt, x, y :: number, z :: number) then
            music.next = nil
            ui.music_on = false
        end
    end
end

-- ---------------------------------------------------------------------------
-- NPC sync
-- ---------------------------------------------------------------------------

local function start_on_guest(h: string, emote): (boolean, boolean)
    if pose_usable(emote) then
        call("TASK::TASK_STAND_STILL", "h,i32->", h, -1)
        set_ik_enabled(h, false)
        pose_play(h, emote.pose, { sync = "1" })
        return true, true
    end
    return start_scenario(h, emote.hash or DEFAULT_DANCE), false
end

local function release_guest(h: string)
    local g = guests[h]
    if g and g.posed then
        pose_stop(h)
    end
    if exists(h) then
        set_ik_enabled(h, true)
        clear_tasks(h, false)
        call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, false)
        call("PED::SET_PED_KEEP_TASK", "h,b->", h, false)
    end
end

local pool_peds: { string } = {}
local pool_peds_seen: { [string]: boolean } = {}
local last_sync_logged = -1

local function end_sync()
    for _, h in ipairs(guest_list) do
        release_guest(h)
    end
    guests = {}
    guest_list = {}
    sync_emote = nil
    sync_on = false
    ui.sync_count = 0
    last_sync_logged = -1
end

local function all_world_peds(ped: string, px: number, py: number, pz: number): { string }
    if pose.ready and #ped == 16 then
        pcall(vise.events.emit, "vi_emotes:pose", {
            cmd = "scan_peds",
            ped = hex_handle(ped),
            x = string.format("%.2f", px),
            y = string.format("%.2f", py),
            z = string.format("%.2f", pz),
            r = tostring(settings.sync_radius),
        })
    end
    local out = {}
    local seen: { [string]: boolean } = {}
    for _, h in ipairs(pool_peds) do
        if not seen[h] then
            seen[h] = true
            table.insert(out, h)
        end
    end
    for _, h in ipairs(nearby_peds(ped)) do
        if not seen[h] then
            seen[h] = true
            table.insert(out, h)
        end
    end
    return out
end

local function recruit(ped: string)
    if not sync_emote then
        return
    end
    local px, py, pz = coords(ped)
    if not px then
        return
    end
    local r2 = settings.sync_radius * settings.sync_radius
    local drop_r = settings.sync_radius + 25
    local drop_r2 = drop_r * drop_r
    -- forget guests that are gone, died or fell far behind while walking
    local kept = {}
    for _, h in ipairs(guest_list) do
        local keep = exists(h) and not flag("ENTITY::IS_ENTITY_DEAD", h)
        if keep and current ~= nil then
            local gx, gy, gz = coords(h)
            if gx then
                local dx, dy, dz = gx - px, (gy :: number) - py, (gz :: number) - (pz :: number)
                if dx * dx + dy * dy + dz * dz > drop_r2 then
                    release_guest(h)
                    keep = false
                end
            end
        end
        if keep then
            local g = guests[h]
            -- Distant dummy peds can promote to full skeletons shortly after receiving a task:
            -- retry the RDR2 pose once so they upgrade seamlessly from the GTA dance fallback.
            if g and g.retry_pose and pose_usable(sync_emote) then
                g.retry_pose = false
                g.retried = true
                clear_tasks(h, true)
                local ok, posed = start_on_guest(h, sync_emote)
                if ok then
                    g.posed = posed
                end
            end
            table.insert(kept, h)
        else
            if guests[h] and guests[h].posed then
                pose_stop(h)
            end
            guests[h] = nil
        end
    end
    guest_list = kept

    local candidates = all_world_peds(ped, px, py :: number, pz :: number)
    for _, h in ipairs(candidates) do
        if #guest_list >= settings.sync_max then
            break
        end
        if h ~= ped and not guests[h] and not flag("PED::IS_PED_A_PLAYER", h) and flag("PED::IS_PED_HUMAN", h) and not flag("ENTITY::IS_ENTITY_ATTACHED", h) and can_emote(h) then
            local x, y, z = coords(h)
            if x then
                local dx, dy, dz = x - px, (y :: number) - py, (z :: number) - (pz :: number)
                if dx * dx + dy * dy + dz * dz <= r2 then
                    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, true)
                    call("PED::SET_PED_KEEP_TASK", "h,b->", h, true)
                    clear_tasks(h, true)
                    level_upright(h)
                    local ok, posed = start_on_guest(h, sync_emote)
                    if ok then
                        guests[h] = { posed = posed, retry_pose = false, retried = false }
                        table.insert(guest_list, h)
                    else
                        call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, false)
                        call("PED::SET_PED_KEEP_TASK", "h,b->", h, false)
                    end
                end
            end
        end
    end
    ui.sync_count = #guest_list
    if ui.sync_count ~= last_sync_logged then
        last_sync_logged = ui.sync_count
        vise.log(TAG .. `sync: {ui.sync_count} dancing ({#candidates} world peds scanned)`)
    end
end

-- every guest switches to the new emote
local function switch_guests(emote)
    sync_emote = emote
    for _, h in ipairs(guest_list) do
        if exists(h) then
            local g = guests[h]
            if g and g.posed and not pose_usable(emote) then
                pose_stop(h)
            end
            clear_tasks(h, true)
            local _, posed = start_on_guest(h, emote)
            guests[h] = { posed = posed, retry_pose = false, retried = false }
        end
    end
end

-- ---------------------------------------------------------------------------
-- Jobs (worker tick: may wait)
-- ---------------------------------------------------------------------------

local start_health = nil :: number?

local function stop_player(ped: string?)
    if ped and current then
        if current_posed then
            pose_stop(ped)
            set_ik_enabled(ped, true)
            if walking or walk_mbr ~= nil then
                clear_walk(ped)
            end
        else
            clear_tasks(ped, false)
        end
    end
    current = nil
    current_posed = false
    walking = false
    ui.walking = false
    ui.playing = nil
end

local function do_play(emote, from_sync: boolean?)
    local ped = player_ped()
    if not ped then
        return
    end
    if not can_emote(ped) then
        toast("Non puoi fare emote adesso")
        return
    end
    if current and current_posed and (walking or walk_mbr ~= nil) then
        clear_walk(ped)
    end
    if current and not current_posed then
        clear_tasks(ped, true)
    end
    walking = false
    ui.walking = false

    local posed = pose_usable(emote)
    if posed then
        if not current then
            clear_tasks(ped, true)
        end
        set_ik_enabled(ped, false)
        pose_play(ped, emote.pose)
        if emote.walk then
            prime_walk(ped, emote.walk_speed)
        end
        vise.log(TAG .. "pose: " .. emote.pose)
    else
        if current and current_posed then
            pose_stop(ped)
            set_ik_enabled(ped, true)
        end
        if not start_scenario(ped, emote.hash or DEFAULT_DANCE) then
            current = nil
            ui.playing = nil
            music_stop()
            toast("Emote non disponibile: " .. emote.label)
            return
        end
    end
    current = emote
    current_posed = posed
    current_t = 0
    start_health = health(ped)
    last_emote = emote
    ui.playing = emote.label
    ui_sound("play")
    local x, y, z = coords(ped)
    if x then
        music_start(emote, x, y :: number, z :: number)
    end

    if sync_on or (settings.party_auto and emote.party) then
        if sync_emote ~= emote then
            switch_guests(emote)
        end
        sync_emote = emote
        if not from_sync then
            recruit(ped)
        end
    end
end

local function do_stop(everyone: boolean)
    local ped = player_ped()
    stop_player(ped)
    if everyone or not sync_on then
        end_sync()
        music_stop()
    elseif music.emote and ped then
        -- NPC sync goes on without you: the music stays with them
        local x, y, z = coords(ped)
        if x then
            music.anchor = { x, y :: number, z :: number }
        end
    end
end

local function do_sync()
    local ped = player_ped()
    if not ped then
        return
    end
    if sync_on then
        end_sync()
        if not current then
            music_stop()
        end
        toast("NPC sync: OFF")
        return
    end
    local emote = current or last_emote
    if not emote then
        toast("Fai prima un'emote, poi premi " .. settings.sync_key)
        return
    end
    sync_on = true
    -- you dance it too, from the start, so everyone is in time
    do_play(emote, true)
    if current ~= emote then
        sync_on = false
        return
    end
    sync_emote = emote
    recruit(ped)
    toast(`NPC sync: {ui.sync_count} persone ballano con te`)
end

local function do_walk(on: boolean)
    local ped = player_ped()
    if not ped or not current or not current_posed or not current.walk then
        walking = false
        ui.walking = false
        return
    end
    if on then
        walking = true
        ui.walking = true
        if not walk_mbr then
            prime_walk(ped, current.walk_speed)
        end
        pose_play(ped, current.pose .. "_move", { keep_phase = "1" })
    else
        walking = false
        ui.walking = false
        call("PED::SET_PED_MOVE_RATE_OVERRIDE", "h,f32->", ped, 1.0)
        pose_play(ped, current.pose, { loop = "1", keep_phase = "1" })
    end
end

-- the plugin could not pose this ped: a GTA dance instead
local function do_fallback(h: string, clip: string, reason: string?)
    local ped = player_ped()
    if ped and h == ped then
        if current and current_posed and current.pose and string.sub(clip, 1, #current.pose) == current.pose then
            current_posed = false
            set_ik_enabled(ped, true)
            if walking or walk_mbr ~= nil then
                clear_walk(ped)
            end
            walking = false
            ui.walking = false
            start_scenario(ped, current.hash or DEFAULT_DANCE)
            toast("Animazione RDR2 non disponibile: ballo GTA")
        end
        return
    end
    local g = guests[h]
    if g and g.posed and sync_emote then
        pose_stop(h)
        g.posed = false
        if reason == "no_skel" and not g.retried then
            g.retry_pose = true
        end
        if exists(h) then
            set_ik_enabled(h, true)
            start_scenario(h, sync_emote.hash or DEFAULT_DANCE)
        end
    end
end

local wheel_scroll = 0      -- pending mouse wheel notches from vi-emotes-pose.asi

vise.events.on("vi_emotes:pose_status", function(msg: any)
    if type(msg) ~= "table" then
        return
    end
    if msg.cmd == "ready" then
        if not pose.ready then
            vise.log(TAG .. "body animations: vi-emotes-pose " .. tostring(msg.version or "?"))
        end
        pose.ready = true
    elseif msg.cmd == "wheel" then
        local d = tonumber(msg.delta)
        if ui.wheel_open and d and d ~= 0 then
            wheel_scroll += math.floor(d)
        end
    elseif msg.cmd == "peds" and type(msg.list) == "string" then
        if msg.first == "1" then
            pool_peds = {}
            pool_peds_seen = {}
        end
        for hex in string.gmatch(msg.list, "%x+") do
            if #hex == 32 then
                local h = string.gsub(hex, "%x%x", function(byte)
                    return string.char(tonumber(byte, 16) :: number)
                end)
                if vise.native.handle_valid(h) and not pool_peds_seen[h] then
                    pool_peds_seen[h] = true
                    table.insert(pool_peds, h)
                end
            end
        end
    elseif msg.cmd == "prepared" and msg.ok == "0" and type(msg.ped) == "string" and #msg.ped == 32 then
        local h = string.gsub(msg.ped, "%x%x", function(byte)
            return string.char(tonumber(byte, 16) :: number)
        end)
        enqueue({ kind = "fallback", ped = h, clip = tostring(msg.clip or ""), reason = tostring(msg.reason or "") })
    end
end)

-- ---------------------------------------------------------------------------
-- VISE menu (Insert > Extensions & Custom Menus)
-- ---------------------------------------------------------------------------

local bridge = nil
local main_page = nil

local function radius_label(): string
    return `Raggio NPC sync: {settings.sync_radius} m  (premi per +50)`
end

local function max_label(): string
    return `Persone al massimo: {settings.sync_max}  (premi per +50)`
end

local function volume_label(): string
    return `Volume musica: {math.floor(settings.music_volume * 100 + 0.5)}%  (premi per +25%)`
end

if MenuBridge then
    local ok, err = pcall(function()
        bridge = MenuBridge.new()
        main_page = bridge:add_menu("vi_emotes", "VI Emotes", "Ruota delle emote RDR2, musica e NPC sync")
        main_page:add_action("stop", "Ferma tutto", "Ferma la tua emote, la musica e chi balla con te.", function()
            enqueue({ kind = "stop", everyone = true })
        end)
        main_page:add_action("sync", "NPC sync (anche con Y)", "Chi ti sta vicino balla la tua emote, a tempo con te.", function()
            enqueue({ kind = "sync" })
        end)
        main_page:add_toggle("use_pose", "Animazioni RDR2", "Le animazioni vere delle emote (plugin vi-emotes-pose). Spento: balli GTA.", settings.use_pose, function(on)
            settings.use_pose = on
            save_settings()
        end)
        main_page:add_toggle("party_auto", "Si uniscono da soli", "Quando balli, chi ti sta vicino si unisce senza premere Y.", settings.party_auto, function(on)
            settings.party_auto = on
            save_settings()
        end)
        main_page:add_toggle("music", "Musica delle emote", "Intro e loop di ogni emote.", settings.music, function(on)
            settings.music = on
            save_settings()
            if not on then
                enqueue({ kind = "music_off" })
            end
        end)
        main_page:add_action("volume", volume_label(), "Da 25% a 200%.", function()
            settings.music_volume = if settings.music_volume >= 2.0 then 0.25 else settings.music_volume + 0.25
            save_settings()
            main_page:set_label("volume", volume_label())
        end)
        main_page:add_toggle("ui_sounds", "Suoni della ruota", "Tick sulla selezione e suono all'avvio.", settings.ui_sounds, function(on)
            settings.ui_sounds = on
            save_settings()
        end)
        main_page:add_toggle("slow_wheel", "Rallentatore con la ruota", "Il gioco rallenta mentre la ruota e' aperta.", settings.slow_wheel, function(on)
            settings.slow_wheel = on
            save_settings()
        end)
        main_page:add_toggle("cancel_on_move", "Muoversi ferma l'emote", "A, S, D, SPAZIO fermano l'emote (W cammina nelle emote che lo permettono).", settings.cancel_on_move, function(on)
            settings.cancel_on_move = on
            save_settings()
        end)
        main_page:add_toggle("extra_pages", "Pagine extra", "Aggiunge in fondo alla ruota i balli GTA e la pagina Fortnite delle versioni precedenti.", settings.extra_pages, function(on)
            settings.extra_pages = on
            save_settings()
            build_pages()
            ui.page = 1
            ui.slot = nil
        end)
        main_page:add_action("radius", radius_label(), "Da 50 a 500 metri.", function()
            settings.sync_radius = if settings.sync_radius >= 500 then 50 else math.min(500, settings.sync_radius + 50)
            save_settings()
            main_page:set_label("radius", radius_label())
        end)
        main_page:add_action("max", max_label(), "Da 50 a 500 persone.", function()
            settings.sync_max = if settings.sync_max >= 500 then 50 else math.min(500, settings.sync_max + 50)
            save_settings()
            main_page:set_label("max", max_label())
        end)

        -- the emotes, 20 to a page
        local per = 20
        for p = 1, math.ceil(#rdr_emotes / per) do
            local first, last = (p - 1) * per + 1, math.min(p * per, #rdr_emotes)
            local page = bridge:add_menu(`vi_emotes_rdr_{p}`, `VI Emotes: {first}-{last}`, "")
            for i = first, last do
                local emote = rdr_emotes[i]
                local mark = if emote.walk then "  (W)" else ""
                page:add_action(`e{i}`, emote.label .. mark, "", function()
                    enqueue({ kind = "play", emote = emote })
                end)
            end
        end
        bridge:sync(true)
    end)
    if not ok then
        vise.log(TAG .. "VISE menu pages not added: " .. tostring(err))
        bridge = nil
    end
end

-- ---------------------------------------------------------------------------
-- Input tick (never waits)
-- ---------------------------------------------------------------------------

local hold_t = 0.0
local hold_down = false
local wheel_cancelled = false
local block_grace_t = 0.0
local sync_t = 0.0

-- Game PAD:: control hashes (verified on build 1.0.2.1 in scripts/lib/ui_kit_game.luau)
-- so PlayStation DualSense / DualShock and any controller the game reads work natively,
-- not only XInput pads seen by vise.input.pad_*.
local GAME_PAD_BTNS: { [string]: { number } } = {
    DPAD_UP = { 0x911CB09E, 0x0DC15ADD, 0x6319DB71 },
    DPAD_DOWN = { 0x4403F97F, 0xB1DA5574, 0x05CA7C52 },
    DPAD_LEFT = { 0xAD7FCC5B, 0x1AF81D9E, 0xA65EBAB4 },
    DPAD_RIGHT = { 0x65F9EC5B, 0x82A9B758, 0xDEB34313 },
    A = { 0x43DBF61F, 0x37933367, 0xC7B5340A },
    B = { 0x308588E6, 0x22A3B800, 0x156F7119 },
    X = { 0xFBD7B3E6, 0xA4DB0458, 0x6DB8C62F },
    Y = { 0xD596CFB0, 0x771D6E13, 0x7C0162C0 },
    LB = { 0xCBD5B26E, 0xE624C062, 0xE885EF16 },
    RB = { 0x110AD1D2, 0x91E9231C, 0x17BEC168 },
}

local GAME_PAD_AXES: { [string]: { hashes: { number }, invert: boolean } } = {
    RX = { hashes = { 0xA6B769E9, 0x3D23549A, 0xA987235F }, invert = false },
    RY = { hashes = { 0x27A5EBC0, 0xEB4130DF, 0xD2047988 }, invert = true },
    LX = { hashes = { 0x1F8EEF84, 0xFB56DD5B, 0x4D8FB4C1 }, invert = false },
    LY = { hashes = { 0x5418D8AB, 0x091178D0, 0xFDA83190 }, invert = true },
}

-- Gameplay controls suppressed each tick while the emote wheel is open so L1/R1,
-- Circle/B, Triangle/Y and Right Stick do not open the weapon wheel, punch or spin the camera.
local WHEEL_BLOCK: { number } = {
    0xAC4BD4F1, -- weapon wheel (L1/LB)
    0xDE794E3E, -- cover (R1/RB)
    0xE30CD707, -- reload (Circle/B)
    0xB2F377E8, -- melee (Circle/B)
    0xCEFD9220, -- enter vehicle (Triangle/Y)
    0x07CE1E61, -- attack
    0xF84FA74F, -- aim
    0xD9D0E1C0, -- jump
    0xD0842EDF, -- next weapon
    0xF78D7337, -- previous weapon
    0x972F8D1E, -- character wheel
    0x4CF871D0, -- phone
    0x0F39B3D4, -- radar mode
    0xB73BCA77, -- context
    0xF19BE385, -- context secondary
    0xF6BB7378, -- interact
    0xA987235F, -- look LR (camera)
    0xD2047988, -- look UD (camera)
}

local pad_prev: { [string]: boolean } = {}
local pad_now: { [string]: boolean } = {}

local function key_down(name: string): boolean
    local ok, r = pcall(vise.input.is_down, name)
    return ok and r == true
end

local function key_pressed(name: string): boolean
    local ok, r = pcall(vise.input.just_pressed, name)
    return ok and r == true
end

local function pad_down(name: string): boolean
    local ok, r = pcall(vise.input.pad_is_down, name)
    if ok and r == true then
        return true
    end
    local hashes = GAME_PAD_BTNS[name]
    if hashes and vise.native.available() then
        for _, h in ipairs(hashes) do
            local okc, down = call("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, h)
            if okc and down == true then
                return true
            end
        end
    end
    return false
end

local function poll_pad_edges()
    for _, btn in ipairs({ "LB", "RB", "B", "Y" }) do
        pad_prev[btn] = pad_now[btn] == true
        pad_now[btn] = pad_down(btn)
    end
end

local function pad_pressed(name: string): boolean
    local ok, r = pcall(vise.input.pad_just_pressed, name)
    if ok and r == true then
        return true
    end
    return pad_now[name] == true and pad_prev[name] ~= true
end

local function pad_axis(name: string): number
    local ok, r = pcall(vise.input.pad_axis, name)
    if ok and type(r) == "number" and math.abs(r) > 0.05 then
        return r
    end
    local spec = GAME_PAD_AXES[name]
    if spec and vise.native.available() then
        local best = 0.0
        for _, h in ipairs(spec.hashes) do
            local okc, v = call("PAD::GET_CONTROL_NORMAL", "i32,u32->f32", 0, h)
            if not okc or type(v) ~= "number" or math.abs(v) < 0.01 then
                okc, v = call("PAD::GET_CONTROL_UNBOUND_NORMAL", "i32,u32->f32", 0, h)
            end
            if okc and type(v) == "number" and v == v and math.abs(v) > math.abs(best) then
                best = v
            end
        end
        if math.abs(best) > 0.01 then
            return if spec.invert then -best else best
        end
    end
    return 0.0
end

local function block_wheel_controls()
    if not vise.native.available() then
        return
    end
    for _, h in ipairs(WHEEL_BLOCK) do
        call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, h, false)
    end
end

local function page_slots(): number
    local page = pages[ui.page]
    return if page then #page.emotes else 0
end

local function select_slot(slot: number?)
    if slot ~= ui.slot then
        ui.slot = slot
        if slot then
            ui_sound("nav")
        end
    end
end

local function change_page(delta: number)
    if #pages == 0 then
        return
    end
    ui.page = ((ui.page - 1 + delta) % #pages) + 1
    ui_sound("nav")
    if ui.slot and ui.slot > page_slots() then
        ui.slot = nil
    end
end

local function open_wheel(open: boolean)
    if ui.wheel_open == open then
        return
    end
    ui.wheel_open = open
    wheel_scroll = 0
    if open then
        -- settle pad buttons so anything already held when opening does not trigger at once
        for _, btn in ipairs({ "LB", "RB", "B", "Y" }) do
            local d = pad_down(btn)
            pad_now[btn] = d
            pad_prev[btn] = d
        end
    else
        block_grace_t = 0.20
    end
    pcall(vise.events.emit, "vi_emotes:pose", { cmd = "wheel", open = if open then "1" else "0" })
    if settings.slow_wheel then
        enqueue({ kind = "time", scale = if open then 0.3 else 1.0 })
    end
end

local function wheel_input()
    poll_pad_edges()
    if pad_pressed("B") then
        open_wheel(false)
        wheel_cancelled = true
        return
    end
    if pad_pressed("Y") then
        enqueue({ kind = "sync" })
    end
    if wheel_scroll ~= 0 then
        -- Fortnite convention: scroll down (negative delta) = next page (+1), scroll up = previous (-1)
        change_page(-wheel_scroll)
        wheel_scroll = 0
    end
    if key_pressed("COMMA") or key_pressed("PAGEUP") or pad_pressed("LB") then
        change_page(-1)
    end
    if key_pressed("PERIOD") or key_pressed("PAGEDOWN") or pad_pressed("RB") then
        change_page(1)
    end
    local n = page_slots()
    for i = 1, math.min(n, SLOTS) do
        if key_pressed(tostring(i)) then
            select_slot(i)
        end
    end
    if key_pressed("0") then
        select_slot(nil)
    end
    local rx, ry = pad_axis("RX"), pad_axis("RY")
    if rx * rx + ry * ry > 0.36 and n > 0 then
        local a = math.atan2(rx, ry) -- 0 at the top, clockwise
        if a < 0 then
            a += 2 * math.pi
        end
        local slot = math.floor((a + math.pi / SLOTS) / (2 * math.pi / SLOTS)) % SLOTS + 1
        if slot <= n then
            select_slot(slot)
        end
    end
    block_wheel_controls()
end

-- "forward" (W, or the left stick) and "other" moves (A, S, D, SPACE)
local function move_keys(): (boolean, boolean)
    local fwd = key_down("W")
    local other = key_down("A") or key_down("S") or key_down("D") or key_down("SPACE")
    local lx, ly = pad_axis("LX"), pad_axis("LY")
    if lx * lx + ly * ly > 0.25 then
        fwd = true -- the stick walks the way it points, like Fortnite
    end
    return fwd, other
end

local move_t = 0.0
local still_t = 0.0
local walk_asked = false    -- a walk job is queued or done (the worker owns `walking`)

local function ask_stop()
    move_t += 1 / 60
    if move_t > 0.12 then
        move_t = 0
        enqueue({ kind = "stop", everyone = false })
    end
end

vise.on_tick(function(dt: number)
    local step = if dt > 0 and dt < 0.5 then dt else 1 / 60

    if ui.toast_t > 0 then
        ui.toast_t -= step
    end
    if block_grace_t > 0 then
        block_grace_t -= step
        if not ui.wheel_open then
            block_wheel_controls()
        end
    end

    if bridge then
        bridge:poll()
        sync_t += step
        if sync_t >= 0.25 and bridge:is_dirty() then
            sync_t = 0
            bridge:sync(false)
        end
    end

    if not ui.wheel_open and key_pressed(settings.sync_key) then
        enqueue({ kind = "sync" })
    end

    local down = key_down(settings.wheel_key) or pad_down(settings.pad_button)
    if down then
        if not hold_down then
            hold_down = true
            hold_t = 0
            wheel_cancelled = false
        end
        hold_t += step
        if not ui.wheel_open and not wheel_cancelled and hold_t >= HOLD_OPEN_S then
            open_wheel(true)
            ui.slot = nil
            ui_sound("open")
        end
        if ui.wheel_open then
            wheel_input()
        end
    elseif hold_down then
        hold_down = false
        if ui.wheel_open then
            open_wheel(false)
            local page = pages[ui.page]
            local emote = if page and ui.slot then page.emotes[ui.slot] else nil
            if emote then
                walk_asked = false
                enqueue({ kind = "play", emote = emote })
            end
        elseif not wheel_cancelled and hold_t < HOLD_OPEN_S then
            if current then
                enqueue({ kind = "stop", everyone = false })
            elseif last_emote then
                walk_asked = false
                enqueue({ kind = "play", emote = last_emote })
            else
                toast("Tieni premuto " .. settings.wheel_key .. " per la ruota delle emote")
            end
        end
    end

    if not current then
        walk_asked = false
    elseif settings.cancel_on_move and not ui.wheel_open then
        local fwd, other = move_keys()
        local can_walk = current.walk and current_posed
        if other and (not can_walk or current.forward_only) then
            ask_stop()
        elseif fwd and not can_walk then
            ask_stop()
        elseif (fwd or other) and can_walk then
            move_t = 0
            still_t = 0
            if not walk_asked then
                walk_asked = true
                enqueue({ kind = "walk", on = true })
            end
        else
            move_t = 0
            if walk_asked then
                still_t += step
                if still_t > 0.07 then
                    still_t = 0
                    walk_asked = false
                    enqueue({ kind = "walk", on = false })
                end
            end
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Worker tick (runs natives, may wait)
-- ---------------------------------------------------------------------------

local check_t = 0.0
local recruit_t = 0.0

vise.on_tick(function(dt: number)
    if not vise.native.available() then
        jobs = {}
        return
    end
    local step = if dt > 0 and dt < 0.5 then dt else 1 / 60

    -- ask the plugin whether it is there (it answers vi_emotes:pose_status "ready")
    if not pose.ready and pose.hellos < 10 then
        pose.hello_t -= step
        if pose.hello_t <= 0 then
            pose.hello_t = 2.0
            pose.hellos += 1
            pcall(vise.events.emit, "vi_emotes:pose", { cmd = "hello" })
            if pose.hellos == 10 then
                vise.log(TAG .. "vi-emotes-pose plugin not found: GTA dances instead of the RDR2 animations")
            end
        end
    end

    while #jobs > 0 do
        local job = table.remove(jobs, 1)
        if job.kind == "play" then
            do_play(job.emote)
        elseif job.kind == "stop" then
            do_stop(job.everyone == true)
        elseif job.kind == "sync" then
            do_sync()
        elseif job.kind == "walk" then
            do_walk(job.on == true)
        elseif job.kind == "fallback" then
            do_fallback(job.ped, job.clip, job.reason)
        elseif job.kind == "time" then
            time_scale(job.scale)
        elseif job.kind == "music_off" then
            music_stop()
        end
    end

    local ped = player_ped()
    music_tick(ped)

    if current and ped then
        current_t += step
        if current_posed then
            set_ik_enabled(ped, false)
        end
        if current.walk and current_posed then
            tick_walk(ped, current, walking)
        end
        -- one-shot emotes (RDR2 mod: loops=0) end with their intro (or one pass of the loop)
        local one_shot = if current.intro_s > 0 then current.intro_s else current.loop_s
        if not current.loop and current.kind == "rdr" and current_t > one_shot + 0.1 then
            do_stop(false)
        end
    end

    check_t += step
    if check_t >= 0.25 then
        check_t = 0
        if current and ped then
            local hp = health(ped)
            local hurt = hp ~= nil and start_health ~= nil and hp < (start_health :: number)
            if not can_emote(ped) or busy(ped) or hurt then
                -- got hit, fell, entered a car, started a fight...
                do_stop(false)
            end
        end
    end
    recruit_t += step
    if recruit_t >= 0.75 then
        recruit_t = 0
        if ped and sync_emote and (current or sync_on) then
            recruit(ped) -- people walking up or streaming in join in
        end
    end
end)

-- ---------------------------------------------------------------------------
-- HUD
-- ---------------------------------------------------------------------------

local fonts = {}
for _, font in ipairs({ "vi_emotes/fortnite/Fortnite.ttf", "vi_emotes/font.ttf" }) do
    pcall(function()
        fonts.title = vise.ui.load_font(font, 34)
        fonts.label = vise.ui.load_font(font, 22)
        fonts.small = vise.ui.load_font(font, 18)
    end)
    if fonts.title then
        break
    end
end

local function with_font(f, fn)
    local pushed = false
    if f then
        local ok, r = pcall(vise.ui.push_font, f)
        pushed = ok and r == true
    end
    fn()
    if pushed then
        vise.ui.pop_font()
    end
end

local function text_centered(x: number, y: number, s: string, r: number, g: number, b: number, a: number)
    local w, h = vise.ui.measure_text(s)
    vise.ui.draw_text(x - w / 2 + 1.5, y - h / 2 + 1.5, s, 0, 0, 0, a * 0.7)
    vise.ui.draw_text(x - w / 2, y - h / 2, s, r, g, b, a)
end

-- splits a label into at most two lines that fit max_w
local function wrap2(s: string, max_w: number): { string }
    local w = vise.ui.measure_text(s)
    if w <= max_w then
        return { s }
    end
    local words = string.split(s, " ")
    local best = { s }
    for cut = 1, #words - 1 do
        local a = table.concat(words, " ", 1, cut)
        local b = table.concat(words, " ", cut + 1)
        local wa = vise.ui.measure_text(a)
        local wb = vise.ui.measure_text(b)
        if wa <= max_w and wb <= max_w then
            return { a, b }
        end
        best = { a, b }
    end
    return best
end

-- The RDR2 mod's wheel: 512 px images, hub radius ~100, icons on the ring at radius 178.
local function draw_wheel(vw: number, vh: number)
    local size = math.min(vw, vh) * 0.62
    local scale = size / 512
    local cx, cy = vw / 2, vh / 2
    local x0, y0 = cx - size / 2, cy - size / 2
    local page = pages[ui.page]

    vise.ui.draw_rect(0, 0, vw, vh, 0, 0, 0, 0.25)
    if not vise.ui.draw_image(RDR_DIR .. "wheel_bg.png", x0, y0, size, size, 1, 1, 1, 0.96) then
        vise.ui.draw_rect(x0, y0, size, size, 0.15, 0.16, 0.24, 0.92, size / 2)
    end
    if ui.slot then
        vise.ui.draw_image(RDR_DIR .. `wheel_sel{ui.slot - 1}.png`, x0, y0, size, size, 1, 1, 1, 1)
    end

    local icon = 104 * scale
    local ring = 178 * scale
    if page then
        for i = 1, SLOTS do
            local emote = page.emotes[i]
            if emote then
                local a = (i - 1) * (2 * math.pi / SLOTS)
                local x = cx + math.sin(a) * ring
                local y = cy - math.cos(a) * ring
                local sel = ui.slot == i
                local s = if sel then icon * 1.12 else icon
                local alpha = if sel then 1 else 0.72
                local drawn = emote.icon ~= nil and vise.ui.draw_image(emote.icon, x - s / 2, y - s / 2, s, s, 1, 1, 1, alpha)
                if not drawn then
                    with_font(fonts.small, function()
                        local lines = wrap2(string.upper(emote.label), 120 * scale)
                        local _, lh = vise.ui.measure_text("A")
                        for k, line in ipairs(lines) do
                            text_centered(x, y + (k - (#lines + 1) / 2) * lh * 1.05, line, 1, 1, 1, alpha)
                        end
                    end)
                end
                if emote.walk then
                    with_font(fonts.small, function()
                        text_centered(x + s * 0.42, y + s * 0.40, "W", 1, 0.85, 0.3, alpha)
                    end)
                end
            end
        end
    end

    -- the hub: the emote's name over the dotted line, the page under it
    local name = if page and ui.slot and page.emotes[ui.slot] then string.upper(page.emotes[ui.slot].label) else ""
    with_font(fonts.title, function()
        local lines = wrap2(name, 170 * scale)
        local _, lh = vise.ui.measure_text("A")
        for k, line in ipairs(lines) do
            text_centered(cx, cy - 14 * scale - (#lines - k) * lh, line, 1, 1, 1, 1)
        end
    end)
    with_font(fonts.small, function()
        local title = if page then page.title else "-"
        text_centered(cx, cy + 24 * scale, `{title}  {ui.page}/{#pages}`, 0.75, 0.78, 0.9, 0.95)
    end)

    -- hints under the wheel
    with_font(fonts.small, function()
        local sync = if sync_on then "NPC SYNC ON" else "NPC SYNC"
        text_centered(cx, y0 + size + 22,
            `1-8 / LEVETTA DX  SCEGLI     ROTELLA / L1-R1 / , .  PAGINA     0 / CERCHIO  ANNULLA     {sync} ({settings.sync_key} / TRIANGOLO)`,
            0.85, 0.85, 0.9, 0.95)
    end)
end

vise.ui.on_hud(function()
    local ok, vw, vh = pcall(vise.ui.viewport_size)
    if not ok or not vw or vw <= 0 or vh <= 0 then
        return
    end
    if ui.wheel_open then
        draw_wheel(vw, vh)
    end
    with_font(fonts.label, function()
        local lines = {}
        if ui.playing then
            local note = if ui.music_on then "   + MUSICA" else ""
            local walk = if ui.walking then "   (CAMMINA)" else ""
            table.insert(lines, `{string.upper(ui.playing)}{note}{walk}`)
        end
        if ui.sync_count > 0 then
            local hint = if sync_on then `  ({settings.sync_key} per fermarle)` else ""
            table.insert(lines, `NPC sync: {ui.sync_count} persone ballano{hint}`)
        end
        if ui.toast_t > 0 and ui.toast ~= "" then
            table.insert(lines, ui.toast)
        end
        local y = vh * 0.80
        for _, s in ipairs(lines) do
            local w, h = vise.ui.measure_text(s)
            vise.ui.draw_rect(vw / 2 - w / 2 - 14, y - 5, w + 28, h + 10, 0.03, 0.05, 0.14, 0.75, 6)
            vise.ui.draw_rect(vw / 2 - w / 2 - 14, y - 5, 4, h + 10, 0.35, 0.75, 1, 1, 2)
            vise.ui.draw_text(vw / 2 - w / 2, y, s, 1, 1, 1, 1)
            y += h + 14
        end
    end)
end)

-- ---------------------------------------------------------------------------
-- Cleanup on reload / removal
-- ---------------------------------------------------------------------------

vise.on_unload(function(reason: string)
    if reason == "shutdown" then
        return
    end
    music_stop()
    pose_stop(nil)
    if ui.wheel_open then
        pcall(vise.events.emit, "vi_emotes:pose", { cmd = "wheel", open = "0" })
        if settings.slow_wheel then
            time_scale(1.0)
        end
    end
    local ped = player_ped()
    if ped and current then
        if current_posed then
            set_ik_enabled(ped, true)
        end
        if walking or walk_mbr ~= nil then
            clear_walk(ped)
        end
        if not current_posed then
            clear_tasks(ped, false)
        end
    end
    for _, h in ipairs(guest_list) do
        release_guest(h)
    end
end)

vise.log(TAG .. `ready: hold {settings.wheel_key} (or {settings.pad_button}) for the emote wheel, {settings.sync_key} for NPC sync`)

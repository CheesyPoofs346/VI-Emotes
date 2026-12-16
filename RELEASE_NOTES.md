# Recovered Fortnite audio overlay

- Add 1,159 deduplicated emotes with recovered audio (1,277 catalog entries).
- Add a reproducible GLB/OGG-to-VIAN/PCM importer with persistent source-ID and animation-fingerprint deduplication.
- Add opt-in exact ground-contact scanning for imported clips.
- Provide converted media and the rebuilt plugin as a release overlay; see docs/FORTNITE_IMPORT.md.
- Offline validated; GTA VI runtime playback is unverified.

## VI Emotes v1.1

Major update adding **3 new Fortnite emotes**, **sample-accurate Pause Menu sync (animation + music)**, a **Party Mode / NPC Sync overhaul**, a **Reset / Unstuck** button, and **VODKA 0.7.6 + VISE 0.6.2** compatibility.

### What's New
- **3 New Fortnite Emotes (118 total)** — added to **Wheel Page 1** with a yellow `NEW` badge (and `[NEW]` tag in the VISE menu), complete with retargeted `.vian` animations, official transparent icons, and gapless 48 kHz intro + loop audio:
  - **BIRDBRAIN**
  - **Miku Miku ni Shite Ageru**
  - **Peko Rap** *(traversal `W` walking emote)*
- **True Pause Menu Freeze & Resume (Animation + Music)**:
  - Added a native **XAudio2** gapless `intro -> loop` music engine directly inside `vi-emotes-pose.asi` (v1.0.4).
  - Added an OS-level GTA VI pause-state watcher reading `fwTimer` pause flags (`0x07446278`, `0x0ABBE2E0`, `0x0ABBE2E1`) and GTA VI's audio pause mask (`[0x074F8AB8]+0x0C`) directly so both the music and every dancing skeleton freeze on the exact frame/sample even while GTA VI suspends its Script VM during the Pause Menu, and resume in lockstep when unpaused.
  - Added post-resume input debounce (`0.25s`) so closing the Pause Menu with `B`/Circle or `ESC` never cancels your emote or jams the wheel.
- **Reset / Unstuck Button**:
  - Press **`R`** (keyboard) or **`Square` / `X`** (controller) while the wheel is open — or use **`Reset / Unstuck (stop all)`** in the VISE menu — to immediately clear any stuck emote state, stop audio, and release all synced NPCs.

### Party Mode / NPC Sync Improvements
- **Persistent NPC Sync**: synced NPCs now keep dancing (with music anchored at the crowd) even if you exit your own emote (by jumping, moving, tapping `B`, taking damage, etc.), and stay synced until you manually unlock them with **`Y`** (or Triangle in the wheel) or **Reset / Unstuck**.
- **Strict NPC State Locking & Scenario Interruption**: recruited NPCs immediately exit active scenarios (sitting, lying down, leaning, ambient tasks), detach from props, level upright, freeze in place, and stay locked to the dance — while still **immediately unfreezing and releasing** if hit by a vehicle, damaged, ragdolled, or killed.
- **Continuous 1.0 s Area Rescan & Budget-Safe Batching**: fixed VISE's `Luau execution budget exceeded (120000 steps)` error at 400+ dancing NPCs and eliminated audio cutoffs by moving audio to a dedicated non-yielding tick and batching recruitment/monitoring smoothly across frames.

### UI / UX Changes
- **Wheel Slow-Motion OFF by Default**: opening the emote wheel no longer slows down game time unless re-enabled in the VISE menu.
- **Minimal HUD by Default**: the bottom active-emote banner and NPC sync toast popups are now hidden by default (toggle **`Show status banner`** in the VISE menu to re-enable them).

### Compatibility
- Verified on **VODKA 0.7.6** + **VISE 0.6.2** (updating to VISE 0.6.2+ resolves the startup DX12 overlay crash alongside VODKA's `MFGUnlocker` / `XeMFG` reported in #1).

### Installation
1. Ensure you are on **VODKA 0.7.6+** and **VISE 0.6.2+**.
2. Download `VI-Emotes-v1.1.zip` below and extract it directly into your VODKA / VISE root folder (`plugins/` and `scripts/`).
3. Launch the game and hold **`B`** (keyboard) or **`D-Pad Left`** (controller) to open the wheel; press **`Y`** for Party Mode and **`R` / `Square`** (in wheel) for Reset / Unstuck.

### Performance Tip (Party Mode)
Party Mode defaults to up to **500 NPCs / 500 m**. If you experience FPS drops in crowded areas, lower **`Max NPCs`** and **`NPC sync radius`** in **`Insert` -> `Extensions & Custom Menus` -> `VI Emotes`**, or set custom values (e.g. `"sync_max": 25`, `"sync_radius": 30`) in `scripts/.data/vi_emotes.json`.

### Credits
- Built on **[VISE](https://github.com/letilav0/VISE)** by `letilav0`.
- Based on the RDR2 **[Emote Wheel and HUD](https://www.nexusmods.com/reddeadredemption2/mods/11628?tab=files&file_id=34928)** mod on Nexus Mods.

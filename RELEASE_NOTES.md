## VI Emotes v1.0.0 — First Release

Fortnite-style emote wheel and custom skeletal pose engine for **GTA VI 1.0.2.1** on **VODKA + VISE**.

### Highlights
- **115 emotes** across 15 wheel pages with real retargeted animations (`vi-emotes-pose.asi`) and intro + loop 3D audio.
- **Walking / traversal emotes** with phase-matched `stand <-> walk` crossfades and steady slope-safe ground speed.
- **Cloth physics & `crExpressions` sync** across player and NPCs (`cloth_job`, `expr_job`, `eval_pose`, `fast_pose_job`).
- **Party Mode (NPC Sync)** scanning the full spatial ped grid and `CPed` pool (up to 500 rendered on-foot NPCs dancing in sync, with smooth blend-in, grounding guard, and upright tilt compensation).
- **Seamless C1 cyclic loop closure** eliminating wrap snaps on non-cyclic source clips.
- **Arm & Head/Look-At IK suppression** during emotes so camera movement never twists arms or head.
- **Mouse wheel page switching** + **PlayStation / Xbox controller** support.

### Installation
1. Download `VI-Emotes-v1.0.0.zip` below.
2. Extract it into your VODKA / VISE root directory (`plugins/` and `scripts/`).
3. Launch the game and hold **`B`** (keyboard) or **`D-Pad Left`** (controller) to open the wheel; press **`Y`** for Party Mode.

### Performance Tip (Party Mode)
Party Mode defaults to up to **500 NPCs / 500 m**. If you experience lag in dense crowds, lower **`Max NPCs`** and **`NPC sync radius`** in **`Insert` -> `Extensions & Custom Menus` -> `VI Emotes`**, or set custom values (e.g. `"sync_max": 25`, `"sync_radius": 30`) in `scripts/.data/vi_emotes.json`.

### Credits
- Built on **[VISE](https://github.com/letilav0/VISE)** by `letilav0`.
- Based on the RDR2 **[Emote Wheel and HUD](https://www.nexusmods.com/reddeadredemption2/mods/11628?tab=files&file_id=34928)** mod on Nexus Mods.

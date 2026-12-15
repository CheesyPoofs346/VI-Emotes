# VI Emotes

Fortnite-style emote wheel and custom skeletal pose engine for **GTA VI (build 1.0.2.1)** running on **VODKA** with **[VISE](https://github.com/letilav0/VISE)**.

> Documentazione in italiano disponibile in [`scripts/vi_emotes/LEGGIMI.txt`](scripts/vi_emotes/LEGGIMI.txt).

## Features

- **115 Emotes (15 Wheel Pages)** retargeted onto GTA VI's live ped skeleton via a native C++20 pose engine (`vi-emotes-pose.asi`).
- **Walking / Traversal Emotes** (`W` or Left Stick): seamless phase-matched transitions between standing and moving clips with steady, slope-safe locomotion speed.
- **Simulated Cloth & Expressions Sync**: hooks GTA VI's `cloth_job` (`0x048B0590`), `crExpressions` (`0x0435EC20`), `eval_pose` (`0x04DA5740`), and LOD `fast_pose_job` (`0x048AB040`) so clothing physics and muscle/roll helpers follow every emote cleanly.
- **Party Mode / NPC Sync (up to 500 NPCs)**: queries GTA VI's spatial ped grid (`0x04F8D270`) and `CPed` entity pool (`g_EntityPools`) to synchronize every rendered on-foot human NPC around you to the same beat, with automatic grounding, upright tilt compensation, and smooth blend-in.
- **Seamless Cyclic Loops**: C1-smooth multiplicative loop-seam closure eliminates frame-wrap hitches across non-cyclic source clips.
- **Post-Pose IK Guard**: disables Arm IK and camera-driven Head/Look-At IK while emoting so rotating the camera never twists arms or head.
- **Full Keyboard + Mouse & Controller Support**: Fortnite-style mouse-wheel page switching plus native PlayStation (DualSense / DualShock) and Xbox controller bindings.
- **3D Spatialized Intro + Loop Audio** and **VISE Menu Integration** (`Insert > Extensions & Custom Menus > VI Emotes`).

## Installation (From Release)

1. Download **`VI-Emotes-v1.0.0.zip`** from the [Releases](https://github.com/skicarver522/VI-Emotes/releases) page.
2. Extract the archive directly into your **VODKA / VISE root folder** so the files land in:
   ```
   plugins/vi-emotes-pose.asi
   scripts/vi_emotes.luau
   scripts/lib/vi_emotes_rdr.luau
   scripts/lib/vi_emotes_list.luau
   scripts/vi_emotes/LEGGIMI.txt
   scripts/vi_emotes/poses/*.vian
   scripts/vi_emotes/rdr/...
   scripts/vi_emotes/ui/...
   ```
3. Launch the game. Look for `vi-emotes-pose: ready` and `[VI Emotes] body animations: vi-emotes-pose 1.0.0` in `vise.log`.

## Controls

### Keyboard & Mouse
| Input | Action |
|---|---|
| **Hold `B`** | Open emote wheel (releases to play selected emote) |
| **Tap `B`** | Stop current emote / replay last emote |
| **`1`–`8`** / **Mouse** | Select wheel slot (`0` clears selection) |
| **Mouse Wheel** / **`, .`** / **`PgUp` `PgDn`** | Previous / next wheel page |
| **`Y`** | Toggle Party Mode (NPC sync ON/OFF) |
| **`W`** | Walk during traversal emotes (marked `W` on the wheel) |
| **`A` `S` `D` `Space`** | Stop emote |

### Controller (PlayStation / Xbox)
| Input | Action |
|---|---|
| **Hold `D-Pad Left`** | Open emote wheel (release to play) |
| **Tap `D-Pad Left`** | Stop emote / replay last emote |
| **Right Stick** | Aim wheel slot |
| **`L1` / `R1`** (`LB` / `RB`) | Previous / next wheel page |
| **`Circle`** (`B`) | Cancel wheel |
| **`Triangle`** (`Y`) | Toggle Party Mode while wheel is open |
| **Left Stick** | Walk (traversal emotes) or stop emote |

Custom bindings can be edited in `scripts/.data/vi_emotes.json` (`wheel_key`, `sync_key`, `pad_button`).

## Performance / Lowering Dancing NPCs (Party Mode)

By default, Party Mode (`Y`) recruits up to **500 NPCs** within **500 m**. If you experience FPS drops in crowded areas, you can lower both limits at any time:

- **In-game via VISE Menu**: press **`Insert`** -> **`Extensions & Custom Menus`** -> **`VI Emotes`**, then adjust:
  - **`Max NPCs`** (cycles `50`–`500` in steps of `+50`; wraps back to `50` after `500`)
  - **`NPC sync radius`** (cycles `50`–`500 m` in steps of `+50`)
- **Custom exact values via config file**: close the game and edit `scripts/.data/vi_emotes.json`, setting e.g. `"sync_max": 25` (range `1`–`500`) and `"sync_radius": 30` (range `10`–`500`).

## Building from Source

Requires **Visual Studio 2022 Build Tools** (MSVC x64) on Windows.

```cmd
cd poseplug\build
call p.cmd
call t.cmd
```

- `p.cmd` builds `vi-emotes-pose.asi` (`/std:c++20 /O2 /W4 /WX`, static CRT).
- `t.cmd` builds the offline math/retargeting test harnesses (`test_core.exe` and `test_v3.exe`).

Run offline tests (requires a `.vian` clip):
```cmd
poseplug\build\test_v3.exe path\to\clip.vian
```

## Repository Layout

- `scripts/vi_emotes.luau` — Wheel UI/HUD, keyboard/mouse/controller input, traversal locomotion, audio, NPC sync, and VISE menu integration.
- `scripts/lib/vi_emotes_rdr.luau` — 115-emote catalog metadata.
- `poseplug/src/plugin.cpp` — Native VISE plugin (pose/fast-pose/expr/cloth hooks, spatial ped grid + pool scanner, mouse wheel hook, per-slot frame dedup).
- `poseplug/src/pose_core.hpp` — Pure C++20 `.vian` loader, C1 cyclic loop closure, RAGE skeleton retargeter, live root & missing-track FK compensation, and foot grounding.
- `poseplug/test/` — Offline mathematical verification suite.
- `converter/` — Python tools (`rdr_to_vian.py`, `rdr_ycd.py`, `rdr_skel.py`) for converting RDR2 `.ycd` emote clips into `.vian`.
- `third_party/vise/` — VISE C/C++ plugin SDK headers (MIT licensed).

## Requirements & Compatibility

- **GTA VI Xbox Series X build `1.0.2.1`** running on **VODKA**
- **VISE 0.6.0+** (all native RVAs are signature-verified at startup before hooking)

## Credits

- Built on **[VISE](https://github.com/letilav0/VISE)** by `letilav0` (MIT License).
- Based on the Red Dead Redemption 2 **[Emote Wheel and HUD](https://www.nexusmods.com/reddeadredemption2/mods/11628?tab=files&file_id=34928)** mod on Nexus Mods (emote catalog, assets, and animation conversion base).

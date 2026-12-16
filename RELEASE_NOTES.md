# Recovered Fortnite audio overlay

- Add 1,159 deduplicated emotes with recovered audio (1,277 catalog entries).
- Add a reproducible GLB/OGG-to-VIAN/PCM importer with persistent source-ID and animation-fingerprint deduplication.
- Add opt-in exact ground-contact scanning for imported clips.
- Provide converted media and the rebuilt plugin as a release overlay; see docs/FORTNITE_IMPORT.md.
- Offline validated; GTA VI runtime playback is unverified.

## VI Emotes v1.1.1 (Hotfix)

Quality-of-life hotfix on top of **v1.1** adding a **vehicle-safe wheel toggle**, **live in-game keybind customization** for both keyboard/mouse and controller, and verified **larp-more-better** compatibility.

### What's New in v1.1.1
- **Disable Emote Wheel in Vehicles (`Wheel in vehicles` — OFF by default)**:
  - Opening the emote wheel is now automatically disabled while inside (or entering) any vehicle so holding `D-Pad Left` / `B` never interferes with the car radio wheel or vehicle controls.
  - Toggleable anytime in **`Insert` -> `Extensions & Custom Menus` -> `VI Emotes` -> `Wheel in vehicles`**.
- **In-Game Keybind Rebinding (Keyboard/Mouse & Controller)**:
  - Added **`Wheel key (KB/Mouse)`** and **`Wheel button (Pad)`** right inside the VISE menu (`Insert` -> `Extensions & Custom Menus` -> `VI Emotes`).
  - Select either option, press your desired keyboard key, extra mouse button (`MMB`, `MOUSE4`, `MOUSE5`), or controller button (`D-Pad`, `L1/LB`, `R1/RB`, `L2/LT`, `R2/RT`, `L3/LS`, `R3/RS`, `Touchpad`, `Select/Share`, face buttons) to bind immediately (`ESC` cancels, `Backspace` resets to default `B` / `D-Pad Left`).
  - Built-in conflict guards prevent bound wheel buttons from accidentally triggering internal wheel actions.
- **Tested & Verified on `larp-more-better` (`v0.6.1`)**:
  - Confirmed working on **larp-more-better 0.6.1** (installed into `larp-more-better\bin\`) alongside **VISE 0.6.2** and **Kerosene 0.13.0-alpha**, in addition to **VODKA 0.7.6+**.

---

### Which File Should I Download?
- **Already have VI Emotes v1.1 installed?** -> Download **`VI-Emotes-v1.1.1-hotfix.zip`** (lightweight script-only patch) and extract it into your VISE root folder (`vodka\` or `larp-more-better\bin\`), overwriting `scripts/vi_emotes.luau`.
- **Fresh install (or upgrading from v1.0.0)?** -> Download **`VI-Emotes-v1.1.1.zip`** (full package with all 118 emotes, audio, icons, and `vi-emotes-pose.asi` v1.0.4) and extract it into your VISE root folder (`vodka\` or `larp-more-better\bin\`).

---

### Included from v1.1
- **3 New Fortnite Emotes (118 total)** on Wheel Page 1 (`NEW` badge): **BIRDBRAIN**, **Miku Miku ni Shite Ageru**, and **Peko Rap** *(traversal `W`)*.
- **True Pause Menu Sync (Animation + Audio)** via built-in XAudio2 engine + OS-level GTA VI pause watcher (`vi-emotes-pose.asi` v1.0.4).
- **Reset / Unstuck Button** (`R` / `Square` in wheel or VISE menu).
- **Persistent Party Mode (NPC Sync)** with 1.0 s budget-safe area rescan, strict NPC state lock (with instant unfreeze on hit/ragdoll/death), and NPCs keeping their dance when you exit your emote until unlocked (`Y` / Triangle / Reset).
- Wheel slow-motion and bottom status/sync popups **OFF by default**.

### Credits
- Built on **[VISE](https://github.com/letilav0/VISE)** by `letilav0`.
- Based on the RDR2 **[Emote Wheel and HUD](https://www.nexusmods.com/reddeadredemption2/mods/11628?tab=files&file_id=34928)** mod on Nexus Mods.

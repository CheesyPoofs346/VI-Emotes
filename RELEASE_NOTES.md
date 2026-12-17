## VI Emotes v1.2

Major content, animation-engine, and performance update bringing **11 new Fortnite emotes (129 total across 17 wheel pages)**, our first **Experimental Prop Emote (`Office Chariot`)**, major **arm/shoulder/cloth stability & stutter fixes**, and **Hold-Only wheel mode** as the new default.

### What's New in v1.2

- **Experimental Prop Emote Engine (`EXP` badge) — Office Chariot**:
  - Added **Office Chariot** (Page 1, Slot 1 — marked **`EXP` / `EXPERIMENTAL PROP`** on the wheel and in the VISE menu) as a first experimental test of prop-based emotes in GTA VI.
  - Spawns, ground-aligns, and tracks a native GTA VI swivel office chair (`prop_am_chair_office_01a`) directly to the ped's live hip bones (`SKEL_L_Thigh` / `SKEL_R_Thigh`) with zero timer drift, synced Fortnite intro + loop SFX, full traversal locomotion (`W` / Left Stick), and standing-only grounding (`kClipGroundStandingOnly`) so the chair stays anchored on the ground while the character sits cleanly on the cushion.
  - *Note: Prop support is marked **Experimental** — minor alignment quirks on steep slopes/curbs or rapid NPC crowd spawns may still occur and will be refined in future updates.*

- **10 Additional New Fortnite Emotes (129 total, 17 Wheel Pages)**:
  - **PINKY UP**, **IShowFlip**, **REDRED**, **SHE DID IT AGAIN**, **She Bugging (Whatchu Gonna Do)**, **Music Box Mannequin** *(traversal `W`)*, **Cry For Me**, **6 Foot 7 Foot**, **It's Me**, and **Jump**.

- **Animation Engine, Arm/Shoulder & Loop Fixes (`vi-emotes-pose.asi` v1.0.15)**:
  - Fixed progressive shoulder/forearm twisting and sleeve clipping after loops or repeated emote switches (proper arm helper & roll-bone reset across `crExpressions` and `cloth_job`).
  - Eliminated the brief crossed-arms GTA idle pose flash when switching directly from one emote to another.
  - Fixed **Take The L** loop seam, **Best Mates** loop pacing, **IShowFlip** audio sync, and rebuilt **Music Box Mannequin** with its complete sequence.

- **Zero-Stutter Switching & Wheel Scrolling**:
  - Moved XAudio2 WAV loading onto an asynchronous background thread so switching emotes never stalls the game thread.
  - Added a 64-clip RAM cache, faster `.vian` seam scanning, and background wheel icon pre-warming (2 PNGs per HUD frame) so flipping across all 17 wheel pages is smooth.

- **Input & UX Improvements**:
  - **Quick-Tap Emote Toggle (`Quick-tap emote` — OFF by default)**: resolves Hold-Only Wheel Mode (#7) — quick-tapping `D-Pad Left` / `B` now does nothing by default (no accidental emotes or pop-up toast in menus/phone), and can be re-enabled anytime in **`Insert` -> `Extensions & Custom Menus` -> `VI Emotes` -> `Quick-tap emote`**.
  - **Controller Menu Conflict Fix**: suppressed VISE / Kerosene shortcut triggers while the emote wheel is open so `D-Pad Left` + `L1`/`R1` page cycling works cleanly without opening other mod menus.

---

### Which File Should I Download?
- **Fresh install (or upgrading from v1.0.0)?** -> Download **`VI-Emotes-v1.2.zip`** (full package with all 129 emotes, audio, icons, scripts, and `vi-emotes-pose.asi` v1.0.15) and extract it into your VISE root folder (`vodka\` or `larp-more-better\bin\`).
- **Already have VI Emotes v1.1 or v1.1.1 installed?** -> Download **`VI-Emotes-v1.2-update.zip`** (lightweight upgrade pack with the new `vi-emotes-pose.asi`, updated scripts, fixed clips, and all 11 new emotes) and extract it into your VISE root folder, overwriting existing files.

> **Requires VISE 0.6.2+** (ABI 1.7) on **VODKA 0.7.6+** or **larp-more-better 0.6.1+**.

### Credits
- Built on **[VISE](https://github.com/letilav0/VISE)** by `letilav0`.
- Based on the RDR2 **[Emote Wheel and HUD](https://www.nexusmods.com/reddeadredemption2/mods/11628?tab=files&file_id=34928)** mod on Nexus Mods.

# VI Emotes - ALL Fortnite Emotes

Fortnite animation and audio collection for the VI Emotes wheel in GTA VI build 1.0.2.1, using VODKA 0.7.6+ and VISE 0.6.2+.

**Coverage: 1,158 recovered Fortnite emotes with audio, plus the 118 existing entries: 1,276 emotes across 160 wheel pages.** Source extraction failures and entries without recovered animation/audio are excluded. The collection does not contain every emote ever released in Fortnite.

## Install

Download the full ZIP from this repository's Releases page, then apply the **standing-spine and icon hotfix** if the full package contains pose plugin 1.0.6. Extract into the VODKA/VISE root, merging `scripts` and `plugins`. Restart the game. VISE itself and the game are separate requirements.

The full release includes the pose plugin, all catalog animation/audio files, wheel UI, and scripts. No older emote release is required. Imported entries include body/finger animations and icons. The 160 confirmed imported traversal emotes support movement at the target game's walking pace without resetting animation or audio; source-specific Fortnite travel speeds were not recovered. Four hidden emotes use gesture icon fallbacks. Props, character meshes, facial effects, and Fortnite visual effects are not included.

## Controls

- Hold **D-pad Left** or **B** to open the wheel; release to play.
- Right stick or mouse selects a slot.
- **L1/R1**, **LB/RB**, or mouse wheel changes wheel page.
- Circle cancels; Square resets; Triangle toggles NPC sync while the wheel is open.
- The VISE menu contains settings and an emote browser with Previous/Next controls.
- Open the wheel on foot; wheel use in vehicles is disabled by default.

Direct PlayStation controllers and Sunshine's DS4 mode use the game's controller input fallback. Sunshine's virtual PlayStation mode appears as a DualShock 4, including when the physical controller is a DualSense.

## Retargeting and large-catalog fixes

Imported clips require **pose plugin 1.0.7** (the hotfix updates the earlier 1.0.6 package). They use complete anatomical reference frames, including bone roll, cross-branch pelvis/spine alignment, the complete seven-bone target spine, and the source facing basis. Spine motion uses the validated standing pose as its neutral posture, falling back to the mesh bind pose when no valid standing snapshot is available. This preserves model proportions while retaining intentional bends. Original RAGE clips keep their existing retargeting path. Restart the game after replacing the plugin.

All 1,276 wheel icons, including the original 118, are packed into five textures. This avoids exhausting the renderer's fixed image pool while browsing the expanded catalog. The original PNGs are retained as a compatibility fallback. To regenerate the sheets, install Pillow and run `converter/build_emote_atlas.py --help`.

The catalog is split into modules below VISE's default 256 KiB source limit. The menu reuses 20 actions instead of registering 1,276 actions at startup, avoiding the execution budget failure. Every catalog entry remains available in the wheel and menu.

## Validation and limits

All 1,276 catalog entries have matching animation and referenced audio files. No duplicate IDs are included. All 1,158 imported clips were regenerated and format checked. Nineteen representative native retargeting cases pass; a separate inversion regression fails on the old path and passes on the corrected path across four bone-axis conventions. Startup and sample original emote animation/audio playback have been observed in-game; all 1,158 imported clips have not been individually playtested. Three imported entries have partial recovered source audio.

## Source and build

Code is provided under the included MIT license. Based on [VI Emotes](https://github.com/skicarver522/VI-Emotes); VISE SDK headers retain their included license. Imported game assets retain their respective owners' rights.

For the native plugin, open an x64 Visual Studio Developer Command Prompt and run `build-plugin.cmd`. Run `test-plugin.cmd clip.vian` for the native retargeting checks; add a skeleton text file as the second argument for geometry checks.

The public repository and release are created from an explicit mod-file allowlist. Local settings, saves, logs, credentials, machine details, personal file paths, and prior Git history are excluded.

## Icon and traversal metadata

Icon sources and four explicit gesture fallbacks are recorded in `converter/icon_sources.json`. Traversal classifications come from the public category recorded in `converter/traversal_emotes.txt`. Runtime playback is offline and sends no telemetry. Rider emotes retain their seated animation; the Fortnite vehicles and other props are not included.

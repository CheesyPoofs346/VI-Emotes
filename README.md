# VI Emotes - ALL Fortnite Emotes

Fortnite animation and audio collection for the VI Emotes wheel in GTA VI build 1.0.2.1, using VODKA 0.7.6+ and VISE 0.6.2+.

**Coverage: 1,158 recovered Fortnite emotes with audio, plus the 118 existing entries: 1,276 emotes across 160 wheel pages.** Source extraction failures and entries without recovered animation/audio are excluded. The collection does not contain every emote ever released in Fortnite.

## Install

Download the full ZIP from this repository's Releases page, then apply the **pelvis, music, and NPC hotfix** (1.2.2) over earlier full packages. The hotfix includes replacement imported pose files and pose plugin 1.0.8; replacing the plugin alone does not correct the old pelvis channels. Extract into the VODKA/VISE root, merging `scripts` and `plugins`. Restart the game to clear cached clips. VISE itself and the game are separate requirements.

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

The current package uses **pose plugin 1.0.8** and regenerated imported pelvis channels. Pelvis motion uses a rotation delta rather than the nearly coincident pelvis/first-spine landmark that could tip the hips forward. It retains complete anatomical bone frames, the seven-bone spine, source facing, and model proportions. Validated standing posture supplies the torso baseline, with a bind-pose fallback. Original RAGE clips keep their existing retargeting path.

Imported looping music plays its initial cue once, then skips recovered near-silent edge padding on repeats. Original music and one-shot behavior are preserved. NPC sync keeps base animation jobs enabled, avoids hard physical freezes, rejects failures for superseded clips, repairs missed switches, and retries visible NPCs after missing pose tracks or LOD changes.

All 1,276 wheel icons, including the original 118, are packed into five textures. This avoids exhausting the renderer's fixed image pool while browsing the expanded catalog. The original PNGs are retained as a compatibility fallback. To regenerate the sheets, install Pillow and run `converter/build_emote_atlas.py --help`.

Developer checks: `test-plugin.cmd clip.vian`, `poseplug/build/test_music.exe --device` (muted XAudio2 loop/pause test), `python -m unittest discover -s converter`, and `lune run tests/guest_sync.luau` / `lune run tests/music_loop.luau`.

Gameplay spot-checks confirmed the updated hips/back, music repeats, and NPC dance switching. Individual animation/model coverage remains partial.

The catalog is split into modules below VISE's default 256 KiB source limit. The menu reuses 20 actions instead of registering 1,276 actions at startup, avoiding the execution budget failure. Every catalog entry remains available in the wheel and menu.

## Validation and limits

All 1,276 catalog entries have matching animation and referenced audio files. No duplicate IDs are included. All 1,158 imported clips were regenerated and format checked. Nineteen representative native retargeting cases pass; a separate inversion regression fails on the old path and passes on the corrected path across four bone-axis conventions. Startup and sample original emote animation/audio playback have been observed in-game; all 1,158 imported clips have not been individually playtested. Three imported entries have partial recovered source audio.

## Source and build

Code is provided under the included MIT license. Based on [VI Emotes](https://github.com/skicarver522/VI-Emotes); VISE SDK headers retain their included license. Imported game assets retain their respective owners' rights.

For the native plugin, open an x64 Visual Studio Developer Command Prompt and run `build-plugin.cmd`. Run `test-plugin.cmd clip.vian` for the native retargeting checks; add a skeleton text file as the second argument for geometry checks.

The public repository and release are created from an explicit mod-file allowlist. Local settings, saves, logs, credentials, machine details, personal file paths, and prior Git history are excluded.

## Icon and traversal metadata

Icon sources and four explicit gesture fallbacks are recorded in `converter/icon_sources.json`. Traversal classifications come from the public category recorded in `converter/traversal_emotes.txt`. Runtime playback is offline and sends no telemetry. Rider emotes retain their seated animation; the Fortnite vehicles and other props are not included.

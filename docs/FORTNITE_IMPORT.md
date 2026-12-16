# Recovered Fortnite audio emotes

This update adds **1,159 emotes**, bringing the catalog to **1,277 entries / 160 wheel pages**. The original 118 entries stay first. New entries have converted body/finger animation and recovered audio. They use stationary playback and the wheel's label fallback (the archive contains no icons).

## Install the overlay

1. Install the upstream **VI Emotes v1.1.1** release normally.
2. Download the [Fortnite audio overlay](https://github.com/CheesyPoofs346/VI-Emotes/releases/tag/fortnite-audio-2026-12-16).
3. Extract the overlay into the same VODKA/VISE root, merging `scripts/` and replacing `plugins/vi-emotes-pose.asi`.
4. Restart the game/VISE. The new entries follow the original catalog.

The overlay contains the complete updated catalog, the rebuilt pose plugin, and only the new animation/audio media. The native plugin adds opt-in full-frame ground-contact sampling for the imported clips (`kClipExactGround`, VIAN flag bit 1). Existing VIAN flags remain compatible. Complete ground scanning runs during retarget setup.

## Import reproducibly

Requires Python 3.11+, the pinned NumPy dependency, FFmpeg on PATH, and the recovered GLB/OGG ZIP from FortnitePorting **v4.3.10 / Fortnite 44.00**.

```powershell
python -m pip install -r converter/requirements-fortnite.txt
python converter/fortnite_archive_to_vian.py C:/path/Fortnite-Emotes.zip --repo . --output C:/path/overlay
python converter/validate_fortnite_import.py C:/path/overlay
python -m unittest discover -s converter -p test_fortnite_archive.py
```

The importer samples glTF channels at 30 FPS, evaluates the source hierarchy including parent scale, transforms Y-up to RAGE's Z-up, maps body/finger joints to the existing native bone tags, and converts source bone axes to the engine's X-axis convention. Head-chain variants are supported. Clip duration includes the last GLB keyframe. Intro/loop metadata comes from the source timing file.

Audio cue offsets and loop flags are mixed into mono 24 kHz / 16-bit PCM WAV, which the existing native XAudio player supports. Intro and loop portions use the engine's existing media layout. Multiple cues can reference the same archived OGG.

Existing normalized labels and IDs win. Imported source IDs and animation fingerprints are stored in catalog entries so later runs skip renamed matches and identical animation data. Rerunning this archive adds zero entries. The overlay's `import-report.json` records additions and exclusions.

## Validation and limits

All 1,159 imported clips and 1,806 WAV files pass format, finite-pose, quaternion, media-reference, and duplicate checks. Unit tests cover scaled hierarchy evaluation, interpolation, coordinate conventions, and Unicode name normalization. Native retargeting checks cover representative clips, long clips, and alternate head chains under three target bone-axis conventions.

Game behavior, NPC performance, and audio synchronization have not been verified in GTA VI. The archive provides skeletal animation and audio; Fortnite character meshes, props, facial animation, and effects are not included. Original source extraction failures and audio-only recoveries cannot become playable entries. Three imported emotes have incomplete recovered audio; their available tracks are included and identified in the import report.

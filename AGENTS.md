# AGENTS.md — Tidewood (Godot 4.8 Android 2.5D Survival)

## 1. Engine & Android Lock (NON-NEGOTIABLE)
- **Engine:** Godot 4.8 (GDScript 2.0 with strict static typing everywhere). Never emit Godot 3 syntax (`KinematicBody2D`, `TileMap`, `yield`, `move_and_slide(vel)`).
- **Renderer:** `rendering/renderer/rendering_method = "gl_compatibility"` and `rendering/renderer/rendering_method.mobile = "gl_compatibility"`. Never use `forward_plus`.
- **Viewport:** `480x270` landscape (`stretch/mode = "canvas_items"`, `stretch/aspect = "expand"`), default texture filter `Nearest`.
- **Target Hardware & FPS:** Budget Android (e.g. Helio G99 / Galaxy A07 class) at a locked `Engine.max_fps = 60` to prevent thermal throttling.
- **Particles:** Use `CPUParticles2D` ONLY (assets in `M1-06`). Never use `GPUParticles2D`, which can fail silently on mobile Compatibility GPUs.
- **Grid:** Square top-down 3/4 oblique `16x16 px` base tiles on stacked `TileMapLayer` nodes with Y-sorting on the gameplay layer.

## 2. Visual, Lighting & Shader Rules
- **Single `CanvasModulate`:** Exactly ONE `CanvasModulate` controls the 24h day-night cycle, weather dimming, and Crimson Tide tint via a looped `Gradient` (`0.0 == 1.0`).
- **Mobile-Safe Glow:** Cap real `PointLight2D` nodes at 2 active lights max (Player Lantern + Main Hearth). All camp lanterns, rune posts, Waystones, fireflies, and beast eyes use unshaded `_emit` textures or additive glow sprites.
- **HUD Isolation:** Place all HUD, clock, compass, joystick, and menus inside a dedicated `CanvasLayer` so world tinting never darkens UI.
- **Survivor Palette Swap:** Always attach `shaders/survivor_palette_swap.gdshader` (HSV hue-range mask) to survivor sprites so skin, hair, and cloak customization stays uniform across `M0-06`, `M0-13`, and `M3-00`.
- **VRAM Compression:** Keep `Import ETC2 ASTC` identical across sprites in the same atlas. Clear `.godot/imported` once if compression defaults change.

## 3. Asset Pipeline (51 Audit-Verified Masters)
- **Modular 2.5D Buildings Rule (PERMANENT):** **Never duplicate static building geometry across full-frame animation sheets.** All structures must assemble modularly from (1) a static Layer 2 walkable or unlit base, (2) a detached Layer 3 overhead roof, canopy, or arch using `canopy_occlusion_fade.gdshader` for walk-under depth, and (3) lightweight child overlays for flames, smoke, swaying lanterns, swinging door leaves, glowing rune masks (`additive_night_glow.gdshader`), or code-bobbed crystals (`sin(TIME)`). Reserve full-frame animation sheets strictly for deforming actors (heroes, pets, enemies, wildlife) and one-shot VFX bursts.
- Raw Nano Banana sheets live untouched in `assets/art/` and are indexed in `assets/art/asset_manifest.json`.
- Always run `python tools/slice_assets.py` to generate nearest-neighbor, alpha-gap-sliced, shared-scale, bottom-center foot-pivoted PNGs in `assets/art_sliced/` before wiring `TileSet` or `SpriteFrames`.
- **Canonical Asset Overrides:**
  - Use `M2-01` (`m2_01_walls_and_smart_gates_4x5.png`) for all 4 wall tiers and closed/open smart gates.
  - Use `M2-02B` (`m2_02b_straight_bed_and_fish_traps_1x3.png`) for the straight bed and fish traps.
  - Use `M3-09B` (`m3_09b_rolling_spike_drum_1x4.png`) instead of Row 1 of `M3-09`.
  - Use `M0-04` for full redwoods (skip row 0 col 2 clipped trunk in `M1-01`).
  - Use `UI-06` (`ui_06_android_app_icon_adaptive.jpg`) for the Android launcher icon.

## 4. Performance, Swarms & Endless World
- **Swarms:** Render nocturnal beast hordes and contact shadows using `MultiMeshInstance2D` buckets per `(enemy_type, anim_frame)` plus a shared shadow `MultiMeshInstance2D`.
- **Spatial Hash:** Run passive projectile collisions and auto-target lookups through `scripts/systems/spatial_hash.gd` using `PackedFloat32Array` / `PackedVector2Array` rather than spawning hundreds of `Area2D` nodes.
- **Chunk Streaming:** Deterministic seed-based `16x16`-tile chunks streaming outward. Persist ONLY modified chunks.

## 5. Controls, Autopilot & Companions
- **Touch Controls:** Godot 4.7+ built-in `VirtualJoystick` on bottom-left + right-hand touch buttons (`UI-05`).
- **Autopilot Priority:** `Manual Joystick (instant override)` > `Auto-Home` > `Auto-Fight` > `Auto-Work (Gather/Base Chores)`.
- **Companions:** Adult white pets **Ollie** (sleek white cat, blue eyes, black collar), **Fenn** (fluffy white cat, yellow left eye, blue right eye), and **Chubby** (fluffy white dog) from `M4-02`, plus Coastal Wisp (`M4-01`), with HUD portraits and emote bubbles (`ADD-05`).

## 6. Verification & Scope Discipline
- Complete ONE milestone at a time. Never build Milestone 1–5 systems while Milestone 0 is incomplete.
- Before finishing any milestone, run headless Godot script validation and GUT tests (`tests/`), fixing all errors and warnings.
- **Release Versioning Rule:** Never bump `config/version` in `project.godot` on minor WIP commits. Only bump `config/version` (`0.1.0` -> `0.2.0`, `0.3.0`, `1.0.0`, etc.) when a major update or milestone is verified and ready to ship to Android via GitHub Releases (`android-release.yml` automatically skips builds when tag `vX.Y.Z` already exists).

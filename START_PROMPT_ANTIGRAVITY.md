# Tidewood — Antigravity Kickoff Prompt (Milestone 0)

Read `AGENTS.md`, `docs/TIDEWOOD_GDD.md`, and `assets/art/asset_manifest.json` completely before making any edits.

We are building **Tidewood**, a Layered 2D 2.5D pixel art coastal survival game for Android in **Godot 4.8** using `gl_compatibility`. All 51 raw assets, `tools/slice_assets.py`, and `shaders/survivor_palette_swap.gdshader` are already inside this workspace.

### Immediate Scope: Milestone 0 (Playable Coastal Vertical Slice)
Build ONLY Milestone 0 first. Do not implement Milestone 1 through 5 systems yet.

1. **Project Setup (`project.godot`):**
   - Lock `rendering/renderer/rendering_method = "gl_compatibility"` and `rendering/renderer/rendering_method.mobile = "gl_compatibility"`.
   - Set viewport to `480x270` landscape, `stretch/mode = "canvas_items"`, `stretch/aspect = "expand"`, default texture filter `Nearest`, and project icon to `assets/art/ui/ui_06_android_app_icon_adaptive.jpg`.
   - Configure 4 audio buses (`Master`, `Music`, `Ambience`, `SFX`) in `default_bus_layout.tres`.
   - Create autoloads: `GameConfig` (locks `Engine.max_fps = 60`), `TimeManager` (24h clock at 10 real minutes per day, Dawn 05:00-08:00, Day 08:00-17:00, Dusk 17:00-20:00, Night 20:00-05:00, Day counter, 5-day Crimson Tide counter, Tide state, Weather state, plus hour-stepping rest fast-forward), and `SaveManager` (stub).
   - Register InputMap actions: `move_up`, `move_down`, `move_left`, `move_right`, `action_attack`, `action_interact`, `action_build`, `action_rest`, `toggle_inventory`, `toggle_map`.

2. **Run Asset Slicer:**
   - Execute `python tools/slice_assets.py` to generate nearest-neighbor, alpha-gap-sliced, shared-scale, bottom-center foot-pivoted sprites in `assets/art_sliced/` without altering `assets/art/`.
   - Verify sliced outputs for `M0-01` through `M0-11`, `M0-13`, `UI-01` through `UI-06`, and `ADD-01` (ambient embers/fireflies).

3. **Main Menu, Async Loading Screen, and Character Creator:**
   - `scenes/ui/main_menu.tscn`: Uses `UI-01` twilight key art, `UI-02` carved TIDEWOOD logo and wood-brass buttons (`New Game`, `Continue`, `Settings`), and subtle `CPUParticles2D` campfire embers (`ADD-01`).
   - `scenes/ui/loading_screen.tscn`: Async `ResourceLoader.load_threaded_request` showing `UI-03` Dawn Coast backdrop (or `UI-04` Crimson Tide backdrop on Day 5 loads) with the `UI-05` ocean wave progress bar.
   - `scenes/ui/character_creator.tscn`: Clean modal letting the player customize Skin Tone, Hair Color, Cloak Color, and 1 of 4 Starter Charms (`M0-11`), previewing the survivor live via `shaders/survivor_palette_swap.gdshader`.

4. **Milestone 0 Playable Coastal Vertical Slice (`scenes/world/m0_coastal_slice.tscn`):**
   - Stacked `TileMapLayer` bands (`16x16 px`): Animated Sapphire Ocean & Surf (`M0-01`), Wet/Dry Beach, Meadow Grass, Slate Cliffs & Stairs (`M0-02`), and coastal ground clutter (`M0-03`).
   - Y-sorted gameplay layer with grounded oval shadows (`M0-07`):
     - Customizable Survivor (`CharacterBody2D`, walk animations from `M0-06` + `survivor_palette_swap.gdshader`, controlled via Godot's built-in `VirtualJoystick` and WASD).
     - Towering Coastal Redwoods (`M0-04`) and mossy boulders/ferns (`M0-05`).
     - Starter Stone Campfire Hearth (`M0-08`: 4-frame fire + unshaded `_emit` mask + 1 `PointLight2D`).
     - 2 Coastal Lantern Posts (`M0-09`: auto-ignite at 17:30 Dusk using unshaded `_emit` masks, zero extra `PointLight2D`).
   - Daytime angled canopy sunbeams (`M0-07`) that fade cleanly at Dusk, plus subtle night fireflies (`CPUParticles2D` using `ADD-01`).
   - Single world `CanvasModulate` driven by `TimeManager` sampling a looped 24h `Gradient` (`0.0 == 1.0`, Dawn `#E8B98E`, Day `#FFFFFF`, Dusk `#E0895A` to `#6B5A8E`, Night `#2E3B59`, Crimson Tide `#5C2230`).
   - Dedicated untinted `CanvasLayer` HUD: `M0-10` Clock Dial (`HH:MM`, Day count, 5-pip Crimson Tide bar, Tide & Weather icons), `UI-05` HP/Stamina/Comfort bars and top Compass Strip pointing to the Hearth, `VirtualJoystick` bottom-left, and touch action buttons bottom-right.
   - Collapsible corner debug bar (`1x`, `20x`, `Dusk`, `Night`, `Crimson Tide`) to test the full 24h lighting cycle on Android in 30 seconds.

5. **Automated Verification Before Finishing:**
   - Write headless GUT tests in `tests/test_time_manager.gd` checking 24h wrap (`0.0 == 1.0`), phase boundaries, Day-5 Crimson Tide trigger, and rest fast-forward emitting every skipped hour signal.
   - Run Godot headless validation and GUT tests, fixing every error or warning.
   - Report all created files, test results, and exact ADB commands to test Milestone 0 on my Android phone.

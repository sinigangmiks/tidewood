# Tidewood — Master Game Design Document (v2 Final)

## Core Vision
A cozy-yet-fierce **Layered 2D 2.5D** pixel art coastal survival game for Android (Godot 4.8). Build a walled timber-to-rune sanctuary between towering Pacific Northwest redwoods and a shifting sapphire bay, craft gear and automated traps, survive nightly beast swarms and Day-5 Crimson Tide bosses, and explore with your adult white companions **Ollie**, **Fenn**, and **Chubby**.

## Master Coastal Palette (32-Color Core)
- Sapphire Ocean: `#142B47`, `#1E4D7B`, `#2B7A9E`, `#5FB7C4`
- Surf & Mist: `#89C9CC`, `#BCE2DE`, `#E1F0EA`, `#F5EFE0`
- Wet & Dry Beach: `#7E6049`, `#B58E67`, `#D9B685`, `#EDD5A8`
- Meadow & Redwood Canopy: `#183029`, `#244C3B`, `#3A6E4E`, `#69A355`, `#A4C968`
- Redwood Bark & Timber: `#2E1B16`, `#593326`, `#874E37`, `#B5744F`
- Coastal Slate Stone: `#242A36`, `#465061`, `#748091`, `#A9B3BF`
- Master Ink & Ember Glow: `#131824`, `#C94A2A`, `#F29F3D`, `#FFE394`

## 24-Hour Day-Night Cycle, Clock & Dynamic Tides (10-12 Real Min / Day)
- **Dawn (05:00-08:00):** `#E8B98E` -> `#FFFDF7`, Low Tide recedes, gardens and fish traps yield drops.
- **Day (08:00-17:00):** `#FFFFFF` + drifting canopy sunbeams (`M0-07`), Low Tide reveals wet-sand loot (`ADD-04`).
- **Dusk (17:00-20:00):** `#E0895A` -> `#6B5A8E`, High Tide floods lower sand, camp lanterns ignite automatically.
- **Night (20:00-05:00):** `#2E3B59` (luminance >= 0.15), fierce swarms emerge from ocean and pines.
- **Crimson Tide (Every 5th Night):** `#5C2230` storm lighting, rain/ember particles (`ADD-01`), Reef Leviathan apex boss (`M3-04`).
- **Rest Fast-Forward:** Resting in a bed inside a flood-fill verified walled enclosure advances hour-by-hour to 06:00 Dawn, firing every skipped hour event and granting Base Comfort Buffs (`ADD-03`).

## Phased Build Roadmap
- **M0 (Vertical Slice):** Godot 4.8 `gl_compatibility` setup, Main Menu (`UI-01`, `UI-02`), Async Loading Screen (`UI-03`, `UI-04`, `UI-05`), Character Creator (`shaders/survivor_palette_swap.gdshader` + `M0-11`), `480x270` coastal slice, `VirtualJoystick`, `TimeManager` + single `CanvasModulate` + HUD Clock Dial (`M0-10`).
- **M1 (Living World):** Seed-based endless chunk streaming (`ADD-06A`, `ADD-06B`), Dynamic Tides + Low Tide discoveries (`ADD-04`), Coastal Weather (`ADD-01` `CPUParticles2D`), harvestable resource nodes (`M1-01`, `M3-11`), 4-bus dynamic audio (`Master`, `Music`, `Ambience`, `SFX`).
- **M2 (Base, Comfort & Crafting):** Drag-to-place auto-tiling 4-tier walls & smart gates (`M2-01`), interior floors, crack decals & green/red build ghosts (`ADD-02`), flood-fill enclosure detection, hearth resting, Base Comfort Score + pet furniture (`ADD-03`), 5-pillar crafting pulling from nearby chests (`M2-03`..`M2-05`), Fish Traps (`M2-02B`) & Berry Gardens (`M2-02`).
- **M3 (Swarms, Siege & Relics):** `MultiMeshInstance2D` fierce beasts (`M3-00`, `M3-01`, `M3-05`), spatial hash projectiles (`M3-10`), orbiting charms (`M3-11`), automated traps & siege turrets (`M3-03`, `M3-06`..`M3-09B`), elemental Relic Synergies (Wet + Chain Lightning), Day-5 Crimson Tide Boss (`M3-02`, `M3-04`).
- **M4 (Autopilot, Navigation & Pets):** `Fight`, `Work`, and `Home` corner toggles with instant joystick override, chunk-friendly steering home, top compass strip + 5 capped Waystones (`M4-01`, `UI-05`), fog-of-war parchment map (`UI-00`), adult **Ollie**, **Fenn**, and **Chubby** AI with loot pickup, beast warnings, play-fighting, and HUD portraits/emotes (`M4-02`, `ADD-05`).
- **M5 (Landmarks & Release):** Shipwreck, Mossy Shrine, and Ruined Watchtower (`M5-01`) with rare blueprints, watercraft (`M1-02`), balance tuning, physical Android profiling, signed ARM64 APK release (`UI-06`).

# Tidewood v1.1.0 — Asset Purpose Audit (Zero Mere Decoration)

Every active prop, structure, NPC, boss, and HUD element in Tidewood has a concrete gameplay role. Day-1 starter camp (`(0,0)` / Starter Cove clearing `10×6` tiles around Hearth `(20,9)`) intentionally shows **only 4 focal objects**: Campfire Hearth, Tier 1 Driftwood Cabin, 1 Basic Storage Chest, and North Trail Signpost.

| Asset / Sheet | World Location | Unlock / Gate | Exact Gameplay Role |
|---|---|---|---|
| **Campfire Hearth** (`M0-08`) | Starter Cove `(320, 152)` | Day 1 (Core Anchor) | Warmth buff, Safe Rest anchor, night light pool (`PointLight2D #1`), cooking/ember focus. |
| **Tier 1 Driftwood Hut** (`M2-12/cabin_0`) | West of Hearth `(214, 142)` | Day 1 (Core Anchor) | Enterable Homestead Interior (`M2-13`), shelter, Safe Rest bed, upgrade kiosk. |
| **Tier 2 Mossy Cottage** (`M2-12/cabin_1`) | Replaces Tier 1 | Upgrade (`homestead_tier >= 2`) | Increases Comfort Cap, unlocks Camp Automation station props. |
| **Tier 3 Lookout Homestead** (`M2-12/cabin_2`) | Replaces Tier 2 | Upgrade (`homestead_tier >= 3`) | Full sanctuary visual, maximum Comfort, trophy showcase. |
| **Starter Storage Chest** (`M2-02/r0_c1`) | Beside Cabin Door `(246, 148)` | Day 1 | Opens Inventory / shared camp storage access. |
| **North Trail Signpost** (`M4-08/r0_c1`) | North Pass `(344, 92)` | Day 1 | Directs eye along North Trail toward bridge, forest, and Sea Cave. |
| **North Rune Arch** (`M4-18/rune_arch`) | North Cliff Pass `(320, 74)` | Day 1 (Landmark Gate) | Frames biome transition from Starter Cove to inland meadow/river/redwoods. |
| **4 Auto-Sort Chests** (`M2-11/r0_*`) | Camp utility alcove | Milestone (`homestead_tier >= 2` or `fortifier`) | Auto-sorted wood/ore/berry/crystal bulk storage near Hearth. |
| **Pet Bowls & Toy Basket** (`M2-11/r1_*`) | Beside Cabin porch | Milestone (`homestead_tier >= 2` or Well-Rested) | Visual pet care station boosting Ollie/Fenn/Chubby camp comfort. |
| **Notice Board & Collector Totem** (`M2-11/r2_*`) | East utility edge | Milestone (`homestead_tier >= 2` or `monsters_slain >= 5`) | Quick access to achievements/quests and auto-pickup deposit target. |
| **Extra Camp Waystone** (`M4-09/r0_*`) | West camp edge `(240, 172)` | Milestone (`homestead_tier >= 2` or lit remote Waystone) | Fast-travel hub back to discovered outer Waystones. |
| **Redwood Bridge Waystone** (`M4-09/r0_*`) | North across river `tile (22, -7)` | Exploration Discovery | Unlocks northern fast-travel point once awakened. |
| **Coastal Rune Lighthouse** (`M2-10`) | East Headland `(584, 148)` | Restoration Endgame | Ignite beacon to trigger Sanctuary Victory (`UI-12`). |
| **Old Salt & Herbalist Traders + Stall** (`M4-04`) | East Coastal Dock Alcove `(506, 184)` | Day 1 (Isolated Alcove) | Buy/sell Tide-Coin economy and rare blueprints; empty space around stall, zero overlaps. |
| **Harvest Nodes** (`M1-01`) | Outer clearing & streamed chunks | Day 1 (Respawning/Persistent) | Wood, stone, ore, berries, salvage resources for building and crafting. |
| **Low-Tide Discoveries** (`ADD-04`) | Shoreline wet sand | Low Tide Window | Timed risk/reward loot (pearl shells, brass gears, flax, sea crystal). |
| **Cliff Waterfall** (`M1-12`) | Far western cliff `(180, 62)` | Day 1 (Ambient Audio Anchor) | Environmental landmark grounding freshwater river source & creek audio. |
| **Swaying Redwoods & Canopies** (`M0-04`, `M4-17`) | Perimeter & Northern Woods | Day 1 (Framing / Layer 3) | Biome silhouettes that frame the clearing and fade cleanly (`alpha = 0.32`) behind player. |
| **Crimson Tide Reef Leviathan** (`M3-02`, `M3-04`) | Outer East Shore Boss Lane `(520, 224)` | Night 5 / Crimson Tide | Apex Boss #1 (Drops Coral Trophy & unlocks Crimson Slayer). |
| **Elder Redwood Treant** (`M5-03`) | Deep Redwood Clearing `(312, -210)` | Day 10 / Northern Woods | Apex Boss #2 (Drops Treant Trophy & unlocks Treant Conqueror). |
| **Abyssal Crystal Monarch** (`M5-04`) | Sea Cave Arena `(424, -366)` | Sea Cave Exploration | Apex Boss #3 (Drops Abyssal Trophy & unlocks Abyssal Victor). |
| **Landmarks** (`M5-01`: Shipwreck, Shrine, Watchtower) | Outer Chunks `(-1,0)`, `(2,-1)`, `(0,-1)` | Exploration Discovery | Rare blueprints, restoration milestones, and endgame map goals. |
| **Passive Orbiting Relics** (`M3-03`, `M3-11`) | Around active Hero | Combat / Outside Camp Only | Auto-hidden inside safe camp clearing so pets and hero remain calm and readable. |
| **Clutter Pebbles/Petals inside Lanes** | Removed from walking paths | Purged in `v1.1.0` | Eliminated visual noise inside Hearth-to-Cabin, North Trail, and Dock lanes. |

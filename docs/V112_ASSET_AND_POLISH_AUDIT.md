# Tidewood `v1.1.2` Asset & Polish Audit

Audited every directory in `assets/art_sliced/` against active references in `scripts/`, `scenes/`, and `.tres` files.
**29 folders** had zero direct code references before `v1.1.2`:

## Newly Wired in `v1.1.2`
| Folder | Asset Purpose | Status in `v1.1.2` |
|---|---|---|
| `terrain/m5_09` | Seamless curved beach, grass-to-sand, surf & bay corners | **Wired** — eliminates outer shoreline stair-steps |
| `characters/h0_05` | Fox Spy & Red Panda water raft (`r1_c2`, `r3_c2`), chop/mine (`r0_c0..1`, `r2_c0..1`), camp poses | **Wired** — full water & gather poses for both heroes |
| `characters/h0_08` | Starlight Witch water raft (`r1_c2`), chop/mine (`r0_c0..1`), 4-dir broom flight | **Wired** — full water & gather poses |
| `characters/m0_20` | Coastal Survivor sprint / lantern walk | **Wired** — sprint & lantern polish |
| `characters/m0_22` | Coastal Survivor dodge-roll & buckler parry | **Wired** — right-thumb Dodge/Dash button |
| `characters/m4_10` | Ollie raft (`r0_c2`), Fenn rowboat (`r1_c2`), Chubby swim (`r2_c2`) & raft (`r2_c3`) | **Wired** — pets cross water cleanly with wake ripples |
| `vfx/m1_13` | Water ripples (`r0_c1`), dappled light (`r1_c2`), petals (`r1_c0`), sea pebbles (`r1_c3`) | **Wired** — swimming wake ripples & off-lane seam decals |
| `enemies/m5_05` | Sea Cave Grotto mobs (Crystal Bats, Tide-Ooze Slimes) | **Documented / Hooked** near Sea Cave northern arena |
| `landmarks/m5_08` | Multi-stage restored Mossy Shrine, Shipwreck, Watchtower | **Documented** for milestone landmark restoration swaps |

## Intentionally Superseded / Atlas Sources (Keep Excluded or Archived)
| Folder | Reason |
|---|---|
| `base/m3_07`, `base/m3_09` | Superseded by canonical `m3_09b` per `AGENTS.md` |
| `lighting/m0_08`, `lighting/m0_09` | Superseded by aligned `m0_08_aligned` / `m0_09_aligned` |
| `terrain/m0_01`, `terrain/m0_02`, `terrain/m0_02_tiles` | Compiled into `m0_01_seamless_atlas.png` and `m0_02_clean_atlas.png` |
| `terrain/add_06a`, `terrain/add_06b` | Alternate cliff/coastline sheets covered by `m0_02` + `m5_09` |
| `ui/m0_10`, `ui/m0_16`, `ui/ui_00`, `ui/ui_06`, `ui/ui_07`, `ui/ui_08` | Cropped into `ui/kit/` or superseded by minimalist `ui_16`/`ui_13` HUD |
| `characters/m0_13`, `m0_14`, `m0_15`, `m0_17`, `m0_23` | Earlier survivor action prototypes; covered by `m0_06`, `m0_20..22`, `m0_24` |
| `characters/m4_02`, `m4_05` | Replaced by smoother 6-frame `m4_11`, `m4_12`, `m4_13`, `m4_15` loops |
| `enemies/m3_05` | Duplicate early brute frames; covered by `m3_00` / `m3_12` |

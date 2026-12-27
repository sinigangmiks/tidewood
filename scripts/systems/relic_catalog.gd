class_name RelicCatalog
extends RefCounted

## Passive orbiting relics, elemental Relic Synergies (Wet + Storm Fang -> Chain Lightning,
## Ember + Wind -> Firestorm Vortex, Rune Ward Shield), and UI-08 Relic Upgrade cards.

const CARD_TEXTURES: Dictionary = {
	"common": "res://assets/art_sliced/ui/kit/card_relic_common.png",
	"rare": "res://assets/art_sliced/ui/kit/card_relic_rare.png",
	"boss": "res://assets/art_sliced/ui/kit/card_relic_boss.png",
}

const RELICS: Array[Dictionary] = [
	{
		"id": "sun_blade",
		"name": "Sun Blade",
		"rarity": "common",
		"icon": "res://assets/art_sliced/vfx/m3_11/r0_c0.png",
		"desc": "Orbiting solar blade slices nearby beasts (+25% dmg).",
		"tag": "Ember",
	},
	{
		"id": "tide_orb",
		"name": "Tide Orb",
		"rarity": "common",
		"icon": "res://assets/art_sliced/vfx/m3_11/r0_c1.png",
		"desc": "Orbiting wave orb soaks foes Wet & pushes them back.",
		"tag": "Wet",
	},
	{
		"id": "storm_fang",
		"name": "Storm Fang",
		"rarity": "rare",
		"icon": "res://assets/art_sliced/vfx/m3_11/r0_c2.png",
		"desc": "Triggers Chain Lightning (2.2x) vs Wet enemies.",
		"tag": "Storm",
	},
	{
		"id": "ember_wind",
		"name": "Firestorm",
		"rarity": "rare",
		"icon": "res://assets/art_sliced/vfx/m3_14/r2_c2.png",
		"desc": "Sun + Gale spawns blazing Firestorm Vortex (1.85x AoE).",
		"tag": "Synergy",
	},
	{
		"id": "rune_ward",
		"name": "Rune Ward",
		"rarity": "rare",
		"icon": "res://assets/art_sliced/vfx/m3_14/r3_c2.png",
		"desc": "Generates an arcane dome absorbing 35% of hits.",
		"tag": "Shield",
	},
	{
		"id": "swift_boots",
		"name": "Gale Step",
		"rarity": "common",
		"icon": "res://assets/art_sliced/items/m2_04/r1_c1.png",
		"desc": "+12% move speed & faster sword strike cadence.",
		"tag": "Wind",
	},
	{
		"id": "hearth_grace",
		"name": "Hearth Grace",
		"rarity": "common",
		"icon": "res://assets/art_sliced/ui/m0_11/charm_sun.png",
		"desc": "Restores 20 HP immediately & boosts turret fire rate.",
		"tag": "Camp",
	},
	{
		"id": "tide_breaker",
		"name": "Tidebreaker",
		"rarity": "boss",
		"icon": "res://assets/art_sliced/vfx/m3_14/r0_c2.png",
		"desc": "Mythic relic: +50% relic dmg & dual lightning arcs!",
		"tag": "Apex",
	},
]


static func find_relic(relic_id: String) -> Dictionary:
	for r in RELICS:
		if str(r["id"]) == relic_id:
			return r
	return {}


static func get_card_texture_path(rarity: String) -> String:
	return str(CARD_TEXTURES.get(rarity, CARD_TEXTURES["common"]))


static func roll_choices(owned_levels: Dictionary, player_level: int, count: int = 3, seed_val: int = 0) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val if seed_val != 0 else (player_level * 9173 + owned_levels.size() * 313 + 77)

	var pool_common: Array[Dictionary] = []
	var pool_rare: Array[Dictionary] = []
	var pool_boss: Array[Dictionary] = []
	for r in RELICS:
		var rar: String = str(r["rarity"])
		if rar == "boss":
			pool_boss.append(r)
		elif rar == "rare":
			pool_rare.append(r)
		else:
			pool_common.append(r)

	var chosen: Array[Dictionary] = []
	var used_ids: Dictionary = {}

	# Always guarantee 1 common, 1 rare, and 1 boss/rare card so UI-08 frames shine!
	var targets: Array[Array] = [pool_common, pool_rare, pool_boss if player_level >= 2 else pool_rare]
	for t_pool in targets:
		if chosen.size() >= count:
			break
		var candidates: Array[Dictionary] = []
		for item in t_pool:
			if not used_ids.has(str(item["id"])):
				candidates.append(item)
		if candidates.is_empty():
			candidates = pool_common
		var pick: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)].duplicate(true)
		var rid: String = str(pick["id"])
		used_ids[rid] = true
		pick["next_level"] = int(owned_levels.get(rid, 0)) + 1
		chosen.append(pick)

	return chosen


static func compute_synergy(wet_target: bool, has_storm: bool, has_ember: bool, has_wind: bool) -> Dictionary:
	if wet_target and has_storm:
		return {
			"triggered": true,
			"synergy": "chain_lightning",
			"multiplier": 2.2,
			"chains": 3,
			"vfx_row": 0,
		}
	if has_ember and has_wind:
		return {
			"triggered": true,
			"synergy": "firestorm_vortex",
			"multiplier": 1.85,
			"chains": 0,
			"vfx_row": 2,
		}
	return {
		"triggered": false,
		"synergy": "none",
		"multiplier": 1.0,
		"chains": 0,
		"vfx_row": -1,
	}

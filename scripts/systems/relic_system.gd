class_name RelicSystem
extends RefCounted

## Tidewood v1.4.0 — 16 Coastal Relics across 4 Families, 4 Equippable Sockets (Ranks 1–3),
## Strike / Dodge / Pack / Sanctuary Procs & Duo Resonance Synergies.
## Zero permanent orbiting sprites! Pure crisp icons + punchy one-shot animated VFX bursts.

const MAX_SOCKETS: int = 4
const MAX_RANK: int = 3

const FAMILY_STORM: String = "Storm/Sea"
const FAMILY_EMBER: String = "Ember/Hearth"
const FAMILY_SHADOW: String = "Shadow/Mist"
const FAMILY_PACK: String = "Pack/Wild"

const RELIC_CATALOG: Array[Dictionary] = [
	# --- Strike Procs ---
	{"id": "stormfang_totem", "name": "Stormfang Totem", "family": FAMILY_STORM, "icon": "res://assets/art_sliced/v140/relics/stormfang_totem.png", "trigger": "Strike (3rd Hit)", "desc": "Every 3rd hit strikes foes with animated Chain Lightning.", "vfx": "lightning"},
	{"id": "cinderbrand_crest", "name": "Cinderbrand Crest", "family": FAMILY_EMBER, "icon": "res://assets/art_sliced/v140/relics/cinderbrand_crest.png", "trigger": "Crit Strike", "desc": "Critical strikes ignite an expanding Ember Ring.", "vfx": "cinderbrand"},
	{"id": "jade_kunai_charm", "name": "Jade Kunai Charm", "family": FAMILY_SHADOW, "icon": "res://assets/art_sliced/v140/relics/jade_kunai_charm.png", "trigger": "Combo Finisher", "desc": "Finisher launches a piercing jade blade.", "vfx": "kunai"},
	{"id": "volcanic_coral", "name": "Volcanic Coral", "family": FAMILY_EMBER, "icon": "res://assets/art_sliced/v140/relics/volcanic_coral.png", "trigger": "Strike Burn", "desc": "Strikes scorch foes and burst on defeat.", "vfx": "cinderbrand"},
	# --- Dodge / Motion Procs ---
	{"id": "tidebreaker_conch", "name": "Tidebreaker Conch", "family": FAMILY_STORM, "icon": "res://assets/art_sliced/v140/relics/tidebreaker_conch.png", "trigger": "Dodge Roll", "desc": "Dodge unleashes a Tidal Wave pushback wake.", "vfx": "tidal_wave"},
	{"id": "mistveil_feather", "name": "Mistveil Feather", "family": FAMILY_SHADOW, "icon": "res://assets/art_sliced/v140/relics/mistveil_feather.png", "trigger": "Dodge Stealth", "desc": "Dodge grants 2s stealth & guaranteed next crit.", "vfx": "mistveil"},
	{"id": "maelstrom_anchor", "name": "Maelstrom Anchor", "family": FAMILY_STORM, "icon": "res://assets/art_sliced/v140/relics/maelstrom_anchor.png", "trigger": "Dodge Pull", "desc": "Pulls and slows nearby enemies on dodge landing.", "vfx": "tidal_wave"},
	{"id": "phantom_fox_mask", "name": "Phantom Fox Mask", "family": FAMILY_SHADOW, "icon": "res://assets/art_sliced/v140/relics/phantom_fox_mask.png", "trigger": "Backstab", "desc": "Boosts dodge distance and ambush crit bonus.", "vfx": "mistveil"},
	# --- Pack Empowerment ---
	{"id": "alpha_pet_whistle", "name": "Alpha Pet Whistle", "family": FAMILY_PACK, "icon": "res://assets/art_sliced/v140/relics/alpha_pet_whistle.png", "trigger": "Pack Play", "desc": "Cuts all Tactical Pet Play cooldowns by 30%.", "vfx": "sanctuary_heal"},
	{"id": "guardian_paw_shield", "name": "Guardian Paw Shield", "family": FAMILY_PACK, "icon": "res://assets/art_sliced/v140/relics/guardian_paw_shield.png", "trigger": "Chubby Taunt", "desc": "Chubby's taunt grants the hero a bark shield.", "vfx": "taunt_ember"},
	{"id": "wisp_dewdrop_vial", "name": "Wisp Dewdrop Vial", "family": FAMILY_PACK, "icon": "res://assets/art_sliced/v140/relics/wisp_dewdrop_vial.png", "trigger": "Wisp Ward", "desc": "Doubles Forest Wisp's healing pulse strength.", "vfx": "sanctuary_heal"},
	{"id": "witch_astrolabe", "name": "Witch Astrolabe", "family": FAMILY_SHADOW, "icon": "res://assets/art_sliced/v140/relics/witch_astrolabe.png", "trigger": "Skill Cast", "desc": "Speeds hero skill cooldown and starlight reach.", "vfx": "lightning"},
	# --- Sanctuary & Exploration ---
	{"id": "hearthstone_amulet", "name": "Hearthstone Amulet", "family": FAMILY_EMBER, "icon": "res://assets/art_sliced/v140/relics/hearthstone_amulet.png", "trigger": "Camp Aura", "desc": "Slow steady HP regen near Hearth or Cabins.", "vfx": "sanctuary_heal"},
	{"id": "driftwood_lantern", "name": "Driftwood Lantern", "family": FAMILY_EMBER, "icon": "res://assets/art_sliced/v140/relics/driftwood_lantern.png", "trigger": "Night Glow", "desc": "Boosts lantern radius and fire damage at night.", "vfx": "cinderbrand"},
	{"id": "abyssal_compass", "name": "Abyssal Compass", "family": FAMILY_STORM, "icon": "res://assets/art_sliced/v140/relics/abyssal_compass.png", "trigger": "Salvage", "desc": "Improves rare drops on islets and low tide.", "vfx": "tidal_wave"},
	{"id": "redwood_heart_seed", "name": "Redwood Heart Seed", "family": FAMILY_PACK, "icon": "res://assets/art_sliced/v140/relics/redwood_heart_seed.png", "trigger": "Vitality", "desc": "+20 max HP feel & stronger stamina recovery.", "vfx": "sanctuary_heal"},
]

const DUO_RESONANCES: Array[Dictionary] = [
	{"id": "tempest_surge", "name": "Tempest Surge", "families": [FAMILY_STORM, FAMILY_SHADOW], "desc": "Lightning crits trigger mist stun waves!", "vfx": "lightning"},
	{"id": "wildfire_pack", "name": "Wildfire Pack", "families": [FAMILY_EMBER, FAMILY_PACK], "desc": "Pet Plays erupt in burning ember rings!", "vfx": "taunt_ember"},
	{"id": "shadow_tide", "name": "Shadow Tide", "families": [FAMILY_STORM, FAMILY_PACK], "desc": "Tidal waves heal pets & soak foes!", "vfx": "tidal_wave"},
	{"id": "hearthwarden", "name": "Hearthwarden", "families": [FAMILY_EMBER, FAMILY_SHADOW], "desc": "Stealth crits scorch with golden flame!", "vfx": "cinderbrand"},
]

var equipped_sockets: Array[String] = ["stormfang_totem", "tidebreaker_conch"]
var ranks: Dictionary = {"stormfang_totem": 1, "tidebreaker_conch": 1}
var _strike_counter: int = 0
var stealth_timer: float = 0.0
var next_crit_guaranteed: bool = false


static func get_relic(relic_id: String) -> Dictionary:
	for r in RELIC_CATALOG:
		if str(r["id"]) == relic_id:
			return r
	return {}


static func get_all_relics() -> Array[Dictionary]:
	return RELIC_CATALOG


func equip_or_upgrade(relic_id: String) -> bool:
	if get_relic(relic_id).is_empty():
		return false
	if equipped_sockets.has(relic_id):
		var cur_r: int = int(ranks.get(relic_id, 1))
		ranks[relic_id] = mini(MAX_RANK, cur_r + 1)
		return true
	if equipped_sockets.size() >= MAX_SOCKETS:
		# Upgrade socketed copy or replace last slot gracefully
		equipped_sockets[MAX_SOCKETS - 1] = relic_id
		ranks[relic_id] = maxi(1, int(ranks.get(relic_id, 1)))
		return true
	equipped_sockets.append(relic_id)
	ranks[relic_id] = 1
	return true


func swap_socket(slot_index: int, relic_id: String) -> bool:
	if slot_index < 0 or slot_index >= MAX_SOCKETS or get_relic(relic_id).is_empty():
		return false
	if not ranks.has(relic_id):
		ranks[relic_id] = 1
	if equipped_sockets.has(relic_id):
		return false
	while equipped_sockets.size() <= slot_index:
		equipped_sockets.append("")
	equipped_sockets[slot_index] = relic_id
	return true


func get_rank(relic_id: String) -> int:
	return int(ranks.get(relic_id, 0)) if equipped_sockets.has(relic_id) else 0


func has_relic(relic_id: String) -> bool:
	return equipped_sockets.has(relic_id)


func get_pet_cd_multiplier() -> float:
	return 0.70 if has_relic("alpha_pet_whistle") else 1.0


func get_wisp_heal_multiplier() -> float:
	return 2.0 if has_relic("wisp_dewdrop_vial") else 1.0


func get_active_resonances() -> Array[Dictionary]:
	var fam_counts: Dictionary = {}
	for rid in equipped_sockets:
		var def: Dictionary = get_relic(rid)
		if def.is_empty():
			continue
		var fam: String = str(def["family"])
		fam_counts[fam] = int(fam_counts.get(fam, 0)) + 1
	var active: Array[Dictionary] = []
	for res in DUO_RESONANCES:
		var fams: Array = res["families"] as Array
		if int(fam_counts.get(str(fams[0]), 0)) >= 1 and int(fam_counts.get(str(fams[1]), 0)) >= 1:
			active.append(res)
	return active


func preview_resonance_with(relic_id: String) -> String:
	var def: Dictionary = get_relic(relic_id)
	if def.is_empty():
		return ""
	var cand_fam: String = str(def["family"])
	for res in DUO_RESONANCES:
		var fams: Array = res["families"] as Array
		var other: String = ""
		if str(fams[0]) == cand_fam:
			other = str(fams[1])
		elif str(fams[1]) == cand_fam:
			other = str(fams[0])
		if other.is_empty():
			continue
		for eq_id in equipped_sockets:
			if str(get_relic(eq_id).get("family", "")) == other:
				return str(res["name"])
	return ""


func step(delta: float) -> void:
	stealth_timer = maxf(0.0, stealth_timer - delta)


func on_player_strike(is_crit: bool = false) -> Array[Dictionary]:
	var procs: Array[Dictionary] = []
	_strike_counter += 1
	var crit_now: bool = is_crit or next_crit_guaranteed
	if next_crit_guaranteed:
		next_crit_guaranteed = false
	if has_relic("stormfang_totem") and (_strike_counter % 3 == 0):
		var rk: int = get_rank("stormfang_totem")
		procs.append({"id": "stormfang_totem", "vfx": "lightning", "dmg": 18.0 + float(rk) * 8.0, "radius": 64.0, "resonance": ""})
	if has_relic("cinderbrand_crest") and crit_now:
		var rk2: int = get_rank("cinderbrand_crest")
		procs.append({"id": "cinderbrand_crest", "vfx": "cinderbrand", "dmg": 16.0 + float(rk2) * 7.0, "radius": 52.0, "resonance": ""})
	if has_relic("jade_kunai_charm") and (_strike_counter % 3 == 0):
		procs.append({"id": "jade_kunai_charm", "vfx": "kunai", "dmg": 22.0 + float(get_rank("jade_kunai_charm")) * 6.0, "radius": 96.0, "resonance": ""})
	if has_relic("volcanic_coral"):
		procs.append({"id": "volcanic_coral", "vfx": "cinderbrand", "dmg": 8.0, "radius": 36.0, "resonance": ""})
	# Check Duo Resonance bonus proc
	for res in get_active_resonances():
		if str(res["id"]) == "tempest_surge" and procs.size() > 0:
			procs[0]["resonance"] = str(res["name"])
		elif str(res["id"]) == "hearthwarden" and crit_now:
			procs.append({"id": "hearthwarden", "vfx": "cinderbrand", "dmg": 24.0, "radius": 56.0, "resonance": str(res["name"])})
	return procs


func on_player_dodge() -> Array[Dictionary]:
	var procs: Array[Dictionary] = []
	if has_relic("tidebreaker_conch"):
		var rk: int = get_rank("tidebreaker_conch")
		procs.append({"id": "tidebreaker_conch", "vfx": "tidal_wave", "dmg": 16.0 + float(rk) * 7.0, "radius": 58.0, "push": 28.0})
	if has_relic("mistveil_feather"):
		stealth_timer = 2.0
		next_crit_guaranteed = true
		procs.append({"id": "mistveil_feather", "vfx": "mistveil", "dmg": 0.0, "radius": 36.0, "push": 0.0})
	if has_relic("maelstrom_anchor"):
		procs.append({"id": "maelstrom_anchor", "vfx": "tidal_wave", "dmg": 12.0, "radius": 62.0, "push": -16.0})
	return procs


func roll_upgrade_choices(count: int = 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = RELIC_CATALOG.duplicate()
	pool.shuffle()
	var out: Array[Dictionary] = []
	for i in range(mini(count, pool.size())):
		var item: Dictionary = (pool[i] as Dictionary).duplicate()
		var rid: String = str(item["id"])
		item["rank"] = get_rank(rid) + 1
		item["resonance_preview"] = preview_resonance_with(rid)
		item["rarity"] = "rare" if (i == 1) else ("boss" if (i == 2) else "common")
		item["blurb"] = "%s · %s" % [str(item["trigger"]), str(item["desc"])]
		out.append(item)
	return out

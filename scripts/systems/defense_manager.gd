class_name DefenseManager
extends Node2D

## Automated Base Traps & Siege Turrets for Tidewood Milestone 3.
## Uses SwarmManager.spatial_hash for fast zero-Area2D targeting & projectiles (M3-10).
## Supports Spike Barrier, Saw Trap, Rolling Spike Drum (canonical M3-09B),
## Rune Post, Ember Brazier, Tide-Mist Totem, Storm Lightning Totem, Heavy Ballista & Catapult.

signal turret_fired(defense_id: String, pos: Vector2)

const DEFENSE_DEFS: Dictionary = {
	"spike_barrier": {"range": 24.0, "cd": 0.9, "dmg": 10.0, "mode": "contact"},
	"saw_trap": {"range": 28.0, "cd": 0.55, "dmg": 14.0, "mode": "contact"},
	"rolling_drum": {"range": 32.0, "cd": 0.70, "dmg": 18.0, "mode": "contact"},
	"rune_post": {"range": 110.0, "cd": 1.6, "dmg": 16.0, "mode": "shot", "proj": "res://assets/art_sliced/vfx/m3_10/r1_c0.png", "speed": 150.0},
	"ember_brazier": {"range": 92.0, "cd": 1.8, "dmg": 14.0, "mode": "shot", "proj": "res://assets/art_sliced/vfx/m3_10/r1_c3.png", "speed": 135.0, "burn": true},
	"mist_totem": {"range": 105.0, "cd": 1.9, "dmg": 9.0, "mode": "shot", "proj": "res://assets/art_sliced/vfx/m3_10/r1_c1.png", "speed": 120.0, "wet": true, "slow": true},
	"storm_totem": {"range": 130.0, "cd": 1.5, "dmg": 22.0, "mode": "shot", "proj": "res://assets/art_sliced/vfx/m3_10/r1_c2.png", "speed": 190.0, "storm": true},
	"ballista": {"range": 165.0, "cd": 1.35, "dmg": 28.0, "mode": "shot", "proj": "res://assets/art_sliced/vfx/m3_10/r0_c0.png", "speed": 225.0},
	"catapult": {"range": 185.0, "cd": 2.6, "dmg": 42.0, "mode": "shot", "proj": "res://assets/art_sliced/vfx/m3_10/r0_c3.png", "speed": 115.0, "aoe": 34.0, "burn": true},
}

var _cooldowns: Dictionary = {}  # "tx,ty" -> float
var _projectiles: Array[Dictionary] = []
var _vfx_list: Array[Dictionary] = []
var _unshaded_add_mat: CanvasItemMaterial = null


func _ready() -> void:
	_unshaded_add_mat = CanvasItemMaterial.new()
	_unshaded_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_unshaded_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED


func _exit_tree() -> void:
	_projectiles.clear()
	_vfx_list.clear()
	_cooldowns.clear()
	_unshaded_add_mat = null


static func pick_target_id(spatial_hash: SpatialHash, origin: Vector2, max_range: float) -> int:
	if spatial_hash == null:
		return -1
	return spatial_hash.find_nearest(origin, max_range)


func step_defenses(delta: float, swarm: SwarmManager, boss_pos: Vector2, boss_alive: bool, combat: CombatManager, rate_mult: float = 1.0) -> void:
	if swarm == null:
		return
	var hash_grid: SpatialHash = swarm.spatial_hash

	for k_var in SaveManager.placed_structures.keys():
		var k: String = str(k_var)
		var st: Dictionary = SaveManager.placed_structures[k] as Dictionary
		var sid: String = str(st.get("id", ""))
		if not DEFENSE_DEFS.has(sid):
			continue
		var def: Dictionary = DEFENSE_DEFS[sid] as Dictionary
		var rem: float = maxf(0.0, float(_cooldowns.get(k, 0.0)) - delta * rate_mult)
		_cooldowns[k] = rem
		if rem > 0.0:
			continue

		var tile: Vector2i = SaveManager.parse_tile_key(k)
		var origin := Vector2(float(tile.x * 16 + 8), float(tile.y * 16 + 6))
		var rng_dist: float = float(def["range"])

		var tid: int = pick_target_id(hash_grid, origin, rng_dist)
		var target_pos := Vector2.ZERO
		var hitting_boss: bool = false
		if tid >= 0:
			target_pos = hash_grid.get_position_of(tid)
		elif boss_alive and origin.distance_to(boss_pos) <= rng_dist:
			target_pos = boss_pos
			hitting_boss = true
		else:
			continue

		_cooldowns[k] = float(def["cd"])
		var mode: String = str(def["mode"])
		var dmg: float = float(def["dmg"])
		if mode == "contact":
			var hits: PackedInt32Array = hash_grid.query_radius(origin, rng_dist)
			for eid in hits:
				swarm.apply_damage(eid, dmg, (hash_grid.get_position_of(eid) - origin), false, false, false)
			if hitting_boss and combat != null:
				combat.damage_boss(dmg)
			turret_fired.emit(sid, origin)
		else:
			var dir: Vector2 = (target_pos - origin).normalized()
			_spawn_projectile(origin + Vector2(0, -10), dir, def)
			turret_fired.emit(sid, origin)

	_tick_projectiles(delta, swarm, boss_pos, boss_alive, combat)
	_tick_vfx(delta)


func _spawn_projectile(start_pos: Vector2, dir: Vector2, def: Dictionary) -> void:
	var sp := Sprite2D.new()
	sp.texture = load(str(def["proj"])) as Texture2D
	sp.position = start_pos
	sp.rotation = dir.angle()
	sp.scale = Vector2(0.75, 0.75)
	sp.z_index = 4
	if bool(def.get("storm", false)) or bool(def.get("burn", false)):
		sp.material = _unshaded_add_mat
	add_child(sp)
	_projectiles.append({
		"node": sp,
		"pos": start_pos,
		"vel": dir * float(def["speed"]),
		"dmg": float(def["dmg"]),
		"aoe": float(def.get("aoe", 0.0)),
		"wet": bool(def.get("wet", false)),
		"slow": bool(def.get("slow", false)),
		"burn": bool(def.get("burn", false)),
		"storm": bool(def.get("storm", false)),
		"life": 1.6,
	})


func _tick_projectiles(delta: float, swarm: SwarmManager, boss_pos: Vector2, boss_alive: bool, combat: CombatManager) -> void:
	var hash_grid: SpatialHash = swarm.spatial_hash
	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		var sp: Sprite2D = p["node"] as Sprite2D
		var life: float = float(p["life"]) - delta
		p["life"] = life
		var pos: Vector2 = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["pos"] = pos
		if is_instance_valid(sp):
			sp.position = pos

		var hit: bool = false
		var eid: int = hash_grid.find_nearest(pos, 14.0)
		if eid >= 0:
			hit = true
			var base_dmg: float = float(p["dmg"])
			var is_storm: bool = bool(p["storm"])
			var wet_flag: bool = bool(p["wet"])
			var slow_flag: bool = bool(p["slow"])
			var burn_flag: bool = bool(p["burn"])
			var aoe: float = float(p["aoe"])
			if aoe > 1.0:
				var splash: PackedInt32Array = hash_grid.query_radius(pos, aoe)
				for s_id in splash:
					swarm.apply_damage(s_id, base_dmg, (hash_grid.get_position_of(s_id) - pos), wet_flag, slow_flag, burn_flag)
				_spawn_impact(pos, "res://assets/art_sliced/vfx/m3_10/r3_c1.png")
			else:
				if is_storm and swarm.is_enemy_wet(eid):
					base_dmg *= 2.2
					_spawn_impact(pos, "res://assets/art_sliced/vfx/m3_14/r0_c2.png")
					# Chain to 2 nearby enemies!
					var arcs: PackedInt32Array = hash_grid.query_radius(pos, 64.0, eid)
					var chained: int = 0
					for a_id in arcs:
						if chained >= 2:
							break
						swarm.apply_damage(a_id, base_dmg * 0.65, Vector2.ZERO, false, false, false)
						chained += 1
				else:
					_spawn_impact(pos, "res://assets/art_sliced/vfx/m3_10/r3_c2.png" if (wet_flag or is_storm) else "res://assets/art_sliced/vfx/m3_10/r3_c0.png")
				swarm.apply_damage(eid, base_dmg, (p["vel"] as Vector2).normalized(), wet_flag, slow_flag, burn_flag)
		elif boss_alive and pos.distance_to(boss_pos + Vector2(0, -18)) <= 28.0:
			hit = true
			if combat != null:
				combat.damage_boss(float(p["dmg"]))
			_spawn_impact(pos, "res://assets/art_sliced/vfx/m3_10/r3_c1.png" if bool(p["burn"]) else "res://assets/art_sliced/vfx/m3_10/r3_c0.png")

		if hit or life <= 0.0:
			if is_instance_valid(sp):
				sp.queue_free()
			_projectiles.remove_at(i)


func spawn_repair_sparkles(pos: Vector2) -> void:
	_spawn_impact(pos, "res://assets/art_sliced/vfx/m3_15/r2_c3.png", 0.34, 0.8)


func _spawn_impact(pos: Vector2, tex_path: String, dur: float = 0.24, sc: float = 0.72) -> void:
	var tex: Texture2D = load(tex_path) as Texture2D
	if tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.position = pos
	sp.scale = Vector2.ONE * sc
	sp.z_index = 5
	sp.material = _unshaded_add_mat
	add_child(sp)
	_vfx_list.append({"node": sp, "t": 0.0, "dur": dur, "sc": sc})


func _tick_vfx(delta: float) -> void:
	for i in range(_vfx_list.size() - 1, -1, -1):
		var v: Dictionary = _vfx_list[i]
		var sp: Sprite2D = v["node"] as Sprite2D
		var t: float = float(v["t"]) + delta
		var dur: float = float(v["dur"])
		v["t"] = t
		if t >= dur or not is_instance_valid(sp):
			if is_instance_valid(sp):
				sp.queue_free()
			_vfx_list.remove_at(i)
			continue
		var u: float = t / dur
		sp.scale = Vector2.ONE * lerpf(float(v["sc"]), float(v["sc"]) * 1.35, u)
		sp.modulate.a = 1.0 - u

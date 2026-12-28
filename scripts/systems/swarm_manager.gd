class_name SwarmManager
extends Node2D

## MultiMeshInstance2D Swarm Engine for Tidewood Milestone 3.
## Renders nocturnal hordes (M3-00/M3-12) using one MultiMesh bucket per (enemy_type, anim_frame),
## one shared oval contact shadow MultiMesh, and unshaded eye/rune glow MultiMeshes (M3-02/M3-13).
## Routes ALL queries, auto-targeting, and projectile hits through SpatialHash (zero Area2D spam).

signal enemy_defeated(enemy_id: int, enemy_type: String, pos: Vector2, is_elite: bool)
signal enemy_hit_player(damage: float, pos: Vector2)
signal wall_damaged(tile: Vector2i, damage: float)
signal enemy_fired_projectile(start_pos: Vector2, dir: Vector2, damage: float, proj_tex: String)

const MAX_PER_BUCKET: int = 48
const MAX_TOTAL_ENEMIES: int = 80
const MAX_HEALTH_BARS: int = 16
const ANIM_FRAMES: int = 4

const ENEMY_DEFS: Dictionary = {
	"tide_crab": {
		"sheet": "res://assets/art_sliced/v140/anim_melee_enemies/tide_crab_move_%d.png",
		"eye_tex": "res://assets/art_sliced/enemies/m3_02/eyes_blue.png",
		"eye_offset": Vector2(0, -14),
		"eye_size": Vector2(10, 5),
		"size": Vector2(28, 26),
		"hp": 34.0, "speed": 30.0, "dmg": 6.0, "radius": 10.0, "elite": false, "ranged": false, "proj": "",
	},
	"shadow_wolf": {
		"sheet": "res://assets/art_sliced/v140/anim_melee_enemies/shadow_wolf_move_%d.png",
		"eye_tex": "res://assets/art_sliced/enemies/m3_02/eyes_amber.png",
		"eye_offset": Vector2(5, -13),
		"eye_size": Vector2(10, 5),
		"size": Vector2(32, 28),
		"hp": 42.0, "speed": 46.0, "dmg": 8.0, "radius": 10.0, "elite": false, "ranged": false, "proj": "",
	},
	"moss_boar": {
		"sheet": "res://assets/art_sliced/v140/anim_melee_enemies/moss_boar_move_%d.png",
		"eye_tex": "res://assets/art_sliced/enemies/m3_02/eyes_orange.png",
		"eye_offset": Vector2(0, -17),
		"eye_size": Vector2(12, 6),
		"size": Vector2(34, 30),
		"hp": 74.0, "speed": 38.0, "dmg": 11.0, "radius": 12.0, "elite": true, "ranged": false, "proj": "",
	},
	"crystal_slime": {
		"sheet": "res://assets/art_sliced/v140/anim_melee_enemies/crystal_slime_move_%d.png",
		"eye_tex": "res://assets/art_sliced/enemies/m3_13/r1_c0.png",
		"eye_offset": Vector2(0, -14),
		"eye_size": Vector2(24, 24),
		"size": Vector2(28, 26),
		"hp": 56.0, "speed": 28.0, "dmg": 9.0, "radius": 11.0, "elite": true, "ranged": false, "proj": "",
	},
	"coral_spitter": {
		"sheet": "res://assets/art_sliced/v140/anim_ranged_enemies/coral_spitter_move_%d.png",
		"eye_tex": "res://assets/art_sliced/enemies/m3_13/r0_c0.png",
		"eye_offset": Vector2(0, -15),
		"eye_size": Vector2(24, 24),
		"size": Vector2(30, 28),
		"hp": 46.0, "speed": 26.0, "dmg": 7.0, "radius": 11.0, "elite": false, "ranged": true,
		"proj": "res://assets/art_sliced/v140/enemies_projectiles/proj_coral_acid_glob.png",
	},
	"ink_squid": {
		"sheet": "res://assets/art_sliced/v140/anim_ranged_enemies/ink_squid_move_%d.png",
		"eye_tex": "res://assets/art_sliced/enemies/m3_13/r0_c0.png",
		"eye_offset": Vector2(0, -16),
		"eye_size": Vector2(24, 24),
		"size": Vector2(30, 30),
		"hp": 48.0, "speed": 28.0, "dmg": 8.0, "radius": 11.0, "elite": false, "ranged": true,
		"proj": "res://assets/art_sliced/v140/enemies_projectiles/proj_coral_acid_glob.png",
	},
	"boglin_archer": {
		"sheet": "res://assets/art_sliced/v140/anim_ranged_enemies/boglin_archer_move_%d.png",
		"eye_tex": "res://assets/art_sliced/enemies/m3_02/eyes_amber.png",
		"eye_offset": Vector2(0, -16),
		"eye_size": Vector2(10, 5),
		"size": Vector2(30, 28),
		"hp": 52.0, "speed": 30.0, "dmg": 9.0, "radius": 10.0, "elite": false, "ranged": true,
		"proj": "res://assets/art_sliced/v140/enemies_projectiles/proj_bramble_dart.png",
	},
	"storm_harpy": {
		"sheet": "res://assets/art_sliced/v140/anim_ranged_enemies/storm_harpy_move_%d.png",
		"eye_tex": "res://assets/art_sliced/enemies/m3_02/eyes_blue.png",
		"eye_offset": Vector2(0, -18),
		"eye_size": Vector2(10, 5),
		"size": Vector2(34, 32),
		"hp": 68.0, "speed": 36.0, "dmg": 10.0, "radius": 11.0, "elite": true, "ranged": true,
		"proj": "res://assets/art_sliced/v140/enemies_projectiles/proj_storm_feather_bolt.png",
	},
}

const ENEMY_ALIASES: Dictionary = {
	"shore_stalker": "tide_crab",
	"horned_brute": "moss_boar",
	"tusk_boar": "moss_boar",
	"bog_wraith": "crystal_slime",
	"reef_spitter": "coral_spitter",
}

const TEX_BAR_FRAME: Texture2D = preload("res://assets/art_sliced/ui/kit/enemy_bar_frame.png")
const TEX_BAR_ELITE: Texture2D = preload("res://assets/art_sliced/ui/kit/enemy_bar_elite_frame.png")
const TEX_BAR_FILL: Texture2D = preload("res://assets/art_sliced/ui/kit/enemy_bar_fill.png")
const TEX_SHADOW: Texture2D = preload("res://assets/art_sliced/vfx/m0_07/shadow_sm.png")

var spatial_hash: SpatialHash = SpatialHash.new(32.0)
var camp_safe_center: Vector2 = Vector2(320.0, 152.0)
var camp_safe_radius: float = 132.0

var _enemies: Array[Dictionary] = []
var _next_id: int = 1
var _spawn_timer: float = 0.0
var _anim_clock: float = 0.0
var _taunt_pos: Vector2 = Vector2.ZERO
var _taunt_timer: float = 0.0
var _ward_pos: Vector2 = Vector2.ZERO
var _ward_radius: float = 0.0
var _ward_timer: float = 0.0
var _rng := RandomNumberGenerator.new()

var _body_buckets: Dictionary = {}   # "type:frame" -> MultiMeshInstance2D
var _eye_buckets: Dictionary = {}    # type -> MultiMeshInstance2D
var _shadow_mm: MultiMeshInstance2D = null
var _hb_pool: Array[Dictionary] = []  # { root, frame, fill }
var _unshaded_add_mat: CanvasItemMaterial = null
var _dissolve_frames: Array[Texture2D] = []
var _spark_tex: Texture2D = null
var _active_vfx: Array[Dictionary] = []


func _ready() -> void:
	_rng.seed = 20260409
	_unshaded_add_mat = CanvasItemMaterial.new()
	_unshaded_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_unshaded_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	for c in range(4):
		var dt: Texture2D = load("res://assets/art_sliced/vfx/m3_15/r1_c%d.png" % c) as Texture2D
		if dt != null:
			_dissolve_frames.append(dt)
	_spark_tex = load("res://assets/art_sliced/vfx/m3_15/r0_c0.png") as Texture2D

	_build_multimeshes()
	_build_health_bar_pool()


func _exit_tree() -> void:
	_body_buckets.clear()
	_eye_buckets.clear()
	_hb_pool.clear()
	_enemies.clear()
	_active_vfx.clear()
	_dissolve_frames.clear()
	_unshaded_add_mat = null
	_spark_tex = null
	spatial_hash.clear()


func _build_multimeshes() -> void:
	# Shared oval shadow MultiMesh (drawn beneath bodies)
	_shadow_mm = _make_quad_mm(Vector2(24, 10), TEX_SHADOW, MAX_TOTAL_ENEMIES, null, -1)
	_shadow_mm.modulate = Color(1, 1, 1, 0.55)
	add_child(_shadow_mm)

	for etype_var in ENEMY_DEFS.keys():
		var etype: String = str(etype_var)
		var def: Dictionary = ENEMY_DEFS[etype] as Dictionary
		var sz: Vector2 = def["size"] as Vector2
		for f in range(ANIM_FRAMES):
			var tex: Texture2D = load(str(def["sheet"]) % f) as Texture2D
			var mm: MultiMeshInstance2D = _make_quad_mm(sz, tex, MAX_PER_BUCKET, null, 1)
			add_child(mm)
			_body_buckets["%s:%d" % [etype, f]] = mm

		var eye_tex: Texture2D = load(str(def["eye_tex"])) as Texture2D
		var eye_sz: Vector2 = def["eye_size"] as Vector2
		var eye_mm: MultiMeshInstance2D = _make_quad_mm(eye_sz, eye_tex, MAX_TOTAL_ENEMIES, _unshaded_add_mat, 2)
		add_child(eye_mm)
		_eye_buckets[etype] = eye_mm


func _make_quad_mm(quad_size: Vector2, tex: Texture2D, capacity: int, mat: Material, z: int) -> MultiMeshInstance2D:
	var mesh := QuadMesh.new()
	mesh.size = quad_size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = capacity
	mm.visible_instance_count = 0

	var node := MultiMeshInstance2D.new()
	node.multimesh = mm
	node.texture = tex
	node.z_index = z
	if mat != null:
		node.material = mat
	return node


func _build_health_bar_pool() -> void:
	for _i in range(MAX_HEALTH_BARS):
		var root := Node2D.new()
		root.z_index = 6
		root.visible = false
		var frame := Sprite2D.new()
		frame.texture = TEX_BAR_FRAME
		frame.scale = Vector2(0.42, 0.42)
		root.add_child(frame)
		var fill := Sprite2D.new()
		fill.texture = TEX_BAR_FILL
		fill.centered = false
		fill.position = Vector2(-10.5, -1.6)
		fill.scale = Vector2(0.44, 0.40)
		root.add_child(fill)
		add_child(root)
		_hb_pool.append({"root": root, "frame": frame, "fill": fill})


func get_active_count() -> int:
	return _enemies.size()


func clear_all() -> void:
	_enemies.clear()
	spatial_hash.clear()
	_sync_multimeshes(false)


func despawn_nocturnal() -> int:
	var cleared: int = _enemies.size()
	if cleared > 0:
		_enemies.clear()
		spatial_hash.clear()
		_sync_multimeshes(false)
	return cleared


func _push_outside_camp(sp: Vector2) -> Vector2:
	var min_r: float = camp_safe_radius + 32.0
	sp.y = clampf(sp.y, 98.0, 232.0)
	var dy: float = sp.y - camp_safe_center.y
	if sp.distance_to(camp_safe_center) < min_r:
		var need_dx: float = sqrt(maxf(0.0, min_r * min_r - dy * dy)) + 2.0
		var sign_x: float = 1.0 if sp.x >= camp_safe_center.x else -1.0
		if absf(sp.x - camp_safe_center.x) < 1.0:
			sign_x = 1.0 if _rng.randf() >= 0.5 else -1.0
		sp.x = camp_safe_center.x + sign_x * need_dx
	return sp


func apply_taunt(pos: Vector2, duration: float = 4.0) -> void:
	_taunt_pos = pos
	_taunt_timer = maxf(_taunt_timer, duration)


func is_taunt_active() -> bool:
	return _taunt_timer > 0.0


func set_sanctuary_ward(pos: Vector2, radius: float, duration: float = 6.0) -> void:
	_ward_pos = pos
	_ward_radius = radius
	_ward_timer = maxf(_ward_timer, duration)


func apply_ambush_mark(enemy_id: int, duration: float = 5.0) -> bool:
	for e in _enemies:
		if int(e["id"]) == enemy_id:
			e["mark_timer"] = duration
			e["atk_cd"] = maxf(float(e["atk_cd"]), 1.2) # Interrupt windups/casts!
			return true
	return false


func spawn_enemy(enemy_type: String, pos: Vector2) -> int:
	var resolved: String = str(ENEMY_ALIASES.get(enemy_type, enemy_type))
	if _enemies.size() >= MAX_TOTAL_ENEMIES or not ENEMY_DEFS.has(resolved):
		return -1
	var def: Dictionary = ENEMY_DEFS[resolved] as Dictionary
	var eid: int = _next_id
	_next_id += 1
	var hp: float = float(def["hp"])
	_enemies.append({
		"id": eid,
		"type": resolved,
		"pos": pos,
		"spawn_origin": pos,
		"leashing": false,
		"kb_vel": Vector2.ZERO,
		"hit_squash": 0.0,
		"hp": hp,
		"max_hp": hp,
		"speed": float(def["speed"]),
		"dmg": float(def["dmg"]),
		"radius": float(def["radius"]),
		"elite": bool(def["elite"]),
		"ranged": bool(def["ranged"]),
		"facing": 1.0,
		"atk_cd": _rng.randf_range(0.3, 1.0),
		"hit_flash": 0.0,
		"wet_timer": 0.0,
		"slow_timer": 0.0,
		"burn_timer": 0.0,
		"mark_timer": 0.0,
		"frame_offset": _rng.randi_range(0, ANIM_FRAMES - 1),
	})
	spatial_hash.insert(eid, pos, float(def["radius"]))
	return eid


func get_enemies_raw() -> Array[Dictionary]:
	return _enemies


func get_enemy_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for e in _enemies:
		out.append(e["pos"] as Vector2)
	return out


func spawn_night_wave(center_pos: Vector2, day_num: int, is_crimson: bool) -> int:
	var wave_size: int = mini(MAX_TOTAL_ENEMIES - _enemies.size(), 5 + day_num + (4 if is_crimson else 0))
	if wave_size <= 0:
		return 0
	var types: Array[String] = ["shore_stalker", "shadow_wolf"]
	if day_num >= 2 or is_crimson:
		types.append("reef_spitter")
		types.append("tusk_boar")
	if day_num >= 3 or is_crimson:
		types.append("bog_wraith")
		types.append("horned_brute")
	for _i in range(wave_size):
		var angle: float = _rng.randf_range(-PI, PI)
		var dist: float = _rng.randf_range(165.0, 225.0)
		var sp := center_pos + Vector2(cos(angle) * dist, sin(angle) * dist * 0.48)
		sp = _push_outside_camp(sp)
		spawn_enemy(types[_rng.randi_range(0, types.size() - 1)], sp)
	return wave_size


func apply_damage(enemy_id: int, amount: float, knock_dir: Vector2 = Vector2.ZERO, apply_wet: bool = false, apply_slow: bool = false, apply_burn: bool = false) -> bool:
	for i in range(_enemies.size() - 1, -1, -1):
		var e: Dictionary = _enemies[i]
		if int(e["id"]) != enemy_id:
			continue
		var mult_mark: float = 1.35 if float(e.get("mark_timer", 0.0)) > 0.0 else 1.0
		e["hp"] = float(e["hp"]) - (amount * mult_mark)
		e["hit_flash"] = CombatProfiles.HIT_FLASH_DURATION
		e["hit_squash"] = 1.0
		if apply_wet:
			e["wet_timer"] = 4.5
		if apply_slow:
			e["slow_timer"] = 2.6
		if apply_burn:
			e["burn_timer"] = 3.2
		if knock_dir.length_squared() > 0.01:
			e["kb_vel"] = knock_dir.normalized() * 88.0
		_spawn_hit_spark(e["pos"] as Vector2)
		if float(e["hp"]) <= 0.0:
			var dpos: Vector2 = e["pos"] as Vector2
			var etype: String = str(e["type"])
			var is_el: bool = bool(e["elite"])
			_enemies.remove_at(i)
			_spawn_dissolve(dpos)
			enemy_defeated.emit(enemy_id, etype, dpos, is_el)
			return true
		return false
	return false


func is_enemy_wet(enemy_id: int) -> bool:
	for e in _enemies:
		if int(e["id"]) == enemy_id:
			return float(e["wet_timer"]) > 0.0 or TimeManager.is_wet_weather()
	return false


func get_enemy_snapshot(enemy_id: int) -> Dictionary:
	for e in _enemies:
		if int(e["id"]) == enemy_id:
			return e
	return {}


func step_swarm(delta: float, target_pos: Vector2, is_night_or_crimson: bool, auto_spawn: bool = true) -> void:
	_anim_clock += delta
	_taunt_timer = maxf(0.0, _taunt_timer - delta)
	_ward_timer = maxf(0.0, _ward_timer - delta)
	_tick_vfx(delta)

	if auto_spawn and is_night_or_crimson and _enemies.size() < 18:
		_spawn_timer += delta
		var interval: float = 4.2 if TimeManager.crimson_tide_active else 6.8
		if _spawn_timer >= interval:
			_spawn_timer = 0.0
			var pool: Array[String] = ["tide_crab", "shadow_wolf", "coral_spitter", "ink_squid", "boglin_archer"]
			if TimeManager.day >= 2 or TimeManager.crimson_tide_active:
				pool.append("moss_boar")
				pool.append("crystal_slime")
				pool.append("storm_harpy")
			var ang: float = _rng.randf_range(-PI, PI)
			var sp := target_pos + Vector2(cos(ang) * 195.0, sin(ang) * 65.0)
			sp = _push_outside_camp(sp)
			spawn_enemy(pool[_rng.randi_range(0, pool.size() - 1)], sp)

	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state if is_inside_tree() and get_world_2d() != null else null

	# Rebuild SpatialHash once per frame using packed arrays
	spatial_hash.clear()
	for i in range(_enemies.size() - 1, -1, -1):
		var e: Dictionary = _enemies[i]
		e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - delta)
		e["hit_squash"] = maxf(0.0, float(e["hit_squash"]) - delta * 7.5)
		e["wet_timer"] = maxf(0.0, float(e["wet_timer"]) - delta)
		e["slow_timer"] = maxf(0.0, float(e["slow_timer"]) - delta)
		e["mark_timer"] = maxf(0.0, float(e.get("mark_timer", 0.0)) - delta)
		e["atk_cd"] = maxf(0.0, float(e["atk_cd"]) - delta)

		# Smooth directional knockback tween decay (clamped off cliffs!)
		var kbv: Vector2 = e["kb_vel"] as Vector2
		if kbv.length_squared() > 1.0:
			var kp: Vector2 = (e["pos"] as Vector2) + kbv * delta
			kp.y = clampf(kp.y, 92.0, 236.0)
			e["pos"] = kp
			e["kb_vel"] = kbv * maxf(0.0, 1.0 - 11.0 * delta)

		if float(e["burn_timer"]) > 0.0:
			e["burn_timer"] = maxf(0.0, float(e["burn_timer"]) - delta)
			e["hp"] = float(e["hp"]) - 6.0 * delta
			if float(e["hp"]) <= 0.0:
				var bp: Vector2 = e["pos"] as Vector2
				var bt: String = str(e["type"])
				var be: bool = bool(e["elite"])
				var bid: int = int(e["id"])
				_enemies.remove_at(i)
				_spawn_dissolve(bp)
				enemy_defeated.emit(bid, bt, bp, be)
				continue

		var pos: Vector2 = e["pos"] as Vector2
		var spawn_orig: Vector2 = e["spawn_origin"] as Vector2
		var dist_home: float = pos.distance_to(spawn_orig)
		var dist_player: float = pos.distance_to(target_pos)
		var is_leashing: bool = bool(e["leashing"])
		# 320px Leash Range: disengage cleanly when pulled too far from spawn origin!
		if not is_leashing and dist_home > CombatProfiles.ENEMY_LEASH_RANGE and dist_player > 140.0:
			is_leashing = true
			e["leashing"] = true
		elif is_leashing and dist_home <= 24.0:
			is_leashing = false
			e["leashing"] = false
			e["hp"] = minf(float(e["max_hp"]), float(e["hp"]) + float(e["max_hp"]) * 0.25)

		var ward_slow: float = 0.65 if (_ward_timer > 0.0 and pos.distance_to(_ward_pos) <= _ward_radius) else 1.0
		var spd: float = float(e["speed"]) * (0.58 if float(e["slow_timer"]) > 0.0 else 1.0) * ward_slow
		if is_leashing:
			var to_home: Vector2 = spawn_orig - pos
			if to_home.length() > 2.0:
				e["facing"] = 1.0 if to_home.x >= 0.0 else -1.0
				pos += to_home.normalized() * spd * 1.15 * delta
				e["pos"] = pos
			spatial_hash.insert(int(e["id"]), pos, float(e["radius"]))
			continue

		var is_ranged: bool = bool(e["ranged"])
		var eff_target: Vector2 = _taunt_pos if (_taunt_timer > 0.0 and not is_ranged) else target_pos
		var to_target: Vector2 = eff_target - pos
		var dist: float = to_target.length()
		e["facing"] = 1.0 if to_target.x >= 0.0 else -1.0

		# Melee enemies fan out across 8 surrounding slots around target instead of stacking!
		var desired_goal: Vector2 = CombatProfiles.get_surround_slot_pos(eff_target, int(e["id"])) if (not is_ranged and dist > 20.0) else eff_target
		var to_goal: Vector2 = desired_goal - pos
		var move_dir: Vector2 = to_goal.normalized() if to_goal.length() > 2.0 else Vector2.ZERO

		# Check if an outer wall or gate blocks the path
		var next_step: Vector2 = pos + move_dir * spd * delta
		var next_tile := Vector2i(int(floor(next_step.x / 16.0)), int(floor(next_step.y / 16.0)))
		var st: Dictionary = SaveManager.get_structure(next_tile)
		if not st.is_empty() and EnclosureChecker.is_enclosing_structure(st):
			if float(e["atk_cd"]) <= 0.0:
				e["atk_cd"] = 1.15
				wall_damaged.emit(next_tile, float(e["dmg"]))
		elif is_ranged:
			# Ranged sweet spot 95..140px, kite away < 55px, LOS ray check before firing!
			if dist < CombatProfiles.RANGED_KITE_BUFFER:
				var away: Vector2 = (-to_target.normalized()) if dist > 0.5 else Vector2.LEFT
				pos += away * spd * 0.9 * delta
				pos.y = clampf(pos.y, 92.0, 236.0)
				e["pos"] = pos
			elif dist <= CombatProfiles.RANGED_MAX_RANGE:
				if float(e["atk_cd"]) <= 0.0:
					if CombatProfiles.has_line_of_sight(space_state, pos + Vector2(0, -10), eff_target + Vector2(0, -10), 1):
						e["atk_cd"] = 2.4
						var proj_p: String = str((ENEMY_DEFS[str(e["type"])] as Dictionary).get("proj", "res://assets/art_sliced/v140/enemies_projectiles/proj_coral_acid_glob.png"))
						enemy_fired_projectile.emit(pos + Vector2(0, -10), to_target.normalized(), float(e["dmg"]), proj_p)
					else:
						# Strafe gently around blocked LOS
						pos += Vector2(-to_target.y, to_target.x).normalized() * spd * 0.65 * delta
						e["pos"] = pos
			else:
				pos = next_step
				pos.y = clampf(pos.y, 92.0, 236.0)
				e["pos"] = pos
		elif dist > CombatProfiles.MELEE_MAX_RANGE:
			pos = next_step
			pos.y = clampf(pos.y, 92.0, 236.0)
			e["pos"] = pos
		else:
			if float(e["atk_cd"]) <= 0.0:
				e["atk_cd"] = 1.05
				enemy_hit_player.emit(float(e["dmg"]), pos)

		spatial_hash.insert(int(e["id"]), e["pos"] as Vector2, float(e["radius"]))

	_sync_multimeshes(is_night_or_crimson or TimeManager.current_phase == TimeManager.Phase.DUSK)


func _sync_multimeshes(show_glow_eyes: bool) -> void:
	# Reset counters
	var body_counts: Dictionary = {}
	for k_var in _body_buckets.keys():
		body_counts[k_var] = 0
	var eye_counts: Dictionary = {}
	for k_var in _eye_buckets.keys():
		eye_counts[k_var] = 0

	var sh_mm: MultiMesh = _shadow_mm.multimesh
	var sh_idx: int = 0
	var hb_idx: int = 0

	for e in _enemies:
		var etype: String = str(e["type"])
		var def: Dictionary = ENEMY_DEFS[etype] as Dictionary
		var pos: Vector2 = e["pos"] as Vector2
		var frame: int = (int(floor(_anim_clock * 5.2)) + int(e["frame_offset"])) % ANIM_FRAMES
		var bkey: String = "%s:%d" % [etype, frame]
		var bi: int = int(body_counts.get(bkey, 0))
		if bi < MAX_PER_BUCKET:
			var bmm: MultiMesh = (_body_buckets[bkey] as MultiMeshInstance2D).multimesh
			var facing: float = float(e["facing"])
			var sq: float = float(e["hit_squash"])
			var xform := Transform2D(0.0, Vector2(facing * (1.0 + sq * 0.22), -1.0 * (1.0 - sq * 0.20)), 0.0, pos + Vector2(0, -12 + sq * 2.0))
			bmm.set_instance_transform_2d(bi, xform)
			var col := Color.WHITE
			if float(e["hit_flash"]) > 0.0:
				col = Color(2.4, 2.4, 2.4, 1.0)
			elif float(e["wet_timer"]) > 0.0:
				col = Color(0.75, 0.92, 1.15, 1.0)
			elif float(e["burn_timer"]) > 0.0:
				col = Color(1.25, 0.85, 0.72, 1.0)
			elif show_glow_eyes:
				# Subtle cool moonlight rim boost so dark nocturnal beasts pop clearly off soil
				col = Color(1.22, 1.30, 1.48, 1.0)
			bmm.set_instance_color(bi, col)
			body_counts[bkey] = bi + 1

		if sh_idx < MAX_TOTAL_ENEMIES:
			sh_mm.set_instance_transform_2d(sh_idx, Transform2D(0.0, Vector2(1.0, 1.0), 0.0, pos + Vector2(0, -1)))
			sh_mm.set_instance_color(sh_idx, Color.WHITE)
			sh_idx += 1

		if show_glow_eyes and _eye_buckets.has(etype):
			var ei: int = int(eye_counts.get(etype, 0))
			if ei < MAX_TOTAL_ENEMIES:
				var emm: MultiMesh = (_eye_buckets[etype] as MultiMeshInstance2D).multimesh
				var eoff: Vector2 = def["eye_offset"] as Vector2
				var facing_e: float = float(e["facing"])
				var ex := Transform2D(0.0, Vector2(facing_e, -1.0), 0.0, pos + Vector2(eoff.x * facing_e, eoff.y))
				emm.set_instance_transform_2d(ei, ex)
				emm.set_instance_color(ei, Color(1.0, 1.0, 1.0, 0.92))
				eye_counts[etype] = ei + 1

		# Slim UI-08 overhead health bar ONLY for damaged enemies/elites
		if float(e["hp"]) < float(e["max_hp"]) and hb_idx < _hb_pool.size():
			var hb: Dictionary = _hb_pool[hb_idx]
			var root: Node2D = hb["root"] as Node2D
			var fr: Sprite2D = hb["frame"] as Sprite2D
			var fl: Sprite2D = hb["fill"] as Sprite2D
			root.visible = true
			root.position = pos + Vector2(0, -30 if bool(e["elite"]) else -26)
			fr.texture = TEX_BAR_ELITE if bool(e["elite"]) else TEX_BAR_FRAME
			var ratio: float = clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
			fl.scale.x = 0.44 * ratio
			hb_idx += 1

	sh_mm.visible_instance_count = sh_idx
	for k_var in _body_buckets.keys():
		(_body_buckets[k_var] as MultiMeshInstance2D).multimesh.visible_instance_count = int(body_counts.get(k_var, 0))
	for k_var in _eye_buckets.keys():
		(_eye_buckets[k_var] as MultiMeshInstance2D).multimesh.visible_instance_count = int(eye_counts.get(k_var, 0))
	for j in range(hb_idx, _hb_pool.size()):
		(_hb_pool[j]["root"] as Node2D).visible = false


func _spawn_hit_spark(pos: Vector2) -> void:
	if _spark_tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = _spark_tex
	sp.position = pos + Vector2(0, -12)
	sp.scale = Vector2(0.45, 0.45)
	sp.z_index = 5
	sp.material = _unshaded_add_mat
	add_child(sp)
	_active_vfx.append({"node": sp, "t": 0.0, "dur": 0.16, "kind": "spark"})


func _spawn_dissolve(pos: Vector2) -> void:
	if _dissolve_frames.is_empty():
		return
	var sp := Sprite2D.new()
	sp.texture = _dissolve_frames[0]
	sp.position = pos + Vector2(0, -12)
	sp.scale = Vector2(0.9, 0.9)
	sp.z_index = 5
	add_child(sp)
	_active_vfx.append({"node": sp, "t": 0.0, "dur": 0.36, "kind": "dissolve"})


func _tick_vfx(delta: float) -> void:
	for i in range(_active_vfx.size() - 1, -1, -1):
		var v: Dictionary = _active_vfx[i]
		var sp: Sprite2D = v["node"] as Sprite2D
		if not is_instance_valid(sp):
			_active_vfx.remove_at(i)
			continue
		var t: float = float(v["t"]) + delta
		var dur: float = float(v["dur"])
		v["t"] = t
		if t >= dur:
			sp.queue_free()
			_active_vfx.remove_at(i)
			continue
		var u: float = t / dur
		if str(v["kind"]) == "spark":
			sp.scale = Vector2.ONE * lerpf(0.45, 0.85, u)
			sp.modulate.a = 1.0 - u
		else:
			var fi: int = clampi(int(floor(u * float(_dissolve_frames.size()))), 0, _dissolve_frames.size() - 1)
			sp.texture = _dissolve_frames[fi]
			sp.modulate.a = 1.0 - u * 0.65

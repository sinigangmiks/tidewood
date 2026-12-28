class_name AutopilotManager
extends RefCounted

## Smart Autopilot v1.3.0:
##   - Priority: Manual Override > Auto-Home / Survival (heal/dodge) > Auto-Fight (true melee/ranged sweet spot) > Auto-Work
##   - Active-zone AStarGrid2D synced with cliffs, deep water, and placed walls (single-cell live updates!)
##   - 8-ray context-based steering (interest minus danger from walls, water, crowds, boss telegraphs)
##   - 0.25s utility priority loop
##   - 1.2s stuck detector (< 8px moved) -> 10s target blacklist

enum Mode { NONE, WORK, FIGHT, HOME }

signal mode_changed(new_mode: Mode)

const GRID_MIN_X: int = -48
const GRID_MIN_Y: int = -48
const GRID_W: int = 128
const GRID_H: int = 96
const TILE_PX: float = 16.0

const UTILITY_INTERVAL: float = 0.25
const STUCK_WINDOW: float = 1.2
const STUCK_MIN_DIST: float = 8.0
const BLACKLIST_DURATION: float = 10.0

const RAY_DIRS: Array[Vector2] = [
	Vector2(1.0, 0.0),
	Vector2(0.7071, -0.7071),
	Vector2(0.0, -1.0),
	Vector2(-0.7071, -0.7071),
	Vector2(-1.0, 0.0),
	Vector2(-0.7071, 0.7071),
	Vector2(0.0, 1.0),
	Vector2(0.7071, 0.7071),
]

var auto_fight: bool = false
var auto_work: bool = false
var auto_home: bool = false
var active_mode: Mode = Mode.NONE

var astar: AStarGrid2D = AStarGrid2D.new()
var grid_ready: bool = false

var _utility_timer: float = 0.0
var _cached_result: Dictionary = {"mode": Mode.NONE, "dir": Vector2.ZERO, "action": "", "target_id": ""}
var _current_target_id: String = ""
var _blacklist: Dictionary = {} # target_id -> remaining_seconds
var _stuck_anchor: Vector2 = Vector2.ZERO
var _stuck_elapsed: float = 0.0
var _has_stuck_anchor: bool = false
var _last_path: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	astar.region = Rect2i(GRID_MIN_X, GRID_MIN_Y, GRID_W, GRID_H)
	astar.cell_size = Vector2(TILE_PX, TILE_PX)
	astar.offset = Vector2(8.0, 8.0)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()


func sync_world_grid(world_seed: int, tide: int, placed_structures: Dictionary, allow_deep_water: bool = false) -> void:
	for y in range(GRID_MIN_Y, GRID_MIN_Y + GRID_H):
		for x in range(GRID_MIN_X, GRID_MIN_X + GRID_W):
			var tile := Vector2i(x, y)
			var solid: bool = _compute_cell_solid(tile, world_seed, tide, placed_structures, allow_deep_water)
			astar.set_point_solid(tile, solid)
	grid_ready = true


func update_structure_cell(tile: Vector2i, solid: bool) -> void:
	if not astar.region.has_point(tile):
		return
	astar.set_point_solid(tile, solid)


func _compute_cell_solid(tile: Vector2i, world_seed: int, tide: int, placed_structures: Dictionary, allow_deep_water: bool) -> bool:
	var cr: int = ChunkManager.get_cliff_row(tile.x, world_seed)
	if (tile.y == cr or tile.y == cr + 1) and not (tile.x >= 18 and tile.x <= 20):
		return true
	if ChunkManager.is_bridge_tile(tile.x, tile.y, world_seed) or ChunkManager.is_ford_tile(tile.x, tile.y, world_seed):
		pass
	elif not allow_deep_water:
		if ChunkManager.is_river_tile(tile.x, tile.y, world_seed):
			return true
		var d: float = ChunkManager.get_water_depth_field(world_seed, float(tile.x) + 0.5, float(tile.y) + 0.5, tide)
		if d >= 0.56:
			return true
	var k: String = "%d,%d" % [tile.x, tile.y]
	if placed_structures.has(k):
		var st: Dictionary = placed_structures[k] as Dictionary
		if EnclosureChecker.is_enclosing_structure(st) and not (str(st.get("id", "")) in ["gate", "smart_gate", "gatehouse"]):
			return true
	return false


func find_path_world(from_pos: Vector2, to_pos: Vector2) -> PackedVector2Array:
	if not grid_ready:
		return PackedVector2Array([to_pos])
	var start_t := Vector2i(int(floor(from_pos.x / TILE_PX)), int(floor(from_pos.y / TILE_PX)))
	var end_t := Vector2i(int(floor(to_pos.x / TILE_PX)), int(floor(to_pos.y / TILE_PX)))
	if not astar.region.has_point(start_t) or not astar.region.has_point(end_t):
		return PackedVector2Array()
	if astar.is_point_solid(start_t):
		start_t = _find_nearest_open_cell(start_t)
	if astar.is_point_solid(end_t):
		end_t = _find_nearest_open_cell(end_t)
	if not astar.region.has_point(start_t) or not astar.region.has_point(end_t):
		return PackedVector2Array()
	return astar.get_point_path(start_t, end_t)


func _find_nearest_open_cell(origin: Vector2i) -> Vector2i:
	for r in range(1, 5):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := origin + Vector2i(dx, dy)
				if astar.region.has_point(c) and not astar.is_point_solid(c):
					return c
	return origin


func get_last_path() -> PackedVector2Array:
	return _last_path


func is_target_blacklisted(target_id: String) -> bool:
	return float(_blacklist.get(target_id, 0.0)) > 0.0


func blacklist_target(target_id: String, duration: float = BLACKLIST_DURATION) -> void:
	if not target_id.is_empty():
		_blacklist[target_id] = duration


func tick_timers(delta: float, player_pos: Vector2) -> void:
	var expired: Array[String] = []
	for k_var in _blacklist.keys():
		var k: String = str(k_var)
		var rem: float = float(_blacklist[k]) - delta
		if rem <= 0.0:
			expired.append(k)
		else:
			_blacklist[k] = rem
	for k in expired:
		_blacklist.erase(k)

	# 1.2s stuck detector (< 8px moved while active target pursuing) -> 10s blacklist!
	if active_mode == Mode.NONE or _current_target_id.is_empty():
		_has_stuck_anchor = false
		_stuck_elapsed = 0.0
		return
	if not _has_stuck_anchor:
		_has_stuck_anchor = true
		_stuck_anchor = player_pos
		_stuck_elapsed = 0.0
		return
	_stuck_elapsed += delta
	if _stuck_elapsed >= STUCK_WINDOW:
		if player_pos.distance_to(_stuck_anchor) < STUCK_MIN_DIST:
			blacklist_target(_current_target_id, BLACKLIST_DURATION)
			_current_target_id = ""
			_cached_result = {"mode": Mode.NONE, "dir": Vector2.ZERO, "action": "", "target_id": ""}
			_utility_timer = 0.0
		_stuck_anchor = player_pos
		_stuck_elapsed = 0.0


func compute_context_steering(origin: Vector2, desired_dir: Vector2, crowd_positions: Array[Vector2], hazard_positions: Array[Vector2]) -> Vector2:
	if desired_dir.length_squared() < 0.001:
		return Vector2.ZERO
	var goal_n: Vector2 = desired_dir.normalized()
	var best_vec := Vector2.ZERO
	var best_score: float = -999.0
	var out_sum := Vector2.ZERO

	for d in RAY_DIRS:
		var interest: float = maxf(0.0, d.dot(goal_n))
		var danger: float = 0.0
		if grid_ready:
			var probe_pos: Vector2 = origin + d * 16.0
			var pt := Vector2i(int(floor(probe_pos.x / TILE_PX)), int(floor(probe_pos.y / TILE_PX)))
			if astar.region.has_point(pt) and astar.is_point_solid(pt):
				danger += 1.0
		for cp in crowd_positions:
			var to_c: Vector2 = cp - origin
			var cd: float = to_c.length()
			if cd > 0.5 and cd < 42.0:
				danger += maxf(0.0, d.dot(to_c / cd)) * ((42.0 - cd) / 42.0) * 0.75
		for hp in hazard_positions:
			var to_h: Vector2 = hp - origin
			var hd: float = to_h.length()
			if hd > 0.5 and hd < 64.0:
				danger += maxf(0.0, d.dot(to_h / hd)) * ((64.0 - hd) / 64.0) * 1.4
		var score: float = interest - danger
		if score > 0.02:
			out_sum += d * score
		if score > best_score:
			best_score = score
			best_vec = d

	if out_sum.length_squared() > 0.001:
		return out_sum.normalized()
	return best_vec


func set_flag(flag_name: String, enabled: bool) -> void:
	match flag_name:
		"fight":
			auto_fight = enabled
		"work":
			auto_work = enabled
		"home":
			auto_home = enabled
	_utility_timer = 0.0
	_recompute_active(false)


func toggle_flag(flag_name: String) -> bool:
	_utility_timer = 0.0
	match flag_name:
		"fight":
			auto_fight = not auto_fight
			_recompute_active(false)
			return auto_fight
		"work":
			auto_work = not auto_work
			_recompute_active(false)
			return auto_work
		"home":
			auto_home = not auto_home
			_recompute_active(false)
			return auto_home
	return false


func clear_all_on_manual_input() -> bool:
	var had_any: bool = auto_fight or auto_work or auto_home or active_mode != Mode.NONE
	if not had_any:
		return false
	auto_fight = false
	auto_work = false
	auto_home = false
	active_mode = Mode.NONE
	_current_target_id = ""
	_last_path = PackedVector2Array()
	_has_stuck_anchor = false
	_stuck_elapsed = 0.0
	mode_changed.emit(active_mode)
	return true


func resolve_priority(has_enemy: bool, has_work_target: bool, is_near_dusk_or_low_hp: bool) -> Mode:
	if auto_home and is_near_dusk_or_low_hp:
		return Mode.HOME
	if auto_home:
		return Mode.HOME
	if auto_fight and has_enemy:
		return Mode.FIGHT
	if auto_work and has_work_target:
		return Mode.WORK
	return Mode.NONE


func step_utility(
	delta: float,
	player_pos: Vector2,
	hearth_pos: Vector2,
	enemy_pos: Vector2,
	enemy_id_str: String,
	has_enemy: bool,
	has_los: bool,
	work_pos: Vector2,
	work_id_str: String,
	has_work: bool,
	is_dusk_or_low_hp: bool,
	hero_id: String,
	player_hp: float,
	crowd_positions: Array[Vector2],
	hazard_positions: Array[Vector2],
	has_heal_item: bool = false
) -> Dictionary:
	tick_timers(delta, player_pos)
	_utility_timer -= delta
	if _utility_timer > 0.0:
		return _cached_result
	_utility_timer = UTILITY_INTERVAL

	# Survival check: heal when HP < 40%, dodge when standing inside hazard telegraph!
	if (auto_fight or auto_work or auto_home):
		if player_hp < 40.0 and has_heal_item:
			_cached_result = {"mode": Mode.HOME, "dir": Vector2.ZERO, "action": "heal", "target_id": "survival_heal"}
			return _cached_result
		for hz in hazard_positions:
			if player_pos.distance_to(hz) < 34.0:
				var away: Vector2 = (player_pos - hz).normalized() if player_pos != hz else Vector2.LEFT
				_cached_result = {"mode": Mode.FIGHT, "dir": away, "action": "dodge", "target_id": "survival_dodge"}
				return _cached_result

	var use_enemy: bool = has_enemy and not is_target_blacklisted(enemy_id_str)
	var use_work: bool = has_work and not is_target_blacklisted(work_id_str)
	var next_mode: Mode = resolve_priority(use_enemy, use_work, is_dusk_or_low_hp)
	if next_mode != active_mode:
		active_mode = next_mode
		_has_stuck_anchor = false
		_stuck_elapsed = 0.0
		mode_changed.emit(active_mode)

	match active_mode:
		Mode.HOME:
			_current_target_id = "hearth"
			var diff_h: Vector2 = hearth_pos - player_pos
			if diff_h.length() < 24.0:
				_last_path = PackedVector2Array()
				_cached_result = {"mode": Mode.HOME, "dir": Vector2.ZERO, "action": "rest", "target_id": "hearth"}
				return _cached_result
			var steer_h: Vector2 = _follow_astar(player_pos, hearth_pos, crowd_positions, hazard_positions)
			_cached_result = {"mode": Mode.HOME, "dir": steer_h, "action": "", "target_id": "hearth"}
			return _cached_result
		Mode.FIGHT:
			_current_target_id = enemy_id_str
			var prof: Dictionary = CombatProfiles.get_hero_profile(hero_id)
			var to_e: Vector2 = enemy_pos - player_pos
			var dist: float = to_e.length()
			if bool(prof["ranged"]):
				if dist < float(prof["kite_buffer"]):
					# Kite & strafe away cleanly below 55px buffer!
					var away_dir: Vector2 = (-to_e.normalized()).rotated(0.35) if dist > 0.1 else Vector2.LEFT
					var steer_k: Vector2 = compute_context_steering(player_pos, away_dir, crowd_positions, hazard_positions)
					_cached_result = {"mode": Mode.FIGHT, "dir": steer_k, "action": "dodge" if dist < 24.0 else "", "target_id": enemy_id_str}
					return _cached_result
				if dist <= float(prof["max_range"]) and has_los:
					_last_path = PackedVector2Array()
					_cached_result = {"mode": Mode.FIGHT, "dir": Vector2.ZERO, "action": "attack", "target_id": enemy_id_str}
					return _cached_result
				var steer_f: Vector2 = _follow_astar(player_pos, enemy_pos, crowd_positions, hazard_positions)
				_cached_result = {"mode": Mode.FIGHT, "dir": steer_f, "action": "", "target_id": enemy_id_str}
				return _cached_result
			else:
				if dist <= float(prof["max_range"]):
					_last_path = PackedVector2Array()
					_cached_result = {"mode": Mode.FIGHT, "dir": Vector2.ZERO, "action": "attack", "target_id": enemy_id_str}
					return _cached_result
				var steer_m: Vector2 = _follow_astar(player_pos, enemy_pos, crowd_positions, hazard_positions)
				_cached_result = {"mode": Mode.FIGHT, "dir": steer_m, "action": "", "target_id": enemy_id_str}
				return _cached_result
		Mode.WORK:
			_current_target_id = work_id_str
			var diff_w: Vector2 = work_pos - player_pos
			if diff_w.length() <= 28.0:
				_last_path = PackedVector2Array()
				_cached_result = {"mode": Mode.WORK, "dir": Vector2.ZERO, "action": "interact", "target_id": work_id_str}
				return _cached_result
			var steer_w: Vector2 = _follow_astar(player_pos, work_pos, crowd_positions, hazard_positions)
			_cached_result = {"mode": Mode.WORK, "dir": steer_w, "action": "", "target_id": work_id_str}
			return _cached_result

	_current_target_id = ""
	_last_path = PackedVector2Array()
	_cached_result = {"mode": Mode.NONE, "dir": Vector2.ZERO, "action": "", "target_id": ""}
	return _cached_result


func _follow_astar(from_pos: Vector2, to_pos: Vector2, crowd_positions: Array[Vector2], hazard_positions: Array[Vector2]) -> Vector2:
	var path: PackedVector2Array = find_path_world(from_pos, to_pos)
	_last_path = path
	var wp: Vector2 = to_pos
	if path.size() >= 2:
		wp = path[1]
		if from_pos.distance_to(wp) < 10.0 and path.size() >= 3:
			wp = path[2]
	elif path.is_empty() and grid_ready:
		return Vector2.ZERO
	var desired: Vector2 = (wp - from_pos).normalized() if wp != from_pos else Vector2.ZERO
	return compute_context_steering(from_pos, desired, crowd_positions, hazard_positions)


func compute_steering(player_pos: Vector2, hearth_pos: Vector2, enemy_pos: Vector2, has_enemy: bool, work_pos: Vector2, has_work: bool, is_dusk_or_low_hp: bool) -> Dictionary:
	_utility_timer = 0.0
	var empty_vec: Array[Vector2] = []
	return step_utility(0.25, player_pos, hearth_pos, enemy_pos, "enemy", has_enemy, true, work_pos, "work", has_work, is_dusk_or_low_hp, "survivor", 100.0, empty_vec, empty_vec)


func _recompute_active(has_any_hint: bool) -> void:
	var nm: Mode = resolve_priority(has_any_hint, has_any_hint, auto_home)
	if nm != active_mode:
		active_mode = nm
		mode_changed.emit(active_mode)

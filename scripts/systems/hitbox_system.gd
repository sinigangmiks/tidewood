class_name HitboxSystem
extends Node2D

## Dedicated Area2D Hurtbox / Swing-Timed Hitbox Layer with Team Filtering (v1.3.0).
## Collision layers:
##   Layer 1 (bit 1):  World solid (cliffs, walls, hearth, cabin)
##   Layer 3 (bit 4):  Player Hurtbox team
##   Layer 4 (bit 8):  Enemy Hurtbox team
## Guarantees STRICTLY ONE hit per target per swing via per-swing hit ID tracking.

signal hitbox_connected(swing_id: int, team: String, target_id: int, damage: float, hit_pos: Vector2)

const LAYER_PLAYER_HURTBOX: int = 4
const LAYER_ENEMY_HURTBOX: int = 8

var _next_swing_id: int = 1
var _active_swings: Dictionary = {} # swing_id -> { team, damage, hit_ids: Dictionary, ttl: float, area: Area2D }
var _swing_hit_log: Dictionary = {} # swing_id -> Dictionary (target_id -> true) for unit-tested one-hit guarantee
var _hurtbox_pool: Array[Area2D] = []
var _hurtbox_to_eid: Dictionary = {} # Area2D instance_id -> enemy_id
var _player_hurtbox: Area2D = null
var _enemy_hurtbox_root: Node2D = null


func _ready() -> void:
	_enemy_hurtbox_root = Node2D.new()
	_enemy_hurtbox_root.name = "EnemyHurtboxes"
	add_child(_enemy_hurtbox_root)
	# Pre-allocate a tight reusable pool (zero GC churn on Android!)
	for i in range(24):
		var area := Area2D.new()
		area.name = "EHurt_%d" % i
		area.collision_layer = LAYER_ENEMY_HURTBOX
		area.collision_mask = 0
		area.monitorable = true
		area.monitoring = false
		var col := CollisionShape2D.new()
		var circ := CircleShape2D.new()
		circ.radius = 11.0
		col.shape = circ
		col.position = Vector2(0, -10)
		area.add_child(col)
		area.visible = false
		area.set_meta("team", "enemy")
		area.set_meta("target_id", -1)
		_enemy_hurtbox_root.add_child(area)
		_hurtbox_pool.append(area)


func _exit_tree() -> void:
	for s_var in _active_swings.values():
		var s: Dictionary = s_var as Dictionary
		var ar: Area2D = s.get("area") as Area2D
		if ar != null and is_instance_valid(ar):
			ar.queue_free()
	_active_swings.clear()
	_swing_hit_log.clear()
	_hurtbox_pool.clear()
	_hurtbox_to_eid.clear()


func register_player_hurtbox(player_node: Node2D) -> Area2D:
	if player_node == null:
		return null
	var existing: Area2D = player_node.get_node_or_null("Hurtbox") as Area2D
	if existing != null:
		_player_hurtbox = existing
		return existing
	var area := Area2D.new()
	area.name = "Hurtbox"
	area.collision_layer = LAYER_PLAYER_HURTBOX
	area.collision_mask = 0
	area.monitorable = true
	area.monitoring = false
	var col := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 5.5
	cap.height = 18.0
	col.shape = cap
	col.position = Vector2(0, -10)
	area.add_child(col)
	area.set_meta("team", "player")
	area.set_meta("target_id", 0)
	player_node.add_child(area)
	_player_hurtbox = area
	return area


func sync_enemy_hurtboxes(enemies: Array[Dictionary], focus_pos: Vector2) -> void:
	_hurtbox_to_eid.clear()
	var used: int = 0
	for e in enemies:
		if used >= _hurtbox_pool.size():
			break
		var ep: Vector2 = e["pos"] as Vector2
		if ep.distance_squared_to(focus_pos) > 280.0 * 280.0:
			continue
		var area: Area2D = _hurtbox_pool[used]
		area.position = ep
		area.visible = true
		area.monitorable = true
		area.set_meta("target_id", int(e["id"]))
		_hurtbox_to_eid[area.get_instance_id()] = int(e["id"])
		used += 1
	for i in range(used, _hurtbox_pool.size()):
		var area: Area2D = _hurtbox_pool[i]
		area.visible = false
		area.monitorable = false
		area.set_meta("target_id", -1)


func begin_swing(team: String, origin: Vector2, dir: Vector2, radius: float, damage: float, duration: float = 0.18) -> int:
	var sid: int = _next_swing_id
	_next_swing_id += 1
	var hit_map: Dictionary = {}
	_swing_hit_log[sid] = hit_map

	var area := Area2D.new()
	area.name = "Hitbox_%d" % sid
	area.collision_layer = 0
	# Team filtering: player hitboxes ONLY see enemies; enemy hitboxes ONLY see player!
	area.collision_mask = LAYER_ENEMY_HURTBOX if team == "player" else LAYER_PLAYER_HURTBOX
	area.monitoring = true
	area.monitorable = false
	var d_norm: Vector2 = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	area.position = origin + d_norm * (radius * 0.45) + Vector2(0, -10)
	var col := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = radius * 0.65
	col.shape = circ
	area.add_child(col)
	add_child(area)

	_active_swings[sid] = {
		"team": team,
		"damage": damage,
		"hit_ids": hit_map,
		"ttl": duration,
		"area": area,
	}
	return sid


func try_register_hit(swing_id: int, target_id: int) -> bool:
	# Strictly one hit per target per swing!
	if not _swing_hit_log.has(swing_id):
		return false
	var hit_map: Dictionary = _swing_hit_log[swing_id] as Dictionary
	if hit_map.has(target_id):
		return false
	hit_map[target_id] = true
	return true


func end_swing(swing_id: int) -> void:
	if _active_swings.has(swing_id):
		var s: Dictionary = _active_swings[swing_id] as Dictionary
		var ar: Area2D = s.get("area") as Area2D
		if ar != null and is_instance_valid(ar):
			ar.queue_free()
		_active_swings.erase(swing_id)


func step_swings(delta: float) -> void:
	var done_ids: Array[int] = []
	for sid_var in _active_swings.keys():
		var sid: int = int(sid_var)
		var s: Dictionary = _active_swings[sid] as Dictionary
		var area: Area2D = s["area"] as Area2D
		var team: String = str(s["team"])
		var dmg: float = float(s["damage"])
		if is_instance_valid(area):
			for other in area.get_overlapping_areas():
				var other_team: String = str(other.get_meta("team", ""))
				if other_team == team or other_team.is_empty():
					continue
				var tid: int = int(other.get_meta("target_id", -1))
				if tid < 0:
					continue
				if try_register_hit(sid, tid):
					hitbox_connected.emit(sid, team, tid, dmg, other.global_position)
		s["ttl"] = float(s["ttl"]) - delta
		if float(s["ttl"]) <= 0.0:
			done_ids.append(sid)
	for sid in done_ids:
		end_swing(sid)

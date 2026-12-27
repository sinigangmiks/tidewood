class_name SpatialHash
extends RefCounted

## Lightweight 2D spatial hash grid using PackedArrays (zero Area2D node spam).
## Powers projectile collision checks, turret auto-targeting, and Relic synergies.

var cell_size: float = 32.0

var _ids: PackedInt32Array = PackedInt32Array()
var _positions: PackedVector2Array = PackedVector2Array()
var _radii: PackedFloat32Array = PackedFloat32Array()
var _buckets: Dictionary = {}  # Vector2i -> PackedInt32Array (indices into _ids/_positions)


func _init(p_cell_size: float = 32.0) -> void:
	cell_size = maxf(8.0, p_cell_size)


func clear() -> void:
	_ids.clear()
	_positions.clear()
	_radii.clear()
	_buckets.clear()


func size() -> int:
	return _ids.size()


func cell_coord(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / cell_size)), int(floor(pos.y / cell_size)))


func insert(entity_id: int, pos: Vector2, radius: float = 8.0) -> void:
	var idx: int = _ids.size()
	_ids.append(entity_id)
	_positions.append(pos)
	_radii.append(maxf(0.0, radius))
	var cell: Vector2i = cell_coord(pos)
	if not _buckets.has(cell):
		var arr := PackedInt32Array()
		arr.append(idx)
		_buckets[cell] = arr
	else:
		var existing: PackedInt32Array = _buckets[cell] as PackedInt32Array
		existing.append(idx)
		_buckets[cell] = existing


func query_radius(center: Vector2, radius: float, exclude_id: int = -1) -> PackedInt32Array:
	var results := PackedInt32Array()
	if _ids.is_empty():
		return results
	var r: float = maxf(0.0, radius)
	var min_c: Vector2i = cell_coord(center - Vector2(r, r))
	var max_c: Vector2i = cell_coord(center + Vector2(r, r))
	for cy in range(min_c.y, max_c.y + 1):
		for cx in range(min_c.x, max_c.x + 1):
			var key := Vector2i(cx, cy)
			if not _buckets.has(key):
				continue
			var bucket: PackedInt32Array = _buckets[key] as PackedInt32Array
			for idx in bucket:
				var eid: int = _ids[idx]
				if eid == exclude_id:
					continue
				var hit_r: float = r + _radii[idx]
				if center.distance_squared_to(_positions[idx]) <= hit_r * hit_r:
					results.append(eid)
	return results


func find_nearest(center: Vector2, max_radius: float, exclude_id: int = -1) -> int:
	if _ids.is_empty():
		return -1
	var r: float = maxf(0.0, max_radius)
	var best_id: int = -1
	var best_d2: float = r * r
	var min_c: Vector2i = cell_coord(center - Vector2(r, r))
	var max_c: Vector2i = cell_coord(center + Vector2(r, r))
	for cy in range(min_c.y, max_c.y + 1):
		for cx in range(min_c.x, max_c.x + 1):
			var key := Vector2i(cx, cy)
			if not _buckets.has(key):
				continue
			var bucket: PackedInt32Array = _buckets[key] as PackedInt32Array
			for idx in bucket:
				var eid: int = _ids[idx]
				if eid == exclude_id:
					continue
				var d2: float = center.distance_squared_to(_positions[idx])
				if d2 <= best_d2:
					best_d2 = d2
					best_id = eid
	return best_id


func get_position_of(entity_id: int) -> Vector2:
	for i in range(_ids.size()):
		if _ids[i] == entity_id:
			return _positions[i]
	return Vector2.ZERO

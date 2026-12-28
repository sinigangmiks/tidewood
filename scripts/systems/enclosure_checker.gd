class_name EnclosureChecker
extends RefCounted

## Bounded flood-fill enclosure detector and Base Comfort Score calculator
## for Tidewood Milestone 2.

const MAX_ENCLOSED_CELLS: int = 196

const DECOR_COMFORT_IDS: Array[String] = [
	"rug",
	"candle_table",
	"chair_l",
	"chair_r",
	"potion_shelf",
	"antler_trophy",
	"indoor_hearth",
	"ollie_bed",
	"fenn_bed",
	"chubby_bed",
	"shelter",
	"camp_banner",
]

const DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
]


static func is_enclosing_structure(st: Dictionary) -> bool:
	if st.is_empty():
		return false
	var st_id: String = str(st.get("id", ""))
	# Smart gates keep the base enclosed even while swung open for the survivor.
	return st_id in ["wall", "smart_gate", "wall_palisade_diag_nw", "wall_palisade_diag_ne", "gatehouse", "tower_watch_round"]


static func _get_structure_at(tile: Vector2i, structures: Dictionary) -> Dictionary:
	var k: String = SaveManager.tile_key(tile)
	if not structures.has(k):
		return {}
	return structures[k] as Dictionary


static func check_enclosure(origin: Vector2i, structures: Dictionary, max_cells: int = MAX_ENCLOSED_CELLS) -> Dictionary:
	var perimeter: Dictionary = {}
	var interior: Array[Vector2i] = []

	if is_enclosing_structure(_get_structure_at(origin, structures)):
		return {
			"enclosed": false,
			"interior_tiles": interior,
			"perimeter_tiles": [],
			"hit_bound": false,
		}

	var visited: Dictionary = {origin: true}
	var queue: Array[Vector2i] = [origin]
	var head: int = 0
	var hit_bound: bool = false

	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		interior.append(cur)

		if interior.size() > max_cells:
			hit_bound = true
			break

		for d in DIRS:
			var nxt: Vector2i = cur + d
			if visited.has(nxt):
				continue
			var st: Dictionary = _get_structure_at(nxt, structures)
			if is_enclosing_structure(st):
				perimeter[nxt] = true
			else:
				visited[nxt] = true
				queue.append(nxt)

	var perim_arr: Array[Vector2i] = []
	for p_var in perimeter.keys():
		perim_arr.append(p_var as Vector2i)

	var is_closed: bool = (not hit_bound) and interior.size() >= 1 and perim_arr.size() >= 4
	return {
		"enclosed": is_closed,
		"interior_tiles": [] if hit_bound else interior,
		"perimeter_tiles": perim_arr,
		"hit_bound": hit_bound,
	}


static func is_tile_inside(tile: Vector2i, enclosure_result: Dictionary) -> bool:
	if not bool(enclosure_result.get("enclosed", false)):
		return false
	var list: Array = enclosure_result.get("interior_tiles", []) as Array
	return list.has(tile)


static func compute_comfort_score(enclosed: bool, near_hearth: bool, placed_floors_count: int, structures: Dictionary) -> int:
	var score: int = 10
	if near_hearth:
		score += 15
	if enclosed:
		score += 25

	var has_bed: bool = false
	var unique_decor: Dictionary = {}
	for k_var in structures.keys():
		var st: Dictionary = structures[k_var] as Dictionary
		var sid: String = str(st.get("id", ""))
		if sid == "bed":
			has_bed = true
		elif DECOR_COMFORT_IDS.has(sid):
			unique_decor[sid] = true

	if has_bed:
		score += 15

	score += mini(12, int(round(float(maxi(0, placed_floors_count)) * 0.75)))
	score += mini(23, unique_decor.size() * 4)
	return clampi(score, 0, 100)

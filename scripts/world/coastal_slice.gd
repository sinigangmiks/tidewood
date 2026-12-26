extends Node2D

## Tidewood v0.2.0 — Milestone 1 Living Coastal World.
## Integrates deterministic endless 16x16 chunk streaming (ChunkManager),
## dynamic tides exposing ADD-04 Low-Tide loot, ADD-01 coastal weather particles,
## M1-07 wildlife, M1-09 swaying nature loops, M1-01 harvestable resources,
## filmic 24h CanvasModulate grading, and non-blocking VignetteLayer.

const MAP_H: int = 24
const TILE_PX: int = 16
const ATLAS_WATER_PATH: String = "res://assets/art_sliced/terrain/m0_01_tiles/m0_01_seamless_atlas.png"
const ATLAS_GROUND_PATH: String = "res://assets/art_sliced/terrain/m0_02_atlas.png"
const HEARTH_POS: Vector2 = Vector2(320.0, 152.0)

@onready var water_layer: TileMapLayer = $WaterLayer
@onready var ground_layer: TileMapLayer = $GroundLayer
@onready var cliff_layer: TileMapLayer = $CliffLayer
@onready var clutter_layer: TileMapLayer = $ClutterLayer
@onready var chunk_nodes_root: Node2D = $ChunkNodes
@onready var entities: Node2D = $Entities
@onready var survivor: CharacterBody2D = $Entities/Survivor
@onready var hearth: StaticBody2D = $Entities/CampfireHearth
@onready var sunbeams_group: Node2D = $Sunbeams
@onready var atmosphere: Node2D = $Atmosphere
@onready var fireflies: CPUParticles2D = $Atmosphere/Fireflies
@onready var storm_rain: CPUParticles2D = $Atmosphere/StormRain
@onready var storm_embers: CPUParticles2D = $Atmosphere/StormEmbers
@onready var coastal_mist: CPUParticles2D = $Atmosphere/CoastalMist
@onready var pine_needles: CPUParticles2D = $Atmosphere/PineNeedles
@onready var world_modulate: CanvasModulate = $WorldModulate
@onready var vignette_rect: TextureRect = $VignetteLayer/Vignette
@onready var camera: Camera2D = $Entities/Survivor/Camera2D
@onready var hud: CanvasLayer = $CoastalHUD

var _chunk_manager: ChunkManager = ChunkManager.new()
var _loaded_chunk_containers: Dictionary = {}  # cx -> Array[Node] (direct children of Entities for true Y-sorting!)
var _chunk_water_cells: Dictionary = {}        # cx -> { deep, shallow, surf }
var _harvest_nodes: Array[HarvestNode] = []
var _last_center_cx: int = 999999
var _last_tide: int = -1

var _water_anim_timer: float = 0.0
var _water_frame_idx: int = 0
const WATER_SEQ: Array[int] = [0, 1, 2, 1]
var _sunbeam_base_xs: Array[float] = []
var _sunbeam_time: float = 0.0
var _south_wall_shape: CollisionShape2D = null


func _ready() -> void:
	_setup_tilesets()
	_populate_camp_props()
	_setup_bounds()
	_setup_sunbeams()

	camera.limit_left = -1000000
	camera.limit_top = 0
	camera.limit_right = 1000000
	camera.limit_bottom = MAP_H * TILE_PX

	survivor.global_position = Vector2(320.0, 184.0)
	hearth.global_position = HEARTH_POS
	survivor.action_triggered.connect(_on_survivor_action)
	TimeManager.tide_changed.connect(_on_tide_changed)

	hud.call("bind_world", survivor, hearth)
	_update_streamed_chunks(true)
	_apply_lighting()


func _exit_tree() -> void:
	if TimeManager.tide_changed.is_connected(_on_tide_changed):
		TimeManager.tide_changed.disconnect(_on_tide_changed)
	if is_instance_valid(_chunk_manager):
		_chunk_manager.free()


func _process(delta: float) -> void:
	_update_streamed_chunks(false)
	_apply_lighting()
	_animate_water(delta)
	_animate_sunbeams(delta)
	atmosphere.position.x = survivor.global_position.x - 320.0


func _on_tide_changed(_new_tide: int) -> void:
	_refresh_all_chunk_tides()


func _update_streamed_chunks(force: bool) -> void:
	var center_cx: int = ChunkManager.world_to_chunk_x(survivor.global_position)
	if not force and center_cx == _last_center_cx and _last_tide == TimeManager.current_tide:
		return
	_last_center_cx = center_cx
	_last_tide = TimeManager.current_tide

	var wanted: Array[int] = _chunk_manager.get_active_chunk_coords(survivor.global_position)
	var existing: Array = _loaded_chunk_containers.keys()
	for cx_var in existing:
		var cx: int = int(cx_var)
		if not wanted.has(cx):
			_unload_chunk(cx)
	for cx in wanted:
		if not _loaded_chunk_containers.has(cx):
			_load_chunk(cx)


func _load_chunk(cx: int) -> void:
	var data: Dictionary = ChunkManager.generate_chunk_data(SaveManager.world_seed, cx)
	var c_key: String = str(data["key"])
	var start_x: int = int(data["tile_start_x"])
	var surf_y: int = ChunkManager.get_shoreline_row(TimeManager.current_tide)

	var spawned: Array[Node] = []
	_loaded_chunk_containers[cx] = spawned

	_paint_chunk_terrain(cx, start_x, surf_y)

	var loot_exposed: bool = ChunkManager.is_low_tide_loot_exposed(TimeManager.current_tide)

	# 1. Harvestable M1-01 resource nodes (added directly to Entities for crisp Y-sorting with Survivor!)
	for res_entry in (data["resources"] as Array):
		var rd: Dictionary = res_entry as Dictionary
		var r_id: String = str(rd["id"])
		if SaveManager.is_node_removed(c_key, r_id):
			continue
		var rtype: String = str(rd["type"])
		var def: Dictionary = ChunkManager.RESOURCE_DEFS[rtype] as Dictionary
		var tile: Vector2i = rd["tile"] as Vector2i
		var node := HarvestNode.new()
		node.setup_resource(c_key, r_id, rtype, def)
		node.position = Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 12))
		node.harvested.connect(_on_node_harvested)
		entities.add_child(node)
		spawned.append(node)
		_harvest_nodes.append(node)

	# 2. ADD-04 Low-Tide Beach Loot
	for loot_entry in (data["loot"] as Array):
		var ld: Dictionary = loot_entry as Dictionary
		var l_id: String = str(ld["id"])
		var ltype: String = str(ld["type"])
		var def: Dictionary = ChunkManager.LOW_TIDE_LOOT_DEFS[ltype] as Dictionary
		var tile: Vector2i = ld["tile"] as Vector2i
		var opened: bool = SaveManager.is_loot_harvested(c_key, l_id)
		var node := HarvestNode.new()
		node.setup_low_tide_loot(c_key, l_id, def, opened)
		node.position = Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 12))
		node.set_tide_exposed(loot_exposed)
		node.harvested.connect(_on_node_harvested)
		entities.add_child(node)
		spawned.append(node)
		_harvest_nodes.append(node)

	# 3. M1-07 Ambient Coastal Wildlife
	for w_idx in range((data["wildlife"] as Array).size()):
		var wd: Dictionary = (data["wildlife"] as Array)[w_idx] as Dictionary
		var tile: Vector2i = wd["tile"] as Vector2i
		var critter := WildlifeAgent.new()
		critter.setup(str(wd["type"]), Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 8)), float(cx * 3 + w_idx))
		entities.add_child(critter)
		spawned.append(critter)

	# 4. M1-09 Swaying Nature Loops
	for nl_entry in (data["nature_loops"] as Array):
		var nd: Dictionary = nl_entry as Dictionary
		var tile: Vector2i = nd["tile"] as Vector2i
		var loop_sprite: AnimatedSprite2D = _make_nature_loop(str(nd["type"]))
		loop_sprite.position = Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 10))
		entities.add_child(loop_sprite)
		spawned.append(loop_sprite)


func _unload_chunk(cx: int) -> void:
	if _loaded_chunk_containers.has(cx):
		var nodes: Array = _loaded_chunk_containers[cx] as Array
		for n_var in nodes:
			var n: Node = n_var as Node
			if is_instance_valid(n):
				if n is HarvestNode:
					_harvest_nodes.erase(n as HarvestNode)
				n.queue_free()
		_loaded_chunk_containers.erase(cx)

	var start_x: int = cx * ChunkManager.CHUNK_TILES
	for x in range(start_x, start_x + ChunkManager.CHUNK_TILES):
		for y in range(MAP_H):
			var cell := Vector2i(x, y)
			water_layer.erase_cell(cell)
			ground_layer.erase_cell(cell)
			cliff_layer.erase_cell(cell)
			clutter_layer.erase_cell(cell)
	_chunk_water_cells.erase(cx)


func _refresh_all_chunk_tides() -> void:
	var surf_y: int = ChunkManager.get_shoreline_row(TimeManager.current_tide)
	var exposed: bool = ChunkManager.is_low_tide_loot_exposed(TimeManager.current_tide)
	for cx_var in _loaded_chunk_containers.keys():
		var cx: int = int(cx_var)
		_paint_chunk_terrain(cx, cx * ChunkManager.CHUNK_TILES, surf_y)
	for hn in _harvest_nodes:
		if is_instance_valid(hn):
			hn.set_tide_exposed(exposed)
	if _south_wall_shape != null:
		_south_wall_shape.position.y = float(surf_y * TILE_PX + 4)


func _paint_chunk_terrain(cx: int, start_x: int, surf_y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ChunkManager.hash_chunk_seed(SaveManager.world_seed, cx)
	var is_camp_chunk: bool = (cx == 1)

	var deep_cells: Array[Vector2i] = []
	var shallow_cells: Array[Vector2i] = []
	var surf_cells: Array[Vector2i] = []

	for y in range(MAP_H):
		for x in range(start_x, start_x + ChunkManager.CHUNK_TILES):
			var cell := Vector2i(x, y)
			water_layer.erase_cell(cell)
			cliff_layer.erase_cell(cell)

			# Water & surf bands (M0-01 seamless periodic atlas)
			if y >= surf_y + 3:
				water_layer.set_cell(cell, 0, Vector2i(0, 0))
				deep_cells.append(cell)
			elif y >= surf_y + 1:
				water_layer.set_cell(cell, 0, Vector2i(0, 1))
				shallow_cells.append(cell)
			elif y == surf_y:
				water_layer.set_cell(cell, 0, Vector2i(0, 2))
				surf_cells.append(cell)

			# Ground bands (M0-02)
			if y >= surf_y - 1 and y < surf_y:
				ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(0, 3), 5)) # wet sand
			elif y >= 13 and y < surf_y - 1:
				ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(0, 3), 0)) # dry sand
			elif y == 12:
				ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(8, 9), 0)) # grass-sand edge
			elif y <= 11:
				var roll: float = rng.randf()
				if roll < 0.08:
					ground_layer.set_cell(cell, 0, Vector2i(0, 2))
				elif roll < 0.14:
					ground_layer.set_cell(cell, 0, Vector2i(1, 2))
				elif roll < 0.19:
					ground_layer.set_cell(cell, 0, Vector2i(2, 2))
				elif roll < 0.25:
					ground_layer.set_cell(cell, 0, Vector2i(3, 2))
				else:
					ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(9, 11), 1))

			# North slate cliff plateau (with stone stairs on camp chunk x=19,20)
			if y <= 2:
				cliff_layer.set_cell(cell, 0, Vector2i(rng.randi_range(9, 11), 1))
			elif y == 3:
				if is_camp_chunk and (x == 19 or x == 20):
					cliff_layer.set_cell(cell, 0, Vector2i(4 + (x - 19), 5))
				else:
					cliff_layer.set_cell(cell, 0, Vector2i(4 + (abs(x) % 5), 3))
			elif y == 4:
				if is_camp_chunk and (x == 19 or x == 20):
					cliff_layer.set_cell(cell, 0, Vector2i(6 + (x - 19), 5))
				else:
					cliff_layer.set_cell(cell, 0, Vector2i(rng.randi_range(9, 11), 3))
			elif y == 5 and not (is_camp_chunk and (x == 19 or x == 20)):
				cliff_layer.set_cell(cell, 0, Vector2i(rng.randi_range(0, 3), 4))

	if is_camp_chunk:
		# Winding stone path & organic scalloped grass-to-dirt campfire clearing
		for py in range(5, 8):
			ground_layer.set_cell(Vector2i(19, py), 0, Vector2i(10, 2) if py % 2 == 0 else Vector2i(5, 2))
			ground_layer.set_cell(Vector2i(20, py), 0, Vector2i(11, 2) if py % 2 == 1 else Vector2i(9, 2))
		for py in range(11, 13):
			ground_layer.set_cell(Vector2i(19, py), 0, Vector2i(10, 2) if py == 12 else Vector2i(5, 2))
			ground_layer.set_cell(Vector2i(20, py), 0, Vector2i(11, 2) if py == 11 else Vector2i(9, 2))

		ground_layer.set_cell(Vector2i(17, 7), 0, Vector2i(4, 6))
		for gx in range(18, 23):
			ground_layer.set_cell(Vector2i(gx, 7), 0, Vector2i(9, 2) if (gx == 19 or gx == 20) else Vector2i(0, 6))
		ground_layer.set_cell(Vector2i(23, 7), 0, Vector2i(5, 6))

		for gy in range(8, 11):
			ground_layer.set_cell(Vector2i(17, gy), 0, Vector2i(2, 6))
			for gx in range(18, 23):
				ground_layer.set_cell(Vector2i(gx, gy), 0, Vector2i(9, 2))
			ground_layer.set_cell(Vector2i(23, gy), 0, Vector2i(3, 6))

		ground_layer.set_cell(Vector2i(17, 11), 0, Vector2i(6, 6))
		for gx in range(18, 23):
			ground_layer.set_cell(Vector2i(gx, 11), 0, Vector2i(9, 2) if (gx == 19 or gx == 20) else Vector2i(1, 6))
		ground_layer.set_cell(Vector2i(23, 11), 0, Vector2i(7, 6))

		ground_layer.set_cell(Vector2i(18, 10), 0, Vector2i(0, 3))
		ground_layer.set_cell(Vector2i(22, 10), 0, Vector2i(1, 3))

	# Coastal clutter (M0-03)
	for _i in range(6):
		var sx: int = rng.randi_range(start_x + 1, start_x + ChunkManager.CHUNK_TILES - 2)
		var sy: int = rng.randi_range(13, maxi(13, surf_y - 2))
		if is_camp_chunk and sx >= 18 and sx <= 21:
			continue
		clutter_layer.set_cell(Vector2i(sx, sy), [0, 1, 2, 6][rng.randi_range(0, 3)], Vector2i.ZERO)
	for _i in range(8):
		var mx: int = rng.randi_range(start_x + 1, start_x + ChunkManager.CHUNK_TILES - 2)
		var my: int = rng.randi_range(6, 11)
		if is_camp_chunk and mx >= 17 and mx <= 23 and my >= 7 and my <= 11:
			continue
		clutter_layer.set_cell(Vector2i(mx, my), [3, 4, 5, 7, 8][rng.randi_range(0, 4)], Vector2i.ZERO)

	_chunk_water_cells[cx] = {"deep": deep_cells, "shallow": shallow_cells, "surf": surf_cells}


func _make_nature_loop(loop_type: String) -> AnimatedSprite2D:
	var spr := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.add_animation(&"loop")
	frames.set_animation_loop(&"loop", true)
	var row: int = 0
	var fps: float = 3.2
	match loop_type:
		"sway_pine":
			row = 0
			fps = 2.6
			spr.offset = Vector2(0, -16)
		"rustle_bush":
			row = 1
			fps = 3.0
			spr.offset = Vector2(0, -14)
		"tide_pool":
			row = 2
			fps = 2.8
			spr.offset = Vector2(0, -10)
			spr.z_index = -1
		_:
			row = 3
			fps = 4.0
			spr.offset = Vector2(0, -14)
			spr.z_index = -1
	frames.set_animation_speed(&"loop", fps)
	for c in range(4):
		var tex: Texture2D = load("res://assets/art_sliced/props/m1_09/r%d_c%d.png" % [row, c]) as Texture2D
		if tex != null:
			frames.add_frame(&"loop", tex)
	spr.sprite_frames = frames
	spr.play(&"loop")
	return spr


func _apply_lighting() -> void:
	world_modulate.color = TimeManager.get_ambient_color()
	vignette_rect.modulate.a = TimeManager.get_vignette_alpha()

	var sb_alpha: float = TimeManager.get_sunbeam_alpha()
	sunbeams_group.visible = sb_alpha > 0.01
	if sunbeams_group.visible:
		for child in sunbeams_group.get_children():
			var s: Sprite2D = child as Sprite2D
			if s != null:
				s.modulate.a = sb_alpha

	var ff_int: float = TimeManager.get_firefly_intensity()
	fireflies.emitting = ff_int > 0.08
	fireflies.modulate.a = ff_int

	var is_wet: bool = TimeManager.is_wet_weather()
	storm_rain.emitting = is_wet
	storm_embers.emitting = TimeManager.crimson_tide_active
	coastal_mist.emitting = (TimeManager.current_weather == TimeManager.WeatherState.FOG or TimeManager.current_phase == TimeManager.Phase.DAWN)
	pine_needles.emitting = (TimeManager.current_phase == TimeManager.Phase.DAY and not is_wet)


func _animate_water(delta: float) -> void:
	_water_anim_timer += delta
	if _water_anim_timer < 0.45:
		return
	_water_anim_timer = 0.0
	_water_frame_idx = (_water_frame_idx + 1) % WATER_SEQ.size()
	var col: int = WATER_SEQ[_water_frame_idx]
	for data_var in _chunk_water_cells.values():
		var d: Dictionary = data_var as Dictionary
		for cell in (d["deep"] as Array):
			water_layer.set_cell(cell as Vector2i, 0, Vector2i(col, 0))
		for cell in (d["shallow"] as Array):
			water_layer.set_cell(cell as Vector2i, 0, Vector2i(col, 1))
		for cell in (d["surf"] as Array):
			water_layer.set_cell(cell as Vector2i, 0, Vector2i(col, 2))


func _animate_sunbeams(delta: float) -> void:
	if not sunbeams_group.visible:
		return
	_sunbeam_time += delta
	var children: Array[Node] = sunbeams_group.get_children()
	for i in range(children.size()):
		var s: Sprite2D = children[i] as Sprite2D
		if s != null and i < _sunbeam_base_xs.size():
			s.position.x = _sunbeam_base_xs[i] + sin(_sunbeam_time * 0.42 + float(i) * 1.9) * 8.0


func _setup_tilesets() -> void:
	var water_ts := TileSet.new()
	water_ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	var water_src := TileSetAtlasSource.new()
	water_src.texture = load(ATLAS_WATER_PATH) as Texture2D
	water_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for y in range(3):
		for x in range(3):
			water_src.create_tile(Vector2i(x, y))
	water_ts.add_source(water_src, 0)
	water_layer.tile_set = water_ts

	var ground_ts := TileSet.new()
	ground_ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	var ground_src := TileSetAtlasSource.new()
	ground_src.texture = load(ATLAS_GROUND_PATH) as Texture2D
	ground_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for y in range(7):
		for x in range(12):
			ground_src.create_tile(Vector2i(x, y))
	ground_ts.add_source(ground_src, 0)
	ground_layer.tile_set = ground_ts
	cliff_layer.tile_set = ground_ts

	var clutter_ts := TileSet.new()
	clutter_ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	var src_id: int = 0
	for r in range(3):
		for c in range(3):
			var c_tex: Texture2D = load("res://assets/art_sliced/props/m0_03/r%d_c%d.png" % [r, c]) as Texture2D
			if c_tex == null:
				continue
			var c_src := TileSetAtlasSource.new()
			c_src.texture = c_tex
			c_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
			c_src.create_tile(Vector2i(0, 0))
			clutter_ts.add_source(c_src, src_id)
			src_id += 1
	clutter_layer.tile_set = clutter_ts


func _populate_camp_props() -> void:
	var redwood_0: Texture2D = load("res://assets/art_sliced/props/m0_04/r0_c0.png") as Texture2D
	var redwood_1: Texture2D = load("res://assets/art_sliced/props/m0_04/r0_c1.png") as Texture2D
	var shadow_lg: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
	var shadow_md: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_md.png") as Texture2D
	var shadow_sm: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D

	var tree_spots: Array[Array] = [
		[Vector2(142, 48), 1, 1.0],
		[Vector2(226, 46), 0, 0.96],
		[Vector2(416, 48), 1, 1.02],
		[Vector2(488, 52), 0, 1.08],
		[Vector2(128, 134), 1, 0.95],
		[Vector2(512, 140), 0, 1.06],
		[Vector2(194, 118), 1, 0.92],
		[Vector2(448, 116), 0, 0.95],
	]
	for t in tree_spots:
		_spawn_prop(redwood_0 if int(t[1]) == 0 else redwood_1, shadow_lg, t[0] as Vector2, Vector2(0, -40), float(t[2]), true, 6.0)

	var boulder: Texture2D = load("res://assets/art_sliced/props/m0_05/r0_c0.png") as Texture2D
	var fern: Texture2D = load("res://assets/art_sliced/props/m0_05/r0_c1.png") as Texture2D
	var shrub: Texture2D = load("res://assets/art_sliced/props/m0_05/r1_c0.png") as Texture2D
	var log_tex: Texture2D = load("res://assets/art_sliced/props/m0_05/r1_c1.png") as Texture2D

	var small_props: Array[Array] = [
		[boulder, shadow_md, Vector2(252, 112), 0.85, true, 8.0],
		[boulder, shadow_md, Vector2(404, 118), 0.9, true, 9.0],
		[log_tex, shadow_md, Vector2(262, 196), 1.0, true, 6.0],
		[log_tex, shadow_md, Vector2(394, 190), 0.95, true, 6.0],
		[shrub, shadow_sm, Vector2(166, 150), 0.95, false, 0.0],
		[shrub, shadow_sm, Vector2(462, 156), 1.0, false, 0.0],
		[fern, shadow_sm, Vector2(226, 162), 0.78, false, 0.0],
		[fern, shadow_sm, Vector2(414, 152), 0.82, false, 0.0],
	]
	for p in small_props:
		_spawn_prop(p[0] as Texture2D, p[1] as Texture2D, p[2] as Vector2, Vector2(0, -16), float(p[3]), bool(p[4]), float(p[5]))


func _spawn_prop(tex: Texture2D, shadow_tex: Texture2D, pos: Vector2, offset: Vector2, sc: float, solid: bool, col_radius: float) -> void:
	var body: Node2D
	if solid:
		var sb := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = col_radius
		col.shape = circle
		col.position = Vector2(0, -2)
		sb.add_child(col)
		body = sb
	else:
		body = Node2D.new()
	body.position = pos

	var sh := Sprite2D.new()
	sh.texture = shadow_tex
	sh.modulate = Color(1, 1, 1, 0.56)
	sh.position = Vector2(0, -1)
	sh.scale = Vector2.ONE * sc
	sh.z_index = -1
	body.add_child(sh)

	var spr := Sprite2D.new()
	spr.texture = tex
	spr.offset = offset
	spr.scale = Vector2.ONE * sc
	body.add_child(spr)

	entities.add_child(body)


func _setup_bounds() -> void:
	var bounds := StaticBody2D.new()
	bounds.name = "WorldBounds"
	add_child(bounds)
	var surf_y: int = ChunkManager.get_shoreline_row(TimeManager.current_tide)

	_south_wall_shape = CollisionShape2D.new()
	var south_rect := RectangleShape2D.new()
	south_rect.size = Vector2(20000.0, 16.0)
	_south_wall_shape.shape = south_rect
	_south_wall_shape.position = Vector2(320.0, float(surf_y * TILE_PX + 4))
	bounds.add_child(_south_wall_shape)

	var north_wall := CollisionShape2D.new()
	var north_rect := RectangleShape2D.new()
	north_rect.size = Vector2(20000.0, 16.0)
	north_wall.shape = north_rect
	north_wall.position = Vector2(320.0, 82.0)
	bounds.add_child(north_wall)


func _setup_sunbeams() -> void:
	_sunbeam_base_xs.clear()
	for child in sunbeams_group.get_children():
		var s: Sprite2D = child as Sprite2D
		if s != null:
			_sunbeam_base_xs.append(s.position.x)


func _try_harvest_nearest() -> bool:
	var best: HarvestNode = null
	var best_dist: float = 42.0
	for hn in _harvest_nodes:
		if not is_instance_valid(hn) or hn.already_harvested or not hn.visible:
			continue
		var d: float = survivor.global_position.distance_to(hn.global_position)
		if d < best_dist:
			best_dist = d
			best = hn
	if best != null:
		var finished: bool = best.interact()
		if not finished:
			hud.call("show_toast", "Hit %s (%d left)" % [best.display_name, best.hits_left])
		return true
	return false


func _on_node_harvested(item_id: String, qty: int, display_name: String) -> void:
	hud.call("show_toast", "+%d %s (%s)" % [qty, item_id.capitalize(), display_name])


func _on_survivor_action(action_name: String) -> void:
	match action_name:
		"interact", "attack":
			if not _try_harvest_nearest():
				hud.call("show_toast", "Move near trees, ore, bushes, or tide loot." if action_name == "interact" else "M1 gathering active! Combat unlocks in M3.")
		"rest":
			if survivor.global_position.distance_to(HEARTH_POS) <= 78.0:
				var hrs: int = TimeManager.rest_fast_forward(6.0)
				hud.call("show_toast", "Rested %d hours until 06:00 Dawn." % hrs)
			else:
				hud.call("show_toast", "Move closer to the campfire hearth to rest.")
		"build":
			hud.call("show_toast", "Base building unlocks in Milestone 2.")
		"inventory":
			var w: int = SaveManager.get_item_count("wood")
			var s: int = SaveManager.get_item_count("stone")
			var b: int = SaveManager.get_item_count("berries")
			var o: int = SaveManager.get_item_count("ore")
			var p: int = SaveManager.get_item_count("pearl")
			hud.call("show_toast", "Bag: Wood %d · Stone %d · Berry %d · Ore %d · Pearl %d" % [w, s, b, o, p])
		"map":
			hud.call("show_toast", "Parchment map unlocks in Milestone 4.")

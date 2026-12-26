extends Node2D

## Milestone 0 Playable Coastal Vertical Slice.
## Builds stacked 16x16 TileMapLayer bands, Y-sorted redwoods/boulders/ferns/hearth/lanterns,
## canopy sunbeams, night fireflies, Crimson Tide storm particles, and single CanvasModulate.

const MAP_W: int = 40
const MAP_H: int = 24
const TILE_PX: int = 16

const ATLAS_WATER_PATH: String = "res://assets/art_sliced/terrain/m0_01_tiles/m0_01_seamless_atlas.png"
const ATLAS_GROUND_PATH: String = "res://assets/art_sliced/terrain/m0_02_atlas.png"

const HEARTH_POS: Vector2 = Vector2(320.0, 152.0)

@onready var water_layer: TileMapLayer = $WaterLayer
@onready var ground_layer: TileMapLayer = $GroundLayer
@onready var cliff_layer: TileMapLayer = $CliffLayer
@onready var clutter_layer: TileMapLayer = $ClutterLayer
@onready var entities: Node2D = $Entities
@onready var survivor: CharacterBody2D = $Entities/Survivor
@onready var hearth: StaticBody2D = $Entities/CampfireHearth
@onready var sunbeams_group: Node2D = $Sunbeams
@onready var fireflies: CPUParticles2D = $Atmosphere/Fireflies
@onready var storm_rain: CPUParticles2D = $Atmosphere/StormRain
@onready var storm_embers: CPUParticles2D = $Atmosphere/StormEmbers
@onready var world_modulate: CanvasModulate = $WorldModulate
@onready var camera: Camera2D = $Entities/Survivor/Camera2D
@onready var hud: CanvasLayer = $CoastalHUD

var _water_anim_timer: float = 0.0
var _water_frame_idx: int = 0
const WATER_SEQ: Array[int] = [0, 1, 2, 1]
var _surf_cells: Array[Vector2i] = []
var _shallow_cells: Array[Vector2i] = []
var _deep_cells: Array[Vector2i] = []
var _sunbeam_base_xs: Array[float] = []
var _sunbeam_time: float = 0.0


func _ready() -> void:
	_setup_tilesets()
	_populate_map()
	_populate_props()
	_setup_bounds()
	_setup_sunbeams()

	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = MAP_W * TILE_PX
	camera.limit_bottom = MAP_H * TILE_PX

	survivor.global_position = Vector2(320.0, 188.0)
	hearth.global_position = HEARTH_POS
	survivor.action_triggered.connect(_on_survivor_action)

	hud.call("bind_world", survivor, hearth)
	_apply_lighting()


func _process(delta: float) -> void:
	_apply_lighting()
	_animate_water(delta)
	_animate_sunbeams(delta)


func _apply_lighting() -> void:
	world_modulate.color = TimeManager.get_ambient_color()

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

	var is_storm: bool = TimeManager.crimson_tide_active or TimeManager.current_weather == TimeManager.WeatherState.STORM
	storm_rain.emitting = is_storm
	storm_embers.emitting = TimeManager.crimson_tide_active


func _animate_water(delta: float) -> void:
	_water_anim_timer += delta
	if _water_anim_timer < 0.45:
		return
	_water_anim_timer = 0.0
	_water_frame_idx = (_water_frame_idx + 1) % WATER_SEQ.size()
	var col: int = WATER_SEQ[_water_frame_idx]
	for cell in _deep_cells:
		water_layer.set_cell(cell, 0, Vector2i(col, 0))
	for cell in _shallow_cells:
		water_layer.set_cell(cell, 0, Vector2i(col, 1))
	for cell in _surf_cells:
		water_layer.set_cell(cell, 0, Vector2i(col, 2))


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

	# Clutter layer uses individual M0-03 sliced sprites as separate TileSetAtlasSources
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


func _populate_map() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4082026

	for y in range(MAP_H):
		for x in range(MAP_W):
			var cell := Vector2i(x, y)
			var surf_y: int = 16
			var cliff_bot_y: int = 4

			# Animated ocean & surf bands (M0-01) — seamless horizontal Pacific shoreline
			if y >= surf_y + 3:
				water_layer.set_cell(cell, 0, Vector2i(0, 0))
				_deep_cells.append(cell)
			elif y >= surf_y + 1:
				water_layer.set_cell(cell, 0, Vector2i(0, 1))
				_shallow_cells.append(cell)
			elif y == surf_y:
				water_layer.set_cell(cell, 0, Vector2i(0, 2))
				_surf_cells.append(cell)

			# Ground bands (M0-02)
			if y == surf_y - 1:
				# Wet beach sand strip cleanly meeting surf foam
				ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(0, 3), 5))
			elif y >= 13 and y < surf_y - 1:
				# Cohesive wavy dry beach sand (no checkerboard!)
				ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(0, 3), 0))
			elif y == 12:
				# Organic meadow-to-sand transition
				ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(8, 9), 0))
			elif y <= 11:
				# Lush meadow grass with wildflower accents
				var roll: float = rng.randf()
				if roll < 0.08:
					ground_layer.set_cell(cell, 0, Vector2i(0, 2)) # white daisies
				elif roll < 0.14:
					ground_layer.set_cell(cell, 0, Vector2i(1, 2)) # yellow flowers
				elif roll < 0.19:
					ground_layer.set_cell(cell, 0, Vector2i(2, 2)) # purple lupines
				elif roll < 0.25:
					ground_layer.set_cell(cell, 0, Vector2i(3, 2)) # leafy patch
				else:
					ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(9, 11), 1))

			# Slate cliff plateau along North edge with stone stairs at center (cols 19-20)
			if y <= 2:
				cliff_layer.set_cell(cell, 0, Vector2i(rng.randi_range(9, 11), 1))
			elif y == 3:
				if x == 19 or x == 20:
					cliff_layer.set_cell(cell, 0, Vector2i(4 + (x - 19), 5)) # upper stairs
				else:
					cliff_layer.set_cell(cell, 0, Vector2i(4 + (x % 5), 3)) # grass cliff top edge
			elif y == cliff_bot_y:
				if x == 19 or x == 20:
					cliff_layer.set_cell(cell, 0, Vector2i(6 + (x - 19), 5)) # lower stairs
				else:
					cliff_layer.set_cell(cell, 0, Vector2i(rng.randi_range(9, 11), 3)) # slate cliff mid-wall
			elif y == 5 and (x < 19 or x > 20):
				cliff_layer.set_cell(cell, 0, Vector2i(rng.randi_range(0, 3), 4)) # lower rock wall accent

	# Winding dirt path & stepping stones from beach -> campfire -> stone stairs
	for py in range(5, 8):
		ground_layer.set_cell(Vector2i(19, py), 0, Vector2i(10, 2) if py % 2 == 0 else Vector2i(5, 2))
		ground_layer.set_cell(Vector2i(20, py), 0, Vector2i(11, 2) if py % 2 == 1 else Vector2i(9, 2))
	for py in range(11, 13):
		ground_layer.set_cell(Vector2i(19, py), 0, Vector2i(10, 2) if py == 12 else Vector2i(5, 2))
		ground_layer.set_cell(Vector2i(20, py), 0, Vector2i(11, 2) if py == 11 else Vector2i(9, 2))

	# Organic grass-to-dirt rounded clearing around campfire hearth (cols 17..23, rows 7..11)
	# Row 6 border atlas coords: 0=N, 1=S, 2=W, 3=E, 4=NW, 5=NE, 6=SW, 7=SE
	ground_layer.set_cell(Vector2i(17, 7), 0, Vector2i(4, 6))
	for cx in range(18, 23):
		if cx == 19 or cx == 20:
			ground_layer.set_cell(Vector2i(cx, 7), 0, Vector2i(9, 2)) # open north entry to stairs
		else:
			ground_layer.set_cell(Vector2i(cx, 7), 0, Vector2i(0, 6))
	ground_layer.set_cell(Vector2i(23, 7), 0, Vector2i(5, 6))

	for cy in range(8, 11):
		ground_layer.set_cell(Vector2i(17, cy), 0, Vector2i(2, 6))
		for cx in range(18, 23):
			ground_layer.set_cell(Vector2i(cx, cy), 0, Vector2i(9, 2))
		ground_layer.set_cell(Vector2i(23, cy), 0, Vector2i(3, 6))

	ground_layer.set_cell(Vector2i(17, 11), 0, Vector2i(6, 6))
	for cx in range(18, 23):
		if cx == 19 or cx == 20:
			ground_layer.set_cell(Vector2i(cx, 11), 0, Vector2i(9, 2)) # open south path to beach
		else:
			ground_layer.set_cell(Vector2i(cx, 11), 0, Vector2i(1, 6))
	ground_layer.set_cell(Vector2i(23, 11), 0, Vector2i(7, 6))

	# Subtle stepping stones leading to lanterns
	ground_layer.set_cell(Vector2i(18, 10), 0, Vector2i(0, 3))
	ground_layer.set_cell(Vector2i(22, 10), 0, Vector2i(1, 3))

	# Coastal clutter (M0-03: 0=shells, 1=driftwood, 2=pebbles, 3=grass tuft, 4=white flowers, 5=lupines, 6=seaweed, 7=mossy stone, 8=pine litter)
	for _i in range(24):
		var sx: int = rng.randi_range(2, MAP_W - 3)
		var sy: int = rng.randi_range(13, 14)
		if sx >= 18 and sx <= 21:
			continue
		var s_pick: int = [0, 1, 2, 6][rng.randi_range(0, 3)]
		clutter_layer.set_cell(Vector2i(sx, sy), s_pick, Vector2i.ZERO)
	for _i in range(32):
		var mx: int = rng.randi_range(2, MAP_W - 3)
		var my: int = rng.randi_range(6, 11)
		if (mx >= 17 and mx <= 23 and my >= 8 and my <= 11):
			continue
		var m_pick: int = [3, 4, 5, 7, 8][rng.randi_range(0, 4)]
		clutter_layer.set_cell(Vector2i(mx, my), m_pick, Vector2i.ZERO)


func _populate_props() -> void:
	var redwood_0: Texture2D = load("res://assets/art_sliced/props/m0_04/r0_c0.png") as Texture2D
	var redwood_1: Texture2D = load("res://assets/art_sliced/props/m0_04/r0_c1.png") as Texture2D
	var shadow_lg: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
	var shadow_md: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_md.png") as Texture2D
	var shadow_sm: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D

	var tree_spots: Array[Array] = [
		[Vector2(76, 54), 0, 1.05],
		[Vector2(142, 48), 1, 1.0],
		[Vector2(226, 46), 0, 0.96],
		[Vector2(416, 48), 1, 1.02],
		[Vector2(488, 52), 0, 1.08],
		[Vector2(564, 56), 1, 0.98],
		[Vector2(66, 152), 0, 1.1],
		[Vector2(128, 134), 1, 0.95],
		[Vector2(512, 140), 0, 1.06],
		[Vector2(578, 162), 1, 1.0],
		[Vector2(194, 118), 1, 0.92],
		[Vector2(448, 116), 0, 0.95],
	]
	for t in tree_spots:
		var pos: Vector2 = t[0] as Vector2
		var variant: int = int(t[1])
		var sc: float = float(t[2])
		_spawn_prop(redwood_0 if variant == 0 else redwood_1, shadow_lg, pos, Vector2(0, -40), sc, true, 6.0)

	var boulder: Texture2D = load("res://assets/art_sliced/props/m0_05/r0_c0.png") as Texture2D
	var fern: Texture2D = load("res://assets/art_sliced/props/m0_05/r0_c1.png") as Texture2D
	var shrub: Texture2D = load("res://assets/art_sliced/props/m0_05/r1_c0.png") as Texture2D
	var log_tex: Texture2D = load("res://assets/art_sliced/props/m0_05/r1_c1.png") as Texture2D

	var small_props: Array[Array] = [
		[boulder, shadow_md, Vector2(106, 194), 1.0, true, 10.0],
		[boulder, shadow_md, Vector2(534, 196), 0.95, true, 9.0],
		[boulder, shadow_md, Vector2(252, 112), 0.85, true, 8.0],
		[boulder, shadow_md, Vector2(404, 118), 0.9, true, 9.0],
		[log_tex, shadow_md, Vector2(264, 196), 1.0, true, 6.0],
		[log_tex, shadow_md, Vector2(394, 190), 0.95, true, 6.0],
		[shrub, shadow_sm, Vector2(166, 150), 0.95, false, 0.0],
		[shrub, shadow_sm, Vector2(462, 156), 1.0, false, 0.0],
		[shrub, shadow_sm, Vector2(92, 172), 0.9, false, 0.0],
		[fern, shadow_sm, Vector2(148, 174), 0.85, false, 0.0],
		[fern, shadow_sm, Vector2(226, 162), 0.78, false, 0.0],
		[fern, shadow_sm, Vector2(414, 152), 0.82, false, 0.0],
		[fern, shadow_sm, Vector2(492, 176), 0.86, false, 0.0],
		[fern, shadow_sm, Vector2(560, 186), 0.8, false, 0.0],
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
	sh.modulate = Color(1, 1, 1, 0.62)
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
	var walls: Array[Array] = [
		[Vector2(320, 276), Vector2(640, 16)],  # Ocean surf south limit
		[Vector2(320, 82), Vector2(260, 16)],   # Cliff west
		[Vector2(320, 82), Vector2(0, 0)],
		[Vector2(148, 86), Vector2(296, 16)],   # Left cliff wall
		[Vector2(492, 86), Vector2(296, 16)],   # Right cliff wall
		[Vector2(320, 10), Vector2(640, 20)],   # Top edge
		[Vector2(8, 192), Vector2(16, 384)],    # West edge
		[Vector2(632, 192), Vector2(16, 384)],  # East edge
	]
	for w in walls:
		var sz: Vector2 = w[1] as Vector2
		if sz == Vector2.ZERO:
			continue
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = sz
		cs.shape = rect
		cs.position = w[0] as Vector2
		bounds.add_child(cs)


func _setup_sunbeams() -> void:
	_sunbeam_base_xs.clear()
	for child in sunbeams_group.get_children():
		var s: Sprite2D = child as Sprite2D
		if s != null:
			_sunbeam_base_xs.append(s.position.x)


func _on_survivor_action(action_name: String) -> void:
	match action_name:
		"rest":
			if survivor.global_position.distance_to(HEARTH_POS) <= 72.0:
				var hrs: int = TimeManager.rest_fast_forward(6.0)
				hud.call("show_toast", "Rested %d hours until 06:00 Dawn." % hrs)
			else:
				hud.call("show_toast", "Move closer to the campfire hearth to rest.")
		"attack":
			hud.call("show_toast", "M0 slice: combat unlocks in Milestone 3.")
		"interact":
			hud.call("show_toast", "Gathering unlocks in Milestone 1.")
		"build":
			hud.call("show_toast", "Base building unlocks in Milestone 2.")
		"inventory":
			hud.call("show_toast", "Inventory unlocks in Milestone 2.")
		"map":
			hud.call("show_toast", "Parchment map unlocks in Milestone 4.")

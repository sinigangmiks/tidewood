extends Node

## Natural Audio & BGM Engine for Tidewood v1.0.0.
## Streams real QOA-compressed WAV assets from audio/bgm/, audio/ambience/, and audio/sfx/
## across Music, Ambience, and SFX buses with smooth BGM crossfading, proximity/biome
## ambience blending, multi-variation footsteps, and 12 natural UX micro-SFX.
## Safely skips playback under headless Dummy driver so CI has zero audio leaks.

const BGM_PATHS: Dictionary = {
	"menu": "res://audio/bgm/bgm_main_menu_loop.wav",
	"day": "res://audio/bgm/bgm_day_coast_loop.wav",
	"night": "res://audio/bgm/bgm_night_camp_loop.wav",
	"boss": "res://audio/bgm/bgm_crimson_boss_loop.wav",
}

const AMB_PATHS: Dictionary = {
	"surf": "res://audio/ambience/amb_ocean_surf_loop.wav",
	"fire": "res://audio/ambience/amb_campfire_hearth_loop.wav",
	"rain": "res://audio/ambience/amb_coastal_rain_loop.wav",
	"wind": "res://audio/ambience/amb_redwood_wind_loop.wav",
	"crickets": "res://audio/ambience/amb_night_crickets_coast_loop.wav",
	"cave": "res://audio/ambience/amb_sea_cave_grotto_loop.wav",
	"creek": "res://audio/ambience/amb_river_creek_loop.wav",
}

const SFX_PATHS: Dictionary = {
	# UI & UX
	"ui_tap": "res://audio/sfx/ui/ui_wood_tap.wav",
	"ui_back": "res://audio/sfx/ui/ui_wood_back.wav",
	"ui_page": "res://audio/sfx/ux/ux_page_flip.wav",
	"ui_slider": "res://audio/sfx/ux/ux_slider_tick.wav",
	"ui_toggle_on": "res://audio/sfx/ux/ux_toggle_on.wav",
	"ui_toggle_off": "res://audio/sfx/ux/ux_toggle_off.wav",
	"ui_radial": "res://audio/sfx/ux/ux_radial_hover.wav",
	"ui_pin": "res://audio/sfx/ux/ux_map_pin_drop.wav",
	"ui_toast": "res://audio/sfx/ux/ux_toast_chime.wav",
	"ui_parchment": "res://audio/sfx/ui/ui_parchment_open.wav",
	"ui_coin": "res://audio/sfx/ui/ui_coin_pickup.wav",
	"ui_loot": "res://audio/sfx/ui/ui_loot_pickup.wav",
	"dawn": "res://audio/sfx/ui/ui_dawn_chime.wav",
	"teleport": "res://audio/sfx/ui/ui_waystone_teleport.wav",
	"shrine": "res://audio/sfx/ux/ux_shrine_blessing.wav",
	"victory": "res://audio/sfx/ux/ux_victory_horn_fanfare.wav",
	"hearth_ignite": "res://audio/sfx/ux/ux_hearth_ignite.wav",
	"oar_dip": "res://audio/sfx/ux/ux_boat_oar_dip.wav",
	"purr": "res://audio/sfx/ux/ux_pet_purr_loop.wav",
	# World & Crafting
	"build_snap": "res://audio/sfx/world/build_wood_snap.wav",
	"build_stone": "res://audio/sfx/world/build_stone_place.wav",
	"wood_hit": "res://audio/sfx/world/chop_wood_01.wav",
	"wood_hit_2": "res://audio/sfx/world/chop_wood_02.wav",
	"wood_hit_3": "res://audio/sfx/world/chop_wood_03.wav",
	"stone_hit": "res://audio/sfx/world/mine_stone_01.wav",
	"stone_hit_2": "res://audio/sfx/world/mine_stone_02.wav",
	"stone_hit_3": "res://audio/sfx/world/mine_stone_03.wav",
	"gate": "res://audio/sfx/world/gate_wood_open.wav",
	"gate_close": "res://audio/sfx/world/gate_wood_close.wav",
	"chest_open": "res://audio/sfx/world/chest_open.wav",
	"craft": "res://audio/sfx/world/craft_anvil_forge.wav",
	"cook": "res://audio/sfx/world/craft_cooking_sizzle.wav",
	"repair": "res://audio/sfx/world/repair_hammer_spark.wav",
	"fish_cast": "res://audio/sfx/world/fish_cast_plop.wav",
	"fish_catch": "res://audio/sfx/world/fish_catch_splash.wav",
	"berries": "res://audio/sfx/world/harvest_foliage_berries.wav",
	# Combat
	"sword_1": "res://audio/sfx/combat/sword_swing_01.wav",
	"sword_2": "res://audio/sfx/combat/sword_swing_02.wav",
	"bow": "res://audio/sfx/combat/bow_release.wav",
	"hit_flesh": "res://audio/sfx/combat/hit_impact_flesh.wav",
	"parry": "res://audio/sfx/combat/shield_parry.wav",
	"dodge": "res://audio/sfx/combat/dodge_roll_whoosh.wav",
	"magic": "res://audio/sfx/combat/magic_relic_surge.wav",
	"thunder": "res://audio/sfx/combat/lightning_strike_thunder.wav",
	"boss_roar": "res://audio/sfx/combat/boss_roar.wav",
	"explosion": "res://audio/sfx/combat/barrel_explosion.wav",
	"ballista": "res://audio/sfx/combat/ballista_fire.wav",
	"beast_growl": "res://audio/sfx/combat/beast_growl.wav",
	# Life & Pets
	"cat_chirp": "res://audio/sfx/life/pet_cat_chirp.wav",
	"dog_woof": "res://audio/sfx/life/pet_dog_woof.wav",
	"whistle": "res://audio/sfx/life/pet_whistle.wav",
	"eat": "res://audio/sfx/life/eat_crunch.wav",
	"drink": "res://audio/sfx/life/drink_potion_glug.wav",
	"seagull": "res://audio/sfx/life/wildlife_seagull.wav",
}

const FOOTSTEP_PATHS: Dictionary = {
	"sand": ["res://audio/sfx/footsteps/step_sand_01.wav", "res://audio/sfx/footsteps/step_sand_02.wav", "res://audio/sfx/footsteps/step_sand_03.wav"],
	"grass": ["res://audio/sfx/footsteps/step_grass_01.wav", "res://audio/sfx/footsteps/step_grass_02.wav", "res://audio/sfx/footsteps/step_grass_03.wav"],
	"wood": ["res://audio/sfx/footsteps/step_wood_01.wav", "res://audio/sfx/footsteps/step_wood_02.wav", "res://audio/sfx/footsteps/step_wood_03.wav"],
	"water": ["res://audio/sfx/footsteps/step_water_01.wav", "res://audio/sfx/footsteps/step_water_02.wav", "res://audio/sfx/footsteps/step_water_03.wav"],
}

var _bgm_a: AudioStreamPlayer = null
var _bgm_b: AudioStreamPlayer = null
var _active_bgm_key: String = ""
var _using_bgm_a: bool = true
var _amb_players: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _stream_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _is_headless: bool = false
var _ambience_running: bool = false


func _ready() -> void:
	_rng.seed = 20261001
	_is_headless = (DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy")

	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.name = "BGM_A"
	_bgm_a.bus = &"Music"
	_bgm_a.volume_db = -10.0
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.name = "BGM_B"
	_bgm_b.bus = &"Music"
	_bgm_b.volume_db = -60.0
	add_child(_bgm_b)

	for key in AMB_PATHS.keys():
		var p := AudioStreamPlayer.new()
		p.name = "Amb_%s" % str(key)
		p.bus = &"Ambience"
		p.volume_db = -60.0
		add_child(p)
		_amb_players[str(key)] = p

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.name = "SFX_%d" % i
		p.bus = &"SFX"
		add_child(p)
		_sfx_pool.append(p)

	TimeManager.phase_changed.connect(_on_phase_changed)


func _exit_tree() -> void:
	if TimeManager.phase_changed.is_connected(_on_phase_changed):
		TimeManager.phase_changed.disconnect(_on_phase_changed)
	stop_ambience()
	for bp in [_bgm_a, _bgm_b]:
		if bp != null and is_instance_valid(bp):
			bp.stop()
			bp.stream = null
	for p_var in _amb_players.values():
		var p: AudioStreamPlayer = p_var as AudioStreamPlayer
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_amb_players.clear()
	for sp in _sfx_pool:
		if is_instance_valid(sp):
			sp.stop()
			sp.stream = null
	_sfx_pool.clear()
	_stream_cache.clear()


func _process(delta: float) -> void:
	if _is_headless:
		return
	var fade_in: AudioStreamPlayer = _bgm_a if _using_bgm_a else _bgm_b
	var fade_out: AudioStreamPlayer = _bgm_b if _using_bgm_a else _bgm_a
	if fade_in != null and fade_in.playing:
		fade_in.volume_db = lerpf(fade_in.volume_db, -11.0, minf(1.0, delta * 2.5))
	if fade_out != null and fade_out.playing:
		fade_out.volume_db = lerpf(fade_out.volume_db, -58.0, minf(1.0, delta * 2.5))
		if fade_out.volume_db <= -55.0:
			fade_out.stop()


func _get_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path] as AudioStream
	if not ResourceLoader.exists(path):
		return null
	var st: AudioStream = load(path) as AudioStream
	if st != null:
		_stream_cache[path] = st
	return st


func play_bgm(track_key: String) -> void:
	if _is_headless or _active_bgm_key == track_key:
		_active_bgm_key = track_key
		return
	if not BGM_PATHS.has(track_key):
		return
	_active_bgm_key = track_key
	var st: AudioStream = _get_stream(str(BGM_PATHS[track_key]))
	if st == null:
		return
	_using_bgm_a = not _using_bgm_a
	var nxt: AudioStreamPlayer = _bgm_a if _using_bgm_a else _bgm_b
	nxt.stream = st
	nxt.volume_db = -42.0
	nxt.play()


func start_ambience() -> void:
	if _is_headless:
		return
	_ambience_running = true
	for key in _amb_players.keys():
		var p: AudioStreamPlayer = _amb_players[key] as AudioStreamPlayer
		if p.stream == null:
			p.stream = _get_stream(str(AMB_PATHS[key]))
		if p.stream != null and not p.playing:
			p.play()


func stop_ambience() -> void:
	_ambience_running = false
	for p_var in _amb_players.values():
		var p: AudioStreamPlayer = p_var as AudioStreamPlayer
		if is_instance_valid(p) and p.playing:
			p.stop()


func update_proximity(beach_dist_px: float, hearth_dist_px: float, in_forest: bool = false, in_cave: bool = false, near_river: bool = false) -> void:
	if _is_headless or not _ambience_running:
		return
	var is_night: bool = (TimeManager.current_phase == TimeManager.Phase.NIGHT or TimeManager.current_phase == TimeManager.Phase.DUSK)
	var is_wet: bool = TimeManager.is_wet_weather()

	var targets: Dictionary = {
		"surf": lerpf(-48.0, -16.0, 1.0 - clampf(beach_dist_px / 220.0, 0.0, 1.0)) if not in_cave else -58.0,
		"fire": lerpf(-54.0, -15.0, 1.0 - clampf(hearth_dist_px / 140.0, 0.0, 1.0)),
		"rain": -16.0 if is_wet else -58.0,
		"wind": -22.0 if (in_forest and not in_cave) else -46.0,
		"crickets": -22.0 if (is_night and not is_wet and not in_cave) else -58.0,
		"cave": -17.0 if in_cave else -58.0,
		"creek": -20.0 if (near_river and not in_cave) else -58.0,
	}
	for key in targets.keys():
		if _amb_players.has(key):
			var p: AudioStreamPlayer = _amb_players[key] as AudioStreamPlayer
			p.volume_db = lerpf(p.volume_db, float(targets[key]), 0.08)


func play_footstep(surface: String = "grass") -> void:
	if _is_headless:
		return
	var arr: Array = FOOTSTEP_PATHS.get(surface, FOOTSTEP_PATHS["grass"]) as Array
	if arr.is_empty():
		return
	var path: String = str(arr[_rng.randi_range(0, arr.size() - 1)])
	_play_path(path, -16.0, true)


func play_sfx(key: String, vol_db: float = -10.0, vary_pitch: bool = true) -> void:
	if _is_headless:
		return
	if not SFX_PATHS.has(key):
		return
	_play_path(str(SFX_PATHS[key]), vol_db, vary_pitch)


# --- Backwards-compatible convenience methods used across Tidewood ---
func play_ui_tap() -> void: play_sfx("ui_tap", -11.0, false)
func play_ui_back() -> void: play_sfx("ui_back", -11.0, false)
func play_page_flip() -> void: play_sfx("ui_page", -10.0, false)
func play_slider_tick() -> void: play_sfx("ui_slider", -14.0, false)
func play_toggle(on: bool) -> void: play_sfx("ui_toggle_on" if on else "ui_toggle_off", -10.0, false)
func play_radial_hover() -> void: play_sfx("ui_radial", -12.0, false)
func play_map_pin() -> void: play_sfx("ui_pin", -9.0, false)
func play_toast_chime() -> void: play_sfx("ui_toast", -11.0, false)
func play_build_snap() -> void: play_sfx("build_snap", -8.0, true)
func play_harvest_wood() -> void: play_sfx(["wood_hit", "wood_hit_2", "wood_hit_3"][_rng.randi_range(0, 2)], -8.0, true)
func play_harvest_stone() -> void: play_sfx(["stone_hit", "stone_hit_2", "stone_hit_3"][_rng.randi_range(0, 2)], -9.0, true)
func play_gate_toggle() -> void: play_sfx("gate", -12.0, true)
func play_craft_done() -> void: play_sfx("craft", -8.0, true)
func play_dawn_chime() -> void: play_sfx("dawn", -10.0, false)
func play_victory_fanfare() -> void: play_sfx("victory", -6.0, false)
func play_teleport() -> void: play_sfx("teleport", -8.0, false)
func play_pet_whistle() -> void: play_sfx("whistle", -8.0, false)
func play_pet_sound(cid: String) -> void:
	if cid == "chubby":
		play_sfx("dog_woof", -10.0, true)
	else:
		play_sfx("cat_chirp", -11.0, true)


func _on_phase_changed(new_phase: int) -> void:
	if new_phase == TimeManager.Phase.DAWN:
		play_dawn_chime()
		if _active_bgm_key != "boss" and _active_bgm_key != "menu":
			play_bgm("day")
	elif new_phase == TimeManager.Phase.NIGHT:
		if _active_bgm_key != "boss" and _active_bgm_key != "menu":
			play_bgm("night")


func _play_path(path: String, vol_db: float, vary_pitch: bool) -> void:
	var st: AudioStream = _get_stream(path)
	if st == null or _sfx_pool.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.stream = st
	p.volume_db = vol_db
	p.pitch_scale = _rng.randf_range(0.94, 1.06) if vary_pitch else 1.0
	p.play()


static func get_all_manifest_paths() -> Array[String]:
	var out: Array[String] = []
	for p in BGM_PATHS.values(): out.append(str(p))
	for p in AMB_PATHS.values(): out.append(str(p))
	for p in SFX_PATHS.values(): out.append(str(p))
	for arr in FOOTSTEP_PATHS.values():
		for p in (arr as Array): out.append(str(p))
	return out

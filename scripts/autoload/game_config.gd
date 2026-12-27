extends Node

## Global configuration, locked target framerate, audio bus helpers,
## and survivor customization state for Tidewood.

signal customization_changed
signal debug_bar_toggled(enabled: bool)

const GITHUB_OWNER: String = "sinigangmiks"
const GITHUB_REPO: String = "tidewood"
const TARGET_FPS: int = 60

var APP_VERSION: String = str(ProjectSettings.get_setting("application/config/version", "0.1.0"))

const SKIN_PRESETS: Array[Dictionary] = [
	{"name": "Sandstone", "color": Color(0.95, 0.78, 0.62, 1.0)},
	{"name": "Amber", "color": Color(0.84, 0.62, 0.44, 1.0)},
	{"name": "Chestnut", "color": Color(0.64, 0.42, 0.28, 1.0)},
	{"name": "Espresso", "color": Color(0.42, 0.26, 0.17, 1.0)},
]

const HAIR_PRESETS: Array[Dictionary] = [
	{"name": "Bark", "color": Color(0.36, 0.22, 0.14, 1.0)},
	{"name": "Midnight", "color": Color(0.16, 0.17, 0.24, 1.0)},
	{"name": "Copper", "color": Color(0.72, 0.34, 0.18, 1.0)},
	{"name": "Driftwood", "color": Color(0.74, 0.64, 0.48, 1.0)},
]

const CLOAK_PRESETS: Array[Dictionary] = [
	{"name": "Sea Teal", "color": Color(0.24, 0.56, 0.62, 1.0)},
	{"name": "Pine Moss", "color": Color(0.32, 0.62, 0.36, 1.0)},
	{"name": "Ember Rust", "color": Color(0.84, 0.34, 0.24, 1.0)},
	{"name": "Storm Slate", "color": Color(0.48, 0.54, 0.72, 1.0)},
]

const STARTER_CHARMS: Array[Dictionary] = [
	{
		"id": "sunstone",
		"name": "Sunstone",
		"desc": "Warmer hearth glow and comfort at camp.",
		"icon": "res://assets/art_sliced/ui/m0_11/charm_sun.png",
	},
	{
		"id": "tide_shell",
		"name": "Tide Shell",
		"desc": "Swifter footing along wet coastal sand.",
		"icon": "res://assets/art_sliced/ui/m0_11/charm_shell.png",
	},
	{
		"id": "redwood_leaf",
		"name": "Redwood Leaf",
		"desc": "Steadier stamina recovery in the pines.",
		"icon": "res://assets/art_sliced/ui/m0_11/charm_leaf.png",
	},
	{
		"id": "storm_crystal",
		"name": "Storm Crystal",
		"desc": "Sharpens relic sparks during squalls.",
		"icon": "res://assets/art_sliced/ui/m0_11/charm_crystal.png",
	},
]

const AUDIO_BUSES: Array[StringName] = [&"Master", &"Music", &"Ambience", &"SFX"]

var skin_index: int = 0
var hair_index: int = 0
var cloak_index: int = 0
var starter_charm_index: int = 0
var next_scene_path: String = "res://scenes/world/m0_coastal_slice.tscn"
var loading_theme: String = "coast"
var unlocked_outfits: Array[int] = [0]
var active_outfit_index: int = -1  # -1 = custom palette-swapped M0-06, 0..3 = M0-18/M0-19 outfit
var muted_all: bool = false
var show_debug_bar: bool = false

const OUTFIT_DEFS: Array[Dictionary] = [
	{"id": 0, "name": "Sou'wester", "desc": "Yellow storm slicker & rain hat"},
	{"id": 1, "name": "Scout Vest", "desc": "Wool beanie & coastal scout vest"},
	{"id": 2, "name": "Trapper", "desc": "Fur trapper cap & woven poncho"},
	{"id": 3, "name": "Rune Mantle", "desc": "Rune-woven deepwoods mantle"},
]

signal outfit_changed(outfit_idx: int)


func set_outfit(idx: int) -> void:
	active_outfit_index = clampi(idx, -1, 3)
	outfit_changed.emit(active_outfit_index)


func unlock_outfit(idx: int) -> void:
	var c: int = clampi(idx, 0, 3)
	if not unlocked_outfits.has(c):
		unlocked_outfits.append(c)


func _ready() -> void:
	Engine.max_fps = TARGET_FPS


func is_github_configured() -> bool:
	var owner_clean: String = GITHUB_OWNER.strip_edges()
	var repo_clean: String = GITHUB_REPO.strip_edges()
	if owner_clean.is_empty() or repo_clean.is_empty():
		return false
	if owner_clean.contains("<") or owner_clean.contains(">"):
		return false
	if repo_clean.contains("<") or repo_clean.contains(">"):
		return false
	return true


func get_skin_color() -> Color:
	var idx: int = clampi(skin_index, 0, SKIN_PRESETS.size() - 1)
	return SKIN_PRESETS[idx]["color"] as Color


func get_hair_color() -> Color:
	var idx: int = clampi(hair_index, 0, HAIR_PRESETS.size() - 1)
	return HAIR_PRESETS[idx]["color"] as Color


func get_cloak_color() -> Color:
	var idx: int = clampi(cloak_index, 0, CLOAK_PRESETS.size() - 1)
	return CLOAK_PRESETS[idx]["color"] as Color


func get_starter_charm() -> Dictionary:
	var idx: int = clampi(starter_charm_index, 0, STARTER_CHARMS.size() - 1)
	return STARTER_CHARMS[idx]


func set_appearance(new_skin: int, new_hair: int, new_cloak: int, new_charm: int) -> void:
	skin_index = clampi(new_skin, 0, SKIN_PRESETS.size() - 1)
	hair_index = clampi(new_hair, 0, HAIR_PRESETS.size() - 1)
	cloak_index = clampi(new_cloak, 0, CLOAK_PRESETS.size() - 1)
	starter_charm_index = clampi(new_charm, 0, STARTER_CHARMS.size() - 1)
	customization_changed.emit()


func apply_survivor_shader(material: ShaderMaterial) -> void:
	if material == null:
		return
	material.set_shader_parameter("skin_target_color", get_skin_color())
	material.set_shader_parameter("hair_target_color", get_hair_color())
	material.set_shader_parameter("cloak_target_color", get_cloak_color())


func set_bus_volume_linear(bus_name: StringName, linear_value: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped: float = clampf(linear_value, 0.0, 1.0)
	if clamped <= 0.001:
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


func get_bus_volume_linear(bus_name: StringName) -> float:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return 1.0
	var db: float = AudioServer.get_bus_volume_db(idx)
	if db <= -79.0:
		return 0.0
	return clampf(db_to_linear(db), 0.0, 1.0)


func toggle_master_mute() -> bool:
	muted_all = not muted_all
	var idx: int = AudioServer.get_bus_index(&"Master")
	if idx >= 0:
		AudioServer.set_bus_mute(idx, muted_all)
	return muted_all


func set_debug_bar_enabled(enabled: bool) -> void:
	if show_debug_bar == enabled:
		return
	show_debug_bar = enabled
	debug_bar_toggled.emit(show_debug_bar)

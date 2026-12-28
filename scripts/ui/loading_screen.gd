extends Control

## Async threaded loading screen using UI-03 (Dawn Coast) or UI-04 (Crimson Tide)
## and the UI-05 ocean wave progress bar.

@onready var backdrop: TextureRect = $Backdrop
@onready var title_label: Label = $BottomBar/VBox/TitleLabel
@onready var status_label: Label = $BottomBar/VBox/StatusLabel
@onready var wave_bar: TextureProgressBar = $BottomBar/VBox/LoaderAnchor/WaveProgressBar

const TEX_DAWN: String = "res://assets/art_sliced/loading/ui_03/ui_03.png"
const TEX_CRIMSON: String = "res://assets/art_sliced/loading/ui_04/ui_04.png"
const TEX_INLAND: String = "res://assets/art_sliced/loading/ui_10/ui_10.png"
const MIN_DISPLAY_SECONDS: float = 0.55

const PREWARM_SHADERS: Array[String] = [
	"res://shaders/additive_night_glow.gdshader",
	"res://shaders/canopy_occlusion_fade.gdshader",
	"res://shaders/cloud_shadows_overlay.gdshader",
	"res://shaders/coastal_ocean_25d.gdshader",
	"res://shaders/directional_shadow_skew.gdshader",
	"res://shaders/foliage_wind_sway.gdshader",
	"res://shaders/hit_flash_squash.gdshader",
	"res://shaders/survivor_palette_swap.gdshader",
	"res://shaders/water_caustics_scroll.gdshader",
	"res://shaders/water_submersion.gdshader",
	"res://shaders/waterfall_scroll.gdshader",
	"res://shaders/world_ground_variation_fast.gdshader",
]

var _target_path: String = ""
var _elapsed: float = 0.0
var _progress_arr: Array = []
var _done: bool = false
var _prewarm_root: Control = null


func _ready() -> void:
	_target_path = GameConfig.next_scene_path
	if _target_path.is_empty():
		_target_path = "res://scenes/world/m0_coastal_slice.tscn"

	var use_crimson: bool = TimeManager.is_crimson_tide_day() or TimeManager.crimson_tide_active
	var use_inland: bool = (not use_crimson) and (GameConfig.loading_theme == "inland")
	if use_crimson:
		backdrop.texture = load(TEX_CRIMSON) as Texture2D
		title_label.text = "Crimson Tide Approaches..."
		TidewoodUITheme.style_label(title_label, 11, Color("#FFB3A6"), 2)
	elif use_inland:
		backdrop.texture = load(TEX_INLAND) as Texture2D
		title_label.text = "Crossing into the Redwoods..."
		TidewoodUITheme.style_label(title_label, 11, TidewoodUITheme.COL_CREAM, 2)
	else:
		backdrop.texture = load(TEX_DAWN) as Texture2D
		title_label.text = "Sailing to Tidewood..."
		TidewoodUITheme.style_label(title_label, 11, TidewoodUITheme.COL_CREAM, 2)
	GameConfig.loading_theme = "coast"
	TidewoodUITheme.style_label(status_label, 7, TidewoodUITheme.COL_SURF, 2)

	wave_bar.value = 0.0
	_prewarm_gl_shaders()
	var err: Error = ResourceLoader.load_threaded_request(_target_path)
	if err != OK:
		status_label.text = "Fallback loading..."
		_done = true
		call_deferred("_finish_immediate")


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	var load_status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_path, _progress_arr)
	var pct: float = 0.0
	if _progress_arr.size() > 0:
		pct = float(_progress_arr[0]) * 100.0
	var smooth_pct: float = minf(pct, (_elapsed / MIN_DISPLAY_SECONDS) * 100.0) if load_status == ResourceLoader.THREAD_LOAD_LOADED else pct
	wave_bar.value = lerpf(wave_bar.value, smooth_pct, minf(1.0, delta * 8.0))
	status_label.text = "Preparing coastal camp... %d%%" % int(round(wave_bar.value))

	match load_status:
		ResourceLoader.THREAD_LOAD_LOADED:
			if _elapsed >= MIN_DISPLAY_SECONDS:
				wave_bar.value = 100.0
				_done = true
				var packed: PackedScene = ResourceLoader.load_threaded_get(_target_path) as PackedScene
				if packed != null:
					get_tree().change_scene_to_packed(packed)
				else:
					status_label.text = "Failed to unpack scene."
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_done = true
			status_label.text = "Could not load scene: %s" % _target_path


func _prewarm_gl_shaders() -> void:
	# Render all 9 gl_compatibility shaders for 1+ frames behind Backdrop so OpenGL compiles them before world load
	_prewarm_root = Control.new()
	_prewarm_root.name = "ShaderPrewarm"
	_prewarm_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prewarm_root.modulate = Color(1, 1, 1, 0.02)
	add_child(_prewarm_root)
	move_child(_prewarm_root, 0)
	var sample_tex: Texture2D = load("res://assets/runtime/textures/ground_mottle_noise_seamless.png") as Texture2D
	for i in range(PREWARM_SHADERS.size()):
		var sp_path: String = PREWARM_SHADERS[i]
		if not ResourceLoader.exists(sp_path):
			continue
		var mat := ShaderMaterial.new()
		mat.shader = load(sp_path) as Shader
		var tr := TextureRect.new()
		tr.texture = sample_tex
		tr.material = mat
		tr.size = Vector2(8, 8)
		tr.position = Vector2(float(i * 9), 0.0)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_prewarm_root.add_child(tr)


func _finish_immediate() -> void:
	get_tree().change_scene_to_file(_target_path)

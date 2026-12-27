extends Node

## Lightweight procedural coastal audio engine (zero external audio file bloat).
## Generates compact 11025 Hz 16-bit mono WAV loops & SFX routed through
## the Ambience and SFX buses in default_bus_layout.tres.

const SAMPLE_RATE: int = 11025

var _surf_player: AudioStreamPlayer = null
var _fire_player: AudioStreamPlayer = null
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0

var _sounds: Dictionary = {}
var _target_surf_db: float = -24.0
var _target_fire_db: float = -30.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20260408
	_build_sounds()

	_surf_player = AudioStreamPlayer.new()
	_surf_player.name = "OceanSurfLoop"
	_surf_player.bus = &"Ambience"
	_surf_player.stream = _sounds["surf"] as AudioStreamWAV
	_surf_player.volume_db = -36.0
	add_child(_surf_player)

	_fire_player = AudioStreamPlayer.new()
	_fire_player.name = "CampfireCrackleLoop"
	_fire_player.bus = &"Ambience"
	_fire_player.stream = _sounds["fire"] as AudioStreamWAV
	_fire_player.volume_db = -40.0
	add_child(_fire_player)

	for i in range(4):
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
	if _surf_player != null:
		_surf_player.stream = null
	if _fire_player != null:
		_fire_player.stream = null
	for p in _sfx_pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_sfx_pool.clear()
	_sounds.clear()


func start_ambience() -> void:
	if _surf_player != null and not _surf_player.playing:
		_surf_player.play()
	if _fire_player != null and not _fire_player.playing:
		_fire_player.play()


func stop_ambience() -> void:
	if _surf_player != null and _surf_player.playing:
		_surf_player.stop()
	if _fire_player != null and _fire_player.playing:
		_fire_player.stop()


func update_proximity(beach_dist_px: float, hearth_dist_px: float) -> void:
	var surf_t: float = 1.0 - clampf(beach_dist_px / 220.0, 0.0, 1.0)
	_target_surf_db = lerpf(-32.0, -14.0, surf_t)
	var fire_t: float = 1.0 - clampf(hearth_dist_px / 140.0, 0.0, 1.0)
	_target_fire_db = lerpf(-48.0, -17.0, fire_t)

	if _surf_player != null:
		_surf_player.volume_db = lerpf(_surf_player.volume_db, _target_surf_db, 0.08)
	if _fire_player != null:
		_fire_player.volume_db = lerpf(_fire_player.volume_db, _target_fire_db, 0.08)


func play_ui_tap() -> void:
	_play_sfx("ui_tap", -11.0)


func play_build_snap() -> void:
	_play_sfx("build_snap", -8.0)


func play_harvest_wood() -> void:
	_play_sfx("wood_hit", -8.0)


func play_harvest_stone() -> void:
	_play_sfx("stone_hit", -9.0)


func play_gate_toggle() -> void:
	_play_sfx("gate", -12.0)


func play_craft_done() -> void:
	_play_sfx("craft", -8.0)


func play_dawn_chime() -> void:
	_play_sfx("dawn", -10.0)


func _on_phase_changed(new_phase: int) -> void:
	if new_phase == TimeManager.Phase.DAWN:
		play_dawn_chime()


func _play_sfx(key: String, vol_db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _sounds.has(key) or _sfx_pool.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.stream = _sounds[key] as AudioStreamWAV
	p.volume_db = vol_db
	p.pitch_scale = _rng.randf_range(0.95, 1.06) if key in ["wood_hit", "stone_hit", "build_snap"] else 1.0
	p.play()


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var count: int = samples.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32767, 32767)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav


func _build_sounds() -> void:
	# 1. Ocean surf loop (~4.0s gentle low-pass noise swelling like waves)
	var surf_n: int = SAMPLE_RATE * 4
	var surf := PackedFloat32Array()
	surf.resize(surf_n)
	var lp: float = 0.0
	for i in range(surf_n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = 0.35 + 0.65 * (0.5 - 0.5 * cos(TAU * t / 4.0))
		var white: float = _rng.randf_range(-1.0, 1.0)
		lp = lp * 0.90 + white * 0.10
		surf[i] = lp * env * 0.72
	_sounds["surf"] = _make_wav(surf, true)

	# 2. Campfire crackle loop (~2.0s warm rumble + tiny pops)
	var fire_n: int = SAMPLE_RATE * 2
	var fire := PackedFloat32Array()
	fire.resize(fire_n)
	var flp: float = 0.0
	var pop_amp: float = 0.0
	for i in range(fire_n):
		var white: float = _rng.randf_range(-1.0, 1.0)
		flp = flp * 0.94 + white * 0.06
		if _rng.randf() < 0.0045:
			pop_amp = _rng.randf_range(0.35, 0.75)
		else:
			pop_amp *= 0.92
		fire[i] = clampf(flp * 0.45 + white * pop_amp * 0.55, -1.0, 1.0)
	_sounds["fire"] = _make_wav(fire, true)

	# 3. UI tap
	var tap_n: int = int(SAMPLE_RATE * 0.045)
	var tap := PackedFloat32Array()
	tap.resize(tap_n)
	for i in range(tap_n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 75.0)
		tap[i] = sin(TAU * 520.0 * t) * env * 0.45
	_sounds["ui_tap"] = _make_wav(tap)

	# 4. Build snap (wood thunk)
	var snap_n: int = int(SAMPLE_RATE * 0.085)
	var snap := PackedFloat32Array()
	snap.resize(snap_n)
	for i in range(snap_n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 48.0)
		snap[i] = (sin(TAU * (185.0 - t * 650.0) * t) * 0.65 + _rng.randf_range(-0.2, 0.2)) * env * 0.65
	_sounds["build_snap"] = _make_wav(snap)

	# 5. Harvest wood hit
	var wood_n: int = int(SAMPLE_RATE * 0.10)
	var wood := PackedFloat32Array()
	wood.resize(wood_n)
	for i in range(wood_n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 36.0)
		wood[i] = (sin(TAU * 230.0 * t) * 0.55 + sin(TAU * 360.0 * t) * 0.25) * env * 0.55
	_sounds["wood_hit"] = _make_wav(wood)

	# 6. Harvest stone hit (bright clink)
	var stone_n: int = int(SAMPLE_RATE * 0.11)
	var stone := PackedFloat32Array()
	stone.resize(stone_n)
	for i in range(stone_n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 32.0)
		stone[i] = (sin(TAU * 980.0 * t) * 0.45 + sin(TAU * 1540.0 * t) * 0.28 + _rng.randf_range(-0.15, 0.15)) * env * 0.5
	_sounds["stone_hit"] = _make_wav(stone)

	# 7. Gate toggle
	var gate_n: int = int(SAMPLE_RATE * 0.12)
	var gate := PackedFloat32Array()
	gate.resize(gate_n)
	for i in range(gate_n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * (float(i) / float(gate_n)))
		gate[i] = sin(TAU * (150.0 + t * 220.0) * t) * env * 0.35
	_sounds["gate"] = _make_wav(gate)

	# 8. Craft chime (warm major triad arpeggio)
	var craft_n: int = int(SAMPLE_RATE * 0.28)
	var craft := PackedFloat32Array()
	craft.resize(craft_n)
	for i in range(craft_n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 10.0)
		var s: float = sin(TAU * 523.25 * t) * 0.35
		if t > 0.06:
			s += sin(TAU * 659.25 * (t - 0.06)) * 0.30 * exp(-(t - 0.06) * 11.0)
		if t > 0.12:
			s += sin(TAU * 783.99 * (t - 0.12)) * 0.28 * exp(-(t - 0.12) * 12.0)
		craft[i] = s * env * 0.72
	_sounds["craft"] = _make_wav(craft)

	# 9. Dawn chime (soft warm coastal bell)
	var dawn_n: int = int(SAMPLE_RATE * 0.55)
	var dawn := PackedFloat32Array()
	dawn.resize(dawn_n)
	for i in range(dawn_n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 4.8)
		dawn[i] = (sin(TAU * 440.0 * t) * 0.4 + sin(TAU * 659.25 * t) * 0.28 + sin(TAU * 880.0 * t) * 0.16) * env * 0.55
	_sounds["dawn"] = _make_wav(dawn)

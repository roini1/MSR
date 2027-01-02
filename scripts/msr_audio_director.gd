extends Node
## MSR original procedural audio director. No third-party samples or copyrighted melodies.
const SAMPLE_RATE := 22050
var music_player: AudioStreamPlayer
var engine_player: AudioStreamPlayer
var shift_player: AudioStreamPlayer
var turbo_player: AudioStreamPlayer
var drift_player: AudioStreamPlayer
var collision_player: AudioStreamPlayer
var brake_player: AudioStreamPlayer
var wind_player: AudioStreamPlayer
var ambience_player: AudioStreamPlayer
var _was_nos := false
var _was_drifting := false
var _last_gear := "N"
var _one_shot_cache: Dictionary = {}
const MUSIC_CHORDS := [[146.83,174.61,220.0],[116.54,146.83,174.61],[130.81,164.81,196.0],[110.0,138.59,164.81]]
const MUSIC_NOTES_JP := [293.66,392.0,349.23,440.0,392.0,523.25,440.0,392.0]
const MUSIC_NOTES_MD := [293.66,329.63,392.0,493.88,392.0,329.63,440.0,392.0]

func _ready() -> void:
	# Settings expose Music/SFX sliders; route players to those buses (the
	# menu creates them too, but autoloads run before the menu exists).
	_ensure_bus("Music")
	_ensure_bus("SFX")
	# Apply saved volumes before the first sound plays.
	var config := ConfigFile.new()
	if config.load("user://msr_settings.cfg") == OK:
		for bus_data in [["Master", 1.0], ["Music", 0.8], ["SFX", 1.0]]:
			var idx := AudioServer.get_bus_index(str(bus_data[0]))
			if idx >= 0:
				var vol := clampf(float(config.get_value("audio", str(bus_data[0]).to_lower(), float(bus_data[1]))), 0.0, 1.0)
				AudioServer.set_bus_mute(idx, vol <= 0.001)
				AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(vol, 0.001)))
	music_player = _make_player("MSRMusic", -11.0, "Music")
	engine_player = _make_player("MSREngine", -8.0, "SFX")
	shift_player = _make_player("MSRShift", -4.0, "SFX")
	turbo_player = _make_player("MSRTurbo", -3.0, "SFX")
	drift_player = _make_player("MSRDrift", -7.0, "SFX")
	collision_player = _make_player("MSRCollision", -5.0, "SFX")
	brake_player = _make_player("MSRBrake", -13.0, "SFX")
	wind_player = _make_player("MSRWind", -30.0, "SFX")
	ambience_player = _make_player("MSRAmbience", -20.0, "SFX")
	wind_player.stream = _build_wave(4.0, "wind", true)
	wind_player.play()
	ambience_player.stream = _build_wave(6.0, "ocean", true)
	ambience_player.play()
	music_player.stream = _build_music()
	music_player.autoplay = true
	music_player.play()
	engine_player.stream = _build_engine_idle()
	# Engine idle starts on first vehicle update, not in splash/menu.

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) < 0:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")


func _make_player(label: String, db: float, bus_name: String = "Master") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = label
	p.volume_db = db
	p.bus = bus_name
	add_child(p)
	return p

func _build_wave(seconds: float, kind: String, looping: bool = false) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 92831 if kind == "music" else (4201 if kind == "idle" else 7789)
	for i in range(count):
		var t := float(i) / SAMPLE_RATE
		var v := 0.0
		if kind == "idle":
			var rpm := 850.0 + 105.0 * sin(TAU * t / seconds)
			phase += TAU * (rpm / 15.0) / SAMPLE_RATE
			v = 0.42 * pow(maxf(0.0, sin(phase)), 4.0) + 0.16 * sin(phase) + 0.09 * sin(phase * 2.0) + 0.055 * sin(TAU * 92.0 * t)
			v += (rng.randf() - 0.5) * 0.035
		elif kind == "accel":
			var rpm := 950.0 + 4900.0 * pow(t / seconds, 1.2)
			phase += TAU * (rpm / 15.0) / SAMPLE_RATE
			v = 0.38 * pow(maxf(0.0, sin(phase)), 4.0) + 0.19 * sin(phase) + 0.1 * sin(phase * 2.0)
			v *= sin(PI * t / seconds)
		elif kind == "shift":
			v = 0.22 * sin(TAU * (105.0 + 180.0 * t) * t) * exp(-pow((t - 0.40) / 0.19, 2.0))
			v -= 0.24 * sin(TAU * 125.0 * t) * exp(-pow((t - 0.16) / 0.065, 2.0))
		elif kind == "turbo":
			v = 0.16 * sin(TAU * (390.0 + 1050.0 * t) * t) * sin(PI * t / seconds)
			v += 0.12 * sin(TAU * 720.0 * t) * exp(-pow((t - 0.88) / 0.12, 2.0))
		elif kind == "drift":
			v = 0.18 * sin(TAU * (980.0 + 190.0 * sin(TAU * 0.55 * t) - 120.0 * t) * t)
			v += (rng.randf() - 0.5) * 0.16
			v *= minf(1.0, t * 8.0) * minf(1.0, (seconds - t) * 4.0)
		elif kind == "collision":
			v = (rng.randf() - 0.5) * 0.9 * exp(-t * 14.0) + 0.5 * sin(TAU * 58.0 * t) * exp(-t * 9.0)
		elif kind == "brake":
			v = 0.10 * sin(TAU * (2100.0 + 300.0 * sin(TAU * 3.0 * t)) * t) + (rng.randf() - 0.5) * 0.05
			v *= minf(1.0, t * 10.0) * minf(1.0, (seconds - t) * 6.0)
		elif kind == "wind":
			v = (rng.randf() - 0.5) * 0.22 * (0.6 + 0.4 * sin(TAU * t / seconds))
		elif kind == "ocean":
			v = (rng.randf() - 0.5) * 0.16 * pow(0.5 + 0.5 * sin(TAU * t / seconds), 2.0)
			v += 0.03 * sin(TAU * 0.5 * t)
		elif kind == "music":
			v = _music_sample(t)
		var sample := int(clampf(v * 0.72, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = count
	return stream

func _music_sample(t: float) -> float:
	# Original drift anthem: minor-key electronic pulse, pentatonic plucks and Madura-inspired tom/reed accents.
	var beat := 60.0 / 128.0
	var bar := int(t / (beat * 4.0)) % 4
	var local_beat := fposmod(t, beat)
	var kick_phase := TAU * (88.0 * t - 24.0 * t * t)
	var kick := 0.0
	var beat_index := int(t / beat) % 4
	if beat_index == 0 or beat_index == 2:
		kick = 0.30 * sin(kick_phase) * exp(-local_beat * 12.0)
	var pad := 0.0
	for hz in MUSIC_CHORDS[bar]:
		pad += 0.045 * sin(TAU * hz * t)
	var step := int(t / (beat * 0.5)) % 16
	var note_hz: float = MUSIC_NOTES_JP[step % 8] if int(t / (beat * 4.0)) % 2 == 0 else MUSIC_NOTES_MD[step % 8]
	var note_age := fposmod(t, beat * 0.5)
	var pluck := 0.075 * sin(TAU * note_hz * t) * exp(-note_age * 5.0)
	var reed := 0.035 * sin(TAU * (note_hz * 0.5) * t + 0.25 * sin(TAU * 5.0 * t))
	var tom := 0.0
	if local_beat < 0.12 and (beat_index == 0 or beat_index == 2):
		tom = 0.10 * sin(TAU * (115.0 - 45.0 * local_beat) * local_beat) * exp(-local_beat * 8.0)
	return kick + pad + pluck + reed + tom

func _build_music() -> AudioStreamWAV:
	return _build_wave(30.0, "music", true)

func _build_engine_idle() -> AudioStreamWAV:
	return _build_wave(3.0, "idle", true)

func stop_engine_audio() -> void:
	# Called when the player leaves the car so the idle loop does not keep
	# playing on foot / in menus at the last pitch.
	if engine_player != null and engine_player.playing:
		engine_player.stop()
	if drift_player != null and drift_player.playing:
		drift_player.stop()
	_was_drifting = false


func _play_one_shot(player: AudioStreamPlayer, kind: String, seconds: float, pitch: float = 1.0) -> void:
	player.stop()
	# Cache generated one-shots; rebuilding tens of thousands of samples on
	# every gear shift/NOS/drift hitched the physics frame.
	if not _one_shot_cache.has(kind):
		_one_shot_cache[kind] = _build_wave(seconds, kind, false)
	player.stream = _one_shot_cache[kind]
	player.pitch_scale = pitch
	player.play()

func update_vehicle_audio(speed_mps: float, throttle: float, nos: bool, drifting: bool, gear: String) -> void:
	if engine_player != null and not engine_player.playing:
		engine_player.play()
	var speed_ratio := clampf(absf(speed_mps) / 55.0, 0.0, 1.0)
	if wind_player != null:
		wind_player.volume_db = lerpf(-34.0, -13.0, speed_ratio)
		wind_player.pitch_scale = lerpf(0.8, 1.35, speed_ratio)
	engine_player.pitch_scale = clampf(0.82 + speed_ratio * 1.15 + throttle * 0.18, 0.78, 2.25)
	engine_player.volume_db = lerpf(-17.0, -7.0, clampf(throttle * 0.7 + speed_ratio * 0.45, 0.0, 1.0))
	if gear != _last_gear and gear != "N" and _last_gear != "N":
		_play_one_shot(shift_player, "shift", 0.65, 1.0 + speed_ratio * 0.15)
	_last_gear = gear
	if nos and not _was_nos:
		_play_one_shot(turbo_player, "turbo", 1.1, 1.0)
	_was_nos = nos
	if drifting and not _was_drifting:
		_play_one_shot(drift_player, "drift", 1.7, 0.92 + speed_ratio * 0.25)
	elif not drifting and drift_player.playing:
		drift_player.stop()
	_was_drifting = drifting


func play_collision(strength: float) -> void:
	if collision_player == null:
		return
	_play_one_shot(collision_player, "collision", 0.55, clampf(0.8 + strength * 0.5, 0.8, 1.3))
	collision_player.volume_db = lerpf(-14.0, -3.0, clampf(strength, 0.0, 1.0))


func play_brake_screech(strength: float) -> void:
	if brake_player == null or brake_player.playing:
		return
	_play_one_shot(brake_player, "brake", 0.8, 1.0)
	brake_player.volume_db = lerpf(-18.0, -9.0, clampf(strength, 0.0, 1.0))

class_name Sound
extends Node
## Studio-mastered CC0 ocean soundscape, water SFX, and dual-track adaptive surf music.
## An "Ocean" audio bus applies real-time low-pass filtering for hollow barrels and underwater wipeouts.

const SR := 22050
const PENT := [1.0, 1.12246, 1.25992, 1.49831, 1.68179, 2.0]

var sfx := {}
var ocean_p: AudioStreamPlayer
var ocean_big_p: AudioStreamPlayer
var foam_p: AudioStreamPlayer
var carve_p: AudioStreamPlayer
var music_menu_p: AudioStreamPlayer
var music_ride_p: AudioStreamPlayer
var pool_wet: Array[AudioStreamPlayer] = []
var pool_dry: Array[AudioStreamPlayer] = []
var wet_i := 0
var dry_i := 0
var lpf: AudioEffectLowPassFilter
var cutoff := 15500.0
var reson := 0.52
var muted := false
var music_on := true
var gull_cd := 14.0

func _ready() -> void:
	_setup_bus()
	_load_streams()
	ocean_p = _mk_loop(sfx.get("ocean"), "Ocean", -11.0)
	ocean_big_p = _mk_loop(sfx.get("ocean_big"), "Ocean", -45.0)
	foam_p = _mk_loop(sfx.get("foam"), "Ocean", -21.0)
	carve_p = _mk_loop(sfx.get("carve_loop"), "Ocean", -42.0)
	music_menu_p = _mk_loop(sfx.get("music_menu"), "Master", -40.0)
	music_ride_p = _mk_loop(sfx.get("music_ride"), "Master", -40.0)
	for i in 5: pool_wet.append(_mk_player("Ocean"))
	for i in 4: pool_dry.append(_mk_player("Master"))

func _setup_bus() -> void:
	var bi := AudioServer.get_bus_index("Ocean")
	if bi < 0:
		AudioServer.add_bus()
		bi = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, "Ocean")
		AudioServer.set_bus_send(bi, "Master")
	lpf = AudioEffectLowPassFilter.new()
	lpf.cutoff_hz = cutoff
	lpf.resonance = reson
	if AudioServer.get_bus_effect_count(bi) == 0:
		AudioServer.add_bus_effect(bi, lpf)
	else:
		lpf = AudioServer.get_bus_effect(bi, 0) as AudioEffectLowPassFilter

func _mk_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.bus = bus; add_child(p); return p

func _mk_loop(st: AudioStream, bus: String, db: float) -> AudioStreamPlayer:
	var p := _mk_player(bus); p.stream = st; p.volume_db = db; return p

func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	return muted

static func _wav(samples: PackedFloat32Array, rate := SR) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray(); bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, clampi(int(samples[i] * 32760.0), -32760, 32760))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w

func _load_ogg(fname: String, looped := false) -> AudioStream:
	var path := "res://assets/audio/" + fname
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is AudioStreamOggVorbis:
			(res as AudioStreamOggVorbis).loop = looped
		return res
	return null

func _load_streams() -> void:
	sfx.ocean = _load_ogg("ocean_loop.ogg", true)
	sfx.ocean_big = _load_ogg("ocean_big.ogg", true)
	sfx.foam = _load_ogg("foam_loop.ogg", true)
	sfx.carve_loop = _load_ogg("carve_loop.ogg", true)
	sfx.music_menu = _load_ogg("music_menu.ogg", true)
	sfx.music_ride = _load_ogg("music_ride.ogg", true)

	for k in ["paddle", "takeoff", "carve", "snap", "air", "land", "tube_in", "tube_out", "wipe", "ko", "seagull"]:
		var st := _load_ogg(k + ".ogg", false)
		if st != null: sfx[k] = st

	if sfx.has("ko"):
		sfx.bump = sfx.ko
		sfx.push = sfx.ko
	if sfx.has("paddle"):
		sfx.whiff = sfx.paddle

	# Soft warm acoustic marimba/chord feedback for completed combos & missions
	sfx.note = _synth(0.26, func(t: float, _u: float) -> float:
		var env := exp(-t * 15.0) * (1.0 - exp(-t * 240.0))
		return (sin(TAU * 440.0 * t) * 0.72 + sin(TAU * 880.0 * t) * 0.14 * exp(-t * 26.0)) * env * 0.34)

	sfx.mission = _synth(0.62, func(t: float, _u: float) -> float:
		var notes := [523.25, 659.25, 783.99]
		var idx := mini(2, int(t / 0.11))
		var lt := t - idx * 0.11
		var f: float = notes[idx]
		var env := exp(-lt * 10.0) * (1.0 - exp(-lt * 220.0))
		return (sin(TAU * f * t) * 0.76 + sin(TAU * f * 2.0 * t) * 0.12 * exp(-lt * 22.0)) * env * 0.32)

func _synth(dur: float, fn: Callable) -> AudioStreamWAV:
	var n := int(SR * dur)
	var b := PackedFloat32Array(); b.resize(n)
	for i in n:
		var t := float(i) / float(SR)
		b[i] = clampf(float(fn.call(t, float(i) / float(n))), -0.98, 0.98)
	return _wav(b, SR)

func play(key: String, db := -4.0, pitch := 1.0, dry := false) -> void:
	if muted or not sfx.has(key): return
	var p: AudioStreamPlayer
	if dry:
		p = pool_dry[dry_i]; dry_i = (dry_i + 1) % pool_dry.size()
	else:
		p = pool_wet[wet_i]; wet_i = (wet_i + 1) % pool_wet.size()
	p.stream = sfx[key]; p.volume_db = db; p.pitch_scale = pitch
	p.play()

func on_event(e: Dictionary) -> void:
	match e.e:
		"paddle":
			play("paddle", -7.5 if e.get("good", false) else -11.5, randf_range(0.92, 1.12))
		"takeoff":
			play("takeoff", -3.0, 1.08 if e.get("ideal", false) else 0.96, true)
		"man":
			var k: String = e.k
			var ch: int = clampi(int(e.get("chain", 0)), 0, PENT.size() - 1)
			if k in ["bottom", "cutback"]: play("carve", -4.5, randf_range(0.92, 1.08))
			elif k == "floater": play("snap", -4.0, 1.10)
			if k != "pouco":
				play("note", -10.5 + minf(2.5, ch * 0.5), PENT[ch], true)
		"snap":
			play("snap", -2.5, randf_range(0.94, 1.08))
		"air":
			play("air", -4.0, 1.12 if e.get("spin", false) else 0.96)
		"land":
			play("land", -2.5, 1.05 if e.get("spin", false) else 0.94)
		"tube_in":
			play("tube_in", -3.5, 0.98)
		"tube_out":
			play("tube_out", -2.5, 1.02, true)
		"whiff":
			play("whiff", -8.0, 1.32, true)
		"bump":
			play("bump", -5.0, 0.88, true)
		"ko":
			play("ko", -1.0, 0.90 if e.get("kind", "") == "orca" else 1.04, true)
		"push":
			play("push", -2.5, randf_range(0.95, 1.06), true)
		"wipe":
			play("wipe", -0.8, 0.90 if e.get("k", "") == "maquina" else 1.0, true)
		"pod":
			play("mission", -7.5, 1.25, true)
		"saida":
			play("takeoff", -4.5, 1.12, true)
		"mission":
			play("mission", -4.5, 1.0, true)

func update_mix(dt: float, V: Dictionary, active: bool, in_menu: bool, silent_test := false) -> void:
	if silent_test or muted:
		for p: AudioStreamPlayer in [ocean_p, ocean_big_p, foam_p, carve_p, music_menu_p, music_ride_p]:
			if p and p.playing: p.stop()
		return
	var s: Dictionary = V.get("s", {})
	var ph: String = V.get("ph", "forma")
	var gap: float = V.get("gap", 240.0)
	var in_tube: bool = V.get("tube", false)
	var wiping: bool = s.get("wipe_t", 0.0) > 0.0
	var menu_state := in_menu or not active

	if music_on:
		if menu_state:
			if music_menu_p.stream and not music_menu_p.playing: music_menu_p.play()
			music_menu_p.volume_db = lerpf(music_menu_p.volume_db, -8.0, minf(1.0, dt * 3.5))
			if music_ride_p.playing:
				music_ride_p.volume_db = lerpf(music_ride_p.volume_db, -45.0, minf(1.0, dt * 4.5))
				if music_ride_p.volume_db < -42.0: music_ride_p.stop()
		else:
			if music_ride_p.stream and not music_ride_p.playing: music_ride_p.play()
			var ride_db := -20.5 if (in_tube or wiping) else (-10.0 if ph == "ride" else -13.0)
			music_ride_p.volume_db = lerpf(music_ride_p.volume_db, ride_db, minf(1.0, dt * 4.0))
			if music_menu_p.playing:
				music_menu_p.volume_db = lerpf(music_menu_p.volume_db, -45.0, minf(1.0, dt * 4.5))
				if music_menu_p.volume_db < -42.0: music_menu_p.stop()
	else:
		if music_menu_p.playing: music_menu_p.stop()
		if music_ride_p.playing: music_ride_p.stop()

	# Keep real ocean swell alive even on start menu for immediate coastal atmosphere
	if not ocean_p.playing and ocean_p.stream: ocean_p.play()
	if not ocean_big_p.playing and ocean_big_p.stream: ocean_big_p.play()
	if not foam_p.playing and foam_p.stream: foam_p.play()
	if active and not carve_p.playing and carve_p.stream: carve_p.play()
	elif not active and carve_p.playing: carve_p.stop()

	gull_cd -= dt
	if gull_cd <= 0.0:
		gull_cd = randf_range(16.0, 28.0)
		if (menu_state or (ph == "forma" and not wiping)) and not in_tube:
			play("seagull", -16.5 if active else -14.0, randf_range(0.92, 1.08), true)

	var air: bool = s.get("air", 0.0) > 0.0
	var stall: float = s.get("stall", 0.0)

	# Acoustic low-pass filter: hollow chamber inside barrel, deep underwater muffle during wipeouts
	var want_cut := 15500.0
	var want_res := 0.52
	if wiping:
		want_cut = 320.0; want_res = 0.45
	elif in_tube:
		var hollow := Wave.exp_p > 4.8
		want_cut = (520.0 if hollow else 590.0) + clampf((gap - 25.0) * 3.2, 0.0, 220.0)
		want_res = 0.85 if hollow else 0.78
	elif menu_state:
		want_cut = 2800.0; want_res = 0.45
	cutoff = lerpf(cutoff, want_cut, minf(1.0, dt * 8.5))
	reson = lerpf(reson, want_res, minf(1.0, dt * 8.5))
	if lpf:
		lpf.cutoff_hz = cutoff; lpf.resonance = reson

	# Ambient ocean & chasing-foam proximity (custom mastered big-wave roar on Nazaré / Mavericks)
	var big := Wave.HW > 11.0
	var slab := Wave.HW > 7.1 and not big
	var hk_v := float(V.get("hk", 0.5))
	var menu_duck := -10.5 if menu_state else 0.0
	var want_ocean_db := (-17.5 if big else (-11.0 if slab else -10.8)) + 2.2 * hk_v + menu_duck
	ocean_p.volume_db = lerpf(ocean_p.volume_db, want_ocean_db, minf(1.0, dt * 5.0))
	ocean_p.pitch_scale = lerpf(ocean_p.pitch_scale, 0.86 if big else (0.92 if slab else 1.0), minf(1.0, dt * 4.0))
	var want_big_db := (-6.2 + 2.8 * hk_v + menu_duck) if big else ((-14.5 + 2.4 * hk_v + menu_duck) if slab else -45.0)
	ocean_big_p.volume_db = lerpf(ocean_big_p.volume_db, want_big_db, minf(1.0, dt * 5.0))
	ocean_big_p.pitch_scale = lerpf(ocean_big_p.pitch_scale, 0.94 if big else 1.0, minf(1.0, dt * 4.0))
	var prox := clampf(1.0 - (gap - 22.0) / 210.0, 0.0, 1.0)
	var want_foam_db := ((-17.5 if big else (-18.5 if slab else -20.0)) + 15.0 * float(V.get("brkk", 0.0)) * (0.35 + 0.65 * prox * prox) + (3.2 if in_tube else 0.0)) + menu_duck
	if ph == "forma" or menu_state: want_foam_db = -21.0 + 5.0 * float(V.get("hk", 0.4)) + menu_duck
	foam_p.volume_db = lerpf(foam_p.volume_db, want_foam_db, minf(1.0, dt * 6.0))
	foam_p.pitch_scale = lerpf(foam_p.pitch_scale, (0.78 if big else (0.84 if slab else 0.90)) + 0.24 * prox, minf(1.0, dt * 5.0))

	# Rail carve & hand-on-wall stall water shear
	var want_carve_db := -44.0
	var want_carve_pitch := 1.0
	if active and ph != "forma" and not air and not wiping and not in_menu:
		var spd: float = s.get("spd", 150.0)
		var turn := clampf(absf(s.get("vx", 0.0)) / 260.0, 0.0, 1.0)
		var intensity := clampf(0.18 * (spd / 220.0) + 0.75 * turn + 0.65 * stall, 0.0, 1.0)
		want_carve_db = -24.0 + 18.0 * intensity
		want_carve_pitch = 0.88 + 0.34 * turn + 0.14 * (spd / 260.0) - 0.10 * stall
	carve_p.volume_db = lerpf(carve_p.volume_db, want_carve_db, minf(1.0, dt * 10.0))
	carve_p.pitch_scale = lerpf(carve_p.pitch_scale, want_carve_pitch, minf(1.0, dt * 8.0))

class_name Sound
extends Node
## Procedural surf soundscape and arcade SFX (16-bit PCM synthesized at startup, zero external assets).
## An "Ocean" audio bus applies a real-time low-pass filter so entering the barrel or wiping out muffles the sea.

const SR := 22050
const PENT := [1.0, 1.12246, 1.25992, 1.49831, 1.68179, 2.0]

var sfx := {}
var ocean_p: AudioStreamPlayer
var foam_p: AudioStreamPlayer
var carve_p: AudioStreamPlayer
var music_p: AudioStreamPlayer
var pool_wet: Array[AudioStreamPlayer] = []
var pool_dry: Array[AudioStreamPlayer] = []
var wet_i := 0
var dry_i := 0
var lpf: AudioEffectLowPassFilter
var cutoff := 15500.0
var reson := 0.52
var muted := false
var music_on := true
var _seed := 1337

func _ready() -> void:
	_setup_bus()
	_build_streams()
	ocean_p = _mk_loop(sfx.ocean, "Ocean", -12.0)
	foam_p = _mk_loop(sfx.foam, "Ocean", -22.0)
	carve_p = _mk_loop(sfx.carve_loop, "Ocean", -40.0)
	music_p = _mk_loop(sfx.music, "Master", -15.0)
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

func _mk_loop(st: AudioStreamWAV, bus: String, db: float) -> AudioStreamPlayer:
	var p := _mk_player(bus); p.stream = st; p.volume_db = db; return p

func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	return muted

func _rn() -> float:
	_seed = int((_seed * 1103515245 + 12345) & 0x7fffffff)
	return float(_seed) / 1073741823.5 - 1.0

static func _wav(samples: PackedFloat32Array, rate := SR, looped := false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray(); bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, clampi(int(samples[i] * 32760.0), -32760, 32760))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	w.data = bytes
	return w

## Crossfades the tail into the head so filtered noise loops with zero boundary click.
static func _seamless(raw: PackedFloat32Array, frames: int, fade: int) -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(frames)
	for i in frames: out[i] = raw[i]
	for i in fade:
		var u := float(i) / float(fade)
		out[i] = raw[i] * u + raw[frames + i] * (1.0 - u)
	return out

func _build_streams() -> void:
	# 1. Ambient Pacific swell loop (2.8 s @ 16 kHz)
	var r1 := 16000; var n1 := int(r1 * 2.8); var f1 := 2400
	var b1 := PackedFloat32Array(); b1.resize(n1 + f1)
	var lp1 := 0.0; var lp2 := 0.0
	for i in n1 + f1:
		var x := _rn()
		lp1 += 0.055 * (x - lp1)
		lp2 += 0.22 * (x - lp2)
		var sw := 0.82 + 0.18 * sin(TAU * float(i % n1) / float(n1))
		b1[i] = clampf((lp1 * 0.72 + (lp2 - lp1) * 0.22) * sw * 1.35, -0.98, 0.98)
	sfx.ocean = _wav(_seamless(b1, n1, f1), r1, true)

	# 2. Chasing whitewater / curl roar loop (1.8 s @ 18 kHz)
	var r2 := 18000; var n2 := int(r2 * 1.8); var f2 := 2000
	var b2 := PackedFloat32Array(); b2.resize(n2 + f2)
	var fl := 0.0; var fh := 0.0; var bub := 0.0
	for i in n2 + f2:
		var x := _rn()
		fl += 0.08 * (x - fl)
		fh += 0.42 * (x - fh)
		bub += 0.008 * (absf(x) - bub)
		var tex := 0.75 + 0.55 * bub + 0.12 * sin(TAU * 3.0 * float(i % n2) / float(n2))
		b2[i] = clampf(((fh - fl) * 0.62 + fl * 0.38) * tex * 1.25, -0.98, 0.98)
	sfx.foam = _wav(_seamless(b2, n2, f2), r2, true)

	# 3. Rail carve & hand-drag water shear loop (1.1 s @ 20 kHz)
	var r3 := 20000; var n3 := int(r3 * 1.1); var f3 := 1600
	var b3 := PackedFloat32Array(); b3.resize(n3 + f3)
	var cl := 0.0; var ch := 0.0
	for i in n3 + f3:
		var x := _rn()
		cl += 0.18 * (x - cl)
		ch += 0.72 * (x - ch)
		b3[i] = clampf((ch - cl) * 1.15, -0.98, 0.98)
	sfx.carve_loop = _wav(_seamless(b3, n3, f3), r3, true)

	# 4. One-shot gameplay SFX (@ 22050 Hz)
	sfx.paddle = _synth(0.24, func(t: float, u: float, st: Dictionary) -> float:
		var n := _rn(); st.l = st.get("l", 0.0) + 0.16 * (n - st.get("l", 0.0))
		var env := sin(PI * pow(u, 0.65))
		return st.l * env * 0.85)

	sfx.takeoff = _synth(0.46, func(t: float, u: float, st: Dictionary) -> float:
		var n := _rn(); st.l = float(st.get("l", 0.0)) + (0.12 + 0.25 * u) * (n - float(st.get("l", 0.0)))
		var rush: float = float(st.l) * sin(PI * u) * 0.5
		var tone := (sin(TAU * 293.66 * t) + 0.7 * sin(TAU * 440.0 * t)) * exp(-t * 5.5) * 0.28
		return rush + tone)

	sfx.carve = _synth(0.30, func(_t: float, u: float, st: Dictionary) -> float:
		var n := _rn()
		st.a = st.get("a", 0.0) + (0.48 - 0.3 * u) * (n - st.get("a", 0.0))
		st.b = st.get("b", 0.0) + 0.09 * (n - st.get("b", 0.0))
		return (st.a - st.b * 0.5) * pow(1.0 - u, 1.3) * 0.9)

	sfx.snap = _synth(0.36, func(t: float, u: float, st: Dictionary) -> float:
		var n := _rn()
		st.a = st.get("a", 0.0) + 0.65 * (n - st.get("a", 0.0))
		var smack := sin(TAU * (150.0 - 80.0 * u) * t) * exp(-t * 24.0) * 0.55
		return smack + st.a * pow(1.0 - u, 1.5) * 0.85)

	sfx.air = _synth(0.32, func(_t: float, u: float, st: Dictionary) -> float:
		var n := _rn()
		var cut := 0.08 + 0.55 * u
		st.l = st.get("l", 0.0) + cut * (n - st.get("l", 0.0))
		st.b = st.get("b", 0.0) + cut * 0.35 * (n - st.get("b", 0.0))
		return (st.l - st.b) * sin(PI * u) * 1.1)

	sfx.land = _synth(0.34, func(t: float, u: float, st: Dictionary) -> float:
		var n := _rn(); st.l = st.get("l", 0.0) + 0.36 * (n - st.get("l", 0.0))
		var slap := sin(TAU * (135.0 * exp(-t * 10.0) + 48.0) * t) * exp(-t * 16.0) * 0.75
		return slap + st.l * pow(1.0 - u, 1.6) * 0.65)

	sfx.tube_in = _synth(0.48, func(t: float, u: float, st: Dictionary) -> float:
		var n := _rn(); st.l = st.get("l", 0.0) + (0.28 - 0.2 * u) * (n - st.get("l", 0.0))
		var hollow := sin(TAU * (210.0 - 85.0 * u) * t) * sin(PI * u) * 0.32
		return st.l * sin(PI * u) * 0.65 + hollow)

	sfx.tube_out = _synth(0.44, func(t: float, u: float, st: Dictionary) -> float:
		var n := _rn(); st.l = float(st.get("l", 0.0)) + (0.14 + 0.55 * u) * (n - float(st.get("l", 0.0)))
		var spit: float = float(st.l) * sin(PI * pow(u, 0.7)) * 0.75
		var chime := (sin(TAU * 523.25 * t) + 0.6 * sin(TAU * 783.99 * t)) * exp(-t * 6.0) * 0.24
		return spit + chime)

	sfx.whiff = _synth(0.16, func(_t: float, u: float, st: Dictionary) -> float:
		var n := _rn(); st.l = st.get("l", 0.0) + (0.2 + 0.45 * sin(PI * u)) * (n - st.get("l", 0.0))
		return st.l * sin(PI * u) * 0.65)

	sfx.bump = _synth(0.25, func(t: float, _u: float, _st: Dictionary) -> float:
		return sin(TAU * (115.0 * exp(-t * 9.0) + 42.0) * t) * exp(-t * 12.0) * 0.85)

	sfx.ko = _synth(0.46, func(t: float, u: float, st: Dictionary) -> float:
		var n := _rn(); st.l = float(st.get("l", 0.0)) + 0.52 * (n - float(st.get("l", 0.0)))
		var punch := sin(TAU * (210.0 * exp(-t * 14.0) + 46.0) * t) * exp(-t * 9.0) * 0.82
		var crack: float = float(st.l) * exp(-t * 28.0) * 0.85
		var tail: float = float(st.l) * clampf((t - 0.14) * 5.0, 0.0, 1.0) * pow(1.0 - u, 1.4) * 0.45
		return clampf(punch + crack + tail, -0.98, 0.98))

	sfx.push = _synth(0.32, func(t: float, u: float, st: Dictionary) -> float:
		var n := _rn(); st.l = st.get("l", 0.0) + 0.32 * (n - st.get("l", 0.0))
		var clack := sin(TAU * (240.0 * exp(-t * 15.0) + 80.0) * t) * exp(-t * 14.0) * 0.65
		return clack + st.l * pow(1.0 - u, 1.4) * 0.5)

	sfx.wipe = _synth(0.82, func(t: float, u: float, st: Dictionary) -> float:
		var n := _rn()
		st.hi = st.get("hi", 0.0) + (0.55 * exp(-t * 5.0) + 0.05) * (n - st.get("hi", 0.0))
		var wbub := (0.5 + 0.5 * sin(TAU * (11.0 + 7.0 * sin(t * 9.0)) * t)) * sin(TAU * 135.0 * t) * 0.25
		var sub := sin(TAU * (95.0 * exp(-t * 5.0) + 36.0) * t) * exp(-t * 4.5) * 0.6
		return clampf(st.hi * pow(1.0 - u, 0.9) * 0.75 + sub + wbub * (1.0 - u), -0.98, 0.98))

	sfx.note = _synth(0.28, func(t: float, _u: float, _st: Dictionary) -> float:
		var f := 440.0
		return (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t) * exp(-t * 14.0)) * exp(-t * 10.5) * 0.42)

	sfx.mission = _synth(0.68, func(t: float, _u: float, _st: Dictionary) -> float:
		var notes := [523.25, 659.25, 783.99]
		var idx := mini(2, int(t / 0.13))
		var lt := t - idx * 0.13
		var f: float = notes[idx]
		return (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * exp(-lt * 6.5) * 0.4)

	# 5. Seamless 126 BPM Indie / Synth-Wave surf groove (2 bars @ 16 kHz, Em -> C -> G -> D)
	var mr := 16000
	var beat := 60.0 / 126.0
	var bar := beat * 4.0
	var mn := int(roundi(mr * bar * 2.0))
	var mf := 900
	var mb := PackedFloat32Array(); mb.resize(mn + mf)
	var roots := [82.41, 65.41, 98.00, 73.42] # E2, C2, G2, D2
	var chords := [
		[164.81, 196.00, 246.94, 293.66],
		[130.81, 164.81, 196.00, 246.94],
		[196.00, 246.94, 293.66, 369.99],
		[146.83, 185.00, 220.00, 293.66],
	]
	var arp := [1.0, 1.5, 2.0, 1.5]
	var h_lp := 0.0
	for i in mn + mf:
		var ti := float(i % mn) / float(mr)
		var bt := ti / beat
		var bar_p := ti / (bar * 0.5)
		var ci := clampi(int(floorf(bar_p)), 0, 3)
		var b_frac: float = bt - floorf(bt)
		var b_t: float = b_frac * beat
		# Driving 8th-note synth bass
		var sub_frac := fmod(bt * 2.0, 1.0)
		var bf: float = roots[ci]
		var bass := (sin(TAU * bf * ti) * 0.72 + sin(TAU * bf * 2.0 * ti) * 0.24) * exp(-sub_frac * 2.2) * 0.34
		# Warm dreamy synth chord + subtle arpeggio
		var chd: Array = chords[ci]
		var pad_v := 0.0
		for cf in chd:
			pad_v += sin(TAU * float(cf) * ti) * 0.085
		var af := float(chd[int(bt * 2.0) % 4]) * float(arp[int(bt * 4.0) % 4])
		var pluck := sin(TAU * af * ti) * exp(-fmod(bt * 2.0, 1.0) * 5.2) * 0.13
		# Tight kick on beats & crisp off-beat hi-hat
		var kick := sin(TAU * (120.0 * exp(-b_t * 28.0) + 46.0) * ti) * exp(-b_t * 17.0) * 0.44
		var off_t := fmod(bt + 0.5, 1.0) * beat
		var n := _rn(); h_lp += 0.32 * (n - h_lp)
		var hat := (n - h_lp) * exp(-off_t * 48.0) * 0.16
		mb[i] = clampf((bass + pad_v + pluck + kick + hat) * 0.85, -0.96, 0.96)
	sfx.music = _wav(_seamless(mb, mn, mf), mr, true)

func _synth(dur: float, fn: Callable) -> AudioStreamWAV:
	var n := int(SR * dur)
	var b := PackedFloat32Array(); b.resize(n)
	var st := {}
	for i in n:
		var t := float(i) / float(SR)
		b[i] = clampf(float(fn.call(t, float(i) / float(n), st)), -0.98, 0.98)
	return _wav(b, SR, false)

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
			play("paddle", -7.0 if e.get("good", false) else -11.0, 0.88 + 0.34 * float(e.get("v", 0.0)))
		"takeoff":
			play("takeoff", -3.0, 1.08 if e.get("ideal", false) else 0.96, true)
		"man":
			var k: String = e.k
			var ch: int = clampi(int(e.get("chain", 0)), 0, PENT.size() - 1)
			if k in ["bottom", "cutback"]: play("carve", -4.5, randf_range(0.92, 1.08))
			elif k == "floater": play("snap", -4.0, 1.12)
			if k != "pouco":
				play("note", -8.0 + minf(3.0, ch * 0.7), PENT[ch], true)
		"snap":
			play("snap", -2.5, randf_range(0.95, 1.08))
		"air":
			play("air", -4.5, 1.15 if e.get("spin", false) else 0.98)
		"land":
			play("land", -2.5, 1.06 if e.get("spin", false) else 0.96)
		"tube_in":
			play("tube_in", -3.0, 1.0)
		"tube_out":
			play("tube_out", -2.5, 1.0)
		"whiff":
			play("whiff", -8.0, randf_range(0.95, 1.1))
		"bump":
			play("bump", -2.0, 0.95)
		"ko":
			play("ko", -1.0, 0.88 if e.get("kind", "") == "orca" else 1.02, true)
		"push":
			play("push", -2.5, randf_range(0.94, 1.06))
		"wipe":
			play("wipe", -1.5, 0.92 if e.get("k", "") == "maquina" else 1.0)
		"pod":
			play("mission", -6.0, 1.25, true)
		"saida":
			play("takeoff", -4.5, 1.14, true)
		"mission":
			play("mission", -2.5, 1.0, true)

func update_mix(dt: float, V: Dictionary, active: bool, in_menu: bool, silent_test := false) -> void:
	if silent_test or muted:
		if ocean_p.playing: ocean_p.stop(); foam_p.stop(); carve_p.stop()
		if music_p.playing: music_p.stop()
		return
	var want_music := music_on and not silent_test and not muted
	if want_music and not music_p.playing: music_p.play()
	elif not want_music and music_p.playing: music_p.stop()
	var s: Dictionary = V.get("s", {})
	var ph: String = V.get("ph", "forma")
	var gap: float = V.get("gap", 240.0)
	var in_tube: bool = V.get("tube", false)
	var wiping: bool = s.get("wipe_t", 0.0) > 0.0
	if want_music:
		var m_db := -17.5 if in_menu else (-22.5 if (in_tube or wiping) else (-13.0 if ph == "ride" else -15.5))
		music_p.volume_db = lerpf(music_p.volume_db, m_db, minf(1.0, dt * 4.5))
	if not active:
		if ocean_p.playing: ocean_p.stop(); foam_p.stop(); carve_p.stop()
		return
	if not ocean_p.playing:
		ocean_p.play(); foam_p.play(); carve_p.play()
	var air: bool = s.get("air", 0.0) > 0.0
	var stall: float = s.get("stall", 0.0)

	# Acoustic low-pass filter: hollow chamber inside the barrel, deep muffle underwater during wipeouts
	var want_cut := 15500.0
	var want_res := 0.52
	if wiping:
		want_cut = 340.0; want_res = 0.45
	elif in_tube:
		var hollow := Wave.exp_p > 4.8
		want_cut = (485.0 if hollow else 540.0) + clampf((gap - 25.0) * 3.0, 0.0, 180.0)
		want_res = 0.85 if hollow else 0.78
	elif in_menu:
		want_cut = 2200.0; want_res = 0.45
	cutoff = lerpf(cutoff, want_cut, minf(1.0, dt * 8.5))
	reson = lerpf(reson, want_res, minf(1.0, dt * 8.5))
	if lpf:
		lpf.cutoff_hz = cutoff; lpf.resonance = reson

	# Ambient ocean & spatial chasing-foam proximity (deeper Atlantic rumble at Nazaré & heavy slab weight at Teahupo'o)
	var big := Wave.HW > 12.0
	var slab := Wave.HW > 7.1 and not big
	var menu_duck := -7.0 if in_menu else 0.0
	ocean_p.volume_db = lerpf(ocean_p.volume_db, (-9.5 if big else (-10.4 if slab else -11.5)) + 2.5 * float(V.get("hk", 0.5)) + menu_duck, minf(1.0, dt * 5.0))
	ocean_p.pitch_scale = lerpf(ocean_p.pitch_scale, 0.76 if big else (0.89 if slab else 1.0), minf(1.0, dt * 4.0))
	var prox := clampf(1.0 - (gap - 22.0) / 210.0, 0.0, 1.0)
	var want_foam_db := ((-20.0 if big else (-20.8 if slab else -22.0)) + 16.0 * float(V.get("brkk", 0.0)) * (0.3 + 0.7 * prox * prox) + (3.0 if in_tube else 0.0)) + menu_duck
	if ph == "forma": want_foam_db = -24.0 + 6.0 * float(V.get("hk", 0.3)) + menu_duck
	foam_p.volume_db = lerpf(foam_p.volume_db, want_foam_db, minf(1.0, dt * 6.0))
	foam_p.pitch_scale = lerpf(foam_p.pitch_scale, (0.76 if big else (0.81 if slab else 0.86)) + 0.28 * prox, minf(1.0, dt * 5.0))

	# Rail carve & hand-on-wall stall water shear
	var want_carve_db := -42.0
	var want_carve_pitch := 1.0
	if ph != "forma" and not air and not wiping and not in_menu:
		var spd: float = s.get("spd", 150.0)
		var turn := clampf(absf(s.get("vx", 0.0)) / 260.0, 0.0, 1.0)
		var intensity := clampf(0.18 * (spd / 220.0) + 0.75 * turn + 0.65 * stall, 0.0, 1.0)
		want_carve_db = -26.0 + 19.5 * intensity
		want_carve_pitch = 0.88 + 0.38 * turn + 0.15 * (spd / 260.0) - 0.12 * stall
	carve_p.volume_db = lerpf(carve_p.volume_db, want_carve_db, minf(1.0, dt * 10.0))
	carve_p.pitch_scale = lerpf(carve_p.pitch_scale, want_carve_pitch, minf(1.0, dt * 8.0))

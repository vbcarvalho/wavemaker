extends Node3D
## First playable slice: the wave forms, you paddle, stand up and ride; the foam chases you.
## Gameplay units follow the web prototype (px on the face), converted to world units.

const C := 62.0          # crest, in game px
const U := 0.037         # game px -> world units across the face
const ZF := 0.06         # game px -> world units along the wave
const XMAX := 360.0      # trough limit in game px

var water_mats := []
var cam: Camera3D
var surfer: Surfer
var foam: Foam
var t := 0.0
var scroll := 0.0

# state
var ph := "forma"      # forma -> drop -> ride
var ph_t := 0.0
var catch_v := 0.0
var s := {"x": 102.0, "tx": 102.0, "vx": 0.0, "accs": 0.0, "spd": 150.0, "cruise": 140.0, "fr": 0.35, "agi": 430.0, "pump": 0.9,
	"ang": 0.0, "air": 0.0, "airD": 0.8, "airCd": 0.0, "inv": 0.0, "lives": 4}
var gap := 240.0
var tube := false
var score := 0.0
var drag_on := false
var drag := {}

# HUD
var hud: CanvasLayer
var lbl_top: Label
var lbl_msg: Label
var lbl_sub: Label
var bar_catch: ProgressBar
var bar_spd: ProgressBar

# testing
var shot_path := ""
var shot_frames := -1
var autoplay := ""

func _ready() -> void:
	_build_env()
	_build_water()
	foam = Foam.new(); add_child(foam)
	surfer = Surfer.new(); add_child(surfer)
	cam = Camera3D.new(); cam.fov = 60; cam.far = 1500; add_child(cam)
	_build_hud()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): shot_path = a.substr(7)
		if a.begins_with("--frames="): shot_frames = int(a.substr(9))
		if a.begins_with("--auto="): autoplay = a.substr(7)
		if a.begins_with("--cam="): cam_preset = int(a.substr(6))
	if shot_path != "" and shot_frames < 0: shot_frames = 8
	start_forming()

# ---------------------------------------------------------------- scene
func _build_env() -> void:
	var env := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.30, 0.56, 0.82); sm.sky_horizon_color = Color(0.80, 0.89, 0.93)
	sm.ground_horizon_color = Color(0.66, 0.81, 0.88); sm.ground_bottom_color = Color(0.1, 0.3, 0.4)
	sky.sky_material = sm; env.sky = sky; env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_energy = 1.3
	sun.look_at_from_position(Vector3.ZERO, Vector3(-0.4, -0.75, -0.5)); add_child(sun)

func _grid(nu: int, zs: PackedFloat32Array) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	for r in zs.size():
		for j in nu:
			v.append(Vector3(0, 0, zs[r])); uv.append(Vector2(float(j) / (nu - 1), 0))
	for r in zs.size() - 1:
		for j in nu - 1:
			var a := r * nu + j
			idx.append_array([a, a + nu, a + 1, a + 1, a + nu, a + nu + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-30, -5, -200), Vector3(120, 30, 400))
	return m

func _build_water() -> void:
	var wm := ShaderMaterial.new(); wm.shader = load("res://shaders/water.gdshader")
	var zs := PackedFloat32Array(); var z := -150.0
	while z <= 150.0:
		zs.append(z); var az := absf(z)
		z += 0.3 if az < 20.0 else (0.8 if az < 45.0 else 2.5)
	var face := MeshInstance3D.new(); face.mesh = _grid(64, zs); face.material_override = wm; add_child(face)
	var bm := wm.duplicate() as ShaderMaterial; bm.set_shader_parameter("part", 1)
	var back := MeshInstance3D.new(); back.mesh = _grid(14, zs); back.material_override = bm; add_child(back)
	var om := wm.duplicate() as ShaderMaterial; om.set_shader_parameter("part", 2)
	var ocean := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); ocean.mesh = pm
	ocean.material_override = om; ocean.position = Vector3(0, -0.06, 0); add_child(ocean)
	water_mats = [wm, bm, om]

func _build_hud() -> void:
	hud = CanvasLayer.new(); add_child(hud)
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(root)
	lbl_top = _label(root, 22, Color.WHITE); lbl_top.position = Vector2(16, 12)
	lbl_msg = _label(root, 30, Color("#ffd35a"))
	lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl_msg.anchor_left = 0; lbl_msg.anchor_right = 1; lbl_msg.anchor_top = 1; lbl_msg.anchor_bottom = 1
	lbl_msg.offset_left = 0; lbl_msg.offset_right = 0; lbl_msg.offset_top = -330; lbl_msg.offset_bottom = -290
	lbl_sub = _label(root, 18, Color("#e9fbf8")); lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl_sub.anchor_left = 0; lbl_sub.anchor_right = 1
	lbl_sub.anchor_top = 1; lbl_sub.anchor_bottom = 1; lbl_sub.offset_left = 20; lbl_sub.offset_right = -20; lbl_sub.offset_top = -288; lbl_sub.offset_bottom = -260; lbl_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar_catch = _bar(root, Color("#ffd35a")); bar_catch.anchor_top = 1; bar_catch.anchor_bottom = 1; bar_catch.offset_top = -240; bar_catch.offset_bottom = -222
	bar_spd = _bar(root, Color("#e9fbf8")); bar_spd.anchor_top = 1; bar_spd.anchor_bottom = 1; bar_spd.offset_top = -40; bar_spd.offset_bottom = -28; bar_spd.anchor_right = 0.45

func _label(p: Control, size: int, c: Color) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.12, 0.16, 0.9)); l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(l); return l

func _bar(p: Control, c: Color) -> ProgressBar:
	var b := ProgressBar.new(); b.show_percentage = false; b.anchor_left = 0; b.anchor_right = 1; b.offset_left = 24; b.offset_right = -24
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(1, 1, 1, 0.2); bg.set_corner_radius_all(6)
	var fg := StyleBoxFlat.new(); fg.bg_color = c; fg.set_corner_radius_all(6)
	b.add_theme_stylebox_override("background", bg); b.add_theme_stylebox_override("fill", fg); b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(b); return b

# ---------------------------------------------------------------- phases
func start_forming() -> void:
	Wave.hk = 0.3; Wave.lipk = 0.0; Wave.brkk = 0.0
	ph = "forma"; ph_t = 0.0; catch_v = 0.0; gap = 240.0
	s.x = C + 40; s.tx = s.x; s.vx = 0.0; s.spd = 150.0; s.air = 0.0

func paddle() -> void:
	if ph != "forma": return
	var good := Wave.hk >= 0.5
	catch_v += 0.16 if good else 0.07
	if catch_v >= 1.0:
		if not good: catch_v = 0.92
		else: takeoff()

func takeoff() -> void:
	ph = "drop"; ph_t = 0.0; s.spd = 225.0; s.tx = C + 200; s.inv = 1.2
	var q := Wave.hk
	if q >= 0.6 and q <= 0.85: score += 50

func try_air() -> void:
	if ph != "ride" or s.air > 0.0 or s.airCd > 0.0 or s.x > C + 44 or s.spd < 185.0: return
	s.airD = 0.7 + clampf((s.spd - 185.0) / 260.0, 0.0, 0.6); s.air = s.airD; s.airCd = 1.2
	score += roundf(40.0 * s.spd / 200.0)

# ---------------------------------------------------------------- input
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			if ph == "forma": paddle(); return
			drag_on = true
			var X0 := maxf(0.3, (s.x - C) * U)
			var a := cam.unproject_position(Wave.point(X0 - 0.3)); var b := cam.unproject_position(Wave.point(X0 + 0.9))
			var d := b - a; var L := maxf(d.length(), 1.0)
			drag = {"p": e.position, "u": d / L, "ppu": L / 1.2, "sx": s.x}
		else:
			if drag_on: try_air()
			drag_on = false
	elif e is InputEventScreenDrag and drag_on:
		var al: float = (e.position - drag.p).dot(drag.u)
		s.tx = clampf(drag.sx + al / drag.ppu / U * 1.2, C + 10, XMAX + 20)
	elif e is InputEventKey and e.pressed and not e.echo:
		if ph == "forma" and e.keycode == KEY_SPACE: paddle()
		if e.keycode == KEY_E: try_air()

# ---------------------------------------------------------------- update
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	t += dt
	_auto(dt)
	if ph == "forma": _forma(dt)
	else: _ride(dt)
	_render(dt)
	if shot_frames > 0:
		shot_frames -= 1
		if shot_frames == 0:
			get_viewport().get_texture().get_image().save_png(shot_path); get_tree().quit()

func _forma(dt: float) -> void:
	ph_t += dt
	Wave.hk = minf(1.0, Wave.hk + dt * 0.12); Wave.lipk = maxf(0.0, (Wave.hk - 0.75) * 1.2); Wave.brkk = 0.0
	catch_v = maxf(0.0, catch_v - dt * 0.22)
	s.x = C + 60.0 - 40.0 * Wave.hk; s.tx = s.x; s.vx = 0.0
	scroll += 2.0 * dt
	if Wave.hk >= 1.0 and ph_t > 2.0:
		Wave.hk = 0.3; Wave.lipk = 0.0; ph_t = 0.0; catch_v = 0.0

func _ride(dt: float) -> void:
	ph_t += dt
	if ph == "drop":
		Wave.hk = minf(1.0, Wave.hk + dt * 0.6); Wave.lipk = minf(1.0, Wave.lipk + dt * 0.45); Wave.brkk = minf(1.0, Wave.brkk + dt * 0.35)
		if ph_t > 1.6 and Wave.lipk > 0.6: ph = "ride"; ph_t = 0.0
	else:
		Wave.hk = minf(1.0, Wave.hk + dt * 0.6); Wave.lipk = minf(1.0, Wave.lipk + dt * 0.45); Wave.brkk = minf(1.0, Wave.brkk + dt * 0.35)
	# steering: spring towards the finger target
	s.tx = clampf(s.tx, C + 10, XMAX + 20)
	var w: float = 6.5 + s.agi / 110.0
	var acc: float = (s.tx - s.x) * w * w - 2.0 * 0.9 * w * s.vx
	s.vx = clampf(s.vx + acc * dt, -s.agi * 1.25, s.agi * 1.25)
	var px: float = s.x
	s.x += s.vx * dt
	s.accs += (acc - s.accs) * minf(1.0, dt * 7.0)
	if s.x < C + 10: s.x = C + 10; s.vx = maxf(0.0, s.vx)
	var dx: float = s.x - px
	if s.air <= 0.0: s.spd += dx * s.pump if dx > 0.0 else dx * 0.45
	if s.x > XMAX: s.spd -= (s.x - XMAX) * 0.8 * dt
	s.spd += (s.cruise - s.spd) * s.fr * dt
	s.spd = clampf(s.spd, 90.0, 340.0)
	s.ang += (atan2(dx / maxf(dt, 0.001), s.spd) * 0.8 - s.ang) * minf(1.0, dt * 10.0)
	s.inv = maxf(0.0, s.inv - dt); s.airCd -= dt
	if s.air > 0.0:
		s.air -= dt
		if s.air <= 0.0: s.spd *= 0.92
	# the curl chases you
	var curl := 125.0
	if ph == "drop": gap = 220.0
	else: gap = minf(260.0, gap + (s.spd - curl) * dt)
	if gap < 20.0:
		gap = 180.0; s.inv = 2.0; s.lives -= 1
	tube = gap < 85.0 and s.x < C + 110
	if tube: score += 25.0 * dt
	score += s.spd * dt * 0.02
	scroll += s.spd * dt * ZF

func _render(dt: float) -> void:
	Wave.zf = -gap * 0.02
	for m in water_mats:
		m.set_shader_parameter("tim", t); m.set_shader_parameter("zf", Wave.zf); m.set_shader_parameter("scroll", scroll)
		m.set_shader_parameter("hk", Wave.hk); m.set_shader_parameter("lipk", Wave.lipk); m.set_shader_parameter("brkk", Wave.brkk)
	var X0: float = (s.x - C) * U
	var air := sin(PI * (1.0 - s.air / s.airD)) if s.air > 0.0 else 0.0
	var turn := clampf(absf(s.accs) / 9000.0, 0.0, 0.4)
	var pad := 1.0 if ph == "forma" else (maxf(0.0, 1.0 - ph_t / 0.45) if ph == "drop" else 0.0)
	_camera(X0, dt)
	surfer.visible = not (s.inv > 0.0 and int(t * 14.0) % 2 == 1 and ph == "ride")
	surfer.pose(X0, 0.0, s.ang, air * 2.2, (1.0 - s.air / s.airD) * TAU if s.air > 0.0 else 0.0,
		1.0 if tube else (0.25 if air > 0.0 else 0.42 + turn), tube, clampf(s.ang * 1.2 + s.accs / 7000.0, -1, 1), t, pad, cam.global_position)
	foam.begin()
	foam.wave_foam(t)
	var emit := 0
	if ph != "forma" and air <= 0.0: emit = int((s.spd / 60.0 + turn * 14.0) * randf_range(0.5, 1.5))
	var sideways := -1.0 if s.vx > 0.0 else 1.0
	foam.rail_spray(dt, emit, surfer.base - surfer.fwd * 1.0 * Surfer.G + surfer.side * sideways * 0.3 * Surfer.G,
		surfer.side * sideways * (1.5 + turn * 9.0) + surfer.up * (1.5 + turn * 8.0))
	foam.finish()
	_hud()

const CAMS := [[18.0, 6.5, 0.0, -1.0, 2.0], [15.0, 8.5, -3.0, -1.0, 6.5], [19.0, 5.5, 1.0, -1.5, 4.0], [18.0, 6.0, 0.0, -1.0, 0.0]]
var cam_preset := 0
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
func _camera(X0: float, dt: float) -> void:
	var sp := Wave.point(X0)
	var cp: Array = CAMS[cam_preset]
	var want := Vector3(sp.x + cp[0], maxf(sp.y, 2.0) * 0.55 + cp[1], cp[2])
	var look := Vector3(sp.x + cp[3], sp.y * 0.7 + 0.8, cp[4])
	if cam_pos == Vector3.ZERO: cam_pos = want; cam_look = look
	cam_pos = cam_pos.lerp(want, minf(1.0, dt * 3.0)); cam_look = cam_look.lerp(look, minf(1.0, dt * 4.0))
	cam.look_at_from_position(cam_pos, cam_look)

func _hud() -> void:
	lbl_top.text = "%d   ♥ %d" % [int(score), s.lives]
	bar_catch.visible = ph == "forma"; bar_catch.value = catch_v * 100.0
	bar_spd.value = (s.spd - 90.0) / 250.0 * 100.0
	if ph == "forma":
		lbl_msg.text = "Agora! Toca para remar" if Wave.hk >= 0.5 else "A onda está a formar-se…"
		lbl_sub.text = "Rema quando ela levanta para a apanhar"
	elif ph == "drop":
		lbl_msg.text = "De pé!"; lbl_sub.text = "Desce a onda"
	else:
		lbl_msg.text = "No tubo!" if tube else ("Larga o dedo na crista: aéreo!" if s.x <= C + 44 and s.spd >= 185.0 else "")
		lbl_sub.text = ""

# ---------------------------------------------------------------- scripted play for screenshots
func _auto(_dt: float) -> void:
	if autoplay == "": return
	if ph == "forma" and Wave.hk > 0.62 and int(t * 60.0) % 6 == 0: paddle()
	if ph == "ride":
		match autoplay:
			"down": s.tx = C + 220
			"crest": s.tx = C + 15
			"tube": s.tx = C + 70; gap = minf(gap, 70.0)
			_: s.tx = C + 120 + sin(t * 1.5) * 90.0

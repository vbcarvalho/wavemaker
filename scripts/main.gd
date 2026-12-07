extends Node3D
## Rendering, input, camera and HUD. Rules live in game.gd.

var g: Game
var water_mats := []
var cam: Camera3D
var surfer: Surfer
var foam: Foam
var t := 0.0
var scroll := 0.0
var pool := {}          # hazard id -> Node3D
var others := []        # pooled Surfer instances for other surfers
var hud: Hud
var ui: Control
var menu: PanelContainer
var started := false

# input
var touch_down := false
var touch := {}

# testing
var shot_path := ""
var shot_frames := -1
var autoplay := ""
var wipe_kind := "catapulta"
var shot_when := ""   # e.g. drop:0.3 or tube:1.0 or air:0.2

const CAMS := [[20.0, 7.0, 4.0, -1.0, 2.5], [15.0, 7.0, -3.0, -1.0, 5.0], [18.0, 6.5, 0.0, -1.0, 2.0]]
const CAM_CLOSE := [11.0, 4.5, 5.0, -0.5, 0.5]
const CAM_TUBE := [7.5, 2.6, 12.0, -0.8, -5.0]
var cam_close := 0.0
var wipe_prev := 0.0
var cam_tube := 0.0
var cam_preset := 0
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO

func _ready() -> void:
	g = Game.new()
	_build_env(); _build_water()
	foam = Foam.new(); add_child(foam)
	surfer = Surfer.new(); add_child(surfer)
	cam = Camera3D.new(); cam.fov = 60; cam.far = 1500; add_child(cam)
	var layer := CanvasLayer.new(); add_child(layer)
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(ui)
	hud = Hud.new(); hud.main = self; hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(hud)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): shot_path = a.substr(7)
		if a.begins_with("--frames="): shot_frames = int(a.substr(9))
		if a.begins_with("--auto="): autoplay = a.substr(7)
		if a.begins_with("--cam="): cam_preset = int(a.substr(6))
		if a.begins_with("--when="): shot_when = a.substr(7)
		if a.begins_with("--wipe="): wipe_kind = a.substr(7)
	if shot_path != "" and shot_frames < 0: shot_frames = 8
	if autoplay != "": started = true
	else: _show_start()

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

# ---------------------------------------------------------------- menus
func _panel() -> VBoxContainer:
	if menu: menu.queue_free()
	menu = PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.17, 0.2, 0.92); sb.set_corner_radius_all(24); sb.set_content_margin_all(36)
	menu.add_theme_stylebox_override("panel", sb)
	menu.anchor_left = 0.06; menu.anchor_right = 0.94; menu.anchor_top = 0.12; menu.anchor_bottom = 0.88
	ui.add_child(menu)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 18); vb.alignment = BoxContainer.ALIGNMENT_CENTER; menu.add_child(vb)
	return vb

func _text(vb: Control, s: String, size: int, c := Color("#e9fbf8")) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(l); return l

func _button(vb: Control, s: String, cb: Callable, main := true) -> Button:
	var b := Button.new(); b.text = s; b.add_theme_font_size_override("font_size", 30); b.custom_minimum_size = Vector2(0, 96)
	var n := StyleBoxFlat.new(); n.bg_color = Color("#ff6b4a") if main else Color(1, 1, 1, 0.1); n.set_corner_radius_all(18); n.set_content_margin_all(16)
	b.add_theme_stylebox_override("normal", n); b.add_theme_stylebox_override("hover", n); b.add_theme_stylebox_override("pressed", n)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(cb); vb.add_child(b); return b

func _close_menu() -> void:
	if menu: menu.queue_free(); menu = null

func _show_start() -> void:
	var vb := _panel()
	_text(vb, "Wavemaker", 64, Color("#ffd35a"))
	_text(vb, "Uma onda que se adapta a ti. O realizador observa como surfas e molda cada onda para te manter no ponto certo.", 26)
	_text(vb, "• Enquanto a onda se forma, toca depressa para remar quando o marcador entra na zona verde.\n• Arrasta o dedo: para baixo desces e ganhas velocidade, para cima sobes à crista.\n• Na crista, com a barra amarela, larga o dedo para um aéreo.\n• Toque rápido ou botão golpe: afasta tubarões e orcas.\n• Cada onda tem um objetivo.", 22, Color("#cfe6e4"))
	_button(vb, "Apanhar a onda", func(): _close_menu(); started = true)

func _show_wave_end() -> void:
	var vb := _panel()
	_text(vb, "Onda %d surfada" % g.wave, 48, Color("#ffd35a"))
	_text(vb, "Objetivo: %s — %s" % [g.goal.txt, "cumprido" if g.goal.done else "falhado"], 26)
	_text(vb, "Escolhe material para a próxima. Cada opção tem um preço, e o realizador vai reagir.", 22, Color("#cfe6e4"))
	for u in g.offer:
		var uu: Dictionary = u
		_button(vb, "%s\n+ %s\n− %s" % [u.n, u.g, u.c], func(): _close_menu(); g.choose(uu), false)

func _show_over() -> void:
	var vb := _panel()
	_text(vb, "Fim da sessão", 52, Color("#ffd35a"))
	_text(vb, "%d pontos · onda %d · %d objetivos cumpridos" % [int(g.score), g.wave, g.tot.goals], 28)
	_text(vb, "Passaste %d%% do tempo em flow." % roundi(g.d.flow_t / maxf(g.t, 1.0) * 100.0), 24, Color("#cfe6e4"))
	_button(vb, "Jogar outra vez", func(): _close_menu(); g.new_game())

# ---------------------------------------------------------------- input
func _unhandled_input(e: InputEvent) -> void:
	if not started or menu: return
	if e is InputEventScreenTouch:
		if e.pressed:
			if hud.hit_strike(e.position): g.strike(); return
			if g.ph == "forma": g.paddle(); return
			touch_down = true
			var X0 := maxf(0.3, Game.X(g.s.x))
			var a := cam.unproject_position(Wave.point(X0 - 0.3)); var b := cam.unproject_position(Wave.point(X0 + 0.9))
			var d := b - a; var L := maxf(d.length(), 1.0)
			touch = {"p": e.position, "u": d / L, "ppu": L / 1.2, "sx": g.s.x, "t0": Time.get_ticks_msec(), "mv": 0.0}
		else:
			if touch_down:
				if touch.mv < 16.0 and Time.get_ticks_msec() - touch.t0 < 230: g.strike()
				else: g.try_air()
			touch_down = false
	elif e is InputEventScreenDrag and touch_down:
		touch.mv = maxf(touch.mv, (e.position - touch.p).length())
		var al: float = (e.position - touch.p).dot(touch.u)
		g.s.tx = touch.sx + al / touch.ppu / Game.U * 1.2
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: g.strike()
			KEY_E: g.try_air()

func _keys() -> void:
	var kx := 0.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_LEFT): kx += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_RIGHT): kx -= 1.0
	if kx != 0.0: g.s.tx = g.s.x + kx * g.s.agi * 0.28

# ---------------------------------------------------------------- frame
func _process(dt: float) -> void:
	dt = minf(dt, 0.05); t += dt
	if started and not menu:
		_keys(); _auto()
		g.update(dt)
		if g.over and not menu: _show_over()
		elif g.pause and not g.offer.is_empty() and not menu: _show_wave_end()
	_render(dt)
	hud.queue_redraw()
	if shot_when != "":
		var w := shot_when.split(":"); var hit := false
		match w[0]:
			"drop": hit = g.ph == "drop" and g.ph_t >= float(w[1])
			"forma": hit = g.ph == "forma" and g.hk >= float(w[1])
			"tube": hit = g.tube and cam_tube >= float(w[1])
			"air": hit = g.s.air > 0.0 and g.s.air <= g.s.airD * (1.0 - float(w[1]))
			"wipe": hit = g.s.wipe_t > 0.0 and g.s.wipe_t <= g.s.wipe_d * (1.0 - float(w[1]))
		if hit: shot_when = ""; shot_frames = 2
		elif shot_frames == 1: shot_frames = 2
	if shot_frames > 0:
		shot_frames -= 1
		if shot_frames == 0:
			get_viewport().get_texture().get_image().save_png(shot_path); get_tree().quit()

func _render(dt: float) -> void:
	Wave.hk = g.hk; Wave.lipk = g.lipk; Wave.brkk = g.brkk; Wave.zf = -g.gap * 0.02
	if g.ph != "forma": scroll += g.s.spd * dt * Game.ZF
	else: scroll += 2.0 * dt
	for m in water_mats:
		m.set_shader_parameter("tim", t); m.set_shader_parameter("zf", Wave.zf); m.set_shader_parameter("scroll", scroll)
		m.set_shader_parameter("hk", Wave.hk); m.set_shader_parameter("lipk", Wave.lipk); m.set_shader_parameter("brkk", Wave.brkk)
	var s: Dictionary = g.s
	var X0 := Game.X(s.x)
	var air := sin(PI * (1.0 - s.air / s.airD)) if s.air > 0.0 else 0.0
	var turn := clampf(absf(s.accs) / 9000.0, 0.0, 0.4)
	# paddling -> push-up -> feet on the board -> turn and drop
	var pad := 0.0; var push := 0.0; var head := NAN
	var ride_va: float = s.ang * 0.8 - 0.15
	if g.ph == "forma": pad = 1.0; head = PI * 0.5
	elif g.ph == "drop":
		push = clampf(g.ph_t / 0.35, 0.0, 1.0)
		pad = 1.0 - clampf((g.ph_t - 0.35) / 0.5, 0.0, 1.0)
		head = lerp_angle(PI * 0.5, ride_va, smoothstep(0.3, 1.2, g.ph_t))
	_camera(X0, dt)
	var wiping: bool = s.wipe_t > 0.0
	surfer.visible = wiping or autoplay != "" or not (s.inv > 0.0 and int(t * 14.0) % 2 == 1 and g.ph == "ride")
	surfer.pose(X0, 0.0, s.ang, air * 2.2, (1.0 - s.air / s.airD) * TAU if s.air > 0.0 else 0.0,
		1.0 if g.tube else (0.25 if air > 0.0 else 0.42 + turn), g.tube, clampf(s.ang * 1.2 + s.accs / 7000.0, -1, 1), t, pad, cam.global_position, head, push)
	foam.begin()
	if wiping:
		var k: float = 1.0 - s.wipe_t / s.wipe_d
		surfer.pose(X0, 0.0, s.ang, 0.0, 0.0, 0.2, false, sin(t * 22.0), t * 3.0, 0.0, cam.global_position)
		var at := surfer.wipe_pose(s.wipe_k, k, t)
		surfer.visible = k < 0.97
		var hit_k: float = {"catapulta": 0.78, "maquina": 0.88, "barriga": 0.42}[s.wipe_k]
		if wipe_prev < hit_k and k >= hit_k:
			foam.burst(Vector3(at.x, Wave.h(at.x, at.z) + 0.2, at.z), 70)
		if s.wipe_k == "maquina" and k > 0.3: foam.burst(at, 3)
		wipe_prev = k
	else: wipe_prev = 0.0
	foam.wave_foam(t)
	_hazards()
	var emit := 0
	if g.ph != "forma" and air <= 0.0: emit = int((s.spd / 60.0 + turn * 14.0) * randf_range(0.5, 1.5))
	var sideways := -1.0 if s.vx > 0.0 else 1.0
	foam.rail_spray(dt, emit, surfer.base - surfer.fwd * 1.0 * Surfer.G + surfer.side * sideways * 0.3 * Surfer.G,
		surfer.side * sideways * (1.5 + turn * 9.0) + surfer.up * (1.5 + turn * 8.0))
	foam.finish()

func _node(id, make: Callable) -> Node3D:
	if not pool.has(id):
		var n: Node3D = make.call(); add_child(n); pool[id] = n
	return pool[id]

func _hazards() -> void:
	var seen := {}
	var oi := 0
	for o in g.ob:
		var X := Game.X(o.x); var Z := Game.Z(o.y); var ko: float = (1.0 - maxf(0.0, o.ko)) if o.has("ko") else 0.0
		match o.type:
			"seccao":
				var x2: float = (g.trx() - Game.C) * o.frac * Game.U
				for i in 60:
					var u := Foam.hh(i * 3.1 + o.id % 97); var X1 := 0.15 + u * x2; var p := fposmod(t * 0.9 + Foam.hh(i), 1.0)
					foam.add(Vector3(X1, Wave.h(X1, Z) + 0.2 + p * 1.4, Z + (Foam.hh(i + 9) - 0.5) * 1.6), 1.3 + p * 1.6, 0.85 * (1.0 - p * 0.6))
			"tubarao":
				var n := _node(o.id, Creatures.shark); seen[o.id] = true
				var yaw := cos(o.t * 1.3 + o.ph) * 0.3
				Creatures.on_surface(n, X, Z, -0.36 - ko * 1.8, yaw, ko * 3.0); Creatures.swim(n, t, o.ph, 0.2 if ko > 0.0 else 1.0)
				for i in 6:
					var p := fposmod(t * 1.6 + i / 6.0, 1.0); foam.add(Vector3(X + sin(yaw) * 0.3, Wave.h(X, Z) + 0.06, Z + 0.35 - p * 1.8), 0.3 + p * 0.6, 0.55 * (1.0 - p))
			"orca":
				var n := _node(o.id, func() -> Node3D:
					var k := Creatures.orca()
					var sh := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 1; cm.bottom_radius = 1; cm.height = 0.02; sh.mesh = cm
					var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0, 0.06, 0.1, 0.35); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					sh.material_override = mt; sh.scale = Vector3(1.6, 1, Creatures.ORC * 0.55); sh.name = "sh"; k.add_child(sh); return k)
				seen[o.id] = true; Creatures.swim(n, t, o.ph, 0.2 if ko > 0.0 else 1.0)
				var sh: MeshInstance3D = n.get_node("sh")
				if o.warn > 0.0:
					Creatures.on_surface(n, X, Z, -2.8, 0.0); sh.visible = true; sh.position = Vector3(0, 2.77, 0)
					(sh.material_override as StandardMaterial3D).albedo_color.a = 0.25 + 0.14 * sin(t * 12.0)
				else:
					sh.visible = false
					var sf := maxf(0.0, sin(o.t * 1.5 + o.ph))
					Creatures.on_surface(n, X, Z, -1.0 + 0.6 * sf - ko * 2.2, o.vx * 0.01, ko * 3.0, cos(o.t * 1.5 + o.ph) * 0.12 * sf)
					if sf > 0.9:
						for i in 8:
							var p := fposmod(t * 2.0 + i / 8.0, 1.0); foam.add(Vector3(X + 0.2, Wave.h(X, Z) + 0.6 + p * 2.2, Z + 2.2), 0.4 + p * 0.9, 0.6 * (1.0 - p))
			"rocha":
				var r: float = o.r / 30.0 * 1.15
				var n := _node(o.id, func() -> Node3D: return Creatures.rock(r)); seen[o.id] = true
				Creatures.on_surface(n, X, Z, -0.1, 0.0)
				for i in 16:
					var a := i / 16.0 * TAU + t * 0.6; var p := fposmod(t * 0.8 + Foam.hh(i), 1.0); var rr := r * 1.2 + p * 0.6
					foam.add(Vector3(X + cos(a) * rr, Wave.h(X, Z) + 0.08, Z + sin(a) * rr * 1.2), 0.5 + p * 0.6, 0.7 * (1.0 - p))
			"surfista":
				if oi >= others.size():
					var sf2 := Surfer.new({"board": Color("#bfe6f2"), "rail": Color("#2f6f8a"), "top": Color("#3d3a7a"), "shorts": Color("#151515"), "skin": Color("#c98a62"), "hair": Color("#d8b46a")})
					add_child(sf2); others.append(sf2)
				var os: Surfer = others[oi]; oi += 1; os.visible = true
				os.pose(X, Z, cos(o.t * 1.5 + o.ph) * 0.3, 0.0, 0.0, 0.5, false, 0.0, t + oi, 0.0, cam.global_position)
	for i in range(oi, others.size()): others[i].visible = false
	for p in g.pods:
		for i in 3:
			var key := "%d:%d" % [p.id, i]; seen[key] = true
			var n := _node(key, Creatures.dolphin); var ph: float = p.t * 3.2 + i * 2.0
			var X := Game.X(p.x + (i - 1) * 42.0); var Z := Game.Z(p.y + absf(i - 1) * 38.0)
			Creatures.on_surface(n, X, Z, sin(ph) * 1.1 - 0.3, sin(p.t * 2.0 + i) * 0.12, 0.0, cos(ph) * 0.6); Creatures.swim(n, t, i, 1.0)
	if g.s.esc > 0.0:
		for i in 2:
			var key := "esc%d" % i; seen[key] = true
			var n := _node(key, Creatures.dolphin); var ph := t * 3.2 + i * 2.1; var sg := 1.0 if i else -1.0
			Creatures.on_surface(n, maxf(0.3, Game.X(g.s.x) + sg * 2.3), -1.2 if i else 1.0, sin(ph) * 0.9 - 0.3, 0.0, 0.0, cos(ph) * 0.55); Creatures.swim(n, t, i, 1.0)
	for p in g.pu:
		seen[p.id] = true
		var n := _node(p.id, func() -> Node3D:
			var m := MeshInstance3D.new(); m.mesh = Surfer.board_mesh(Color("#ffd35a"), Color("#e0663a")); var k := Node3D.new(); k.add_child(m); return k)
		var X := Game.X(p.x); var Z := Game.Z(p.y)
		n.transform = Transform3D(Basis(Vector3.UP, t * 2.0) * Basis(Vector3.RIGHT, -0.5) * Basis.from_scale(Vector3.ONE * 0.7), Wave.point(X, Z) + Vector3(0, 0.7 + sin(t * 3.0) * 0.15, 0))
		for i in 6:
			var a := i / 6.0 * TAU + t; foam.add(Vector3(X + cos(a) * 0.9, Wave.h(X, Z) + 0.6, Z + sin(a) * 0.9), 0.35, 0.6)
	for k in pool.keys():
		if not seen.has(k): pool[k].queue_free(); pool.erase(k)

func _camera(X0: float, dt: float) -> void:
	var sp := Wave.point(X0)
	cam_close = move_toward(cam_close, 1.0 if g.ph != "ride" else 0.0, dt * 0.8)
	cam_tube = move_toward(cam_tube, 1.0 if g.tube else 0.0, dt * (1.2 if g.tube else 0.9))
	var cp: Array = []
	for i in 5:
		var v: float = lerpf(CAMS[cam_preset][i], CAM_CLOSE[i], smoothstep(0.0, 1.0, cam_close))
		cp.append(lerpf(v, CAM_TUBE[i], smoothstep(0.0, 1.0, cam_tube)))
	var want := Vector3(sp.x + cp[0], sp.y * 0.5 + cp[1], cp[2])
	var look := Vector3(sp.x + cp[3], sp.y * 0.6 + 0.6, cp[4])
	if cam_pos == Vector3.ZERO: cam_pos = want; cam_look = look
	cam_pos = cam_pos.lerp(want, minf(1.0, dt * 3.0)); cam_look = cam_look.lerp(look, minf(1.0, dt * 4.0))
	cam.look_at_from_position(cam_pos, cam_look)

## screen position of a game point (x, y) lifted by h
func screen(x: float, y: float, h := 0.0) -> Vector2:
	var X := Game.X(x); var Z := Game.Z(y)
	return cam.unproject_position(Vector3(X, Wave.h(X, Z) + h, Z))

func behind_cam(x: float, y: float) -> bool:
	var X := Game.X(x); var Z := Game.Z(y)
	return cam.is_position_behind(Vector3(X, Wave.h(X, Z), Z))

# ---------------------------------------------------------------- scripted play for screenshots
func _auto() -> void:
	if autoplay == "": return
	if g.ph == "forma" and g.hk > 0.62 and int(t * 60.0) % 6 == 0: g.paddle()
	if g.ph == "ride":
		match autoplay:
			"down": g.s.tx = Game.C + 220
			"crest": g.s.tx = Game.C + 15
			"tube": g.s.tx = Game.C + 70; g.gap = minf(g.gap, 70.0); g.s.inv = 1.0
			"wipe":
				g.s.tx = Game.C + 120 + sin(t * 1.5) * 90.0
				if g.ph == "ride" and g.ph_t > 1.0 and g.s.wipe_t <= 0.0 and g.s.inv <= 0.0: g.wipe("teste", wipe_kind)
			"air":
				g.s.tx = Game.C + (220 if int(t * 0.7) % 2 == 0 else 10); g.s.inv = 1.0
				if g.s.x < Game.C + 40: g.try_air()
			"hazards":
				g.s.tx = Game.C + 120 + sin(t * 1.5) * 90.0; g.s.inv = 1.0
				if g.ob.size() < 4: g.mk(["tubarao", "orca", "rocha", "surfista"][randi() % 4], {"y": randf_range(150, 330)})
				if g.pods.is_empty(): g.pod(); g.pods[0].y = 250.0
			_: g.s.tx = Game.C + 120 + sin(t * 1.5) * 90.0

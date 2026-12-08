extends Node3D
## Rendering, input, the director's camera (shots and replays) and menus. Rules live in game.gd.
## Everything drawn comes from a snapshot V of the game, so a replay is just older snapshots.

var g: Game
var water_mats := []
var cam: Camera3D
var surfer: Surfer
var foam: Foam
var t := 0.0
var scroll := 0.0
var pool := {}          # hazard id -> Node3D
var others := {}        # other surfer id -> Surfer
var hud: Hud
var ui: Control
var menu: PanelContainer
var started := false
var V := {}             # what is drawn this frame (live or replay)

# input
var touch_down := false
var touch := {}

# director's camera
const SHOTS := {
	"lateral": [19.0, 6.5, 5.0, -1.0, 2.0],
	"close": [10.0, 4.0, 5.0, -0.5, 0.5],
	"tubo": [8.0, 2.4, 13.0, -0.8, -6.0],
	"aereo": [9.0, 0.8, 6.5, -0.6, 0.0],
	"wipe": [12.0, 3.5, 7.0, -1.0, -1.0],
	"golpe": [6.5, 3.0, 5.5, 0.0, 1.5],
	"drone": [4.0, 24.0, -5.0, 1.0, 7.0],
	"replay": [8.0, 2.0, -6.0, -0.5, 2.0]}
var shot := "lateral"
var shot_t := 0.0
var cam_p := []
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var golpe_t := 0.0
var golpe_at := Vector3.ZERO
var drone_t := 0.0
var drone_cd := 12.0
var slow_until := 0
var ko_prev := {}
var wipe_prev := 0.0
var comp_s := 0.0
var carve_s := 0.0

# replay
var rec := []            # snapshots of the current wave
var best := {}           # best manoeuvre of the wave {t, v, k}
var replay := []         # frames being replayed
var replay_i := 0.0
var replay_name := ""

# testing
var shot_path := ""
var shot_frames := -1
var autoplay := ""
var shot_when := ""
var wipe_kind := "catapulta"
var closeup := Vector3.ZERO
var closeup_look_y := 0.0

func _ready() -> void:
	g = Game.new()
	_build_env(); _build_water()
	foam = Foam.new(); add_child(foam)
	surfer = Surfer.new({}, true, false, true); add_child(surfer)
	cam = Camera3D.new(); cam.fov = 60; cam.far = 1500; add_child(cam)
	var layer := CanvasLayer.new(); add_child(layer)
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(ui)
	hud = Hud.new(); hud.main = self; hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(hud)
	cam_p = SHOTS.lateral.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): shot_path = a.substr(7)
		if a.begins_with("--frames="): shot_frames = int(a.substr(9))
		if a.begins_with("--auto="): autoplay = a.substr(7)
		if a.begins_with("--when="): shot_when = a.substr(7)
		if a.begins_with("--wipe="): wipe_kind = a.substr(7)
		if a.begins_with("--closeup="):
			var c := a.substr(10).split(","); closeup = Vector3(float(c[0]), float(c[1]), float(c[2]))
			if c.size() > 3: closeup_look_y = float(c[3])
	if shot_path != "" and shot_frames < 0: shot_frames = 8
	if autoplay != "": started = true
	else: _show_start()
	V = _snap()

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
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.17, 0.2, 0.92); sb.set_corner_radius_all(24); sb.set_content_margin_all(34)
	menu.add_theme_stylebox_override("panel", sb)
	menu.anchor_left = 0.05; menu.anchor_right = 0.95; menu.anchor_top = 0.1; menu.anchor_bottom = 0.9
	ui.add_child(menu)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 16); vb.alignment = BoxContainer.ALIGNMENT_CENTER; menu.add_child(vb)
	return vb

func _text(vb: Control, s: String, size: int, c := Color("#e9fbf8")) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(l); return l

func _button(vb: Control, s: String, cb: Callable, main := true) -> Button:
	var b := Button.new(); b.text = s; b.add_theme_font_size_override("font_size", 30); b.custom_minimum_size = Vector2(0, 92)
	var n := StyleBoxFlat.new(); n.bg_color = Color("#ff6b4a") if main else Color(1, 1, 1, 0.1); n.set_corner_radius_all(18); n.set_content_margin_all(16)
	b.add_theme_stylebox_override("normal", n); b.add_theme_stylebox_override("hover", n); b.add_theme_stylebox_override("pressed", n)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(cb); vb.add_child(b); return b

func _close_menu() -> void:
	if menu: menu.queue_free(); menu = null

func _show_start() -> void:
	var vb := _panel()
	_text(vb, "Wavemaker", 64, Color("#ffd35a"))
	_text(vb, "Campeonato de Pipeline. Cada bateria tem 3 ondas e contam as tuas duas melhores notas. Fica nos 2 primeiros para passar de ronda e ganha a final.", 24)
	_text(vb, "• Toca depressa para remar quando a onda levanta.\n• Arrasta o dedo para descer e subir na face.\n• Manobras: bottom turn (vira para cima no fundo), cutback (volta a descer a meio), batida (vira para baixo junto à crista), floater (passa por cima de uma secção), tubo.\n• Aéreo: larga o dedo na crista. Desliza para o lado ao largar para um 360.\n• Golpe (toque rápido): pontapé em tubarões e orcas, ou empurra outros surfistas (os juízes não gostam).", 21, Color("#cfe6e4"))
	_button(vb, "Entrar na água", func(): _close_menu(); started = true)

func _show_judges() -> void:
	var vb := _panel()
	_text(vb, "%s · onda %d de %d" % [Game.ROUNDS[g.rnd], g.heat_wave, Game.HEAT_WAVES], 24, Color("#7ff0dd"))
	_text(vb, "%.2f" % g.last_score, 84, Color("#ffd35a"))
	var cards := ""
	var lo := 0; var hi := 0
	for i in g.last_judges.size():
		if g.last_judges[i] < g.last_judges[lo]: lo = i
		if g.last_judges[i] > g.last_judges[hi]: hi = i
	if hi == lo: hi = (lo + 1) % 5
	for i in g.last_judges.size():
		cards += ("(%.1f)" if i == lo or i == hi else "%.1f") % g.last_judges[i] + "   "
	_text(vb, "Juízes: " + cards.strip_edges(), 24)
	var mans := {}
	for m in g.wave_log:
		if m.k != "pouco": mans[Game.MAN[m.k][0]] = mans.get(Game.MAN[m.k][0], 0) + 1
	var parts := []
	for k in mans: parts.append(k + (" ×%d" % mans[k] if mans[k] > 1 else ""))
	_text(vb, ("Manobras: " + ", ".join(parts)) if parts.size() > 0 else "Sem manobras: os juízes só viram uma descida.", 22, Color("#cfe6e4"))
	if g.pen_log.size() > 0: _text(vb, "Penalizações: " + ", ".join(g.pen_log), 22, Color("#ffb38a"))
	_standings(vb)
	_button(vb, "Próxima onda" if g.heat_wave < Game.HEAT_WAVES else "Resultado da bateria", func(): _close_menu(); g.after_judges(); rec.clear(); best = {})

func _standings(vb: Control) -> void:
	var rows := g.standings()
	var s := ""
	for i in rows.size():
		var r: Dictionary = rows[i]
		var sc := []
		for x in r.scores: sc.append("%.2f" % x)
		s += "%d.º  %s  %.2f   (%s)\n" % [i + 1, r.n, r.tot, ", ".join(sc)]
	_text(vb, s.strip_edges(), 24, Color.WHITE)
	var m: Dictionary = g.mission
	_text(vb, "Missão: %s — %s" % [m.txt, "cumprida (+1,0)" if m.done else ("%s/%d" % [("%.1f" % m.p) if m.k == "tubo_s" else str(int(m.p)), m.N])], 20, Color("#ffe9a8"))

func _show_heat() -> void:
	var vb := _panel()
	var place := g.my_place(); var final := g.rnd == Game.ROUNDS.size() - 1
	var ok := (final and place == 1) or (not final and place <= 2)
	_text(vb, "%s terminada" % Game.ROUNDS[g.rnd], 30, Color("#7ff0dd"))
	_text(vb, ("Passaste!" if ok else "Eliminado") if not final else ("Campeão de Pipeline!" if ok else "%d.º na final" % place), 56, Color("#ffd35a") if ok else Color("#ffb38a"))
	_standings(vb)
	_button(vb, "Continuar", func(): _close_menu(); g.after_heat())

func _show_gear() -> void:
	var vb := _panel()
	_text(vb, "Próxima: %s" % Game.ROUNDS[g.rnd], 40, Color("#ffd35a"))
	_text(vb, "Escolhe material. Cada opção tem um preço, e o realizador vai reagir.", 22, Color("#cfe6e4"))
	for u in g.offer:
		var uu: Dictionary = u
		_button(vb, "%s\n+ %s\n− %s" % [u.n, u.g, u.c], func(): _close_menu(); g.choose(uu), false)

func _show_over() -> void:
	var vb := _panel()
	_text(vb, "Campeão!" if g.won_tour else "Fim do campeonato", 56, Color("#ffd35a"))
	_text(vb, "Chegaste a: %s · melhor onda %.2f · %d missões cumpridas" % [Game.ROUNDS[g.rnd], g.tot.best, g.tot.missions], 26)
	if g.tot.push > 0: _text(vb, "Empurraste %d surfistas. Os locais lembram-se." % g.tot.push, 22, Color("#ffb38a"))
	_text(vb, "Estiveste %d%% do tempo em flow." % roundi(g.d.flow_t / maxf(g.t, 1.0) * 100.0), 22, Color("#cfe6e4"))
	_button(vb, "Jogar outra vez", func(): _close_menu(); g.new_game(); rec.clear(); best = {})

# ---------------------------------------------------------------- input
func _unhandled_input(e: InputEvent) -> void:
	if not started or menu: return
	if not replay.is_empty():
		if e is InputEventScreenTouch and e.pressed: replay_i = 1e9
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if hud.hit_strike(e.position): g.strike(); return
			if g.ph == "forma": g.paddle(); return
			touch_down = true
			var X0 := maxf(0.3, Game.X(g.s.x))
			var a := cam.unproject_position(Wave.point(X0 - 0.3)); var b := cam.unproject_position(Wave.point(X0 + 0.9))
			var d := b - a; var L := maxf(d.length(), 1.0)
			touch = {"p": e.position, "u": d / L, "ppu": L / 1.2, "sx": g.s.x, "t0": Time.get_ticks_msec(), "mv": 0.0, "last": e.position, "vel": Vector2.ZERO}
		else:
			if touch_down:
				if touch.mv < 16.0 and Time.get_ticks_msec() - touch.t0 < 230: g.strike()
				else:
					# a sideways flick while letting go asks for a 360
					var perp: float = absf(touch.vel.dot(Vector2(-touch.u.y, touch.u.x)))
					g.try_air(perp > 900.0)
			touch_down = false
	elif e is InputEventScreenDrag and touch_down:
		touch.mv = maxf(touch.mv, (e.position - touch.p).length())
		touch.vel = touch.vel.lerp(e.velocity, 0.5)
		var al: float = (e.position - touch.p).dot(touch.u)
		g.s.tx = touch.sx + al / touch.ppu / Game.U * 1.2
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: g.strike()
			KEY_E: g.try_air()
			KEY_R: g.try_air(true)

func _keys() -> void:
	var kx := 0.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_LEFT): kx += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_RIGHT): kx -= 1.0
	if kx != 0.0: g.s.tx = g.s.x + kx * g.s.agi * 0.28

# ---------------------------------------------------------------- frame
func _process(dt_in: float) -> void:
	var real_dt := minf(dt_in / maxf(Engine.time_scale, 0.01), 0.05)
	if slow_until > 0 and Time.get_ticks_msec() > slow_until: Engine.time_scale = 1.0; slow_until = 0
	var dt := minf(dt_in, 0.05); t += dt
	if not replay.is_empty():
		_replay_step(real_dt)
	elif started and not menu:
		_keys(); _auto()
		g.update(dt)
		_events()
		V = _snap()
		if g.ph != "forma" and not g.pause: _record()
		if g.stage == "judges" and not menu: _start_replay()
		elif g.stage == "heat" and not menu: _show_heat()
		elif g.stage == "gear" and not menu: _show_gear()
		elif g.stage == "over" and not menu: _show_over()
	_render(dt)
	hud.queue_redraw()
	_test_shots()

func _events() -> void:
	for e in g.events:
		match e.e:
			"ko", "push":
				golpe_t = 1.5; _slowmo(0.22, 450); golpe_at = Wave.point(Game.X(g.s.x), 0.0)
				for o in g.ob:
					if o.id == e.id: golpe_at = Wave.point(Game.X(o.x), Game.Z(o.y))
				shot = "golpe"; cam_p = SHOTS.golpe.duplicate(); cam_pos = Vector3.ZERO
			"bump": _slowmo(0.4, 200)
			"snap": foam.burst(surfer.base + Vector3(0, 0.6, 0), 40)
			"man":
				if e.v > best.get("v", 0.0) and e.k != "pouco": best = {"t": g.t, "v": e.v, "k": e.k}
	g.events.clear()

func _slowmo(scale: float, ms: int) -> void:
	if autoplay != "": return
	Engine.time_scale = scale; slow_until = Time.get_ticks_msec() + ms

# ---------------------------------------------------------------- snapshots and replays
func _snap() -> Dictionary:
	var s: Dictionary = g.s
	var obs := []
	for o in g.ob:
		obs.append({"id": o.id, "type": o.type, "x": o.x, "y": o.y, "t": o.t, "ph": o.ph, "warn": o.warn, "vx": o.vx, "ko": o.get("ko", -1.0),
			"fall": o.get("fall", 0.0), "frac": o.get("frac", 0.0), "r": o.r})
	var pds := []
	for p in g.pods: pds.append({"id": p.id, "x": p.x, "y": p.y, "t": p.t})
	return {"t": g.t, "ph": g.ph, "ph_t": g.ph_t, "gap": g.gap, "hk": g.hk, "lipk": g.lipk, "brkk": g.brkk, "tube": g.tube, "trx": g.trx(),
		"s": {"x": s.x, "ang": s.ang, "air": s.air, "airD": s.airD, "air360": s.air360, "accs": s.accs, "vx": s.vx, "spd": s.spd, "wipe_t": s.wipe_t,
			"wipe_d": s.wipe_d, "wipe_k": s.wipe_k, "esc": s.esc, "sk": s.sk, "alt": s.alt, "inv": s.inv}, "ob": obs, "pods": pds}

func _record() -> void:
	rec.append(V)
	if rec.size() > 1800: rec.pop_front()

func _start_replay() -> void:
	replay = []
	if not best.is_empty():
		for f in rec:
			if f.t >= best.t - 2.4 and f.t <= best.t + 1.4: replay.append(f)
	if replay.size() < 20 or (autoplay != "" and autoplay != "judge"):
		replay = []; _show_judges(); return
	replay_i = 0.0; replay_name = Game.MAN[best.k][0]
	shot = "replay"

func _replay_step(dt: float) -> void:
	replay_i += dt * 60.0 * 0.45
	var i := int(replay_i)
	if i >= replay.size():
		replay = []; shot = "lateral"; V = _snap(); _show_judges(); return
	V = replay[i]

# ---------------------------------------------------------------- drawing
func _render(dt: float) -> void:
	Wave.hk = V.hk; Wave.lipk = V.lipk; Wave.brkk = V.brkk; Wave.zf = -V.gap * 0.02
	var s: Dictionary = V.s
	if V.ph != "forma": scroll += s.spd * dt * Game.ZF
	else: scroll += 2.0 * dt
	for m in water_mats:
		m.set_shader_parameter("tim", t); m.set_shader_parameter("zf", Wave.zf); m.set_shader_parameter("scroll", scroll)
		m.set_shader_parameter("hk", Wave.hk); m.set_shader_parameter("lipk", Wave.lipk); m.set_shader_parameter("brkk", Wave.brkk)
	var X0 := Game.X(s.x)
	var air := sin(PI * (1.0 - s.air / s.airD)) if s.air > 0.0 else 0.0
	var turn := clampf(absf(s.accs) / 9000.0, 0.0, 0.4)
	comp_s = lerpf(comp_s, clampf(absf(s.accs) / 7000.0, 0.0, 1.0) * (1.0 if s.x > Game.C + 140.0 else 0.6), minf(1.0, dt * 5.0))
	carve_s = lerpf(carve_s, clampf(s.accs / 6000.0, -1.0, 1.0), minf(1.0, dt * 4.0))
	# paddling -> push-up -> feet on the board -> turn and drop
	var pad := 0.0; var push := 0.0; var head := NAN
	var ride_va: float = s.ang * 0.8 - 0.15
	if V.ph == "forma": pad = 1.0; head = PI * 0.5
	elif V.ph == "drop":
		push = clampf(V.ph_t / 0.35, 0.0, 1.0)
		pad = 1.0 - clampf((V.ph_t - 0.35) / 0.5, 0.0, 1.0)
		head = lerp_angle(PI * 0.5, ride_va, smoothstep(0.3, 1.2, V.ph_t))
	_camera(X0, dt)
	var wiping: bool = s.wipe_t > 0.0
	var kick := sin(PI * (1.0 - s.sk / 0.35)) if s.sk > 0.0 else 0.0
	var spin := 0.0
	if s.air > 0.0: spin = (1.0 - s.air / s.airD) * TAU * (2.0 if s.air360 else 1.0)
	surfer.visible = wiping or autoplay != "" or not (s.inv > 0.0 and int(t * 14.0) % 2 == 1 and V.ph == "ride")
	surfer.pose(X0, 0.0, s.ang, air * 2.2, spin, 1.0 if V.tube else (0.25 if air > 0.0 else 0.42 + turn), V.tube,
		clampf(s.ang * 1.2 + s.accs / 7000.0, -1, 1), t, pad, cam.global_position, head, push, kick, s.alt, {"comp": comp_s, "carve": carve_s})
	foam.begin()
	if wiping:
		var k: float = 1.0 - s.wipe_t / s.wipe_d
		surfer.pose(X0, 0.0, s.ang, 0.0, 0.0, 0.2, false, sin(t * 22.0), t * 3.0, 0.0, cam.global_position)
		var at := surfer.wipe_pose(s.wipe_k, k, t)
		surfer.visible = k < 0.97
		var hit_k: float = {"catapulta": 0.78, "maquina": 0.88, "barriga": 0.42}[s.wipe_k]
		if wipe_prev < hit_k and k >= hit_k: foam.burst(Vector3(at.x, Wave.h(at.x, at.z) + 0.2, at.z), 70)
		if s.wipe_k == "maquina" and k > 0.3: foam.burst(at, 3)
		wipe_prev = k
	else: wipe_prev = 0.0
	foam.wave_foam(t)
	_hazards()
	var emit := 0
	if V.ph != "forma" and air <= 0.0 and not wiping: emit = int((s.spd / 60.0 + turn * 14.0) * randf_range(0.5, 1.5))
	var sideways := -1.0 if s.vx > 0.0 else 1.0
	foam.rail_spray(dt, emit, surfer.base - surfer.fwd * 1.0 * Surfer.G + surfer.side * sideways * 0.3 * Surfer.G,
		surfer.side * sideways * (1.5 + turn * 9.0) + surfer.up * (1.5 + turn * 8.0))
	foam.finish()

func _node(id, make: Callable) -> Node3D:
	if not pool.has(id):
		var n: Node3D = make.call(); add_child(n); pool[id] = n
	return pool[id]

func _splash_once(id, kp: float, at_k: float, p: Vector3, n: int) -> void:
	var prev: float = ko_prev.get(id, 0.0)
	if prev < at_k and kp >= at_k: foam.burst(p, n)
	ko_prev[id] = kp

func _hazards() -> void:
	var seen := {}
	var oseen := {}
	for o in V.ob:
		var X := Game.X(o.x); var Z := Game.Z(o.y)
		var kp: float = clampf(1.0 - o.ko / 1.6, 0.0, 1.0) if o.ko >= 0.0 else 0.0   # 0..1 through the knock-out
		match o.type:
			"seccao":
				# a stretch of the wave breaking early. First the lip is thrown from the crest as a white sheet
				# that lands on the face at x2; then it leaves a band of whitewater on the face that slowly fades,
				# while the wave beyond stays open
				var x2: float = maxf((V.trx - Game.C) * o.frac * Game.U, 1.5)
				var H := Wave.h(0.0, Z) + 0.25; var Hl := Wave.h(x2, Z) + 0.15
				var fall := clampf(o.t / 1.1, 0.0, 1.0); var after := clampf((o.t - 1.0) / 0.5, 0.0, 1.0)
				if after < 1.0:
					for i in 480:
						var zz := Z + (Foam.hh(i + 9.0) - 0.5) * 5.0
						var u := Foam.hh(i * 3.7 + float(o.id % 97)) * fall
						var X1 := x2 * u; var Y := H + 0.9 * u * (1.0 - u) * 2.0 + (Hl - H) * u * u
						foam.add(Vector3(X1, Y + (Foam.hh(i + 21.0) - 0.5) * 0.15, zz), 0.8 + 0.4 * Foam.hh(i + 3.0), 0.7 * (1.0 - after))
				if fall >= 1.0:
					# explosion where the lip landed, then the whitewater band
					for i in 70:
						var p := fposmod(t * 0.9 + Foam.hh(i + 77.0), 1.0); var k := 1.0 - 0.6 * after
						foam.add(Vector3(x2 + (Foam.hh(i + 5.0) - 0.3) * 1.6 * (0.5 + p), Hl + 0.1 + p * 2.4 * k * (1.0 - 0.4 * p), Z + (Foam.hh(i + 13.0) - 0.5) * 5.0), 0.7 + 1.2 * p, 0.85 * (1.0 - p))
					var fade := clampf(1.0 - (o.t - 1.0) / 6.0, 0.45, 1.0)
					for i in 260:
						var X1 := 0.3 + (x2 + 0.6) * Foam.hh(i + 401.0); var zz := Z + (Foam.hh(i + 402.0) - 0.5) * 5.4
						foam.add(Vector3(X1 + 0.15 * sin(t * 1.7 + i), Wave.h(X1, zz) + 0.25 + 0.25 * Foam.hh(i + 403.0) + 0.08 * sin(t * 2.3 + i), zz), 0.8 + 0.9 * Foam.hh(i + 404.0), 0.75 * fade)
			"tubarao":
				var n := _node(o.id, Creatures.shark); seen[o.id] = true
				var yaw := cos(o.t * 1.3 + o.ph) * 0.3
				if kp > 0.0:
					# kicked: launched out of the water, spinning, then a splash
					var up := 4.2 * sin(PI * minf(kp * 1.3, 1.0))
					Creatures.on_surface(n, X + kp * 3.0, Z + kp * 1.5, -0.25 + up - maxf(0.0, kp - 0.77) * 6.0, yaw + kp * 5.0, kp * TAU * 1.5, kp * 4.0)
					_splash_once(o.id, kp, 0.77, Wave.point(X + 2.3, Z + 1.2), 60)
				else:
					Creatures.on_surface(n, X, Z, -0.25, yaw); Creatures.swim(n, t, o.ph, 1.0)
					for i in 6:
						var p := fposmod(t * 1.6 + i / 6.0, 1.0); foam.add(Vector3(X + sin(yaw) * 0.3, Wave.h(X, Z) + 0.06, Z + 0.35 - p * 1.8), 0.3 + p * 0.6, 0.55 * (1.0 - p))
			"orca":
				var n := _node(o.id, func() -> Node3D:
					var k := Creatures.orca()
					var sh := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 1; cm.bottom_radius = 1; cm.height = 0.02; sh.mesh = cm
					var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0, 0.06, 0.1, 0.35); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					sh.material_override = mt; sh.scale = Vector3(1.1, 1, Creatures.ORC * 0.4); sh.name = "sh"; k.add_child(sh); return k)
				seen[o.id] = true
				var sh: MeshInstance3D = n.get_node("sh")
				if kp > 0.0:
					# kicked: a breach and a belly flop on its side
					sh.visible = false
					var up := 3.4 * sin(PI * minf(kp * 1.2, 1.0))
					Creatures.on_surface(n, X + kp * 1.5, Z, -0.65 + up - maxf(0.0, kp - 0.83) * 6.0, o.vx * 0.01, minf(1.0, kp * 1.4) * PI * 0.55, sin(PI * kp) * 0.6)
					_splash_once(o.id, kp, 0.83, Wave.point(X + 1.5, Z), 120)
				elif o.warn > 0.0:
					Creatures.on_surface(n, X, Z, -2.0, 0.0); sh.visible = true; sh.position = Vector3(0, 1.97, 0)
					(sh.material_override as StandardMaterial3D).albedo_color.a = 0.25 + 0.14 * sin(t * 12.0)
				else:
					sh.visible = false; Creatures.swim(n, t, o.ph, 1.0)
					var sf := maxf(0.0, sin(o.t * 1.5 + o.ph))
					Creatures.on_surface(n, X, Z, -0.7 + 0.42 * sf, o.vx * 0.01, 0.0, cos(o.t * 1.5 + o.ph) * 0.12 * sf)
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
				oseen[o.id] = true
				if not others.has(o.id):
					var cols: Array = [["#3d3a7a", "#bfe6f2"], ["#2e7d4f", "#f2e1bf"], ["#7a2e5e", "#d4f0ff"], ["#1f1f1f", "#ffd1a8"]][o.id % 4]
					var sf2 := Surfer.new({"board": Color(cols[1]), "rail": Color("#2f6f8a"), "top": Color(cols[0]), "shorts": Color("#151515"), "skin": Color("#c98a62"), "hair": Color("#d8b46a")}, true, o.id % 2 == 0)
					add_child(sf2); others[o.id] = sf2
				var os: Surfer = others[o.id]; os.visible = true
				os.pose(X, Z, cos(o.t * 1.5 + o.ph) * 0.3, 0.0, 0.0, 0.5, false, 0.0, t + o.ph, 0.0, cam.global_position)
				if o.fall > 0.0:
					var k: float = 1.0 - o.fall / 1.9
					os.pose(X, Z, 0.0, 0.0, 0.0, 0.2, false, sin(t * 22.0 + o.ph), t * 3.0, 0.0, cam.global_position)
					var at := os.wipe_pose("catapulta", k, t)
					os.visible = k < 0.97
					_splash_once(o.id, k, 0.78, Vector3(at.x, Wave.h(at.x, at.z) + 0.2, at.z), 60)
	for k in others.keys():
		if not oseen.has(k): others[k].queue_free(); others.erase(k)
	for p in V.pods:
		for i in 3:
			var key := "%d:%d" % [p.id, i]; seen[key] = true
			var n := _node(key, Creatures.dolphin); var ph: float = p.t * 3.2 + i * 2.0
			var X := Game.X(p.x + (i - 1) * 42.0); var Z := Game.Z(p.y + absf(i - 1) * 38.0)
			Creatures.on_surface(n, X, Z, sin(ph) * 1.1 - 0.3, sin(p.t * 2.0 + i) * 0.12, 0.0, cos(ph) * 0.6); Creatures.swim(n, t, i, 1.0)
	if V.s.esc > 0.0:
		for i in 2:
			var key := "esc%d" % i; seen[key] = true
			var n := _node(key, Creatures.dolphin); var ph := t * 3.2 + i * 2.1; var sg := 1.0 if i else -1.0
			Creatures.on_surface(n, maxf(0.3, Game.X(V.s.x) + sg * 2.3), -1.2 if i else 1.0, sin(ph) * 0.9 - 0.3, 0.0, 0.0, cos(ph) * 0.55); Creatures.swim(n, t, i, 1.0)
	for k in pool.keys():
		if not seen.has(k): pool[k].queue_free(); pool.erase(k)

# ---------------------------------------------------------------- the director's camera
func _choose_shot(dt: float) -> String:
	var s: Dictionary = V.s
	if not replay.is_empty():
		if V.tube: return "tubo"
		if s.air > 0.0: return "aereo"
		return "replay"
	golpe_t = maxf(0.0, golpe_t - dt)
	if golpe_t > 0.0: return "golpe"
	if s.wipe_t > 0.0: return "wipe"
	if V.ph != "ride": return "close"
	if V.tube: return "tubo"
	if s.air > 0.0: return "aereo"
	drone_t = maxf(0.0, drone_t - dt); drone_cd -= dt
	if drone_t > 0.0: return "drone"
	if drone_cd <= 0.0 and g.d.state == "flow" and autoplay == "":
		drone_cd = randf_range(14.0, 22.0); drone_t = 3.5; return "drone"
	return "lateral"

func _camera(X0: float, dt: float) -> void:
	var want_shot := _choose_shot(dt)
	if want_shot != shot:
		shot = want_shot; shot_t = 0.0
	shot_t += dt
	var target: Array = SHOTS[shot]
	var rate := 2.2
	if shot == "aereo": rate = 3.5
	if shot == "drone": rate = 1.2
	for i in 5: cam_p[i] = lerpf(cam_p[i], target[i], minf(1.0, dt * rate))
	var sp := Wave.point(X0)
	var cp := cam_p
	if shot == "replay":
		# slow orbit around the surfer for replays
		var a := -0.9 + shot_t * 0.3
		cp = [9.0 + 1.5 * cos(a), 3.0, 8.0 * sin(a), -0.5, 0.0]
	var want := Vector3(sp.x + cp[0], sp.y * 0.5 + cp[1], cp[2])
	var look := Vector3(sp.x + cp[3], sp.y * 0.6 + 0.6, cp[4])
	if shot == "aereo": look.y += 1.5
	if shot == "golpe":
		# frame the surfer and what was hit, with room above for it to fly
		var mid := sp.lerp(golpe_at, 0.5) + Vector3(0, 1.8, 0)
		var sep := sp.distance_to(golpe_at)
		look = mid; want = mid + Vector3(8.0 + sep, 2.0, 6.0 + sep * 0.5)
	if closeup != Vector3.ZERO:
		want = surfer.base + closeup; look = surfer.base + Vector3(0, 0.55 if closeup_look_y == 0.0 else closeup_look_y, 0); cam_pos = want; cam_look = look
	if cam_pos == Vector3.ZERO: cam_pos = want; cam_look = look
	var follow := 1.0 if shot == "replay" else 4.0
	cam_pos = cam_pos.lerp(want, minf(1.0, dt * follow)); cam_look = cam_look.lerp(look, minf(1.0, dt * 5.0))
	cam.look_at_from_position(cam_pos, cam_look)

## screen position of a game point (x, y) lifted by h
func screen(x: float, y: float, h := 0.0) -> Vector2:
	var X := Game.X(x); var Z := Game.Z(y)
	return cam.unproject_position(Vector3(X, Wave.h(X, Z) + h, Z))

func behind_cam(x: float, y: float) -> bool:
	var X := Game.X(x); var Z := Game.Z(y)
	return cam.is_position_behind(Vector3(X, Wave.h(X, Z), Z))

# ---------------------------------------------------------------- scripted play for screenshots
func _test_shots() -> void:
	if shot_when != "":
		var w := shot_when.split(":"); var hit := false
		match w[0]:
			"drop": hit = g.ph == "drop" and g.ph_t >= float(w[1])
			"forma": hit = g.ph == "forma" and g.hk >= float(w[1])
			"tube": hit = g.tube and shot == "tubo" and shot_t >= float(w[1])
			"air": hit = g.s.air > 0.0 and g.s.air <= g.s.airD * (1.0 - float(w[1]))
			"wipe": hit = g.s.wipe_t > 0.0 and g.s.wipe_t <= g.s.wipe_d * (1.0 - float(w[1]))
			"golpe": hit = golpe_t > 0.0 and golpe_t <= 1.5 - float(w[1])
			"judges": hit = menu != null and g.stage == "judges"
			"drone": hit = shot == "drone" and shot_t >= float(w[1])
			"replay": hit = not replay.is_empty() and replay_i >= float(w[1])
		if hit: shot_when = ""; shot_frames = 2
		elif shot_frames == 1: shot_frames = 2
	if shot_frames > 0:
		shot_frames -= 1
		if shot_frames == 0:
			get_viewport().get_texture().get_image().save_png(shot_path); get_tree().quit()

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
				if g.ph_t > 1.0 and g.s.wipe_t <= 0.0 and g.s.inv <= 0.0: g.wipe("teste", wipe_kind)
			"air":
				g.s.tx = Game.C + (220 if int(t * 0.7) % 2 == 0 else 10); g.s.inv = 1.0
				if g.s.x < Game.C + 40: g.try_air(true)
			"golpe":
				g.s.tx = Game.C + 120; g.s.inv = 1.0
				if g.ob.is_empty(): g.mk("tubarao", {"y": Game.SY - 12.0, "x": Game.C + 150})
				if g.s.scd <= 0.0: g.strike()
			"push":
				g.s.tx = Game.C + 120; g.s.inv = 1.0; g.spawn_t = 99.0; g.d.tick = 0.0
				for o in g.ob: if o.type != "surfista": o.y = 2000.0
				if g.ob.is_empty(): g.mk("surfista", {"y": Game.SY - 20.0, "x": Game.C + 140})
				if g.s.scd <= 0.0: g.strike()
			"judge":
				g.s.tx = Game.C + (230 if int(t * 1.2) % 2 == 0 else 20); g.s.inv = 1.0; g.WAVE = 8.0
			"seccao":
				g.s.tx = Game.C + 160.0; g.s.inv = 1.0
				if not g.ob.any(func(o): return o.type == "seccao"): g.mk("seccao", {"y": 300.0})
			"hazards":
				g.s.tx = Game.C + 120 + sin(t * 1.5) * 90.0; g.s.inv = 1.0
				if g.ob.size() < 3: g.mk(["tubarao", "orca", "surfista"][randi() % 3], {"y": randf_range(150, 330)})
				if g.pods.is_empty(): g.pod(); g.pods[0].y = 250.0
			_: g.s.tx = Game.C + 120 + sin(t * 1.5) * 90.0

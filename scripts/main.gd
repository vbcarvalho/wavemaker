extends Node3D
## Rendering, input, the director's camera (shots and replays) and menus. Rules live in game.gd.
## Everything drawn comes from a snapshot V of the game, so a replay is just older snapshots.

var g: Game
var water_mats := []
var cam: Camera3D
var surfer: Surfer
var foam: Foam
var scenery: Scenery
var t := 0.0
var scroll := 0.0
var pool := {}          # hazard id -> Node3D
var others := {}        # other surfer id -> Surfer
var rival_pool := {"bryce": [], "kate": [], "sophie": [], "adam": [], "remy": []}
var hud: Hud
var sound: Sound
var ui: Control
var menu: PanelContainer
var sky_mat: ProceduralSkyMaterial
var env_ref: Environment
var sun_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var cur_glow := Color(0.22, 0.88, 0.80)
var font_disp: FontVariation
var font_bold: FontVariation
var started := false
var paused := false
var customizing := false
var active_menu := ""
var last_land := true
var V := {}             # what is drawn this frame (live or replay)

const RIVAL_STYLES := [
	{"top": "#1e88e5", "board": "#dff4ff", "rail": "#155fa0", "hair": "#d8b46a"},
	{"top": "#f4b400", "board": "#fff6db", "rail": "#c77c02", "hair": "#3b2618"},
	{"top": "#1fa463", "board": "#e5faef", "rail": "#146c43", "hair": "#7a4424"},
	{"top": "#9b51e0", "board": "#f3e8ff", "rail": "#5e2a96", "hair": "#1f1a17"},
	{"top": "#eef4f7", "board": "#ffd8b8", "rail": "#e0663a", "hair": "#b88746"},
	{"top": "#00acc1", "board": "#e0f9fc", "rail": "#006978", "hair": "#4a3222"},
]

# input
var touch_down := false
var steer_idx := -1
var touch := {}
var air_idx := -1
var air_p0 := Vector2.ZERO
var air_fired := false
var air_buf_t := 0.0
var air_buf_spin := false
var kb_mode := false

# director's camera
const SHOTS := {
	"lateral": [17.0, 5.4, 4.4, -0.8, 1.8],
	"custom": [7.2, 2.05, 2.6, -0.35, 0.35],
	"close": [8.5, 3.2, 4.2, -0.4, 0.4],
	"tubo": [6.8, 2.0, 11.2, -0.6, -5.0],
	"housing": [4.2, 0.42, 4.8, -0.4, 1.2],
	"tele": [28.0, 6.2, 9.5, -0.4, 1.5],
	"aereo": [8.2, 0.9, 5.8, -0.5, 0.0],
	"wipe": [2.35, 1.05, 2.15, 0.0, 0.0],
	"mordida": [1.85, 0.34, 1.85, 0.0, 0.0],
	"saida": [5.6, 2.2, -2.9, -0.2, 0.2],
	"golpe": [3.5, 1.35, 3.3, 0.0, 0.45],
	"drone": [3.5, 19.0, -4.2, 0.8, 5.8],
	"replay": [7.2, 1.8, -5.4, -0.4, 1.8]}
var shot := "lateral"
var cam_mode := "auto"   # "auto" (director + water housing + tele + barrel POV), "pov", "housing", "tele"
var shot_t := 0.0
var cam_p := []
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var cam_roll := 0.0
var pov_dir := Vector3.ZERO
var pov_up_s := Vector3.UP
var golpe_t := 0.0
var golpe_at := Vector3.ZERO
var drone_t := 0.0
var drone_cd := 12.0
var tele_t := 0.0
var tele_cd := 18.0
var slow_until := 0
var ko_prev := {}
var wipe_prev := 0.0
var comp_s := 0.0
var carve_s := 0.0
var pad_ph := 0.0
var pump_ph := 0.0
var pump_pulse_cd := 0.0
var wall_haptic_cd := 0.0
var wipe_at := Vector3.ZERO
var wipe_shake := 0.0
var wipe_bounce_hit := false
var golpe_flash := 0.0
var golpe_shake := 0.0
var strike_fx_cd := 0.0
var start_cta: Button
var start_cta_sb: StyleBoxFlat
var haptic_q := []
var ghost_surfer: Surfer
var ghost_vis := false
var ghost_head_w := Vector3.ZERO
var share_toast := ""
var face_state := {}
var face_raw_img: Image
var face_baked_img: Image
var face_preview_tr: TextureRect
var face_dragging := false
var face_drag_p := Vector2.ZERO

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
var dbg_marine := ""

func _ready() -> void:
	g = Game.new()
	face_state = FaceCustomizer.load_saved_state()
	face_raw_img = FaceCustomizer.load_raw_image()
	font_disp = FontVariation.new(); font_disp.base_font = ThemeDB.fallback_font; font_disp.variation_embolden = 0.62; font_disp.spacing_glyph = 2
	font_bold = FontVariation.new(); font_bold.base_font = ThemeDB.fallback_font; font_bold.variation_embolden = 0.34; font_bold.spacing_glyph = 1
	_build_env(); _build_water()
	scenery = Scenery.new(); add_child(scenery)
	foam = Foam.new(); add_child(foam)
	_rebuild_player_surfer()
	_prewarm_rivals()
	cam = Camera3D.new(); cam.near = 0.08; cam.fov = 60; cam.far = 1500; add_child(cam)
	var layer := CanvasLayer.new(); add_child(layer)
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(ui)
	hud = Hud.new(); hud.main = self; hud.font_disp = font_disp; hud.font_bold = font_bold
	hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(hud)
	sound = Sound.new(); add_child(sound)
	sound.music_on = g.music_on
	kb_mode = not DisplayServer.is_touchscreen_available()
	g.kb_hint = kb_mode
	cam_mode = g.cam_pref
	cam_p = SHOTS.lateral.duplicate()
	var open_custom := false
	var open_lab := false
	var open_daily := false
	var open_face := false
	var face_cli := ""
	var wm_arg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): shot_path = a.substr(7)
		if a.begins_with("--frames="): shot_frames = int(a.substr(9))
		if a.begins_with("--auto="): autoplay = a.substr(7)
		if a.begins_with("--spot="): g.set_spot(a.substr(7))
		if a.begins_with("--mode="): g.set_game_mode(a.substr(7))
		if a.begins_with("--tod="): g.set_tod(a.substr(6))
		if a.begins_with("--cam="): cam_mode = a.substr(6)
		if a.begins_with("--style="): g.profile.style = clampi(int(a.substr(8)), 0, Game.STYLES.size() - 1); _rebuild_player_surfer()
		if a.begins_with("--board="): g.profile.board_type = clampi(int(a.substr(8)), 0, Game.BOARD_TYPES.size() - 1); g.new_game(); _rebuild_player_surfer()
		if a == "--nomusic": sound.music_on = false
		if a == "--custom": open_custom = true
		if a == "--lab": open_lab = true
		if a == "--daily": open_daily = true
		if a == "--face-studio": open_face = true
		if a.begins_with("--face="): face_cli = a.substr(7)
		if a.begins_with("--wm="): wm_arg = a.substr(5)
		if a.begins_with("--when="): shot_when = a.substr(7)
		if a.begins_with("--wipe="): wipe_kind = a.substr(7)
		if a.begins_with("--closeup="):
			var c := a.substr(10).split(","); closeup = Vector3(float(c[0]), float(c[1]), float(c[2]))
			if c.size() > 3: closeup_look_y = float(c[3])
		if a.begins_with("--marine="): dbg_marine = a.substr(9)
	if face_cli != "":
		var imp := FaceCustomizer.import_external_image(face_cli)
		if imp != null:
			face_raw_img = imp
			var af0 := FaceCustomizer.auto_frame_selfie(face_raw_img)
			var bk := FaceCustomizer.bake_face(face_raw_img, float(af0.ox), float(af0.oy), float(af0.zoom), 0.04)
			face_baked_img = bk.baked_img
			face_state = {"enabled": true, "ox": float(af0.ox), "oy": float(af0.oy), "zoom": float(af0.zoom), "tan_bias": 0.04, "skin": bk.skin_col, "tex": bk.face_tex}
			_apply_saved_face()
	else:
		var boot_cap := FaceCustomizer.consume_pending_flag()
		if boot_cap != null:
			face_raw_img = boot_cap
			var afb := FaceCustomizer.auto_frame_selfie(face_raw_img)
			face_state = {"enabled": true, "ox": float(afb.ox), "oy": float(afb.oy), "zoom": float(afb.zoom), "tan_bias": 0.04, "skin": Color("#c98e6b"), "tex": null}
			_rebake_face_live(true)
			open_face = true
	if wm_arg == "" and OS.has_feature("web"):
		var url_q := str(JavaScriptBridge.eval("window.location.search || ''"))
		if url_q.find("WM1-") >= 0: wm_arg = url_q
	var loaded_wm := wm_arg != "" and g.start_challenge_from_code(wm_arg)
	_apply_spot()
	if shot_path != "" and shot_frames < 0: shot_frames = 8
	_sync_orientation()
	last_land = _is_landscape()
	get_viewport().size_changed.connect(_on_vp_resized)
	if autoplay != "": started = true; g.save_records = false
	elif loaded_wm:
		if g.special_mode == "daily": _show_daily()
		else: _show_challenge_card()
	elif open_face: _show_face_studio()
	elif open_lab: _show_lab()
	elif open_daily: _show_daily()
	elif open_custom: _show_customize()
	else: _show_start()
	V = _snap()

func _apply_saved_face() -> void:
	if surfer == null: return
	if bool(face_state.get("enabled", false)) and face_state.get("tex") != null:
		surfer.set_custom_face(face_state.tex as Texture2D, face_state.get("skin", Color("#c98e6b")) as Color)
	else:
		surfer.set_custom_face(null, Color.WHITE)

func _rebuild_player_surfer() -> void:
	var st := g.player_style()
	var pal := g.player_palette()
	var fem: bool = st.fem
	var lng: bool = bool(st.get("long", false))
	var cid: String = str(st.get("id", "remy"))
	if surfer != null and surfer.get_meta("cid", "") == cid:
		surfer.set_palette(pal)
		_apply_saved_face()
		return
	if surfer != null: surfer.queue_free()
	surfer = Surfer.new(pal, true, fem, lng, cid)
	surfer.set_meta("cid", cid); surfer.set_meta("fem", fem); surfer.set_meta("long", lng)
	add_child(surfer)
	_apply_saved_face()

func _apply_spot() -> void:
	if scenery == null: return
	var golden := g.is_golden()
	var pal := scenery.set_spot(g.spot, golden)
	cur_glow = pal.glow_col
	if sun_light:
		if golden:
			sun_light.light_color = Color(1.0, 0.72, 0.40)
			sun_light.light_energy = 1.48
			sun_light.look_at_from_position(Vector3.ZERO, Vector3(0.68, -0.26, -0.68))
		else:
			sun_light.light_color = Color(1.0, 0.96, 0.89)
			sun_light.light_energy = 1.34
			sun_light.look_at_from_position(Vector3.ZERO, Vector3(-0.42, -0.74, -0.52))
	if fill_light:
		fill_light.light_color = Color(0.95, 0.74, 0.62) if golden else (pal.glow_col as Color).lerp(Color(0.94, 0.94, 0.93), 0.78)
		fill_light.light_energy = 0.28 if golden else 0.24
	if env_ref:
		env_ref.ambient_light_energy = 0.72 if golden else 0.78
		env_ref.tonemap_exposure = 1.08 if golden else 1.04
	if sky_mat:
		sky_mat.sky_top_color = pal.sky_top
		sky_mat.sky_horizon_color = pal.sky_hor
		sky_mat.ground_horizon_color = pal.fog_col
		sky_mat.ground_bottom_color = Color(0.32, 0.22, 0.28) if golden else Color(0.46, 0.62, 0.70)
	for m in water_mats:
		var sm := m as ShaderMaterial
		sm.set_shader_parameter("HW", Wave.HW)
		sm.set_shader_parameter("XW", Wave.XW)
		sm.set_shader_parameter("exp_p", Wave.exp_p)
		sm.set_shader_parameter("zdir", Wave.dir)
		sm.set_shader_parameter("sky_top", pal.sky_top)
		sm.set_shader_parameter("sky_hor", pal.sky_hor)
		sm.set_shader_parameter("fog_col", pal.fog_col)
		sm.set_shader_parameter("deep_col", pal.deep_col)
		sm.set_shader_parameter("mid_col", pal.mid_col)
		sm.set_shader_parameter("top_col", pal.top_col)
		sm.set_shader_parameter("glow_col", pal.glow_col)
		sm.set_shader_parameter("sun", pal.get("sun_dir", Scenery.SUN_DIR))
		sm.set_shader_parameter("golden", 1.0 if golden else 0.0)

func _prewarm_rivals() -> void:
	# Prewarm one lightweight default rival; additional styles load lazily on demand to keep startup instant
	var sf := Surfer.new({}, true, false, false, "bryce")
	sf.visible = false; add_child(sf)
	(rival_pool["bryce"] as Array).append(sf)

func _acquire_rival(id: int) -> Surfer:
	var cids := ["bryce", "kate", "sophie", "adam", "remy"]
	var cid: String = cids[posmod(id, cids.size())]
	var arr: Array = rival_pool[cid]
	var sf: Surfer = arr.pop_back() if not arr.is_empty() else Surfer.new({}, true, cid in ["sophie", "kate"], false, cid)
	if sf.get_parent() == null: add_child(sf)
	var st: Dictionary = RIVAL_STYLES[posmod(id, RIVAL_STYLES.size())]
	sf.set_palette({"board": Color(st.board), "rail": Color(st.rail), "top": Color(st.top), "hair": Color.WHITE})
	sf.set_meta("cid", cid)
	sf.visible = true
	return sf

func _release_rival(sf: Surfer) -> void:
	sf.visible = false
	var cid: String = str(sf.get_meta("cid", "bryce"))
	if rival_pool.has(cid): (rival_pool[cid] as Array).append(sf)
	else: sf.queue_free()

# ---------------------------------------------------------------- scene
func _build_env() -> void:
	var env := Environment.new()
	var sky := Sky.new(); sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.30, 0.56, 0.82); sky_mat.sky_horizon_color = Color(0.80, 0.89, 0.93)
	sky_mat.ground_horizon_color = Color(0.72, 0.84, 0.90); sky_mat.ground_bottom_color = Color(0.46, 0.62, 0.70)
	sky.sky_material = sky_mat; env.sky = sky; env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.04
	env_ref = env
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun_light = DirectionalLight3D.new(); sun_light.light_color = Color(1.0, 0.96, 0.89); sun_light.light_energy = 1.34
	sun_light.look_at_from_position(Vector3.ZERO, Vector3(-0.42, -0.74, -0.52)); add_child(sun_light)
	# Soft neutral-warm ocean bounce fill so shadowed skin stays healthy
	fill_light = DirectionalLight3D.new(); fill_light.light_color = Color(0.92, 0.94, 0.95); fill_light.light_energy = 0.24
	fill_light.shadow_enabled = false
	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.65, 0.48, -0.15)); add_child(fill_light)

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
	m.custom_aabb = AABB(Vector3(-110, -5, -200), Vector3(210, 48, 400))
	return m

func _build_water() -> void:
	var wm := ShaderMaterial.new(); wm.shader = load("res://shaders/water.gdshader")
	var zs := PackedFloat32Array(); var z := -150.0
	while z <= 150.0:
		zs.append(z); var az := absf(z)
		z += 0.3 if az < 20.0 else (0.8 if az < 45.0 else 2.5)
	var face := MeshInstance3D.new(); face.mesh = _grid(64, zs); face.material_override = wm; add_child(face)
	var bm := wm.duplicate() as ShaderMaterial; bm.set_shader_parameter("part", 1)
	var back := MeshInstance3D.new(); back.mesh = _grid(28, zs); back.material_override = bm; add_child(back)
	var om := wm.duplicate() as ShaderMaterial; om.set_shader_parameter("part", 2)
	var ocean := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); ocean.mesh = pm
	ocean.material_override = om; ocean.position = Vector3(0, -0.06, 0); add_child(ocean)
	water_mats = [wm, bm, om]

# ---------------------------------------------------------------- menus
func _is_landscape() -> bool:
	var sz := get_viewport().get_visible_rect().size
	return sz.x >= sz.y

func _sync_orientation() -> void:
	if shot_path != "": return
	var ws := DisplayServer.window_get_size()
	if ws.x <= 0 or ws.y <= 0: return
	var want := Vector2i(1280, 720) if ws.x >= ws.y else Vector2i(720, 1280)
	if get_tree().root.content_scale_size != want:
		get_tree().root.content_scale_size = want

func _on_vp_resized() -> void:
	_sync_orientation()
	var now_land := _is_landscape()
	if now_land == last_land: return
	last_land = now_land
	if menu != null and active_menu != "":
		match active_menu:
			"start": _show_start()
			"customize": _show_customize()
			"pause": _show_pause()
			"help": _show_help()
			"judges": _show_judges()
			"heat": _show_heat()
			"gear": _show_gear()
			"over": _show_over()
			"lab": _show_lab()
			"daily": _show_daily()
			"challenge": _show_challenge_card()
			"face": _show_face_studio()

func _reset_touches() -> void:
	touch_down = false; steer_idx = -1; air_idx = -1; air_fired = false; air_buf_t = 0.0

func _panel(menu_id: String, compact := false, studio := false) -> VBoxContainer:
	if menu: menu.queue_free()
	start_cta = null; start_cta_sb = null
	active_menu = menu_id
	customizing = studio
	var side_card := studio or (menu_id in ["start", "spots", "lab", "daily", "challenge"])
	var land := _is_landscape()
	menu = PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.015, 0.12, 0.16, 0.78 if menu_id == "start" else (0.86 if side_card else (0.90 if compact else 0.93)))
	sb.border_color = Color("#ffd35a") if menu_id == "start" else Color(0.5, 0.94, 0.87, 0.28)
	if menu_id == "start": sb.border_color.a = 0.42
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0.04, 0.08, 0.48); sb.shadow_size = 18; sb.shadow_offset = Vector2(0, 8)
	sb.set_corner_radius_all(22 if land else 26); sb.set_content_margin_all(18 if land else (22 if side_card else 28))
	menu.add_theme_stylebox_override("panel", sb)
	var vp := get_viewport().get_visible_rect().size
	if land and side_card:
		menu.anchor_left = 0.485; menu.anchor_right = 0.97
		menu.offset_left = 0.0; menu.offset_right = 0.0
		menu.anchor_top = 0.04; menu.anchor_bottom = 0.96
	elif land:
		var mw := minf(maxf(vp.x, 1280.0) * 0.88, 660.0 if compact else 760.0)
		menu.anchor_left = 0.5; menu.anchor_right = 0.5
		menu.offset_left = -mw * 0.5; menu.offset_right = mw * 0.5
		menu.anchor_top = 0.07 if compact else 0.04
		menu.anchor_bottom = 0.93 if compact else 0.96
	else:
		var mw := minf(maxf(vp.x, 720.0) * 0.93, 660.0)
		menu.anchor_left = 0.5; menu.anchor_right = 0.5
		menu.offset_left = -mw * 0.5; menu.offset_right = mw * 0.5
		menu.anchor_top = 0.46 if menu_id == "start" else (0.41 if side_card else (0.16 if compact else 0.08))
		menu.anchor_bottom = 0.955 if side_card else (0.84 if compact else 0.92)
	ui.add_child(menu)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8 if land else (12 if studio else 15))
	vb.alignment = BoxContainer.ALIGNMENT_CENTER; sc.add_child(vb)
	return vb

func _text(vb: Control, s: String, size: int, c := Color("#e9fbf8"), disp := false) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c)
	if disp and font_disp: l.add_theme_font_override("font", font_disp)
	elif size >= 22 and font_bold: l.add_theme_font_override("font", font_bold)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(l); return l

func _btn_box(bg: Color, border := Color.TRANSPARENT, pad := 14) -> StyleBoxFlat:
	var st := StyleBoxFlat.new(); st.bg_color = bg; st.set_corner_radius_all(16); st.set_content_margin_all(pad)
	if border.a > 0.0: st.border_color = border; st.set_border_width_all(3)
	return st

func _button(vb: Control, s: String, cb: Callable, main := true, grab := false, min_h := -1.0, fsz := -1) -> Button:
	var land := _is_landscape()
	var mh := min_h if min_h > 0.0 else (62.0 if land else 92.0)
	var sz := fsz if fsz > 0 else (24 if land else 30)
	var pad := 11 if land else 16
	var b := Button.new(); b.text = s; b.add_theme_font_size_override("font_size", sz); b.custom_minimum_size = Vector2(0, mh)
	if font_bold: b.add_theme_font_override("font", font_bold)
	var base := Color("#ff6b4a") if main else Color(1, 1, 1, 0.11)
	var hov := Color("#ff8266") if main else Color(1, 1, 1, 0.20)
	var prs := Color("#e05536") if main else Color(1, 1, 1, 0.26)
	b.add_theme_stylebox_override("normal", _btn_box(base, Color.TRANSPARENT, pad))
	b.add_theme_stylebox_override("hover", _btn_box(hov, Color(1, 0.92, 0.7, 0.55), pad))
	b.add_theme_stylebox_override("focus", _btn_box(hov, Color("#ffd35a"), pad))
	b.add_theme_stylebox_override("pressed", _btn_box(prs, Color.TRANSPARENT, pad))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(cb); vb.add_child(b)
	if main or grab: b.call_deferred("grab_focus")
	return b

func _close_menu() -> void:
	customizing = false; active_menu = ""; _reset_touches()
	if menu: menu.queue_free(); menu = null

func _cycle_spot() -> void:
	var idx := Game.SPOT_ORDER.find(g.spot)
	var nxt: String = Game.SPOT_ORDER[(idx + 1) % Game.SPOT_ORDER.size()]
	g.set_spot(nxt); g.save_state(); _apply_spot(); V = _snap()
	_show_start()

func _toggle_game_mode() -> void:
	var modes := ["tour", "arcade", "free"]
	var i := modes.find(g.game_mode)
	g.set_game_mode(modes[(i + 1) % modes.size()])
	g.save_state(); V = _snap()
	_show_start()

func _toggle_tod() -> void:
	g.set_tod("day" if g.is_golden() else "golden")
	g.save_state(); _apply_spot()

func _show_start() -> void:
	var land := _is_landscape()
	var cfg := g.spot_cfg()
	var pure := g.pure_surf()
	var free_s := g.free_surf()
	var golden := g.is_golden()
	var vb := _panel("start", true)

	# Eyebrow tour/arcade/free badge
	var tag_pill := PanelContainer.new()
	var tp_sb := StyleBoxFlat.new()
	var acc_col := Color("#9cf5a6") if free_s else (Color("#7ff0dd") if pure else Color("#ff8d6b"))
	tp_sb.bg_color = Color(acc_col.r, acc_col.g, acc_col.b, 0.22)
	tp_sb.border_color = Color(acc_col.r, acc_col.g, acc_col.b, 0.58)
	tp_sb.set_border_width_all(1); tp_sb.set_corner_radius_all(99)
	tp_sb.set_content_margin_all(5); tp_sb.content_margin_left = 14; tp_sb.content_margin_right = 14
	tag_pill.add_theme_stylebox_override("panel", tp_sb); tag_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tl := Label.new()
	tl.text = "FREE SURF · SESSÃO LIVRE SEM PRESSÃO" if free_s else (("WORLD TOUR · CIRCUITO PRO (%d ETAPAS)" % Game.SPOT_ORDER.size()) if pure else "MODO ARCADE · SLALOM, TUBARÕES & RANKING")
	tl.add_theme_font_size_override("font_size", 12 if land else 14)
	tl.add_theme_color_override("font_color", acc_col)
	if font_bold: tl.add_theme_font_override("font", font_bold)
	tag_pill.add_child(tl); vb.add_child(tag_pill)

	# Punchy masthead title with retro wave surfer emblem + ocean drop-shadow + accent bar
	var ttl_row := HBoxContainer.new(); ttl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ttl_row.add_theme_constant_override("separation", 12 if land else 14); vb.add_child(ttl_row)
	var logo_tex := ResourceLoader.load("res://assets/icon_retro.png") as Texture2D
	if logo_tex:
		var logo_tr := TextureRect.new(); logo_tr.texture = logo_tex
		logo_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var lsz := 54.0 if land else 64.0
		logo_tr.custom_minimum_size = Vector2(lsz, lsz)
		logo_tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ttl_row.add_child(logo_tr)
	var ttl_l := _text(ttl_row, "WAVEMAKER", 46 if land else 54, Color("#ffd35a"), true)
	ttl_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	ttl_l.add_theme_color_override("font_shadow_color", Color(0.0, 0.08, 0.14, 0.95))
	ttl_l.add_theme_constant_override("shadow_offset_x", 0); ttl_l.add_theme_constant_override("shadow_offset_y", 4)
	ttl_l.add_theme_color_override("font_outline_color", Color(0.02, 0.22, 0.28, 0.95))
	ttl_l.add_theme_constant_override("outline_size", 4)

	var bar_wrap := CenterContainer.new(); vb.add_child(bar_wrap)
	var bar_r := ColorRect.new(); bar_r.custom_minimum_size = Vector2(180 if land else 220, 3)
	bar_r.color = Color("#ff8a3d") if golden else acc_col
	bar_wrap.add_child(bar_r)

	# Spotlight stage card
	var spot_card := PanelContainer.new()
	var sc_sb := _btn_box(Color(1, 1, 1, 0.08), Color(1.0, 0.72, 0.36, 0.35) if golden else Color(0.5, 0.94, 0.87, 0.25), 10 if land else 12)
	spot_card.add_theme_stylebox_override("panel", sc_sb); vb.add_child(spot_card)
	var sc_vb := VBoxContainer.new(); sc_vb.add_theme_constant_override("separation", 2); spot_card.add_child(sc_vb)
	var stop_i := maxi(0, Game.SPOT_ORDER.find(g.spot)) + 1
	_text(sc_vb, "ETAPA %d/%d · %s  (%s)" % [stop_i, Game.SPOT_ORDER.size(), str(cfg.name).to_upper(), str(cfg.get("tag", ""))], 17 if land else 19, Color.WHITE, true)
	_text(sc_vb, str(cfg.sub), 14 if land else 16, Color("#a9eae2"))
	var arc_r := int(g.arc_best.get(g.spot, 0))
	if g.arcade_mode() and arc_r > 0:
		_text(sc_vb, "Recorde Arcade (%s): %d pts" % [cfg.name, arc_r], 13 if land else 15, Color("#ffd35a"))
	elif g.rec_best > 0.0:
		var tparts := []
		for sid in Game.SPOT_ORDER:
			var cnt := int(g.rec_spot_titles.get(sid, 0))
			if cnt > 0: tparts.append("%s %d×★" % [Game.SPOTS[sid].name, cnt])
		var ttl_s := (" · " + ", ".join(tparts)) if not tparts.is_empty() else ((" · %d× Campeão" % g.rec_titles) if g.rec_titles > 0 else "")
		_text(sc_vb, "Melhor onda %.2f · bateria %.2f%s" % [g.rec_best, g.rec_heat, ttl_s], 13 if land else 15, Color("#ffd35a"))

	# Vibrant primary CTA with subtle gold pulse
	start_cta = _button(vb, "▶  ENTRAR NA ÁGUA — %s" % str(cfg.name).to_upper(), func(): _close_menu(); started = true, true, false, 54.0 if land else 66.0, 20 if land else 23)
	start_cta_sb = _btn_box(Color("#ff6342"), Color("#ffd35a"), 11 if land else 14)
	start_cta_sb.shadow_color = Color(1.0, 0.38, 0.22, 0.45); start_cta_sb.shadow_size = 12
	start_cta.add_theme_stylebox_override("normal", start_cta_sb)

	# Signature Wavemaker Identity Row: Swell do Dia (3 tries) + Laboratório Criador de Ondas
	var sig_row := HBoxContainer.new(); sig_row.add_theme_constant_override("separation", 8); vb.add_child(sig_row)
	var d_left := g.daily_tries_left()
	var d_badge := (" · %.2f★" % g.daily_best) if g.daily_best > 0.0 else (" · %d/3 ondas" % d_left if d_left > 0 else " · concluído")
	var b_daily := _button(sig_row, "🌊 Swell do Dia (%s)%s" % [WaveDNA.daily_label(), d_badge], func(): _show_daily(), false, false, 44.0 if land else 50.0, 14 if land else 16)
	b_daily.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_daily.add_theme_stylebox_override("normal", _btn_box(Color(0.06, 0.32, 0.36, 0.85), Color(0.5, 0.94, 0.87, 0.55), 9))
	var b_lab := _button(sig_row, "🧪 Criar Onda & Desafios", func(): _show_lab(), false, false, 44.0 if land else 50.0, 14 if land else 16)
	b_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_lab.add_theme_stylebox_override("normal", _btn_box(Color(0.32, 0.22, 0.06, 0.85), Color(1.0, 0.83, 0.35, 0.55), 9))

	var grid := GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 6 if land else 8)
	vb.add_child(grid)
	var bh := 42.0 if land else 50.0
	var bfs := 14 if land else 16
	var bt_d := g.player_board_type()
	var mode_lbl := "Free Surf (Livre)" if free_s else ("Circuito Puro" if pure else "Arcade (Ação)")
	var tod_lbl := "Golden Hour (Pôr do Sol)" if golden else "Meio-Dia (Sol Alto)"
	var b_spot := _button(grid, "Escolher Pico ⇄\n%s" % cfg.name, func(): _show_spots(false), false, false, bh, bfs)
	b_spot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_mode := _button(grid, "Modo de Jogo ⇄\n%s" % mode_lbl, func(): _toggle_game_mode(), false, false, bh, bfs)
	b_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_cust := _button(grid, "Surfista & Quiver\n%s · %s" % [g.player_name(), bt_d.n], func(): _show_customize(), false, false, bh, bfs)
	b_cust.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_tod := _button(grid, "Ambiente ⇄\n%s" % tod_lbl, func(): _toggle_tod(); _show_start(), false, false, bh, bfs)
	b_tod.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var hb_row := HBoxContainer.new(); hb_row.add_theme_constant_override("separation", 8); vb.add_child(hb_row)
	var mlbl := "Música: ON" if g.music_on else "Música: OFF"
	var slbl := "Som: ON" if not (sound and sound.muted) else "Som: OFF"
	var b_mus := _button(hb_row, "♪ %s" % mlbl, func(): _toggle_music(); _show_start(), false, false, 36.0 if land else 42.0, 14 if land else 15)
	b_mus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_snd := _button(hb_row, slbl, func(): sound.toggle_mute(); _show_start(), false, false, 36.0 if land else 42.0, 14 if land else 15)
	b_snd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_rnk := _button(hb_row, "★ Top Arcade", func(): _show_ranking(), false, false, 36.0 if land else 42.0, 14 if land else 15)
	b_rnk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_glo := _button(hb_row, "Dicionário", func(): _show_glossary(0, "start"), false, false, 36.0 if land else 42.0, 14 if land else 15)
	b_glo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_tut := _button(hb_row, "? Regras", func(): _show_help(), false, false, 36.0 if land else 42.0, 14 if land else 15)
	b_tut.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _show_spots(from_over := false) -> void:
	var land := _is_landscape()
	var vb := _panel("spots", not from_over)
	_text(vb, "CIRCUITO PRO · %d ETAPAS" % Game.SPOT_ORDER.size(), 26 if land else 32, Color("#ffd35a"), true)
	_text(vb, "Escolhe o pico onde queres competir.", 16 if land else 18, Color("#cfe6e4"))
	var grid := GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 8 if land else 10)
	vb.add_child(grid)
	for i in Game.SPOT_ORDER.size():
		var sid: String = Game.SPOT_ORDER[i]
		var scfg: Dictionary = Game.SPOTS[sid]
		var wins := int(g.rec_spot_titles.get(sid, 0))
		var wtxt := (" · %d×★" % wins) if wins > 0 else ""
		var lbl := "%d. %s\n%s%s" % [i + 1, scfg.name, scfg.get("tag", ""), wtxt]
		var active := sid == g.spot
		var b := _button(grid, lbl, func():
			g.set_spot(sid); g.save_state(); _apply_spot(); rec.clear(); best = {}; V = _snap()
			if from_over: _close_menu()
			else: _show_start(), active, active, 48.0 if land else 60.0, 15 if land else 17)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(vb, "Voltar", func():
		if from_over and g.stage == "judges": _show_judges()
		elif from_over: _show_over()
		else: _show_start(), false, false, 46.0 if land else 56.0, 18 if land else 20)

func _show_customize() -> void:
	var land := _is_landscape()
	var vb := _panel("customize", false, true)
	_text(vb, "PERSONALIZAR SURFISTA", 26 if land else 30, Color("#ffd35a"), true)
	var name_row := HBoxContainer.new(); name_row.add_theme_constant_override("separation", 10); vb.add_child(name_row)
	var nl := Label.new(); nl.text = "Nome:"; nl.add_theme_font_size_override("font_size", 20 if land else 22); nl.add_theme_color_override("font_color", Color("#7ff0dd"))
	if font_bold: nl.add_theme_font_override("font", font_bold)
	name_row.add_child(nl)
	var le := LineEdit.new(); le.text = g.player_name(); le.max_length = 16; le.placeholder_text = "O teu nome"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL; le.custom_minimum_size = Vector2(0, 46 if land else 52)
	le.add_theme_font_size_override("font_size", 20 if land else 22); le.add_theme_color_override("font_color", Color.WHITE)
	le.add_theme_stylebox_override("normal", _btn_box(Color(1, 1, 1, 0.12), Color(0.5, 0.94, 0.87, 0.3), 10))
	le.add_theme_stylebox_override("focus", _btn_box(Color(1, 1, 1, 0.18), Color("#ffd35a"), 10))
	le.text_changed.connect(func(nt: String): g.profile.name = nt.substr(0, 16); g.save_state())
	name_row.add_child(le)

	var grid := GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	var st_d: Dictionary = Game.STYLES[int(g.profile.style)]
	var jr_d: Dictionary = Game.JERSEYS[int(g.profile.jersey)]
	var hr_d: Dictionary = Game.HAIRS[int(g.profile.hair)]
	var bd_d: Dictionary = Game.BOARDS[int(g.profile.board)]
	var bt_d: Dictionary = g.player_board_type()
	var ch := 60.0 if land else 70.0
	var cfsz := 16 if land else 18

	var b1 := _button(grid, "Modelo\n%s" % st_d.n, func():
		g.profile.style = (int(g.profile.style) + 1) % Game.STYLES.size()
		g.save_state(); _rebuild_player_surfer(); _show_customize(), false, false, ch, cfsz)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b2 := _button(grid, "Cabelo\n%s" % hr_d.n, func():
		g.profile.hair = (int(g.profile.hair) + 1) % Game.HAIRS.size()
		g.save_state(); _rebuild_player_surfer(); _show_customize(), false, false, ch, cfsz)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var swim_lbl := "Biquíni" if str(st_d.id) == "sophie" else ("Fato Neoprene" if bool(st_d.fem) or str(st_d.id) == "adam" else "Calções / Lycra")
	var b3 := _button(grid, "%s\n%s" % [swim_lbl, jr_d.n], func():
		g.profile.jersey = (int(g.profile.jersey) + 1) % Game.JERSEYS.size()
		g.save_state(); _rebuild_player_surfer(); _show_customize(), false, false, ch, cfsz)
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b4 := _button(grid, "Prancha\n%s" % bd_d.n, func():
		g.profile.board = (int(g.profile.board) + 1) % Game.BOARDS.size()
		g.save_state(); _rebuild_player_surfer(); _show_customize(), false, false, ch, cfsz)
	b4.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_button(vb, "Tipo de Prancha: %s  ·  %s" % [bt_d.n, bt_d.tag], func():
		g.profile.board_type = (int(g.profile.board_type) + 1) % Game.BOARD_TYPES.size()
		g.save_state(); _rebuild_player_surfer(); _show_customize(), false, false, 44.0 if land else 52.0, 16 if land else 18)

	var has_fc := bool(face_state.get("enabled", false))
	var b_fc := _button(vb, "📸 A Minha Cara: %s  ·  Tirar Selfie / Ajustar" % ("ATIVA ✔" if has_fc else "Original"), func():
		_show_face_studio(), false, false, 46.0 if land else 54.0, 16 if land else 18)
	b_fc.add_theme_stylebox_override("normal", _btn_box(Color(0.06, 0.30, 0.34, 0.88), Color("#7ff0dd"), 9))

	_button(vb, "Guardar e voltar", func(): g.new_game(); V = _snap(); _show_start(), true, false, 54.0 if land else 68.0, 21 if land else 24)

func _persist_current_face() -> void:
	if face_baked_img != null and bool(face_state.get("enabled", false)):
		FaceCustomizer.save_baked(face_baked_img, face_state.get("skin", Color("#c98e6b")) as Color, float(face_state.get("ox", 0.0)), float(face_state.get("oy", 0.0)), float(face_state.get("zoom", 1.25)), float(face_state.get("tan_bias", 0.04)))

func _rebake_face_live(persist := true) -> void:
	if face_raw_img == null or face_raw_img.is_empty(): return
	var ox := float(face_state.get("ox", 0.0))
	var oy := float(face_state.get("oy", 0.0))
	var zm := float(face_state.get("zoom", 1.25))
	var tb := float(face_state.get("tan_bias", 0.04))
	var res := FaceCustomizer.bake_face(face_raw_img, ox, oy, zm, tb)
	face_baked_img = res.baked_img
	face_state.tex = res.face_tex
	face_state.skin = res.skin_col
	face_state.enabled = true
	if face_preview_tr != null:
		face_preview_tr.texture = res.guide_tex
	_apply_saved_face()
	if persist:
		_persist_current_face()

func _open_desktop_face_picker() -> void:
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Fotos"])
	fd.size = Vector2i(760, 480)
	ui.add_child(fd)
	fd.file_selected.connect(func(p: String):
		var img := FaceCustomizer.import_external_image(p)
		fd.queue_free()
		if img != null:
			face_raw_img = img
			var afd := FaceCustomizer.auto_frame_selfie(face_raw_img)
			face_state.ox = float(afd.ox); face_state.oy = float(afd.oy); face_state.zoom = float(afd.zoom); face_state.tan_bias = 0.04; face_state.enabled = true
			_rebake_face_live(true)
			_show_face_studio())
	fd.canceled.connect(func(): fd.queue_free())
	fd.popup_centered()

func _show_face_studio() -> void:
	var land := _is_landscape()
	var vb := _panel("face", true, true)
	_text(vb, "📸 A TUA CARA NO SURFISTA", 24 if land else 28, Color("#ffd35a"), true)
	_text(vb, "Alinha os olhos na linha dourada e a boca na linha coral — o tom de pele ajusta-se ao corpo todo!", 13 if land else 15, Color("#cfe6e4"))

	var cap_row := HBoxContainer.new(); cap_row.add_theme_constant_override("separation", 8); vb.add_child(cap_row)
	var b_cam := _button(cap_row, "📷 Tirar Selfie", func():
		if not FaceCustomizer.trigger_capture(true):
			_open_desktop_face_picker(), false, false, 42.0 if land else 48.0, 15 if land else 16)
	b_cam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cam.add_theme_stylebox_override("normal", _btn_box(Color(0.08, 0.34, 0.38, 0.90), Color("#7ff0dd"), 8))
	var b_gal := _button(cap_row, "🖼 Escolher Foto", func():
		if not FaceCustomizer.trigger_capture(false):
			_open_desktop_face_picker(), false, false, 42.0 if land else 48.0, 15 if land else 16)
	b_gal.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if face_raw_img != null and not face_raw_img.is_empty():
		var mid_row := HBoxContainer.new(); mid_row.alignment = BoxContainer.ALIGNMENT_CENTER
		mid_row.add_theme_constant_override("separation", 12); vb.add_child(mid_row)

		var p_frame := PanelContainer.new()
		p_frame.add_theme_stylebox_override("panel", _btn_box(Color(0, 0.08, 0.12, 0.9), Color("#7ff0dd"), 4))
		mid_row.add_child(p_frame)
		face_preview_tr = TextureRect.new()
		var psz := 156.0 if land else 176.0
		face_preview_tr.custom_minimum_size = Vector2(psz, psz)
		face_preview_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face_preview_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face_preview_tr.mouse_filter = Control.MOUSE_FILTER_STOP
		face_preview_tr.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT:
					face_dragging = mb.pressed
					face_drag_p = mb.position
					if not mb.pressed:
						_persist_current_face()
			elif ev is InputEventScreenTouch:
				var st_ev := ev as InputEventScreenTouch
				if not st_ev.pressed:
					_persist_current_face()
			elif ev is InputEventMouseMotion and face_dragging:
				var mm := ev as InputEventMouseMotion
				var d_uv := (mm.position - face_drag_p) / maxf(psz, 60.0)
				face_drag_p = mm.position
				var zm_k := maxf(float(face_state.get("zoom", 1.25)), 0.7)
				face_state.ox = clampf(float(face_state.get("ox", 0.0)) - d_uv.x / zm_k, -0.42, 0.42)
				face_state.oy = clampf(float(face_state.get("oy", 0.0)) - d_uv.y / zm_k, -0.42, 0.42)
				_rebake_face_live(false)
			elif ev is InputEventScreenDrag:
				var sd := ev as InputEventScreenDrag
				var d_uv2 := sd.relative / maxf(psz, 60.0)
				var zm_k2 := maxf(float(face_state.get("zoom", 1.25)), 0.7)
				face_state.ox = clampf(float(face_state.get("ox", 0.0)) - d_uv2.x / zm_k2, -0.42, 0.42)
				face_state.oy = clampf(float(face_state.get("oy", 0.0)) - d_uv2.y / zm_k2, -0.42, 0.42)
				_rebake_face_live(false))
		p_frame.add_child(face_preview_tr)

		var ctrl_vb := VBoxContainer.new(); ctrl_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ctrl_vb.add_theme_constant_override("separation", 6); mid_row.add_child(ctrl_vb)
		_text(ctrl_vb, "Arrasta a foto para centrar", 13 if land else 14, Color("#a9eae2"))

		var z_row := HBoxContainer.new(); z_row.add_theme_constant_override("separation", 6); ctrl_vb.add_child(z_row)
		var bz_m := _button(z_row, "Zoom −", func():
			face_state.zoom = clampf(float(face_state.get("zoom", 1.25)) - 0.14, 0.75, 3.0); _rebake_face_live(), false, false, 36.0, 14)
		bz_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bz_p := _button(z_row, "Zoom +", func():
			face_state.zoom = clampf(float(face_state.get("zoom", 1.25)) + 0.14, 0.75, 3.0); _rebake_face_live(), false, false, 36.0, 14)
		bz_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var t_row := HBoxContainer.new(); t_row.add_theme_constant_override("separation", 6); ctrl_vb.add_child(t_row)
		var bt_m := _button(t_row, "Pele −Sol", func():
			face_state.tan_bias = clampf(float(face_state.get("tan_bias", 0.04)) - 0.06, -0.18, 0.24); _rebake_face_live(), false, false, 36.0, 14)
		bt_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bt_p := _button(t_row, "Pele +Sol", func():
			face_state.tan_bias = clampf(float(face_state.get("tan_bias", 0.04)) + 0.06, -0.18, 0.24); _rebake_face_live(), false, false, 36.0, 14)
		bt_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var br_rst := _button(ctrl_vb, "Centrar Mira", func():
			face_state.ox = 0.0; face_state.oy = 0.0; face_state.zoom = 1.25; face_state.tan_bias = 0.04; _rebake_face_live(), false, false, 34.0, 13)
		br_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		_rebake_face_live()
	else:
		_text(vb, "Tira uma selfie frontal com boa luz para projetar o teu rosto em 3D e ajustar a pele do surfista!", 14 if land else 16, Color("#ffe9a8"))

	var bot_row := HBoxContainer.new(); bot_row.add_theme_constant_override("separation", 8); vb.add_child(bot_row)
	if face_raw_img != null and not face_raw_img.is_empty():
		var b_ok := _button(bot_row, "✔ Aplicar & Voltar", func():
			_persist_current_face()
			_show_customize(), true, false, 48.0 if land else 56.0, 17 if land else 19)
		b_ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var b_back := _button(bot_row, "Voltar", func():
			_show_customize(), false, false, 48.0 if land else 56.0, 16 if land else 18)
		b_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if bool(face_state.get("enabled", false)):
		var b_clr := _button(bot_row, "🗑 Cara Original", func():
			FaceCustomizer.clear_saved()
			face_state.enabled = false; face_state.tex = null
			_apply_saved_face(); _show_customize(), false, false, 48.0 if land else 56.0, 15 if land else 17)
		b_clr.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _preview_spec(sp: Dictionary, is_daily := false) -> void:
	var cfg := WaveDNA.spec_to_cfg(sp, is_daily)
	g.spot = str(cfg.get("biome_id", "pipeline"))
	Wave.HW = float(cfg.hw); Wave.XW = float(cfg.xw)
	Wave.exp_p = float(cfg.exp); Wave.dir = float(cfg.dir)
	Game.base_face = float(cfg.face)
	var prev_tod := g.tod
	g.tod = str(cfg.get("tod", "day"))
	_apply_spot()
	g.tod = prev_tod

func _copy_challenge_link(toast_cb: Callable) -> void:
	var code := g.export_current_challenge()
	var url := "https://vbcarvalho.github.io/wavemaker/?wm=" + code
	var sc_v := g.last_score if g.last_score > 0.0 else float(g.tot.get("best", 0.0))
	var msg := "🌊 WAVEMAKER · %s\n🏆 %s cravou %.2f pts! Consegues bater o meu Fantasma na mesma onda?\n▶ %s" % [str(g.spot_cfg().name), g.player_name(), sc_v, url]
	DisplayServer.clipboard_set(msg)
	share_toast = "✔ Desafio + Fantasma copiados! Cola no WhatsApp!"
	toast_cb.call()

func _show_daily() -> void:
	var land := _is_landscape()
	g._sync_daily_date()
	var sp := WaveDNA.daily_spec(g.daily_date)
	_preview_spec(sp, true)
	var vb := _panel("daily", true)
	_text(vb, "🌊 SWELL DO DIA · %s" % WaveDNA.daily_label(), 26 if land else 32, Color("#7ff0dd"), true)
	_text(vb, WaveDNA.spec_summary(sp), 15 if land else 17, Color("#ffd35a"), true)
	_text(vb, "Condições iguais para todos hoje! Tens 3 ondas oficiais para decidir quanto arriscas antes de saltar pela crista e bancar a nota.", 14 if land else 16, Color("#cfe6e4"))
	var d_left := g.daily_tries_left()
	var st_box := PanelContainer.new()
	st_box.add_theme_stylebox_override("panel", _btn_box(Color(1, 1, 1, 0.08), Color(0.5, 0.94, 0.87, 0.35), 10))
	vb.add_child(st_box)
	var st_vb := VBoxContainer.new(); st_vb.add_theme_constant_override("separation", 3); st_box.add_child(st_vb)
	_text(st_vb, "Tentativas oficiais hoje: %d / %d restantes" % [d_left, Game.DAILY_MAX_TRIES], 16 if land else 18, Color.WHITE, true)
	_text(st_vb, ("Melhor onda hoje: %.2f pts (Fantasma gravado!)" % g.daily_best) if g.daily_best > 0.0 else "Ainda sem nota oficial hoje — entra na água!", 15 if land else 17, Color("#ffd35a"))
	if share_toast != "":
		_text(vb, share_toast, 14 if land else 16, Color("#9cf5a6"), true)
	if d_left > 0:
		_button(vb, "▶ SURFAR SWELL DO DIA (%d/%d)" % [Game.DAILY_MAX_TRIES - d_left + 1, Game.DAILY_MAX_TRIES], func():
			share_toast = ""; _close_menu(); g.start_daily_swell(false); _apply_spot(); rec.clear(); best = {}; V = _snap(); started = true, true, false, 54.0 if land else 66.0, 20 if land else 23)
	else:
		_button(vb, "Treinar Swell de Hoje (Livre c/ Teu Fantasma)", func():
			share_toast = ""; _close_menu(); g.start_daily_swell(true); _apply_spot(); rec.clear(); best = {}; V = _snap(); started = true, true, false, 52.0 if land else 64.0, 18 if land else 21)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); vb.add_child(row)
	if g.daily_best_code != "":
		var b_sh := _button(row, "📤 Partilhar Swell & Fantasma", func():
			var url := "https://vbcarvalho.github.io/wavemaker/?wm=" + g.daily_best_code
			var msg := "🌊 WAVEMAKER · SWELL DO DIA (%s)\n🏆 %s bancou %.2f pts! Consegues bater o meu Fantasma?\n▶ %s" % [WaveDNA.daily_label(), g.player_name(), g.daily_best, url]
			DisplayServer.clipboard_set(msg)
			share_toast = "✔ Resultado + Fantasma copiados!"
			_show_daily(), false, false, 44.0 if land else 52.0, 15 if land else 17)
		b_sh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_bk := _button(row, "Voltar ao Menu", func():
		share_toast = ""; g.set_spot(g.spot); _apply_spot(); V = _snap(); _show_start(), false, false, 44.0 if land else 52.0, 15 if land else 17)
	b_bk.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _show_challenge_card() -> void:
	var land := _is_landscape()
	_preview_spec(g.custom_spec, false)
	var vb := _panel("challenge", true)
	_text(vb, "👻 DESAFIO WAVEMAKER!", 28 if land else 34, Color("#ffd35a"), true)
	_text(vb, "%s desafia-te em «%s»!" % [g.ghost_author, str(g.custom_spec.get("name", "Onda Custom"))], 18 if land else 21, Color("#7ff0dd"), true)
	_text(vb, WaveDNA.spec_summary(g.custom_spec), 15 if land else 17, Color("#cfe6e4"))
	_text(vb, "Alvo a bater: %.2f pts · O Fantasma 3D de %s vai surfar na mesma parede ao teu lado!" % [g.ghost_score, g.ghost_author], 15 if land else 17, Color("#ffe9a8"))
	_button(vb, "▶ ACEITAR DUELO CONTRA FANTASMA!", func():
		_close_menu(); _apply_spot(); rec.clear(); best = {}; V = _snap(); started = true, true, false, 56.0 if land else 68.0, 20 if land else 24)
	_button(vb, "Abrir no Laboratório / Menu", func():
		g.special_mode = ""; g.set_spot(g.spot); _apply_spot(); V = _snap(); _show_start(), false, false, 44.0 if land else 52.0, 16 if land else 18)

func _show_lab() -> void:
	var land := _is_landscape()
	g.custom_spec = WaveDNA.clamp_spec(g.custom_spec)
	var sp := g.custom_spec
	_preview_spec(sp, false)
	var vb := _panel("lab", true)
	_text(vb, "🧪 LABORATÓRIO WAVEMAKER", 24 if land else 30, Color("#ffd35a"), true)
	_text(vb, "Molda a tua onda ao vivo, crava o recorde e desafia amigos contra o teu Fantasma!", 13 if land else 15, Color("#cfe6e4"))

	var nm_row := HBoxContainer.new(); nm_row.add_theme_constant_override("separation", 8); vb.add_child(nm_row)
	var nm_lbl := _text(nm_row, "Nome:", 15 if land else 17, Color("#7ff0dd"))
	nm_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	var ne := LineEdit.new(); ne.text = str(sp.get("name", "Laje Secreta")); ne.max_length = 20
	ne.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ne.custom_minimum_size = Vector2(0, 36 if land else 42)
	ne.add_theme_font_size_override("font_size", 15 if land else 17)
	ne.add_theme_stylebox_override("normal", _btn_box(Color(1, 1, 1, 0.10), Color(0.5, 0.94, 0.87, 0.30), 7))
	ne.text_changed.connect(func(nt: String): g.custom_spec.name = nt.strip_edges().substr(0, 20); g.save_state())
	nm_row.add_child(ne)
	var b_rnd := _button(nm_row, "🎲 Mutante", func():
		g.custom_spec = WaveDNA.random_spec(); g.save_state(); _show_lab(), false, false, 36.0 if land else 42.0, 14 if land else 15)
	b_rnd.custom_minimum_size.x = 112.0

	var grid := GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	var ch := 42.0 if land else 48.0
	var cfs := 13 if land else 15
	var b_id: String = Game.SPOT_ORDER[int(sp.biome)]
	var b_bio := _button(grid, "Cenário ⇄\n%s" % Game.SPOTS[b_id].name, func():
		g.custom_spec.biome = (int(g.custom_spec.biome) + 1) % Game.SPOT_ORDER.size(); g.save_state(); _show_lab(), false, false, ch, cfs)
	b_bio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_h := _button(grid, "Altura ⇄\n%s" % WaveDNA.HEIGHTS[int(sp.height)].n, func():
		g.custom_spec.height = (int(g.custom_spec.height) + 1) % WaveDNA.HEIGHTS.size(); g.save_state(); _show_lab(), false, false, ch, cfs)
	b_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_t := _button(grid, "Tubo / Lábio ⇄\n%s" % WaveDNA.TUBES[int(sp.tube)].n, func():
		g.custom_spec.tube = (int(g.custom_spec.tube) + 1) % WaveDNA.TUBES.size(); g.save_state(); _show_lab(), false, false, ch, cfs)
	b_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_d := _button(grid, "Direção & Luz ⇄\n%s · %s" % ["Direita" if int(sp.dir) == 0 else "Esquerda", "Golden Hour" if int(sp.tod) == 1 else "Sol Alto"], func():
		var combo := (int(sp.dir) * 2 + int(sp.tod) + 1) % 4
		g.custom_spec.dir = combo / 2; g.custom_spec.tod = combo % 2; g.save_state(); _show_lab(), false, false, ch, cfs)
	b_d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_s := _button(grid, "Velocidade ⇄\n%s" % WaveDNA.SPEEDS[int(sp.speed)].n, func():
		g.custom_spec.speed = (int(g.custom_spec.speed) + 1) % WaveDNA.SPEEDS.size(); g.save_state(); _show_lab(), false, false, ch, cfs)
	b_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_hz := _button(grid, "Perigos ⇄\n%s" % WaveDNA.HAZARDS[int(sp.hazard)].n, func():
		g.custom_spec.hazard = (int(g.custom_spec.hazard) + 1) % WaveDNA.HAZARDS.size(); g.save_state(); _show_lab(), false, false, ch, cfs)
	b_hz.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if share_toast != "":
		_text(vb, share_toast, 13 if land else 15, Color("#9cf5a6"), true)

	_button(vb, "▶ SURFAR & GRAVAR FANTASMA — %s" % str(sp.name).to_upper(), func():
		share_toast = ""; _close_menu(); g.start_custom_wave(g.custom_spec, "custom"); _apply_spot(); rec.clear(); best = {}; V = _snap(); started = true, true, false, 50.0 if land else 60.0, 18 if land else 21)

	var act_row := HBoxContainer.new(); act_row.add_theme_constant_override("separation", 8); vb.add_child(act_row)
	var b_imp := _button(act_row, "📋 Colar Desafio (WM1)", func():
		var clip := DisplayServer.clipboard_get()
		if g.start_challenge_from_code(clip):
			share_toast = ""
			_show_challenge_card()
		else:
			share_toast = "⚠ Nenhum código/link WM1- encontrado na área de transferência!"
			_show_lab(), false, false, 40.0 if land else 48.0, 14 if land else 15)
	b_imp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_exp := _button(act_row, "📤 Copiar ADN da Onda", func():
		var code := WaveDNA.encode_challenge(g.custom_spec, g.player_name(), 0.0, 0, [])
		var url := "https://vbcarvalho.github.io/wavemaker/?wm=" + code
		DisplayServer.clipboard_set("🌊 Surfa a minha onda «%s» no Wavemaker!\n▶ %s" % [str(g.custom_spec.name), url])
		share_toast = "✔ Link da onda copiado!"
		_show_lab(), false, false, 40.0 if land else 48.0, 14 if land else 15)
	b_exp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_ret := _button(act_row, "Voltar", func():
		share_toast = ""; g.special_mode = ""; g.set_spot(g.spot); _apply_spot(); V = _snap(); _show_start(), false, false, 40.0 if land else 48.0, 14 if land else 15)
	b_ret.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _toggle_pause() -> void:
	if paused:
		paused = false; _close_menu()
	elif started and menu == null and replay.is_empty():
		paused = true; _reset_touches()
		Engine.time_scale = 1.0; slow_until = 0
		_show_pause()

func _toggle_cam_mode() -> void:
	var order := ["auto", "pov", "housing", "tele"]
	var i := order.find(cam_mode)
	cam_mode = order[(i + 1) % order.size()]
	g.cam_pref = cam_mode; g.save_state()
	if started and menu == null and replay.is_empty():
		var info: Array = {
			"auto": ["Câmara Realizador (Auto)", "cortes dinâmicos · água · telefoto · POV", Color("#7ff0dd")],
			"pov": ["Câmara GoPro POV", "1.ª pessoa na onda inteira", Color("#ffd35a")],
			"housing": ["Câmara na Água (Housing)", "plano rasante junto ao tubo e lip", Color("#64e8ff")],
			"tele": ["Telefoto da Praia", "lente longa · foco nas manobras e aéreos", Color("#ffa86a")]
		}[cam_mode]
		g.announce(info[0], info[1], 1.5, info[2])

func _toggle_music() -> void:
	g.music_on = not g.music_on
	if sound: sound.music_on = g.music_on
	g.save_state()

func _toggle_haptic() -> void:
	g.haptic_on = not g.haptic_on; g.save_state()
	if g.haptic_on: _haptic(18)

func _show_pause() -> void:
	var land := _is_landscape()
	var vb := _panel("pause", true)
	_text(vb, "PAUSA", 40 if land else 48, Color("#ffd35a"), true)
	var m_txt := "Free Surf" if g.free_surf() else ("Circuito Puro" if g.pure_surf() else "Arcade")
	var w_txt := ("Onda %d (Sessão Livre)" % g.heat_wave) if g.free_surf() else ("%s · Onda %d/%d" % [Game.ROUNDS[g.rnd], g.heat_wave, Game.HEAT_WAVES])
	_text(vb, "%s · %s · %s" % [g.spot_cfg().name, m_txt, w_txt], 19 if land else 22, Color("#7ff0dd"))
	if not g.mission.is_empty():
		_text(vb, "Missão: %s\n%s" % [g.mission.txt, g.mission_how(kb_mode)], 17 if land else 19, Color("#cfe6e4"))
	_button(vb, "Continuar", func(): _toggle_pause(), true, false, 58.0 if land else 72.0, 24 if land else 27)
	var slbl := "Som: OFF" if (sound and sound.muted) else "Som: ON"
	var mlbl := "Música: ON" if g.music_on else "Música: OFF"
	var vlbl := "Vibração: ON" if g.haptic_on else "Vibração: OFF"
	var tlbl := "Hora: Golden Hour" if g.is_golden() else "Hora: Meio-Dia"
	var cnames := {"auto": "Auto (Realizador)", "pov": "POV GoPro", "housing": "Água (Housing)", "tele": "Telefoto"}
	var clbl := "Câmara: %s" % cnames.get(cam_mode, "Auto")
	if land:
		var grid := GridContainer.new(); grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 8)
		vb.add_child(grid)
		var bc := _button(grid, clbl, func(): _toggle_cam_mode(); _show_pause(), false, false, 44.0, 16)
		bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bt := _button(grid, tlbl, func(): _toggle_tod(); _show_pause(), false, false, 44.0, 16)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bs := _button(grid, slbl, func(): sound.toggle_mute(); _show_pause(), false, false, 44.0, 16)
		bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bm := _button(grid, mlbl, func(): _toggle_music(); _show_pause(), false, false, 44.0, 16)
		bm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bv := _button(grid, vlbl, func(): _toggle_haptic(); _show_pause(), false, false, 44.0, 16)
		bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var br := _button(grid, "Nova onda %s" % g.spot_cfg().name, func():
			paused = false; _close_menu(); g.new_game(); rec.clear(); best = {}; V = _snap(), false, false, 44.0, 16)
		br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := _button(vb, "Dicionário de Surf", func(): _show_glossary(0, "pause"), false, false, 42.0, 16)
		bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		_button(vb, clbl, func(): _toggle_cam_mode(); _show_pause(), false, false, 46.0, 18)
		_button(vb, tlbl, func(): _toggle_tod(); _show_pause(), false, false, 46.0, 18)
		_button(vb, mlbl, func(): _toggle_music(); _show_pause(), false, false, 46.0, 18)
		_button(vb, slbl, func(): sound.toggle_mute(); _show_pause(), false, false, 46.0, 18)
		_button(vb, vlbl, func(): _toggle_haptic(); _show_pause(), false, false, 46.0, 18)
		_button(vb, "Dicionário de Surf", func(): _show_glossary(0, "pause"), false, false, 46.0, 18)
		_button(vb, "Nova onda %s" % g.spot_cfg().name, func():
			paused = false; _close_menu(); g.new_game(); rec.clear(); best = {}; V = _snap(), false, false, 46.0, 18)
	_button(vb, "Menu inicial (etapa / surfista)", func():
		paused = false; started = false; replay.clear(); rec.clear(); best = {}; g.new_game(); V = _snap(); _show_start(), false, false, 46.0 if land else 54.0, 18 if land else 20)

func _show_ranking() -> void:
	var land := _is_landscape()
	var vb := _panel("ranking")
	_text(vb, "RANKING ARCADE · %s" % str(g.spot_cfg().name).to_upper(), 28 if land else 34, Color("#ffd35a"), true)
	var lb := g.arcade_leaderboard()
	if lb.is_empty():
		_text(vb, "Ainda não há pontuações em %s.\nJoga no Modo Arcade: passa bóias slalom (+220), atravessa anéis (+350), salta rochas (+500) e acumula combos até ×6!" % g.spot_cfg().name, 17 if land else 20, Color("#cfe6e4"))
	else:
		var lines := []
		for i in lb.size():
			var row: Dictionary = lb[i]
			lines.append("%d.º   %s   —   %d pts" % [i + 1, str(row.get("n", "Tu")), int(row.get("pts", 0))])
		_text(vb, "\n".join(lines), 21 if land else 25, Color.WHITE)
	var best_s := []
	for sid in Game.SPOT_ORDER:
		var bp := int(g.arc_best.get(sid, 0))
		if bp > 0: best_s.append("%s: %d" % [Game.SPOTS[sid].name, bp])
	if not best_s.is_empty():
		_text(vb, "Recordes por praia · " + "  |  ".join(best_s), 14 if land else 16, Color("#ffd35a"))
	_button(vb, "Jogar Arcade aqui", func(): g.set_game_mode("arcade"); g.save_state(); _close_menu(); started = true, true, false, 54.0 if land else 68.0, 21 if land else 24)
	_button(vb, "Voltar", func(): _show_start(), false, false, 48.0 if land else 58.0, 18 if land else 21)

const GLOSSARY := [
	{"t": "Onda & Mar", "items": [
		["Pico (Peak / Spot)", "Sítio onde a onda ganha altura e começa a partir, ou o nome da praia onde surfas."],
		["Parede (Face)", "Parte inclinada e lisa à frente da crista por onde deslizas e fazes manobras."],
		["Crista & Lábio (Lip)", "Crista é o topo da onda; lábio é a borda de água que dobra e cai para a frente."],
		["Espuma (Whitewater)", "Água branca atrás onde a onda já partiu. Se te apanhar em cheio, perdes a onda."],
		["Canal (Channel)", "Zona funda e calma ao lado da onda para onde sais no fim ou personalizas o surfista."],
		["Pocket", "Faixa mais íngreme e potente junto à espuma — surfar no pocket acelera e sobe a nota."],
		["Tubo & Spit", "Tubo é o túnel de água sob o lábio; spit é o jato de nevoeiro que sai pela boca do tubo."],
		["Direita vs. Esquerda", "Da perspetiva do surfista a olhar para a praia: avança para a direita (Nazaré, Coxos) ou esquerda (Pipeline, Teahupo'o)."],
		["Point-Break & Slab", "Point-Break corre longo junto a rochas (Coxos, J-Bay); Slab explode em recife raso (Teahupo'o)."],
	]},
	{"t": "Manobras", "items": [
		["Remada & Take-off", "Remar deitado no tempo certo até ficares de pé na prancha para descer a parede."],
		["Drop & Drop Gigante", "Descida a pique desde a crista até à base; na Nazaré/Mavericks com velocidade dá bónus extra."],
		["Pump (Bombear)", "Sobe/desce rápido na parede para gerar velocidade contínua sem perder ritmo."],
		["Bottom Turn", "Curva forte feita cá em baixo na base para lançar a prancha lá para cima rumo à crista."],
		["Carve & Cutback", "Carve é curva larga na parede; Cutback é volta em S para regressar ao pocket perto da espuma."],
		["Batida (Snap)", "Subir à crista e rodar a prancha bruscamente no topo atirando um leque de água."],
		["Floater", "Passar a planar por cima da crista ou espuma e cair de volta na parede limpa."],
		["Aéreo & 360", "Saltar acima da crista (Aéreo) ou dar uma volta completa no ar (360) e aterrar na parede."],
		["Rail Grab", "Segurar AGARRA / [E] no ar para agarrar a borda da prancha com a mão e pontuar extra."],
		["Pigdog & Layback", "Pigdog: agachado dentro do tubo a agarrar a borda; Layback: inclinado para trás no carve."],
		["Stall, Kick-out & Claim", "Stall abranda p/ entrar no tubo; Kick-out sai por cima da crista; Claim festeja no fim da onda."],
	]},
	{"t": "Pranchas & Quiver", "items": [
		["Quiver", "O conjunto de pranchas de um surfista para diferentes tipos de ondas."],
		["Shortboard (3 quilhas)", "Prancha curta e ágil para curvas verticais, batidas rápidas e aéreos."],
		["Twin-Fin Fish (2 quilhas)", "Mais larga e solta, acelera com facilidade em carves fluídos."],
		["Longboard (Single-fin)", "Comprida e muito estável com uma só quilha central — ótimo controlo no tubo."],
		["Gun Big-Wave", "Longa e estreita de ponta afiada para ondas gigantes como Nazaré e Mavericks."],
		["Rail, Nose & Tail", "Rail = borda lateral; Nose = ponta da frente; Tail = cauda traseira."],
		["Quilhas (Fins)", "Barbatanas debaixo da cauda que dão aderência e direção nas curvas."],
		["Leash & Cera (Wax)", "Leash prende a prancha ao tornozelo; cera dá tração aos pés no deck."],
		["Lycra & Fatos 3/2 / 4/3", "Lycra protege do sol; Fato Neoprene 3/2 (água amena) ou 4/3 (água fria como a Nazaré)."],
	]},
	{"t": "Jogo & Câmaras", "items": [
		["Bateria (Heat)", "Ronda de 3 ondas contra rivais avaliada por 5 juízes."],
		["Modo Arcade", "Pontuação combo até ×6, ranking Top 5 por praia, bóias slalom, rochas rasas e anéis bónus."],
		["Free Surf", "Sessão livre sem juízes, sem rivais e sem limite de tempo."],
		["POV / Water Housing / Tele", "POV = 1.ª pessoa; Housing = caixa estanque dentro de água; Tele = telefoto da praia."],
		["Flow & Snaking", "Flow liga manobras sem hesitar; Snaking (roubar onda a locais) dá penalização!"],
		["Golden Hour", "Luz dourada e quente do pôr do sol sobre a parede e o horizonte."],
	]},
]

func _show_glossary(cat_idx := 0, ret_to := "start") -> void:
	var land := _is_landscape()
	var vb := _panel("glossary")
	_text(vb, "DICIONÁRIO DE SURF", 28 if land else 34, Color("#ffd35a"), true)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 6); vb.add_child(tabs)
	for ci in GLOSSARY.size():
		var c_d: Dictionary = GLOSSARY[ci]
		var act := ci == cat_idx
		var tb := _button(tabs, str(c_d.t), func(): _show_glossary(ci, ret_to), act, act, 36.0 if land else 44.0, 13 if land else 15)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 260.0 if land else 430.0)
	vb.add_child(sc)
	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 6)
	sc.add_child(list_vb)
	var items: Array = GLOSSARY[posmod(cat_idx, GLOSSARY.size())].items
	for pair in items:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _btn_box(Color(1, 1, 1, 0.06), Color(0.5, 0.94, 0.87, 0.22), 8))
		var cv := VBoxContainer.new(); cv.add_theme_constant_override("separation", 2); card.add_child(cv)
		_text(cv, str(pair[0]), 16 if land else 18, Color("#ffd35a"), true)
		_text(cv, str(pair[1]), 14 if land else 16, Color("#d9eeec"))
		list_vb.add_child(card)
	_button(vb, "Voltar", func():
		if ret_to == "pause": _show_pause()
		elif ret_to == "help": _show_help()
		else: _show_start(), false, false, 44.0 if land else 56.0, 18 if land else 21)

func _show_help() -> void:
	var land := _is_landscape()
	var vb := _panel("help")
	_text(vb, "COMO JOGAR", 32 if land else 40, Color("#ffd35a"), true)
	if kb_mode:
		var last_kb := "• Prioridade (Circuito Puro): contorna surfistas sem choque · Câmara Auto/POV: C · Som: M." if g.pure_surf() else "• Golpe (Espaço): pontapé em tubarões/orcas ou empurrão a rivais · Câmara: C · Som: M."
		_text(vb, "• Remada: carrega depressa em Espaço quando o marcador entra na zona verde.\n• Na onda: ↓/S desce · ↑/W sobe à crista · ←/A trava para o tubo · E/R aéreo/360.\n• Arrisca ou Sai & Hydro-Flow: acumula multiplicador em risco e SOBE À CRISTA antes de a onda fechar para BANCAR tudo (em Flow 100% ganhas câmara lenta tática!).\n• Swell do Dia & Laboratório: cria ondas próprias, joga as 3 ondas diárias e desafia o Fantasma 3D dos teus amigos!\n" + last_kb, 16 if land else 19, Color("#cfe6e4"))
	else:
		var last_tc := "• Prioridade (Circuito Puro): contorna surfistas sem interferência · Botão CÂM no topo: Realizador vs GoPro POV!" if g.pure_surf() else "• Golpe (botão Golpe) em tubarões/orcas · Botão CÂM no topo: Realizador vs GoPro POV 1.ª pessoa!"
		_text(vb, "• Remada: toca depressa quando o marcador entra na zona verde.\n• Direção & Tubo: arrasta para baixo (velocidade), cima (crista), trás (tubo) · Botão Aéreo (arrasta p/ 360!).\n• Arrisca ou Sai & Hydro-Flow: encadeia manobras e tubos para subir o multiplicador em risco, e SALTA PELA CRISTA antes do fecho para BANCAR os pontos!\n• Swell do Dia & Laboratório: molda ondas em 3D, joga as 3 tentativas diárias e partilha o link para amigos baterem o teu Fantasma na água!\n" + last_tc, 16 if land else 19, Color("#cfe6e4"))
	_button(vb, "Entrar na água", func(): _close_menu(); started = true, true, false, 58.0 if land else 84.0, 24 if land else 28)
	var slbl := "Som: Desligado (ligar)" if (sound and sound.muted) else "Som: Ligado (silenciar)"
	if land:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); vb.add_child(row)
		var bs := _button(row, slbl, func(): sound.toggle_mute(); _show_help(), false, false, 48.0, 18)
		bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := _button(row, "Dicionário", func(): _show_glossary(0, "help"), false, false, 48.0, 18)
		bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bv := _button(row, "Voltar", func(): _show_start(), false, false, 48.0, 19)
		bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		_button(vb, slbl, func(): sound.toggle_mute(); _show_help(), false, false, 54.0, 20)
		_button(vb, "Dicionário de Surf", func(): _show_glossary(0, "help"), false, false, 54.0, 20)
		_button(vb, "Voltar", func(): _show_start(), false, false, 54.0, 21)

func _show_judges() -> void:
	var land := _is_landscape()
	var vb := _panel("judges")
	var hdr := ("%s · FREE SURF · ONDA %d" % [g.spot_cfg().name, g.heat_wave]).to_upper() if g.free_surf() else ("%s · %s · ONDA %d DE %d" % [g.spot_cfg().name, Game.ROUNDS[g.rnd], g.heat_wave, Game.HEAT_WAVES]).to_upper()
	_text(vb, hdr, 18 if land else 21, Color("#7ff0dd"), true)
	if g.arcade_mode():
		_text(vb, "%d pts" % g.arc_pts, 54 if land else 76, Color("#ffd35a"), true)
		_text(vb, "Nesta onda: +%d pts · Nota %.2f" % [g.arc_wave_pts, g.last_score], 17 if land else 20, Color("#cfe6e4"))
	else:
		_text(vb, "%.2f" % g.last_score, 60 if land else 86, Color("#ffd35a"), true)
	if g.is_new_record: _text(vb, "NOVO RECORDE PESSOAL!", 18 if land else 22, Color("#7ff0dd"), true)
	if g.risk_active():
		if g.banked_exit:
			_text(vb, "★ KICK-OUT BANCADO! Multiplicador ×%.1f garantido!" % g.last_bank_mult, 16 if land else 19, Color("#ffd35a"), true)
		elif g.closeout_wipe:
			_text(vb, "✖ A ONDA FECHOU EM CIMA — pote em risco queimado!", 16 if land else 19, Color("#ff7b5c"), true)
	if g.ghost_score > 0.0:
		var beat_g: bool = g.last_score >= g.ghost_score
		_text(vb, ("👻 Bateste o Fantasma de %s (%.2f)!" if beat_g else "👻 Fantasma de %s: %.2f pts (faltaram %.2f)") % ([g.ghost_author, g.ghost_score] if beat_g else [g.ghost_author, g.ghost_score, g.ghost_score - g.last_score]), 16 if land else 19, Color("#9cf5a6") if beat_g else Color("#ffe9a8"), true)
	if not g.free_surf() and not g.arcade_mode():
		var cards := ""
		var lo := 0; var hi := 0
		for i in g.last_judges.size():
			if g.last_judges[i] < g.last_judges[lo]: lo = i
			if g.last_judges[i] > g.last_judges[hi]: hi = i
		if hi == lo: hi = (lo + 1) % 5
		for i in g.last_judges.size():
			cards += ("(%.1f)" if i == lo or i == hi else "%.1f") % g.last_judges[i] + "   "
		_text(vb, "Juízes: " + cards.strip_edges(), 20 if land else 24)
	var mans := {}
	for m in g.wave_log:
		if m.k != "pouco": mans[Game.MAN[m.k][0]] = mans.get(Game.MAN[m.k][0], 0) + 1
	var parts := []
	for k in mans: parts.append(k + (" ×%d" % mans[k] if mans[k] > 1 else ""))
	_text(vb, ("Manobras: " + ", ".join(parts)) if parts.size() > 0 else "Sem manobras: só uma descida limpa.", 18 if land else 22, Color("#cfe6e4"))
	if g.pen_log.size() > 0: _text(vb, "Penalizações: " + ", ".join(g.pen_log), 18 if land else 22, Color("#ffb38a"))
	if g.arcade_mode():
		var lb := g.arcade_leaderboard()
		if not lb.is_empty():
			var ltxt := "TOP %s:  " % str(g.spot_cfg().name).to_upper()
			var rstrs := []
			for li in lb.size():
				var row: Dictionary = lb[li]
				rstrs.append("%d.º %s (%d)" % [li + 1, str(row.get("n", "Tu")), int(row.get("pts", 0))])
			_text(vb, ltxt + " · ".join(rstrs), 15 if land else 18, Color("#ffe9a8"))
	if share_toast != "":
		_text(vb, share_toast, 15 if land else 17, Color("#9cf5a6"), true)
	if not g.free_surf():
		if g.special_mode == "":
			_standings(vb, land)
		var next_lbl := "Próxima onda" if g.heat_wave < Game.HEAT_WAVES else ("Resumo Final" if g.special_mode != "" else "Resultado da bateria")
		if g.special_mode == "daily" and not g.daily_practice and g.daily_tries_left() <= 0:
			next_lbl = "Resumo do Swell do Dia"
		_button(vb, next_lbl, func(): share_toast = ""; _close_menu(); g.after_judges(); rec.clear(); best = {}, true, false, 54.0 if land else 80.0, 22 if land else 26)
		_button(vb, "📤 Partilhar Onda & Meu Fantasma", func(): _copy_challenge_link(func(): _show_judges()), false, false, 44.0 if land else 54.0, 16 if land else 19)
	else:
		_button(vb, "Próxima onda (Free Surf)", func(): _close_menu(); g.after_judges(); rec.clear(); best = {}, true, false, 58.0 if land else 84.0, 24 if land else 27)
		_button(vb, "Trocar de praia", func(): _show_spots(true), false, false, 48.0 if land else 64.0, 19 if land else 22)

func _standings(vb: Control, land := false) -> void:
	var rows := g.standings()
	var s := ""
	for i in rows.size():
		var r: Dictionary = rows[i]
		var sc := []
		for x in r.scores: sc.append("%.2f" % x)
		s += "%d.º  %s  %.2f   (%s)\n" % [i + 1, r.n, r.tot, ", ".join(sc)]
	_text(vb, s.strip_edges(), 20 if land else 24, Color.WHITE)
	var m: Dictionary = g.mission
	_text(vb, "Missão: %s — %s" % [m.txt, "cumprida (+1,0)" if m.done else ("%s/%d" % [("%.1f" % m.p) if m.k == "tubo_s" else str(int(m.p)), m.N])], 17 if land else 20, Color("#ffe9a8"))

func _show_heat() -> void:
	var land := _is_landscape()
	var vb := _panel("heat")
	var place := g.my_place(); var final := g.rnd == Game.ROUNDS.size() - 1
	var ok := (final and place == 1) or (not final and place <= 2)
	_text(vb, ("%s · %s TERMINADA" % [g.spot_cfg().name, Game.ROUNDS[g.rnd]]).to_upper(), 20 if land else 24, Color("#7ff0dd"), true)
	_text(vb, ("PASSASTE!" if ok else "ELIMINADO") if not final else (str(g.spot_cfg().champ) if ok else "%d.º NA FINAL" % place), 40 if land else 48, Color("#ffd35a") if ok else Color("#ffb38a"), true)
	_standings(vb, land)
	_button(vb, "Continuar", func(): _close_menu(); g.after_heat(), true, false, 60.0 if land else 88.0, 24 if land else 28)

func _show_gear() -> void:
	var land := _is_landscape()
	var vb := _panel("gear")
	_text(vb, ("PRÓXIMA: %s" % Game.ROUNDS[g.rnd]).to_upper(), 30 if land else 36, Color("#ffd35a"), true)
	_text(vb, "Escolhe material. Cada opção tem um preço, e o realizador vai reagir.", 18 if land else 22, Color("#cfe6e4"))
	var holder: Control = vb
	if land:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); vb.add_child(row)
		holder = row
	for i in g.offer.size():
		var uu: Dictionary = g.offer[i]
		var prefix := "[%d] " % (i + 1) if kb_mode else ""
		var b := _button(holder, "%s%s\n+ %s\n− %s" % [prefix, uu.n, uu.g, uu.c], func(): _close_menu(); g.choose(uu), false, i == 0, 148.0 if land else 96.0, 20 if land else 26)
		if land: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _show_over() -> void:
	if g.won_tour: sound.play("mission", -2.0, 1.12, true)
	var land := _is_landscape()
	var vb := _panel("over")
	_text(vb, str(g.spot_cfg().champ) if g.won_tour else "FIM DO CAMPEONATO", 38 if land else 48, Color("#ffd35a"), true)
	_text(vb, "%s · chegaste a: %s · melhor onda %.2f · %d missões" % [g.spot_cfg().name, Game.ROUNDS[g.rnd], g.tot.best, g.tot.missions], 20 if land else 24)
	if g.tot.push > 0: _text(vb, "Empurraste %d surfistas. Os locais lembram-se." % g.tot.push, 18 if land else 21, Color("#ffb38a"))
	_text(vb, "Estiveste %d%% do tempo em flow." % roundi(g.d.flow_t / maxf(g.t, 1.0) * 100.0), 18 if land else 21, Color("#cfe6e4"))
	if g.rec_best > 0.0:
		_text(vb, "Recorde histórico: onda %.2f · %d× Campeão" % [g.rec_best, g.rec_titles], 17 if land else 19, Color("#ffe9a8"))
	if share_toast != "":
		_text(vb, share_toast, 15 if land else 17, Color("#9cf5a6"), true)
	_button(vb, "📤 Partilhar Desafio & Meu Fantasma", func(): _copy_challenge_link(func(): _show_over()), false, false, 46.0 if land else 56.0, 17 if land else 20)
	var cur_idx := maxi(0, Game.SPOT_ORDER.find(g.spot))
	var nxt_id: String = Game.SPOT_ORDER[(cur_idx + 1) % Game.SPOT_ORDER.size()]
	var nxt_nm: String = Game.SPOTS[nxt_id].name
	_button(vb, "Jogar outra vez em %s" % g.spot_cfg().name, func(): _close_menu(); g.new_game(); rec.clear(); best = {}, true, false, 58.0 if land else 74.0, 23 if land else 26)
	if land:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); vb.add_child(row)
		var b_nxt := _button(row, "Próxima: %s" % nxt_nm, func():
			_close_menu(); g.set_spot(nxt_id); g.save_state(); _apply_spot(); rec.clear(); best = {}; V = _snap(), false, false, 50.0, 18)
		b_nxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b_all := _button(row, "Todas as praias (%d)" % Game.SPOT_ORDER.size(), func(): _show_spots(true), false, false, 50.0, 18)
		b_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b_mnu := _button(row, "Menu inicial", func():
			_close_menu(); started = false; g.new_game(); rec.clear(); best = {}; V = _snap(); _show_start(), false, false, 50.0, 18)
		b_mnu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		_button(vb, "Próxima etapa: %s" % nxt_nm, func():
			_close_menu(); g.set_spot(nxt_id); g.save_state(); _apply_spot(); rec.clear(); best = {}; V = _snap(), false, false, 60.0, 21)
		_button(vb, "Escolher outra praia (%d)" % Game.SPOT_ORDER.size(), func(): _show_spots(true), false, false, 58.0, 20)
		_button(vb, "Menu inicial", func():
			_close_menu(); started = false; g.new_game(); rec.clear(); best = {}; V = _snap(); _show_start(), false, false, 54.0, 20)

# ---------------------------------------------------------------- input
func _haptic(ms: int) -> void:
	if not g.haptic_on or autoplay != "" or shot_path != "" or kb_mode: return
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(ms)

func _haptic_seq(steps: Array) -> void:
	if not g.haptic_on or autoplay != "" or shot_path != "" or kb_mode: return
	for st: Array in steps:
		var dl: float = float(st[0])
		var ms: int = int(st[1])
		if dl <= 0.005: _haptic(ms)
		else: haptic_q.append({"t": dl, "ms": ms})

func _trigger_air(spin: bool) -> void:
	if g.ph != "ride" or g.tube or g.s.wipe_t > 0.0: return
	if g.try_air(spin):
		air_buf_t = 0.0; _haptic(18)
	else:
		air_buf_t = 0.42; air_buf_spin = spin
		if g.s.vx <= 15.0: g.s.tx = minf(g.s.tx, Game.C + 16.0)

func _touch_axes(X0: float) -> Dictionary:
	if shot == "pov":
		var vh := maxf(get_viewport().get_visible_rect().size.y, 420.0)
		return {"u": Vector2(-0.24 * Wave.dir, 0.97).normalized(), "bd": Vector2(Wave.dir, 0.0), "ppu": vh / (Wave.XW * 0.92)}
	var a := cam.unproject_position(Wave.point(X0 - 0.3)); var b := cam.unproject_position(Wave.point(X0 + 0.9))
	var d := b - a; var L := maxf(d.length(), 1.0)
	var z0 := cam.unproject_position(Wave.point(X0, 0.0)); var zb := cam.unproject_position(Wave.point(X0, -2.0 * Wave.dir))
	var bd := zb - z0; var bL := maxf(bd.length(), 1.0)
	return {"u": d / L, "bd": bd / bL, "ppu": L / 1.2}

func _unhandled_input(e: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit: return
	if e is InputEventKey and e.pressed:
		kb_mode = true; g.kb_hint = true
		if not e.echo and e.keycode == KEY_M:
			sound.toggle_mute(); return
		if not e.echo and e.keycode in [KEY_C, KEY_V] and started and (menu == null or paused):
			_toggle_cam_mode()
			if paused: _show_pause()
			return
		if not e.echo and e.keycode in [KEY_P, KEY_ESCAPE] and started and replay.is_empty() and (menu == null or paused):
			_toggle_pause(); return
		if menu and g.stage == "gear" and not e.echo:
			if e.keycode in [KEY_1, KEY_KP_1] and g.offer.size() >= 1:
				var u0: Dictionary = g.offer[0]; _close_menu(); g.choose(u0); return
			if e.keycode in [KEY_2, KEY_KP_2] and g.offer.size() >= 2:
				var u1: Dictionary = g.offer[1]; _close_menu(); g.choose(u1); return
	elif e is InputEventScreenTouch and e.pressed:
		kb_mode = false; g.kb_hint = false
		if started and (not menu or paused):
			if hud.hit_mute(e.position):
				sound.toggle_mute()
				if paused: _show_pause()
				return
			if hud.hit_cam(e.position):
				_toggle_cam_mode()
				if paused: _show_pause()
				return
			if replay.is_empty() and hud.hit_pause(e.position): _toggle_pause(); return
	if not started or menu: return
	if not replay.is_empty():
		if (e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]):
			replay_i = 1e9
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if hud.hit_strike(e.position): g.strike(); return
			if hud.hit_air(e.position):
				air_idx = e.index; air_p0 = e.position; air_fired = false; return
			if g.ph == "forma": g.paddle(); return
			if not touch_down:
				touch_down = true; steer_idx = e.index
				var X0 := maxf(0.3, Game.X(g.s.x))
				var ax := _touch_axes(X0)
				touch = {"p": e.position, "u": ax.u, "bd": ax.bd, "ppu": ax.ppu, "sx": g.s.x, "t0": Time.get_ticks_msec(), "mv": 0.0, "last": e.position, "vel": Vector2.ZERO, "braking": false}
		else:
			if e.index == air_idx:
				if not air_fired and g.s.air <= 0.0: _trigger_air(false)
				air_idx = -1; air_fired = false
				return
			if touch_down and e.index == steer_idx:
				if not g.pure_surf() and touch.mv < 16.0 and Time.get_ticks_msec() - touch.t0 < 230: g.strike()
				elif g.s.air <= 0.0 and air_buf_t <= 0.0:
					# classic one-thumb gesture: sideways flick asks for 360, or release while climbing with speed at crest
					var perp: float = absf(touch.vel.dot(Vector2(-touch.u.y, touch.u.x)))
					var spin := perp > 900.0
					var up_flick: float = -touch.vel.dot(touch.u)
					if not g.tube and g.s.get("stall", 0.0) < 0.45 and (spin or up_flick > 320.0 or (g.s.vx < -30.0 and g.s.spd >= g.air_spd() * 0.88)):
						if g.try_air(spin): _haptic(18)
				touch_down = false; steer_idx = -1
	elif e is InputEventScreenDrag:
		if e.index == air_idx:
			if not air_fired and (e.position - air_p0).length() >= 22.0:
				air_fired = true; _trigger_air(true)
			return
		if touch_down and e.index == steer_idx:
			touch.last = e.position
			touch.mv = maxf(touch.mv, (e.position - touch.p).length())
			touch.vel = touch.vel.lerp(e.velocity, 0.5)
			var delta: Vector2 = e.position - touch.p
			var al: float = delta.dot(touch.u)
			g.s.tx = touch.sx + al / touch.ppu / Game.ux() * 1.2
			touch.braking = delta.dot(touch.bd) > 44.0
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE:
				if g.ph == "forma": g.paddle()
				elif g.pure_surf(): _trigger_air(false)
				else: g.strike()
			KEY_E, KEY_SHIFT: _trigger_air(false)
			KEY_R, KEY_CTRL: _trigger_air(true)

func _keys() -> void:
	var kx := 0.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): kx += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): kx -= 1.0
	if kx != 0.0: g.s.tx = g.s.x + kx * g.s.agi * 0.28
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A) or (touch_down and touch.get("braking", false)):
		g.s.brake = true
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		g.s.drive = true
	if g.s.air > 0.0 and (Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_R) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT) or air_idx >= 0):
		g.s.grab = true

# ---------------------------------------------------------------- frame
func _process(dt_in: float) -> void:
	var real_dt := minf(dt_in / maxf(Engine.time_scale, 0.01), 0.05)
	if slow_until > 0 and Time.get_ticks_msec() > slow_until: Engine.time_scale = 1.0; slow_until = 0
	var dt := 0.0 if paused else minf(dt_in, 0.05)
	t += dt
	pump_pulse_cd = maxf(0.0, pump_pulse_cd - real_dt)
	wall_haptic_cd = maxf(0.0, wall_haptic_cd - real_dt)
	wipe_shake = maxf(0.0, wipe_shake - real_dt * 1.15)
	golpe_flash = maxf(0.0, golpe_flash - real_dt * 2.8)
	golpe_shake = maxf(0.0, golpe_shake - real_dt * 1.6)
	strike_fx_cd = maxf(0.0, strike_fx_cd - real_dt)
	if active_menu == "start" and is_instance_valid(start_cta_sb):
		start_cta_sb.border_color = Color(1.0, 0.85, 0.36, 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.005))
	if not haptic_q.is_empty():
		var h_keep := []
		for hq: Dictionary in haptic_q:
			hq.t = float(hq.t) - real_dt
			if float(hq.t) <= 0.0: _haptic(int(hq.ms))
			else: h_keep.append(hq)
		haptic_q = h_keep
	if not replay.is_empty():
		_replay_step(real_dt)
	elif started and not menu:
		_keys(); _auto()
		if air_buf_t > 0.0:
			air_buf_t = maxf(0.0, air_buf_t - dt)
			if g.ph == "ride" and not g.tube and g.s.wipe_t <= 0.0 and g.try_air(air_buf_spin):
				air_buf_t = 0.0; _haptic(18)
		g.update(dt)
		_events()
		V = _snap()
		if g.ph != "forma" and not g.pause: _record()
		if g.stage == "judges" and not menu: _start_replay()
		elif g.stage == "heat" and not menu: _show_heat()
		elif g.stage == "gear" and not menu: _show_gear()
		elif g.stage == "over" and not menu: _show_over()
	var cap_img := FaceCustomizer.poll_capture()
	if cap_img != null:
		face_raw_img = cap_img
		var af2 := FaceCustomizer.auto_frame_selfie(face_raw_img)
		face_state.ox = float(af2.ox); face_state.oy = float(af2.oy); face_state.zoom = float(af2.zoom); face_state.tan_bias = 0.04; face_state.enabled = true
		_rebake_face_live(true)
		_show_face_studio()
	_render(dt)
	sound.update_mix(real_dt, V, started, menu != null, shot_path != "")
	hud.queue_redraw()
	_test_shots()

func _events() -> void:
	for e in g.events:
		sound.on_event(e)
		match e.e:
			"ko", "push":
				_haptic_seq([[0.0, 58], [0.09, 28]])
				golpe_t = 1.45; golpe_flash = 1.0; golpe_shake = 0.28; _slowmo(0.24, 420); golpe_at = Wave.point(Game.X(g.s.x), 0.0)
				for o in g.ob:
					if o.id == e.id: golpe_at = Wave.point(Game.X(o.x), Game.Z(o.y))
				shot = "golpe"; cam_p = SHOTS.golpe.duplicate(); cam_pos = Vector3.ZERO
				var kmsg := "BOMBA NA ORCA!" if e.get("kind", "") == "orca" else ("FORA DA ONDA!" if e.e == "push" else "PATADA CERTEIRA!")
				g.announce(kmsg, "golpe perfeito!", 1.1, Color("#ffb25a"))
			"bump": _haptic(30); _slowmo(0.4, 200)
			"paddle":
				if bool(e.get("good", false)): _haptic(8)
			"wipe": _haptic_seq([[0.0, 44], [0.10, 20]]); _slowmo(0.48, 220)
			"saida": _haptic_seq([[0.0, 16], [0.11, 22]])
			"pod": _haptic(12)
			"mission": _haptic_seq([[0.0, 18], [0.10, 26]])
			"takeoff": _haptic(22)
			"tube_in": _haptic(20)
			"tube_out":
				_haptic(28)
				var Lp := Foam.lip_at(0.0)
				foam.spit_burst(float(Lp.Lr), float(Lp.H), Wave.zf + 0.35 * Wave.dir, 50)
			"snap":
				_haptic(16); foam.burst(surfer.base + Vector3(0, 0.6, 0), 40)
				var sw_s := -1.0 if float(g.s.vx) > 0.0 else 1.0
				foam.fan_spray(surfer.base - surfer.fwd * 0.72 * Surfer.G, surfer.up, surfer.fwd, surfer.side * sw_s, 1.0, 22)
			"land": _haptic(26); foam.burst(surfer.base + Vector3(0, 0.15, 0), 26)
			"remount":
				foam.burst(surfer.base + Vector3(0, 0.18, 0), 18)
				sound.play("paddle", -6.0, 1.15)
			"flow_on":
				_haptic_seq([[0.0, 22], [0.09, 32]])
				sound.play("mission", -3.8, 1.18, true)
				foam.burst(surfer.base + Vector3(0, 0.5, 0), 34)
			"flow_bullet":
				_haptic(20); _slowmo(0.34, 560); golpe_flash = maxf(golpe_flash, 0.42)
				sound.play("tube_in", -4.5, 1.24, true)
			"closeout_warn":
				_haptic_seq([[0.0, 24], [0.14, 24]])
				sound.play("takeoff", -5.0, 0.78, true)
			"bank":
				_haptic_seq([[0.0, 28], [0.10, 42], [0.22, 26]])
				sound.play("mission", -1.6, 1.08, true)
				foam.burst(surfer.base + Vector3(0, 0.4, 0), 64)
			"man":
				if e.k == "pouco": _haptic(10)
				elif str(e.k) in ["bottom", "cutback", "batida", "floater"]:
					var sw_m := -1.0 if float(g.s.vx) > 0.0 else 1.0
					foam.fan_spray(surfer.base - surfer.fwd * 0.72 * Surfer.G, surfer.up, surfer.fwd, surfer.side * sw_m, 0.92, 18)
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
			"fall": o.get("fall", 0.0), "r": o.r, "hit": o.get("hit", false)})
	var pds := []
	for p in g.pods: pds.append({"id": p.id, "x": p.x, "y": p.y, "t": p.t})
	var wake := 2 if (s.spd >= g.air_360_spd() or (g.chain >= 2 and g.chain_t > 0.0)) else (1 if s.spd >= g.air_spd() else 0)
	return {"t": g.t, "ph": g.ph, "ph_t": g.ph_t, "gap": g.gap, "hk": g.hk, "lipk": g.lipk, "brkk": g.brkk, "tube": g.tube, "tube_t": g.tube_time, "trx": g.trx(),
		"stroke": g.stroke, "catch_v": g.catch_v, "pad_target": g.pad_target,
		"s": {"x": s.x, "ang": s.ang, "air": s.air, "airD": s.airD, "air360": s.air360, "accs": s.accs, "vx": s.vx, "spd": s.spd, "wipe_t": s.wipe_t,
			"wipe_d": s.wipe_d, "wipe_k": s.wipe_k, "pop_t": s.get("pop_t", 0.0), "esc": s.esc, "sk": s.sk, "alt": s.alt, "inv": s.inv,
			"stall": s.get("stall", 0.0), "floater": s.get("floater", false), "grab": s.get("grab", false), "saida_k": s.get("saida_k", ""), "wake": wake}, "ob": obs, "pods": pds}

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
	var showcase := not started and not customizing
	if showcase:
		Wave.hk = 0.96; Wave.lipk = 0.64; Wave.brkk = 0.38; Wave.zf = -0.6 * Wave.dir
	elif customizing:
		Wave.hk = 0.40; Wave.lipk = 0.0; Wave.brkk = 0.0; Wave.zf = -12.0 * Wave.dir
	else:
		Wave.hk = V.hk; Wave.lipk = V.lipk; Wave.brkk = V.brkk; Wave.zf = -V.gap * 0.02 * Wave.dir
	var s: Dictionary = V.s
	var prev_scroll := scroll
	if showcase or customizing: scroll += (5.2 if showcase else 1.2) * dt * Wave.dir
	elif V.ph != "forma": scroll += s.spd * dt * Game.ZF * Wave.dir
	else: scroll += 2.0 * dt * Wave.dir
	var scroll_dz := scroll - prev_scroll
	if scenery: scenery.update_scroll(scroll, t)
	for m in water_mats:
		m.set_shader_parameter("tim", t); m.set_shader_parameter("zf", Wave.zf); m.set_shader_parameter("scroll", scroll)
		m.set_shader_parameter("hk", Wave.hk); m.set_shader_parameter("lipk", Wave.lipk); m.set_shader_parameter("brkk", Wave.brkk)
	var X0 := Wave.XW * 0.94 if customizing else (Wave.XW * (0.44 + 0.14 * sin(t * 1.10)) if showcase else Game.X(s.x))
	var air := sin(PI * (1.0 - s.air / s.airD)) if s.air > 0.0 else 0.0
	var turn := clampf(absf(s.accs) / 9000.0, 0.0, 0.4)
	comp_s = lerpf(comp_s, clampf(absf(s.accs) / 7000.0, 0.0, 1.0) * (1.0 if s.x > Game.C + 140.0 else 0.6), minf(1.0, dt * 5.0))
	carve_s = lerpf(carve_s, clampf(s.accs / 6000.0, -1.0, 1.0), minf(1.0, dt * 4.0))
	# paddling -> push-up -> feet on the board -> turn and drop
	var pad := 0.0; var push := 0.0; var head := NAN
	var ride_va: float = s.ang * 0.8 - 0.15
	if customizing or showcase:
		pad = 0.0; push = 0.0; head = (0.78 if active_menu == "face" else 0.56) if customizing else (sin(t * 1.10) * 0.34 - 0.15)
	elif V.ph == "forma": pad = 1.0; head = PI * 0.5
	elif V.ph == "drop":
		# Quick athletic pop-up (0..0.44s) angled diagonally down the shoulder so feet plant cleanly before racing down the wall
		var p_t := float(V.ph_t)
		push = sin(PI * clampf(p_t / 0.46, 0.0, 1.0))
		pad = 1.0 - smoothstep(0.04, 0.44, p_t)
		head = lerp_angle(0.46, ride_va, smoothstep(0.06, 0.68, p_t))
	elif float(s.get("pop_t", 0.0)) > 0.0:
		var pu := 1.0 - clampf(float(s.get("pop_t", 0.0)) / 0.72, 0.0, 1.0)
		push = sin(PI * clampf(pu / 0.68, 0.0, 1.0))
		pad = 1.0 - smoothstep(0.18, 0.92, pu)
	var wiping: bool = s.wipe_t > 0.0
	var popping: bool = float(s.get("pop_t", 0.0)) > 0.0
	var kick := maxf(sin(PI * (1.0 - s.sk / 0.35)) if s.sk > 0.0 else 0.0, clampf((golpe_t - 0.92) / 0.48, 0.0, 1.0) * 0.92)
	var spin := 0.0
	if s.air > 0.0: spin = (1.0 - s.air / s.airD) * TAU * (2.0 if s.air360 else 1.0)
	var flt_lift := 0.16 if (s.get("floater", false) and air <= 0.0) else 0.0
	var pad_tgt: float = float(V.get("pad_target", 0.0))
	var pad_err := 0.0
	if V.ph == "forma" and pad_tgt <= 0.001:
		pad_ph = 0.0
	elif pad > 0.0:
		if pad_tgt < pad_ph - 0.25:
			pad_ph = pad_tgt
		pad_err = maxf(0.0, pad_tgt - pad_ph)
		if pad_err > 0.001:
			pad_ph += minf(pad_err, dt * clampf(1.85 + pad_err * 3.8, 1.85, 7.5))
	var strk_k := clampf(maxf(float(V.get("stroke", 0.0)) / 0.35, pad_err * 2.0), 0.0, 1.0)
	# rhythmic "saltinhos" (pumping hops) when generating speed down the wave face
	var pump_hop := 0.0; var pump_c := 0.0; var pump_pitch := 0.0
	var p_want := 0.0
	if V.ph == "ride" and air <= 0.0 and not V.tube and not wiping and not popping and not s.get("floater", false) and float(s.get("stall", 0.0)) < 0.25 and not customizing:
		p_want = clampf((absf(float(s.vx)) - 38.0) / 150.0, 0.0, 1.0)
	if p_want > 0.12:
		pump_ph += dt * TAU * (2.6 + 1.15 * p_want)
		var ph_s := sin(pump_ph)
		var ph_c := cos(pump_ph)
		pump_hop = maxf(0.0, ph_s) * 0.14 * p_want
		pump_c = maxf(0.0, -ph_s) * 0.20 * p_want
		pump_pitch = ph_c * 0.10 * p_want
		if replay.is_empty() and ph_c < -0.55 and p_want > 0.30 and pump_pulse_cd <= 0.0:
			_haptic(9); pump_pulse_cd = 0.28
	var s_hop := 0.0; var claim := 0.0
	if V.ph == "saida":
		if str(s.get("saida_k", "channel")) == "crest":
			s_hop = sin(PI * clampf((float(V.ph_t) - 0.25) / 0.65, 0.0, 1.0)) * 0.92
		claim = smoothstep(0.55, 1.08, float(V.ph_t))
	var fp_want := (shot == "pov" or cam_mode == "pov") and not customizing and not wiping
	var ref_cam := Vector3.ZERO if fp_want else (cam.global_position if cam_pos != Vector3.ZERO else Vector3(X0 + 18.0, 6.0, 5.0))
	if fp_want: ref_cam = Wave.point(X0)
	var idle_demo := customizing or not started
	var demo_carve := (0.0 if customizing else sin(t * 1.15) * 0.42) if idle_demo else 0.0
	var demo_comp := (0.0 if customizing else (0.5 + 0.5 * sin(t * 2.30 - 0.6)) * 0.36) if idle_demo else 0.0
	var demo_ang := ((0.56 if active_menu == "face" else 0.36) if customizing else sin(t * 1.15) * 0.22) if idle_demo else 0.0
	var demo_lift := 0.0
	var pose_ang := demo_ang if idle_demo else float(s.ang)
	var pose_lean := (0.0 if customizing else (sin(t * 1.15 + 0.3) * 0.46)) if idle_demo else clampf(s.ang * 1.2 + s.accs / 7000.0, -1, 1)
	var fp_now := shot == "pov" and not customizing and not wiping
	surfer.set_first_person(fp_now, pad < 0.20)
	surfer.pose(X0, 0.0, pose_ang, air * 2.2 + flt_lift + pump_hop + s_hop + demo_lift, spin, ((0.08 if active_menu == "face" else 0.18) if customizing else (0.24 + 0.14 * demo_comp)) if idle_demo else (1.0 if V.tube else (0.25 if air > 0.0 else 0.34 + turn)), V.tube,
		pose_lean, t, pad, ref_cam, head, push, kick, s.alt,
		{"comp": demo_comp if idle_demo else comp_s, "carve": demo_carve if idle_demo else carve_s, "stall": s.get("stall", 0.0), "pad_ph": pad_ph, "strk_k": strk_k, "pump_c": pump_c, "pump_pitch": pump_pitch, "claim": claim, "air_k": air, "grab_k": (1.0 if bool(s.get("grab", false)) else 0.0), "studio": customizing})
	var Lp := Foam.lip_at(0.0)
	var b_sh := clampf(float(Lp.w) * (1.0 - 0.65 * X0 / maxf(float(Lp.Lr), 0.5)) * (1.0 - float(Lp.b)), 0.0, 1.0) if (X0 >= 0.0 and X0 < float(Lp.Lr) * 1.15 and air <= 0.0) else 0.0
	if bool(V.get("tube", false)): b_sh = maxf(b_sh, 0.82)
	surfer.set_barrel_shade(b_sh, cur_glow)
	if hud:
		var drop_rate := 0.0
		if wiping:
			drop_rate = 14.5 if str(s.get("wipe_k", "")).begins_with("mordida_") else 11.0
		elif golpe_flash > 0.12:
			drop_rate = 8.0
		elif shot == "housing" and started and not customizing:
			drop_rate = 3.2 if bool(V.get("tube", false)) else 1.4
		elif fp_now:
			if V.ph == "forma": drop_rate = 1.4 + 4.5 * strk_k
			elif bool(V.get("tube", false)): drop_rate = 3.2
			elif float(V.get("gap", 240.0)) < 75.0: drop_rate = 2.4
			elif absf(float(s.get("vx", 0.0))) > 165.0: drop_rate = 1.8
			elif popping: drop_rate = 5.5
		hud.step_lens_drops(dt, (fp_now or wiping or golpe_flash > 0.12 or shot == "housing") and started and not customizing, drop_rate)
	surfer.visible = fp_now or wiping or popping or autoplay != "" or not (s.inv > 0.0 and int(t * 10.0) % 2 == 1 and V.ph == "ride")
	# 3D Translucent Water-Ghost Surfer racing on the exact same wave wall!
	if started and replay.is_empty() and not g.ghost_target.is_empty() and V.ph in ["drop", "ride", "saida"]:
		if ghost_surfer == null:
			ghost_surfer = Surfer.new({}, true, false, false, "remy")
			if ghost_surfer.leash_mi: ghost_surfer.leash_mi.visible = false
			add_child(ghost_surfer)
			WaveDNA.apply_ghost_look(ghost_surfer)
		var gt_now := 0.0 if V.ph == "drop" else (float(g.wt) + (float(V.ph_t) if V.ph == "saida" else 0.0))
		var gs := WaveDNA.sample_ghost(g.ghost_target, gt_now)
		if not gs.is_empty() and not bool(gs.get("done", false)) and not bool(gs.get("wipe", false)):
			var gx := maxf(-1.2, Game.X(Game.C + float(gs.u) * Game.base_face))
			var gz := 1.35 * Wave.dir
			var g_air := 1.35 if bool(gs.get("air", false)) else 0.0
			var g_spn := (t * 7.5) if bool(gs.get("spin", false)) else 0.0
			var g_ang := float(gs.ang)
			ghost_surfer.visible = true
			ghost_surfer.pose(gx, gz, g_ang, g_air, g_spn, 0.95 if bool(gs.get("tube", false)) else 0.36, bool(gs.get("tube", false)),
				clampf(g_ang * 1.1, -1.0, 1.0), t + 0.4, 0.0, cam.global_position, NAN, 0.0, 0.0, 0, {"claim": 1.0 if bool(gs.get("saida", false)) else 0.0})
			ghost_vis = true
			ghost_head_w = ghost_surfer.base + Vector3(0.0, 2.05, 0.0)
		else:
			ghost_surfer.visible = false
			ghost_vis = false
	else:
		if ghost_surfer != null: ghost_surfer.visible = false
		ghost_vis = false
	foam.begin()
	if kick > 0.55 and strike_fx_cd <= 0.0 and not wiping and not showcase:
		strike_fx_cd = 0.25
		foam.hand_spray(surfer.base + surfer.fwd * 0.9 * Surfer.G + surfer.up * 0.35, surfer.fwd * 3.8 + surfer.up * 2.2 - surfer.side * 1.4, 14)
	if wiping:
		var k: float = 1.0 - s.wipe_t / s.wipe_d
		surfer.pose(X0, 0.0, s.ang, 0.0, 0.0, 0.2, false, sin(t * 9.0) * 0.45, t, 0.0, cam.global_position, NAN, 0.0, 0.0, 0, {"wipe": true})
		wipe_at = surfer.wipe_pose(s.wipe_k, k, t)
		var is_bite: bool = str(s.wipe_k).begins_with("mordida_")
		surfer.visible = k < (0.86 if is_bite else 0.97)
		var bnc_k: float = {"catapulta": 0.56, "maquina": 0.58, "barriga": 0.44, "mordida_tubarao": 0.14, "mordida_orca": 0.14}[s.wipe_k]
		var hit_k: float = {"catapulta": 0.84, "maquina": 0.88, "barriga": 0.78, "mordida_tubarao": 0.32, "mordida_orca": 0.32}[s.wipe_k]
		if not wipe_bounce_hit and k >= bnc_k:
			wipe_bounce_hit = true
			foam.burst(Vector3(wipe_at.x, Wave.h(wipe_at.x, wipe_at.z) + 0.18, wipe_at.z), 75 if is_bite else 68)
			if replay.is_empty():
				wipe_shake = maxf(wipe_shake, 0.38 if is_bite else 0.32)
				_haptic_seq([[0.0, 52], [0.10, 22]] if is_bite else [[0.0, 42], [0.10, 18]])
		if wipe_prev < hit_k and k >= hit_k:
			foam.burst(Vector3(wipe_at.x, Wave.h(wipe_at.x, wipe_at.z) + 0.18, wipe_at.z), 88 if is_bite else 120)
			if replay.is_empty():
				wipe_shake = 0.64 if is_bite else 0.52
				_slowmo(0.24 if is_bite else 0.42, 420 if is_bite else 260)
				if is_bite: _haptic_seq([[0.0, 88], [0.11, 52], [0.23, 28]])
				elif s.wipe_k == "maquina": _haptic_seq([[0.0, 65], [0.14, 24], [0.30, 18]])
				else: _haptic_seq([[0.0, 60], [0.13, 22]])
		if k > 0.22:
			var sp_at := Vector3(wipe_at.x, Wave.h(wipe_at.x, wipe_at.z) + 0.16, wipe_at.z) if is_bite else wipe_at
			foam.burst(sp_at, 3 if is_bite else (5 if s.wipe_k == "maquina" else 3))
		wipe_prev = k
	else:
		wipe_prev = 0.0; wipe_bounce_hit = false; wipe_at = Vector3.ZERO
	_camera(X0, dt, pad, s, push, strk_k)
	foam.wave_foam(t)
	_hazards()
	var emit := 0
	var wk: int = int(s.get("wake", 0))
	var spray_col := Color(0.92, 0.98, 1.0) if (wk >= 1 or showcase) else Color.WHITE
	if showcase:
		emit = 6
	elif V.ph == "forma" and not wiping:
		var sp_cnt := 2 if strk_k > 0.15 else 1
		for hi in 2:
			if surfer.pad_in_water[hi]:
				var hp_w := surfer.pad_hands[hi]
				foam.hand_spray(Vector3(hp_w.x, Wave.h(maxf(0.0, hp_w.x), hp_w.z) + 0.06, hp_w.z), -surfer.fwd * (2.2 + 2.4 * strk_k) + Vector3.UP * (0.9 + 0.8 * strk_k), sp_cnt)
		foam.rail_spray(dt, 0, surfer.base, Vector3.ZERO)
	elif V.ph != "forma" and air <= 0.0 and not wiping:
		emit = int((s.spd / 55.0 + turn * 16.0) * randf_range(0.6, 1.5)) + (4 if s.get("floater", false) else 0) + wk * 4
	var sideways := -1.0 if s.vx > 0.0 else 1.0
	if V.ph != "forma" and air <= 0.0 and not wiping and surfer.wall_touch > 0.35:
		foam.hand_spray(surfer.drag_hand, surfer.up * 1.2 - surfer.fwd * 1.8, 2 if surfer.wall_touch > 0.7 else 1)
		if replay.is_empty() and V.ph == "ride" and surfer.wall_touch > 0.65 and wall_haptic_cd <= 0.0:
			_haptic(8); wall_haptic_cd = 0.42
	if fp_now and V.ph == "ride":
		foam.pov_chasing_spray(t, surfer.base, surfer.fwd, surfer.up, float(V.gap))
	var on_water := not wiping and not customizing and air <= 0.0 and pad < 0.2
	foam.step_wake(dt, on_water, surfer.base - surfer.fwd * 0.85 * Surfer.G, scroll_dz, clampf(float(s.spd) / 360.0, 0.25, 1.0) if not showcase else 0.65, absf(carve_s) if not showcase else 0.55)
	if V.ph == "ride" and air <= 0.0 and not wiping and turn > 0.22 and randf() < dt * 22.0:
		foam.fan_spray(surfer.base - surfer.fwd * 0.72 * Surfer.G, surfer.up, surfer.fwd, surfer.side * sideways, clampf(turn * 2.1, 0.45, 1.0), 12)
	foam.rail_spray(dt, emit, surfer.base - surfer.fwd * 1.0 * Surfer.G + surfer.side * sideways * 0.3 * Surfer.G,
		surfer.side * sideways * (1.5 + turn * 9.0) + surfer.up * (1.5 + turn * 8.0), spray_col)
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
	var dr := Wave.dir
	for o in V.ob:
		var X := Game.X(o.x); var Z := Game.Z(o.y)
		var kp: float = clampf(1.0 - o.ko / 1.6, 0.0, 1.0) if o.ko >= 0.0 else 0.0   # 0..1 through the knock-out
		match o.type:
			"tubarao":
				var n := _node(o.id, Creatures.shark); seen[o.id] = true
				n.visible = not (bool(o.get("hit", false)) and o.ko < 0.0)
				Creatures.set_jaw(n, 0.0)
				var yaw := cos(o.t * 1.3 + o.ph) * 0.32
				if kp > 0.0:
					var up := 4.2 * sin(PI * minf(kp * 1.3, 1.0))
					Creatures.on_surface(n, X + kp * 3.0, Z + kp * 1.5 * dr, -0.25 + up - maxf(0.0, kp - 0.77) * 6.0, yaw + kp * 5.0, kp * TAU * 1.5, kp * 4.0)
					_splash_once(o.id, kp, 0.77, Wave.point(X + 2.3, Z + 1.2 * dr), 60)
				else:
					Creatures.on_surface(n, X, Z, -0.26, yaw, -yaw * 0.42, 0.02 * sin(o.t * 2.2)); Creatures.swim(n, t, o.ph, 1.0)
					for i in 6:
						var p := fposmod(t * 1.6 + i / 6.0, 1.0); foam.add(Vector3(X + sin(yaw) * 0.28, Wave.h(X, Z) + 0.05, Z + (0.25 - p * 1.6) * dr), 0.26 + p * 0.52, 0.55 * (1.0 - p))
			"orca":
				var n := _node(o.id, func() -> Node3D:
					var k := Creatures.orca()
					var sh := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(2.6, Creatures.ORC * 1.15)
					qm.orientation = PlaneMesh.FACE_Y; sh.mesh = qm
					sh.material_override = Creatures.orca_shadow_mat().duplicate()
					sh.name = "sh"; k.add_child(sh); return k)
				seen[o.id] = true
				n.visible = not (bool(o.get("hit", false)) and o.ko < 0.0)
				Creatures.set_jaw(n, 0.0)
				var sh: MeshInstance3D = n.get_node("sh")
				if kp > 0.0:
					sh.visible = false
					var up := 3.4 * sin(PI * minf(kp * 1.2, 1.0))
					Creatures.on_surface(n, X + kp * 1.5, Z, -0.65 + up - maxf(0.0, kp - 0.83) * 6.0, o.vx * 0.01, minf(1.0, kp * 1.4) * PI * 0.55, sin(PI * kp) * 0.6)
					_splash_once(o.id, kp, 0.83, Wave.point(X + 1.5, Z), 120)
				elif o.warn > 0.0:
					Creatures.on_surface(n, X, Z, -1.85, 0.0); sh.visible = true; sh.position = Vector3(0, 1.90, 0)
					(sh.material_override as ShaderMaterial).set_shader_parameter("alpha_k", 0.34 + 0.16 * sin(t * 12.0))
				else:
					sh.visible = false; Creatures.swim(n, t, o.ph, 1.0)
					var sf := maxf(0.0, sin(o.t * 1.5 + o.ph))
					Creatures.on_surface(n, X, Z, -0.52 + 0.58 * sf, o.vx * 0.01, 0.0, cos(o.t * 1.5 + o.ph) * 0.22 * sf)
					if sf > 0.86:
						for i in 8:
							var p := fposmod(t * 2.0 + i / 8.0, 1.0); foam.add(Vector3(X + 0.2, Wave.h(X, Z) + 0.55 + p * 2.1, Z + 2.0 * dr), 0.38 + p * 0.85, 0.62 * (1.0 - p))
			"surfista":
				oseen[o.id] = true
				if not others.has(o.id):
					others[o.id] = _acquire_rival(int(o.id))
				var os: Surfer = others[o.id]; os.visible = true
				os.pose(X, Z, cos(o.t * 1.5 + o.ph) * 0.3, 0.0, 0.0, 0.5, false, 0.0, t + o.ph, 0.0, cam.global_position)
				if o.fall > 0.0:
					var k: float = 1.0 - o.fall / 1.9
					os.pose(X, Z, 0.0, 0.0, 0.0, 0.2, false, sin(t * 22.0 + o.ph), t * 3.0, 0.0, cam.global_position)
					var at := os.wipe_pose("catapulta", k, t)
					os.visible = k < 0.97
					_splash_once(o.id, k, 0.78, Vector3(at.x, Wave.h(at.x, at.z) + 0.2, at.z), 60)
			"boia":
				var n := _node(o.id, Creatures.buoy_gate); seen[o.id] = true
				Creatures.on_surface(n, X, Z, sin(t * 2.6 + o.ph) * 0.08, 0.25, cos(t * 2.0 + o.ph) * 0.14, sin(t * 2.3 + o.ph) * 0.14)
			"rocha":
				var n := _node(o.id, Creatures.reef_rock); seen[o.id] = true
				Creatures.on_surface(n, X, Z, -0.05, o.ph, 0.0, 0.0)
			"anel":
				var n := _node(o.id, Creatures.bonus_ring); seen[o.id] = true
				n.visible = not bool(o.get("hit", false))
				Creatures.on_surface(n, X, Z, 0.12 + sin(t * 3.0 + o.ph) * 0.10, t * 2.2 + o.ph, 0.0, 0.0)
	for k in others.keys():
		if not oseen.has(k): _release_rival(others[k]); others.erase(k)
	for p in V.pods:
		for i in 3:
			var key := "%d:%d" % [p.id, i]; seen[key] = true
			var n := _node(key, Creatures.dolphin); var ph: float = p.t * 3.1 + i * 2.0
			var X := Game.X(p.x + (i - 1) * 42.0); var Z := Game.Z(p.y + absf(i - 1) * 38.0)
			var dy := maxf(-0.46, sin(ph) * 1.12 - 0.12)
			Creatures.on_surface(n, X, Z, dy, sin(p.t * 2.0 + i) * 0.14, cos(ph * 0.5) * 0.16, cos(ph) * 0.62); Creatures.swim(n, t, i, 1.0)
			if absf(sin(ph) - 0.10) < 0.14: foam.add(Vector3(X, Wave.h(X, Z) + 0.08, Z), 0.34, 0.52)
	if V.s.esc > 0.0:
		for i in 2:
			var key := "esc%d" % i; seen[key] = true
			var n := _node(key, Creatures.dolphin); var ph := t * 3.1 + i * 2.1; var sg := 1.0 if i else -1.0
			var d_x := maxf(0.3, Game.X(V.s.x) + sg * 2.3); var d_z := (-1.2 if i else 1.0) * dr
			var dy := maxf(-0.44, sin(ph) * 0.98 - 0.12)
			Creatures.on_surface(n, d_x, d_z, dy, 0.0, cos(ph * 0.5) * 0.15, cos(ph) * 0.56); Creatures.swim(n, t, i, 1.0)
			if absf(sin(ph) - 0.12) < 0.15: foam.add(Vector3(d_x, Wave.h(d_x, d_z) + 0.08, d_z), 0.30, 0.48)
	if dbg_marine != "":
		seen["dbg_m"] = true
		var mk_fn := Creatures.shark if dbg_marine == "shark" else (Creatures.orca if dbg_marine == "orca" else Creatures.dolphin)
		var dn := _node("dbg_m", mk_fn)
		var mx := Game.X(V.s.x)
		var dy_m := 0.25 if dbg_marine == "dolphin" else (0.10 if dbg_marine == "orca" else -0.05)
		Creatures.on_surface(dn, mx, 0.0, dy_m, 0.45, -0.18, 0.22 if dbg_marine == "dolphin" else 0.08)
		Creatures.swim(dn, t, 0.8, 1.0)
		surfer.visible = false
	var bite_k := str(V.s.get("wipe_k", ""))
	if float(V.s.get("wipe_t", 0.0)) > 0.0 and bite_k.begins_with("mordida_"):
		var is_ob := bite_k == "mordida_orca"
		var bkey := "bite_orca" if is_ob else "bite_shark"
		seen[bkey] = true
		var bn := _node(bkey, Creatures.orca if is_ob else Creatures.shark)
		bn.visible = true
		var bk := clampf(1.0 - float(V.s.wipe_t) / maxf(0.01, float(V.s.wipe_d)), 0.0, 1.0)
		var j_open := lerpf(0.35, 0.84, smoothstep(0.0, 0.24, bk)) if bk < 0.30 else (lerpf(0.84, 0.14, (bk - 0.30) / 0.06) if bk < 0.36 else 0.14 + 0.07 * absf(sin((bk - 0.36) * 18.0)))
		Creatures.set_jaw(bn, j_open)
		Creatures.swim(bn, t, 0.5, 1.35)
		var thr_k := clampf((bk - 0.32) / 0.40, 0.0, 1.0)
		var yaw_b := -0.48 * dr + sin(thr_k * PI * 3.0) * 0.28
		var pitch_b := lerpf(1.06, 0.78, clampf(bk / 0.72, 0.0, 1.0)) if bk < 0.72 else lerpf(0.78, -0.45, smoothstep(0.72, 1.0, bk))
		var roll_b := -0.28 + sin(thr_k * PI * 3.2) * 0.36
		var bf := Vector3(sin(yaw_b), 0.0, cos(yaw_b) * dr).normalized()
		var bs := Vector3.UP.cross(bf).normalized()
		var bb := Basis(bs, Vector3.UP, bf) * Basis(Vector3.RIGHT, -pitch_b) * Basis(Vector3.FORWARD, roll_b)
		var j_len := (Creatures.ORC * 0.365) if is_ob else (Creatures.SHK * 0.375)
		var jaw_loc := Vector3(0.0, -0.02, j_len)
		var wp_b := wipe_at if wipe_at != Vector3.ZERO else surfer.base
		var emerge := smoothstep(0.0, 0.32, bk)
		var j_tgt := wp_b + Vector3(0.0, -(1.0 - emerge) * 1.15 - (0.04 if bk >= 0.32 else 0.0), 0.0)
		bn.transform = Transform3D(bb, j_tgt - bb * jaw_loc)
	for k in pool.keys():
		if not seen.has(k): pool[k].queue_free(); pool.erase(k)

# ---------------------------------------------------------------- the director's camera
func _choose_shot(dt: float) -> String:
	var s: Dictionary = V.s
	if customizing:
		return "custom"
	if not started:
		return "lateral"
	if not replay.is_empty():
		if s.wipe_t > 0.0:
			return "mordida" if str(s.get("wipe_k", "")).begins_with("mordida_") else "wipe"
		if cam_mode == "pov" and s.wipe_t <= 0.0: return "pov"
		if cam_mode == "housing" and s.wipe_t <= 0.0: return "housing"
		if cam_mode == "tele" and s.wipe_t <= 0.0: return "tele"
		if V.tube: return "pov" if float(V.get("tube_t", 0.0)) >= 0.45 else "housing"
		if s.air > 0.0: return "aereo"
		return "replay"
	golpe_t = maxf(0.0, golpe_t - dt)
	if golpe_t > 0.0: return "golpe"
	if s.wipe_t > 0.0:
		return "mordida" if str(s.get("wipe_k", "")).begins_with("mordida_") else "wipe"
	if V.ph == "saida": return cam_mode if cam_mode in ["pov", "tele"] else "saida"
	if cam_mode == "pov": return "pov"
	if cam_mode == "housing": return "housing"
	if cam_mode == "tele": return "tele"
	if V.ph != "ride": return "close"
	if V.tube:
		return "pov" if float(V.get("tube_t", 0.0)) >= 0.55 else "housing"
	if s.air > 0.0: return "aereo"
	drone_t = maxf(0.0, drone_t - dt); drone_cd -= dt
	tele_t = maxf(0.0, tele_t - dt); tele_cd -= dt
	if drone_t > 0.0: return "drone"
	if tele_t > 0.0: return "tele"
	if drone_cd <= 0.0 and g.d.state == "flow" and autoplay == "":
		drone_cd = randf_range(16.0, 24.0); drone_t = 3.2; return "drone"
	if tele_cd <= 0.0 and g.d.state == "flow" and autoplay == "":
		tele_cd = randf_range(14.0, 21.0); tele_t = 3.6; return "tele"
	return "lateral"

func _camera(X0: float, dt: float, pad := 0.0, s := {}, push := 0.0, strk_k := 0.0) -> void:
	var prev_shot := shot
	var want_shot := _choose_shot(dt)
	if want_shot != shot:
		shot = want_shot; shot_t = 0.0
		if touch_down and (prev_shot == "pov" or shot == "pov"):
			var ax := _touch_axes(maxf(0.3, X0))
			touch.p = touch.last; touch.sx = g.s.x; touch.u = ax.u; touch.bd = ax.bd; touch.ppu = ax.ppu
	shot_t += dt
	if shot == "pov" and not customizing and closeup == Vector3.ZERO:
		var dr := Wave.dir
		var n := Wave.normal(X0, 0.0); var hp := Wave.slope(X0, 0.0)
		var va := float(s.get("ang", 0.0)) * 0.8 - 0.15
		if V.ph == "forma": va = PI * 0.5
		elif V.ph == "drop": va = lerp_angle(PI * 0.5, float(s.get("ang", 0.0)) * 0.8 - 0.15, smoothstep(0.3, 1.2, float(V.get("ph_t", 0.0))))
		var rf := Vector3(sin(va), hp * sin(va), cos(va) * dr).normalized()
		var air_t := float(s.get("air", 0.0))
		if air_t > 0.0 and bool(s.get("air360", false)):
			var rsd := n.cross(rf).normalized()
			var spn := smoothstep(0.0, 1.0, 1.0 - air_t / maxf(float(s.get("airD", 0.8)), 0.01)) * TAU
			rf = (rf * cos(spn) + rsd * sin(spn)).normalized()
		var p_up := (surfer.up * lerpf(0.60, 0.82, pad) + Vector3.UP * lerpf(0.40, 0.18, pad)).normalized()
		var look_f := rf.lerp(surfer.fwd, pad).normalized()
		var cr_k := 1.0 if bool(V.get("tube", false)) else (0.72 if V.ph == "drop" else 0.35)
		var h_stand := (1.16 - 0.18 * cr_k) * Surfer.G
		var h_pad := (0.68 + 0.38 * push) * Surfer.G
		var h_eye := lerpf(h_stand, h_pad, pad)
		# Mount GoPro lens cleanly forward of chin/eyes so neck/shoulders never slice the lens frame
		var f_off := lerpf(0.24, 0.36 + 0.10 * push, pad) * Surfer.G
		var p_want := surfer.base + p_up * h_eye + look_f * f_off
		if pad > 0.05 and push < 0.5:
			var bob_amp := (0.45 + 0.55 * strk_k) * pad * (1.0 - push)
			p_want += p_up * sin(pad_ph * TAU * 2.0) * 0.022 * bob_amp + look_f * cos(pad_ph * TAU * 2.0) * 0.020 * bob_amp + p_up.cross(look_f) * sin(pad_ph * TAU) * 0.026 * bob_amp
		# Feel the ocean swell lift & pitch as the wave forms under you, then look steeply down the drop wall!
		var pitch_dn := lerpf(0.18, 0.24 - 0.08 * push, pad) + (0.26 if V.ph == "drop" else (0.08 if air_t > 0.0 else 0.0))
		if V.ph == "forma":
			var swell_p := clampf((float(V.get("hk", 0.3)) - 0.3) / 0.7, 0.0, 1.0)
			pitch_dn = lerpf(-0.04, 0.24, swell_p)
		elif float(s.get("vx", 0.0)) < -25.0 and V.ph == "ride":
			# Bottom turn sweep: look back UP toward the throwing lip
			pitch_dn = maxf(-0.08, pitch_dn - clampf(absf(float(s.get("vx", 0.0))) / 260.0, 0.0, 0.26))
		# Physical hydro-turbulence camera rumble as the roaring whitewater closes in behind you
		var gp := float(V.get("gap", 240.0))
		if V.ph == "ride" and gp < 68.0:
			var shk := pow(clampf((68.0 - gp) / 48.0, 0.0, 1.0), 1.5) * 0.055
			p_want += p_up * sin(t * 49.0) * shk + p_up.cross(look_f) * cos(t * 63.0) * shk * 0.8
		var want_dir := (look_f - p_up * pitch_dn).normalized()
		if prev_shot != "pov" or pov_dir == Vector3.ZERO:
			pov_dir = want_dir; pov_up_s = p_up
		else:
			pov_dir = pov_dir.lerp(want_dir, minf(1.0, dt * 14.0)).normalized()
			pov_up_s = pov_up_s.lerp(p_up, minf(1.0, dt * 10.0)).normalized()
		cam_pos = p_want; cam_look = p_want + pov_dir * 12.0
		cam.fov = lerpf(cam.fov, 86.0, minf(1.0, dt * 12.0) if prev_shot == "pov" else 1.0)
		cam.look_at_from_position(cam_pos, cam_look, pov_up_s)
		return
	var fov_want := 74.0 if shot == "housing" else (30.0 if shot == "tele" else (52.0 if (not started and not customizing) else (50.0 if shot == "mordida" else (48.0 if shot == "golpe" else (52.0 if shot == "wipe" else 60.0)))))
	if prev_shot == "pov" or prev_shot == "tele" or shot == "tele" or shot == "golpe" or shot == "mordida":
		cam.fov = fov_want if (prev_shot == "pov" or (shot == "tele" and prev_shot != "tele") or (prev_shot == "tele" and shot != "tele") or (shot == "golpe" and prev_shot != "golpe") or (shot == "mordida" and prev_shot != "mordida")) else lerpf(cam.fov, fov_want, minf(1.0, dt * 10.0))
	else:
		cam.fov = lerpf(cam.fov, fov_want, minf(1.0, dt * 10.0))
	var dr3 := Wave.dir
	var target: Array = SHOTS[shot]
	var rate := 2.2
	if shot == "aereo" or shot == "wipe" or shot == "housing" or shot == "mordida": rate = 4.6 if shot == "mordida" else 3.8
	elif shot == "saida" or shot == "tele": rate = 3.4
	if shot == "drone": rate = 1.2
	for i in 5: cam_p[i] = lerpf(cam_p[i], target[i], minf(1.0, dt * rate))
	var sp := Wave.point(X0)
	var cp := cam_p
	var ws := lerpf(1.0, Wave.HW / 6.8, 0.58) if shot in ["lateral", "drone", "close", "tele", "housing"] else (lerpf(1.0, Wave.HW / 6.8, 0.32) if shot in ["wipe", "saida"] else 1.0)
	if shot == "replay":
		# slow orbit around the surfer for replays
		var a := -0.9 + shot_t * 0.3
		cp = [8.2 + 1.4 * cos(a), 2.5, 7.2 * sin(a), -0.4, 0.0]
	var want := Vector3(sp.x + cp[0] * ws, sp.y * 0.5 + cp[1] * ws, cp[2] * ws * dr3)
	var look := Vector3(sp.x + cp[3], sp.y * 0.6 + 0.65, cp[4] * dr3)
	if shot == "housing":
		want.y = maxf(Wave.h(maxf(0.0, want.x), want.z) + 0.38, sp.y * 0.22 + 0.44)
		look.y = sp.y * 0.56 + 0.80
	elif shot == "tele":
		want.y = maxf(Wave.h(maxf(0.0, want.x), want.z) + 1.6, want.y)
		look.y = sp.y * 0.68 + 0.72
	if shot == "mordida":
		var w_tgt := wipe_at if wipe_at != Vector3.ZERO else sp
		var wk_str := str(s.get("wipe_k", ""))
		var wd := maxf(0.01, float(s.get("wipe_d", 2.35)))
		var mk := clampf(1.0 - float(s.get("wipe_t", 0.0)) / wd, 0.0, 1.0)
		var cam_d := (3.25 if wk_str == "mordida_orca" else 2.42) * lerpf(1.12, 0.92, smoothstep(0.05, 0.36, mk))
		var orb := -0.22 + mk * 0.65
		want = w_tgt + Vector3(cos(orb) * cam_d, -0.05, sin(orb) * cam_d * dr3)
		want.y = maxf(Wave.h(maxf(0.0, want.x), want.z) + 0.34, w_tgt.y - 0.12)
		look = w_tgt + Vector3(0.0, 0.06, 0.0)
		if wipe_shake > 0.001:
			var w_amp := pow(wipe_shake / 0.52, 1.25) * 0.44
			var w_jit := Vector3(sin(t * 62.0), cos(t * 76.0) * 0.78, sin(t * 68.0 + 1.2)) * w_amp
			want += w_jit; look += w_jit * 0.55
	elif shot == "wipe":
		var w_tgt := wipe_at if wipe_at != Vector3.ZERO else sp
		var orb := -0.45 + shot_t * 0.55
		want = w_tgt + Vector3((2.45 + 0.45 * cos(orb)) * ws, 1.05 * ws, (2.1 * sin(orb) + 1.3) * ws * dr3)
		look = w_tgt + Vector3(0.0, 0.22, 0.0)
		if wipe_shake > 0.001:
			var w_amp := pow(wipe_shake / 0.52, 1.3) * 0.36
			var w_jit := Vector3(sin(t * 58.0), cos(t * 71.0) * 0.78, sin(t * 64.0 + 1.2)) * w_amp
			want += w_jit; look += w_jit * 0.55
	elif shot == "saida":
		want = Vector3(sp.x + 6.0 * ws, maxf(sp.y, 1.2) + 2.4 * ws, -3.2 * ws * dr3)
		look = sp + Vector3(-0.15, 0.85, 0.0)
	if customizing or (not started and not customizing):
		var ca := t * (0.45 if customizing else 0.32)
		var dist_k := 1.0 if customizing else 1.22
		if _is_landscape():
			if active_menu == "face":
				# Crisp close-up 3D portrait bust on the left half so the player sees their face locked onto the surfer!
				want = sp + Vector3(0.74, 1.56, 0.72 * dr3)
				var fwd_f := (sp + Vector3(0.0, 1.51, 0.0) - want).normalized()
				var right_f := fwd_f.cross(Vector3.UP).normalized()
				look = sp + Vector3(0.0, 1.50, 0.0) + right_f * 0.30
			else:
				# Frame surfer & curling wave on left half in 3/4 athletic stance clear of the right panel
				want = sp + Vector3((2.68 + 0.18 * cos(ca)) if customizing else (3.8 + 0.35 * cos(ca)) * dist_k, 1.24 if customizing else 1.15, ((1.15 * sin(ca) + 1.25) if customizing else (2.2 * sin(ca) + 1.35)) * dr3)
				var fwd_h := Vector3(sp.x - want.x, 0.0, sp.z - want.z).normalized()
				var cam_right := fwd_h.cross(Vector3.UP)
				look = sp + Vector3(0.0, 0.84 if customizing else 0.72, 0.0) + cam_right * (0.82 if customizing else 1.25)
		else:
			if active_menu == "face":
				want = sp + Vector3(0.86, 1.55, 0.82 * dr3)
				look = sp + Vector3(0.0, 1.22, 0.0)
			else:
				# Frame hero wave & surfer in upper 42% above lower panel
				want = sp + Vector3((3.6 + 0.4 * cos(ca)) * dist_k, 1.48 if customizing else 1.26, (2.4 * sin(ca) + 1.45) * dr3)
				look = sp + Vector3(0.0, -0.32 if customizing else -0.22, 0.0)
	if shot == "aereo": look.y += 1.2
	if shot == "golpe":
		# Dramatic action close-up framing both surfer and knocked-away threat with FOV punch + impact rattle
		var mid := sp.lerp(golpe_at, 0.42) + Vector3(0, 0.95, 0)
		var sep := clampf(sp.distance_to(golpe_at), 0.8, 5.5)
		look = mid; want = mid + Vector3(3.1 + sep * 0.42, 1.05, (2.8 + sep * 0.35) * dr3)
		if golpe_shake > 0.001:
			var gj := Vector3(sin(t * 72.0), cos(t * 64.0) * 0.7, sin(t * 59.0 + 1.1)) * (golpe_shake * 0.38)
			want += gj; look += gj * 0.5
	if closeup != Vector3.ZERO:
		want = surfer.base + closeup; look = surfer.base + Vector3(0, 0.72 if closeup_look_y == 0.0 else closeup_look_y, 0); cam_pos = want; cam_look = look
	if cam_pos == Vector3.ZERO or prev_shot == "pov" or prev_shot == "tele" or shot == "tele" or (shot == "golpe" and prev_shot != "golpe") or (shot == "mordida" and prev_shot != "mordida"):
		cam_pos = want; cam_look = look
	var follow := 9.2 if shot == "mordida" else (7.5 if (shot == "wipe" or shot == "golpe" or customizing) else (1.0 if shot == "replay" else (9.0 if shot == "tele" else 4.2)))
	cam_pos = cam_pos.lerp(want, minf(1.0, dt * follow)); cam_look = cam_look.lerp(look, minf(1.0, dt * (11.0 if (shot in ["wipe", "mordida", "tele", "golpe"] or customizing) else 5.2)))
	var want_roll := 0.0
	if shot == "mordida":
		want_roll = -0.22 + sin(shot_t * 5.8) * 0.16
	elif shot == "wipe":
		want_roll = sin(shot_t * 3.8 + 0.5) * 0.22
	elif shot == "golpe":
		want_roll = -0.11 * signf(float(s.get("vx", 1.0)))
	elif started and not customizing and closeup == Vector3.ZERO and not (shot in ["drone", "replay"]):
		var air_now := float(s.get("air", 0.0))
		var cs_sgn := signf(carve_s) if absf(carve_s) > 0.1 else 1.0
		want_roll = clampf(carve_s * 0.065 + (0.032 * cs_sgn if air_now > 0.0 else 0.0), -0.08, 0.08)
	cam_roll = lerpf(cam_roll, want_roll, minf(1.0, dt * 6.0))
	var look_dir := cam_look - cam_pos
	var cam_up := Vector3.UP.rotated(look_dir.normalized(), cam_roll) if look_dir.length_squared() > 0.0001 else Vector3.UP
	cam.look_at_from_position(cam_pos, cam_look, cam_up)

## screen position of a game point (x, y) lifted by h
func screen(x: float, y: float, h := 0.0) -> Vector2:
	var X := Game.X(x); var Z := Game.Z(y)
	return cam.unproject_position(Vector3(X, Wave.h(X, Z) + h, Z))

func behind_cam(x: float, y: float, h := 0.0) -> bool:
	var X := Game.X(x); var Z := Game.Z(y)
	return cam.is_position_behind(Vector3(X, Wave.h(X, Z) + h, Z))

# ---------------------------------------------------------------- scripted play for screenshots
func _test_shots() -> void:
	if shot_when != "":
		var w := shot_when.split(":"); var hit := false
		match w[0]:
			"drop": hit = g.ph == "drop" and g.ph_t >= float(w[1])
			"forma": hit = g.ph == "forma" and g.hk >= float(w[1])
			"tube": hit = g.tube and shot in ["tubo", "housing", "tele", "pov"] and shot_t >= float(w[1])
			"air": hit = g.s.air > 0.0 and g.s.air <= g.s.airD * (1.0 - float(w[1]))
			"wipe": hit = g.s.wipe_t > 0.0 and g.s.wipe_t <= g.s.wipe_d * (1.0 - float(w[1]))
			"saida": hit = g.ph == "saida" and g.ph_t >= float(w[1])
			"golpe": hit = golpe_t > 0.0 and golpe_t <= 1.5 - float(w[1])
			"judges": hit = menu != null and g.stage == "judges"
			"drone": hit = shot == "drone" and shot_t >= float(w[1])
			"replay": hit = not replay.is_empty() and replay_i >= float(w[1])
			"closeout": hit = g.ph == "ride" and g.closeout_k >= float(w[1])
			"menu": hit = menu != null and t >= float(w[1])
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
				if g.closeout_k > 0.38:
					g.s.tx = Game.C + 10.0
				else:
					g.s.tx = Game.C + (230 if int(t * 1.2) % 2 == 0 else 20)
				g.s.inv = 1.0; g.WAVE = 8.0
			"saida":
				g.s.tx = Game.C + 175.0; g.s.inv = 1.0; g.WAVE = 2.6
			"saida_crest":
				g.s.tx = Game.C + 28.0; g.s.inv = 1.0; g.WAVE = 2.6
			"floater":
				var cyc := fposmod(t, 4.2)
				g.s.tx = Game.C + (18.0 if (cyc >= 1.2 and cyc < 2.8) else 210.0); g.s.inv = 1.0
			"hazards":
				g.s.tx = Game.C + 120 + sin(t * 1.5) * 90.0; g.s.inv = 1.0
				if g.ob.size() < 3: g.mk(["tubarao", "orca", "surfista"][randi() % 3], {"y": randf_range(150, 330)})
				if g.pods.is_empty(): g.pod(); g.pods[0].y = 250.0
			_: g.s.tx = Game.C + 120 + sin(t * 1.5) * 90.0

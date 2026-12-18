class_name Surfer
extends Node3D
## Articulated surfer + board built from simple meshes and posed procedurally every frame.

const MixamoHuman = preload("res://scripts/human_mixamo.gd")
const G := 1.0
var parts := {}
var board: MeshInstance3D
var human: Human
var mixamo: MixamoHuman
var is_fem := false
var colors := {"board": Color("#f6f1e4"), "rail": Color("#e0663a"), "top": Color("#ff5a3c"), "shorts": Color("#1c2a44"), "skin": Color("#d9946b"), "hair": Color("#2a1d14"), "wood": false, "bkind": "short"}
# last pose, used for spray and the camera
var base := Vector3.ZERO
var fwd := Vector3.FORWARD
var side := Vector3.RIGHT
var up := Vector3.UP
var drag_hand := Vector3.ZERO
var wall_touch := 0.0
var pad_hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var pad_in_water: Array[bool] = [false, false]
var board_tail_z := -0.80
var board_th := 0.068
var leash_mi: MeshInstance3D
var leash_im: ImmediateMesh

static var _cyl: CylinderMesh
static var _cyl_up: CylinderMesh     # thicker at the top end (thighs, shins)
static var _cyl_dn: CylinderMesh     # thicker at the bottom end (arms)
static var _sph: SphereMesh
static var _board_meshes := {}
static var _mats := {}
static var _wood_shader: Shader

static func mat(c: Color, rough := 0.55, spec := 0.55) -> StandardMaterial3D:
	var k := "%s:%.2f:%.2f" % [c.to_html(), rough, spec]
	if not _mats.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic_specular = spec
		m.rim_enabled = true; m.rim = 0.16; m.rim_tint = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[k] = m
	return _mats[k]

func _init(cols := {}, use_human := true, female := false, long_hair := false, char_id := "") -> void:
	is_fem = female
	for k in cols: colors[k] = cols[k]
	var bk := str(colors.get("bkind", "short"))
	board = MeshInstance3D.new(); board.mesh = Surfer.get_board_mesh(bk); add_child(board)
	_sync_board_dims(bk)
	leash_im = ImmediateMesh.new()
	leash_mi = MeshInstance3D.new(); leash_mi.mesh = leash_im
	leash_mi.material_override = Surfer.mat(Color("#12171d"), 0.42, 0.55)
	add_child(leash_mi)
	if use_human and char_id != "" and ResourceLoader.exists(MixamoHuman.MODELS.get(char_id, "")):
		mixamo = MixamoHuman.new(char_id); add_child(mixamo)
	elif use_human and ResourceLoader.exists(Human.SCENE):
		human = Human.new(Human.SCENE_F if female else Human.SCENE, long_hair); add_child(human)
	else:
		if _cyl == null:
			_cyl = CylinderMesh.new(); _cyl.top_radius = 1; _cyl.bottom_radius = 1; _cyl.height = 1; _cyl.radial_segments = 10; _cyl.rings = 1
			_sph = SphereMesh.new(); _sph.radius = 1; _sph.height = 2; _sph.radial_segments = 14; _sph.rings = 8
			_cyl_up = CylinderMesh.new(); _cyl_up.top_radius = 1.0; _cyl_up.bottom_radius = 0.7; _cyl_up.height = 1; _cyl_up.radial_segments = 10; _cyl_up.rings = 1
			_cyl_dn = CylinderMesh.new(); _cyl_dn.top_radius = 0.72; _cyl_dn.bottom_radius = 1.0; _cyl_dn.height = 1; _cyl_dn.radial_segments = 10; _cyl_dn.rings = 1
		for k in ["thB", "thF"]: _add(k, _cyl_up, colors.shorts)
		for k in ["shB", "shF"]: _add(k, _cyl_up, colors.skin)
		for k in ["faB", "faF"]: _add(k, _cyl_dn, colors.skin)
		_add("neck", _cyl, colors.skin)
		for k in ["uaB", "uaF"]: _add(k, _cyl_dn, colors.top)
		_add("torso", _sph, colors.top)
		for k in ["chest", "sB", "sF"]: _add(k, _sph, colors.top)
		for k in ["pelvis", "kB", "kF"]: _add(k, _sph, colors.shorts)
		for k in ["eB", "eF", "hB", "hF", "head", "ftB", "ftF"]: _add(k, _sph, colors.skin)
		_add("hair", _sph, colors.hair)
	set_palette(colors)

static func _wood_mat(c: Color) -> ShaderMaterial:
	if _wood_shader == null:
		_wood_shader = Shader.new()
		_wood_shader.code = """shader_type spatial;
uniform vec3 base_col : source_color = vec3(0.79, 0.55, 0.32);
varying vec3 bp;
void vertex(){ bp = VERTEX; }
void fragment(){
	float grain = sin(bp.x * 62.0 + sin(bp.z * 3.8) * 1.4) * 0.5 + 0.5;
	float ring = sin(bp.x * 18.0 + bp.z * 1.2) * 0.5 + 0.5;
	vec3 col = mix(base_col * 0.74, base_col * 1.14, clamp(grain * 0.65 + ring * 0.35, 0.0, 1.0));
	ALBEDO = col; ROUGHNESS = 0.24; SPECULAR = 0.72; RIM = 0.14;
}"""
	var m := ShaderMaterial.new(); m.shader = _wood_shader; m.set_shader_parameter("base_col", c)
	return m

func _sync_board_dims(bk: String) -> void:
	match bk:
		"fish": board_tail_z = -0.72; board_th = 0.072
		"long": board_tail_z = -1.10; board_th = 0.078
		"gun": board_tail_z = -1.02; board_th = 0.072
		_: board_tail_z = -0.80; board_th = 0.068

func set_palette(cols: Dictionary) -> void:
	for k in cols: colors[k] = cols[k]
	var bk := str(colors.get("bkind", "short"))
	_sync_board_dims(bk)
	if board: board.mesh = Surfer.get_board_mesh(bk)
	var is_w := bool(colors.get("wood", false))
	board.set_surface_override_material(0, Surfer._wood_mat(colors.board) if is_w else Surfer.mat(colors.board, 0.20, 0.80))
	board.set_surface_override_material(1, Surfer.mat(colors.rail, 0.26, 0.74))
	if mixamo:
		mixamo.set_style(colors.top, colors.hair)
	if human:
		human.set_style(colors.top, colors.hair)

func set_barrel_shade(sh: float, glow_c := Color(0.22, 0.88, 0.80)) -> void:
	if mixamo:
		mixamo.set_barrel_shade(sh, glow_c)
	if human:
		human.set_barrel_shade(sh, glow_c)

func set_custom_face(face_tex: Texture2D, skin_col: Color) -> void:
	if mixamo:
		mixamo.set_custom_face(face_tex, skin_col)

func set_first_person(fp: bool, stand_mode := false) -> void:
	if mixamo:
		mixamo.set_first_person(0 if not fp else (2 if stand_mode else 1))
	elif human:
		human.set_first_person(0 if not fp else (2 if stand_mode else 1))
	else:
		for k: String in parts:
			var hide_p: bool = fp and (k in (["head", "hair", "neck", "torso", "chest", "sB", "sF", "uaB", "uaF"] if stand_mode else ["head", "hair", "neck"]))
			(parts[k] as MeshInstance3D).visible = not hide_p

func _add(k: String, m: Mesh, c: Color) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = Surfer.mat(c); add_child(mi); parts[k] = mi

static func get_board_mesh(kind := "short") -> ArrayMesh:
	var k := kind if kind in ["short", "fish", "long", "gun"] else "short"
	if not _board_meshes.has(k):
		_board_meshes[k] = build_board_mesh(k)
	return _board_meshes[k]

static func build_board_mesh(kind := "short") -> ArrayMesh:
	var N := 24
	var LB := 1.98; var BL := -0.92; var max_w := 0.285; var th := 0.068
	var nose_u := 0.42; var tail_notch := 0.0
	match kind:
		"fish":
			LB = 1.86; BL = -0.86; max_w = 0.325; th = 0.072; nose_u = 0.35; tail_notch = 0.14
		"long":
			LB = 2.62; BL = -1.24; max_w = 0.335; th = 0.078; nose_u = 0.48
		"gun":
			LB = 2.50; BL = -1.16; max_w = 0.260; th = 0.072; nose_u = 0.45
	var pts := PackedVector2Array()
	var hw := func(l: float) -> float:
		var q := clampf((l - BL) / LB, 0.0, 1.0)
		if kind == "long":
			if q > 0.50: return max_w * sqrt(maxf(0.02, 1.0 - pow((q - 0.50) / 0.50, 2.2)))
			return max_w * (1.0 - 0.34 * pow((0.50 - q) / 0.50, 1.85))
		elif kind == "fish":
			if q > nose_u: return max_w * sqrt(maxf(0.0, 1.0 - pow((q - nose_u) / (1.0 - nose_u), 2.0)))
			return max_w * (1.0 - 0.32 * pow((nose_u - q) / nose_u, 2.0))
		elif kind == "gun":
			if q > nose_u: return max_w * pow(maxf(0.0, 1.0 - pow((q - nose_u) / (1.0 - nose_u), 1.8)), 0.72)
			return max_w * (1.0 - 0.72 * pow((nose_u - q) / nose_u, 1.75))
		return max_w * sqrt(maxf(0.0, 1.0 - pow((q - nose_u) / (1.0 - nose_u), 2.0))) if q > nose_u else max_w * (1.0 - 0.52 * pow((nose_u - q) / nose_u, 2.0))
	for i in N + 1:
		var l := BL + LB * i / N; pts.append(Vector2(hw.call(l), l))
	if tail_notch > 0.0:
		pts.append(Vector2(0.0, BL + tail_notch))
	for i in range(N, -1, -1):
		var l := BL + LB * i / N; pts.append(Vector2(-hw.call(l), l))
	var tri := Geometry2D.triangulate_polygon(pts)
	var m := ArrayMesh.new()
	# Surface 0: board deck
	var st0 := SurfaceTool.new(); st0.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tri.size(), 3):
		for id in [tri[i], tri[i + 1], tri[i + 2]]:
			var p: Vector2 = pts[id]; st0.set_normal(Vector3.UP); st0.add_vertex(Vector3(p.x, th, p.y))
	st0.commit(m)
	# Surface 1: bottom, rails, center stringer and shape-specific fins
	var st1 := SurfaceTool.new(); st1.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tri.size(), 3):
		for id in [tri[i], tri[i + 2], tri[i + 1]]:
			var p: Vector2 = pts[id]; st1.set_normal(Vector3.DOWN); st1.add_vertex(Vector3(p.x, 0.0, p.y))
	for i in pts.size():
		var a := pts[i]; var b := pts[(i + 1) % pts.size()]
		var n := Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized()
		for v in [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, th, b.y), Vector3(a.x, 0, a.y), Vector3(b.x, th, b.y), Vector3(a.x, th, a.y)]:
			st1.set_normal(n); st1.add_vertex(v)
	var st_z0 := BL + tail_notch + 0.08
	for v in [Vector3(-0.011, th + 0.003, st_z0), Vector3(0.011, th + 0.003, st_z0), Vector3(0.011, th + 0.003, BL + LB - 0.08), Vector3(-0.011, th + 0.003, st_z0), Vector3(0.011, th + 0.003, BL + LB - 0.08), Vector3(-0.011, th + 0.003, BL + LB - 0.08)]:
		st1.set_normal(Vector3.UP); st1.add_vertex(v)
	var add_fin := func(fx: float, fz0: float, chord: float, depth: float, rake: float, cant: float) -> void:
		var th_f := 0.0055
		var p_le := Vector3(fx, 0.005, fz0 + chord)
		var p_te := Vector3(fx, 0.005, fz0)
		var p_tip := Vector3(fx + cant, -depth, fz0 - rake)
		var p_mid := Vector3(fx + cant * 0.65, -depth * 0.62, fz0 + chord * 0.42 - rake * 0.45)
		for sg_f: float in [-1.0, 1.0]:
			var off := Vector3(sg_f * th_f, 0.0, 0.0)
			var n_f := Vector3(sg_f, -0.12 * sg_f * signf(cant if cant != 0.0 else 1.0), 0.0).normalized()
			var tri1 := [p_le + off, p_mid + off, p_te + off] if sg_f > 0.0 else [p_le + off, p_te + off, p_mid + off]
			var tri2 := [p_te + off, p_mid + off, p_tip * 1.0] if sg_f > 0.0 else [p_te + off, p_tip * 1.0, p_mid + off]
			for fv in tri1: st1.set_normal(n_f); st1.add_vertex(fv)
			for fv in tri2: st1.set_normal(n_f); st1.add_vertex(fv)
	if kind == "fish":
		add_fin.call(0.185, BL + 0.22, 0.19, 0.145, 0.055, 0.020)
		add_fin.call(-0.185, BL + 0.22, 0.19, 0.145, 0.055, -0.020)
	elif kind == "long":
		add_fin.call(0.0, BL + 0.24, 0.19, 0.225, 0.085, 0.0)
	else:
		add_fin.call(0.0, BL + 0.13, 0.15, 0.135, 0.045, 0.0)
		add_fin.call(0.15, BL + 0.25, 0.14, 0.122, 0.040, 0.018)
		add_fin.call(-0.15, BL + 0.25, 0.14, 0.122, 0.040, -0.018)
	st1.commit(m)
	return m

func _limb(k: String, a: Vector3, b: Vector3, r: float) -> void:
	var mi: MeshInstance3D = parts[k]; var d := b - a; var L := maxf(d.length(), 0.001)
	var y := d / L; var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized(); var z := x.cross(y)
	mi.transform = Transform3D(Basis(x * r, y * L, z * r), (a + b) * 0.5)

func _ball(k: String, p: Vector3, r: Vector3) -> void:
	(parts[k] as MeshInstance3D).transform = Transform3D(Basis.from_scale(r), p)

## X0: position across the face; Z0 along the wave. ang: heading (+ = down the face).
func pose(X0: float, Z0: float, ang: float, lift: float, spin: float, cr: float, tube: bool, lean: float, tt: float, pad: float, cam_pos: Vector3, head := NAN, push := 0.0, kick := 0.0, alt := 0, mv := {}) -> void:
	var studio := bool(mv.get("studio", false))
	var n := Wave.normal(X0, Z0); var hp := Wave.slope(X0, Z0)
	var va := ang * 0.8 - 0.15 if is_nan(head) else head
	var f := Vector3(sin(va), hp * sin(va), cos(va) * Wave.dir).normalized()
	var sd := n.cross(f).normalized()
	if spin != 0.0:
		f = (f * cos(spin) + sd * sin(spin)).normalized(); sd = n.cross(f).normalized()
	# Follow real two-point surface height (tail -> nose) on the curved wave so nose/hull never dip inside the lip
	var wy_mid := Wave.h(X0, Z0)
	if lift < 0.25:
		var air_fade := 1.0 - smoothstep(0.0, 0.25, lift)
		var f_flat := Vector3(f.x, 0.0, f.z)
		if f_flat.length_squared() < 0.001: f_flat = Vector3.BACK
		f_flat = f_flat.normalized()
		var tail_xz := Vector3(X0, 0.0, Z0) - f_flat * (0.85 * G)
		var nose_xz := Vector3(X0, 0.0, Z0) + f_flat * (0.90 * G)
		var ht := Wave.h(maxf(0.0, tail_xz.x), tail_xz.z)
		var hn := Wave.h(maxf(0.0, nose_xz.x), nose_xz.z)
		var f_surf := Vector3(nose_xz.x - tail_xz.x, hn - ht, nose_xz.z - tail_xz.z).normalized()
		f = f.lerp(f_surf, air_fade * 0.85).normalized()
		wy_mid = lerpf(wy_mid, maxf(wy_mid, 0.5 * (ht + hn) * 0.55 + wy_mid * 0.45), air_fade)
	var nb := n.lerp(Vector3.UP, (0.04 if studio else 0.14) + 0.36 * pad).normalized().rotated(f, -lean * 0.24).normalized()
	f = (f - nb * f.dot(nb)).normalized(); sd = nb.cross(f).normalized()
	# Keep board deck cleanly at/above water surface while submerged fins stay underneath
	var sink_n := lerpf(-0.002, 0.035, smoothstep(0.0, 0.22, lift))
	var B := Vector3(X0, wy_mid + lift, Z0) + n * sink_n
	base = B; fwd = f; side = sd; up = nb
	board.transform = Transform3D(Basis(sd, nb, f) * Basis.from_scale(Vector3.ONE * G), B)
	# Keep stance frame flush with deck on water (prevents back/front foot separation)
	var upv := nb.lerp(Vector3.UP, 0.02 if (studio or lift < 0.04) else (0.06 + 0.34 * smoothstep(0.0, 0.35, lift))).normalized(); var ch := upv.cross(f).normalized()
	if (cam_pos - B).length_squared() < 9.0:
		if ch.x > 0.0: ch = -ch
	elif ch.dot(cam_pos - B) < 0.0:
		ch = -ch
	var at := func(o: Vector3, a: float, b: float, c: float) -> Vector3: return o + f * a * G + upv * b * G + ch * c * G
	# living dynamic body language: continuous ocean weight transfer, counter-rotating shoulders, fluid balancing arms, drop-knee style & victory claim
	var comp: float = mv.get("comp", 0.0); var carve: float = mv.get("carve", 0.0)
	var pump_c: float = float(mv.get("pump_c", 0.0)); var pump_pitch: float = float(mv.get("pump_pitch", 0.0))
	var claim: float = clampf(float(mv.get("claim", 0.0)), 0.0, 1.0)
	if pump_pitch != 0.0:
		nb = nb.rotated(sd, pump_pitch).normalized()
		f = (f - nb * f.dot(nb)).normalized(); sd = nb.cross(f).normalized()
		up = nb; fwd = f; side = sd
		board.transform = Transform3D(Basis(sd, nb, f) * Basis.from_scale(Vector3.ONE * G), B)
		upv = (nb * 0.6 + Vector3.UP).normalized()
	var flow_t := tt * 1.15
	var wave_br := sin(flow_t * 1.45) * 0.09 + cos(flow_t * 2.3) * 0.04
	var c := clampf(lerpf(cr + 0.35 * comp + pump_c + wave_br, 0.10, claim), 0.08, 1.0)
	var bob := sin(tt * 3.8) * 0.024 + sin(tt * 6.5) * 0.008; var B2 := B + nb * 0.1 * G
	var sway := sin(flow_t * 1.55) * (1.0 - claim)
	if mixamo:
		var wall_k := clampf(maxf(1.0 if tube else 0.0, float(mv.get("stall", 0.0))) * (1.0 - claim), 0.0, 1.0)
		wall_touch = wall_k
		var hands: Array[Vector3] = mixamo.apply_pose(B, f, nb, upv, ch, G, tt, pad, push, lift, carve, comp, c, wall_k, claim, float(mv.get("strk_k", 0.0)), bool(mv.get("wipe", false)), float(mv.get("pad_ph", tt * 0.95)), float(mv.get("air_k", 0.0)), kick, alt, float(mv.get("grab_k", 0.0)), 1.0 if studio else 0.0)
		pad_hands[0] = hands[0]; pad_hands[1] = hands[1]
		var fl_h := (ch.cross(upv).dot(f)) >= 0.0
		drag_hand = hands[1] if fl_h else hands[0]
		if pad > 0.35 and push < 0.25:
			pad_in_water[0] = hands[0].y <= Wave.h(maxf(0.0, hands[0].x), hands[0].z) + 0.42
			pad_in_water[1] = hands[1].y <= Wave.h(maxf(0.0, hands[1].x), hands[1].z) + 0.42
		else:
			pad_in_water[0] = false; pad_in_water[1] = false
		if pad > 0.05:
			if leash_im: leash_im.clear_surfaces()
		else:
			_update_leash(mixamo.back_ankle_w, false)
		return
	var hx := -0.05 + 0.10 * carve + 0.045 * sway; var hh := 0.99 - 0.41 * c + bob
	var dk := clampf(c * 0.65 + maxf(-carve, 0.0) * 0.25, 0.0, 0.85) * (1.0 - claim)
	var J := {}
	J.Fb = at.call(B2, -0.60, 0, 0); J.Ff = at.call(B2, 0.42, 0, 0)
	J.Kf = at.call(B2, 0.28 + 0.08 * c + 0.05 * carve, 0.50 - 0.22 * c, 0.20 + 0.18 * c + 0.04 * sway)
	J.Kb = at.call(B2, -0.14 + 0.16 * dk + 0.06 * carve, 0.45 - 0.23 * c, 0.15 + 0.14 * c - 0.03 * sway)
	J.Hm = at.call(B2, hx, hh, -0.04 - 0.05 * c + 0.045 * sway); J.Hb = at.call(J.Hm, -0.12, 0, 0); J.Hf = at.call(J.Hm, 0.12, 0, 0)
	J.Sm = at.call(J.Hm, 0.06 + 0.12 * carve * (1.0 - claim) + 0.035 * sway, 0.62 - 0.10 * c + 0.05 * claim, 0.05 + 0.18 * c + 0.10 * absf(carve) + lean * 0.07 * (1.0 - claim) + 0.04 * cos(flow_t * 1.3))
	var rot := (0.24 + 0.36 * carve + 0.18 * sin(flow_t * 1.32) + 0.08 * cos(flow_t * 2.15)) * (1.0 - claim)
	var sh := (f * cos(rot) + ch * sin(rot)) * 0.17 * G
	J.Sf = J.Sm + sh; J.Sb = J.Sm - sh
	var look_sw := 0.05 * sin(flow_t * 1.12) + 0.06 * carve
	J.Nk = at.call(J.Sm, 0.04, 0.12, 0.02); J.Hd = at.call(J.Sm, 0.08 + look_sw, 0.29, 0.04 + 0.03 * cos(flow_t * 1.12))
	var wd := maxf(carve, 0.0); var wu := maxf(-carve, 0.0); var wg := 1.0 - maxf(wd, wu)
	var nf := Vector3(sin(flow_t * 1.52) * 0.11 + cos(flow_t * 2.4) * 0.04, sin(flow_t * 1.95 + 0.7) * 0.11, cos(flow_t * 1.28) * 0.09)
	var nr := Vector3(sin(flow_t * 1.38 + 2.4) * 0.12 + cos(flow_t * 2.2 + 1.1) * 0.04, sin(flow_t * 1.82 + 2.9) * 0.12, cos(flow_t * 1.24 + 1.9) * 0.10)
	# classic relaxed pro-surfer wing stance with live counter-balancing arms
	J.Wf = at.call(J.Sf, 0.40 * wg + 0.46 * wd + 0.28 * wu + nf.x, -0.17 * wg - 0.16 * wd - 0.26 * wu + nf.y, 0.13 * wg + 0.16 * wd - 0.04 * wu + nf.z)
	J.Ef = J.Sf.lerp(J.Wf, 0.50) - ch * (0.04 + 0.03 * cos(flow_t * 1.7)) * G - upv * (0.11 + 0.03 * sin(flow_t * 2.1)) * G - f * 0.03 * G
	if kick > 0.0:
		if alt == 1:
			# a side kick with the front leg, arms out for balance
			J.Kf = J.Kf.lerp(at.call(B2, 0.55, 0.55, 0.45), kick); J.Ff = J.Ff.lerp(at.call(B2, 0.85, 0.5, 0.95), kick)
			J.Wf = J.Wf.lerp(at.call(J.Sf, -0.1, 0.25, -0.5), kick)
		else:
			# a swinging slap with the front arm
			J.Ef = J.Ef.lerp(at.call(J.Sf, 0.2, 0.25, 0.45), kick); J.Wf = J.Wf.lerp(at.call(J.Sf, 0.35, 0.1, 0.95), kick)
	# back hand: lowered & swept open behind hip/heelside with live counter-swing to keep motion fluid
	var free_wb: Vector3 = at.call(J.Sb, -0.37 * wg - 0.34 * wd - 0.40 * wu + nr.x, -0.13 * wg + 0.14 * wd + 0.20 * wu + nr.y, -0.18 * wg - 0.18 * wd - 0.14 * wu + nr.z)
	var free_eb: Vector3 = J.Sb.lerp(free_wb, 0.50) - ch * (0.05 + 0.03 * sin(flow_t * 1.6)) * G - upv * (0.10 + 0.03 * cos(flow_t * 2.0)) * G + f * 0.03 * G
	var wall_eb: Vector3 = at.call(J.Sb, -0.08, -0.22, 0.05) - n * 0.3 * G
	var wall_wb: Vector3 = at.call(J.Sb, -0.2, -0.55, 0.05) - n * 0.75 * G
	wall_touch = clampf(maxf(1.0 if tube else 0.0, float(mv.get("stall", 0.0))) * (1.0 - claim), 0.0, 1.0)
	J.Eb = free_eb.lerp(wall_eb, wall_touch)
	J.Wb = free_wb.lerp(wall_wb, wall_touch)
	if claim > 0.01:
		var cl_wf: Vector3 = at.call(J.Sf, 0.12, 0.36 + 0.04 * sin(tt * 9.0), 0.16)
		var cl_ef: Vector3 = at.call(J.Sf, 0.06, 0.16, 0.22) - f * 0.03 * G
		var cl_wb: Vector3 = at.call(J.Sb, -0.18, -0.18, 0.18)
		var cl_eb: Vector3 = at.call(J.Sb, -0.10, -0.08, 0.24)
		J.Wf = J.Wf.lerp(cl_wf, claim); J.Ef = J.Ef.lerp(cl_ef, claim)
		J.Wb = J.Wb.lerp(cl_wb, claim); J.Eb = J.Eb.lerp(cl_eb, claim)
	drag_hand = J.Wb
	pad_in_water[0] = false; pad_in_water[1] = false
	if pad > 0.0:
		var lie := func(a: float, b: float, cc: float) -> Vector3: return B2 + f * a * G + nb * b * G + sd * cc * G
		# a real crawl stroke: the hand enters far ahead beside the nose rail, pulls deep along the rail
		# to the hip, then exits and recovers forward over the water in full view of the GoPro POV lens
		var ph := fposmod(float(mv.get("pad_ph", tt * 0.95)), 1.0)
		var ph2 := fposmod(ph + 0.5, 1.0)
		var stroke := func(u: float, sg: float) -> Array:
			var w: Vector3; var e: Vector3
			if u < 0.58:
				var k := u / 0.58
				w = lie.call(lerpf(1.26, 0.04, k), -0.06 - 0.26 * sin(k * PI), sg * (0.28 + 0.08 * sin(k * PI)))
				e = lie.call(lerpf(0.96, 0.34, k), 0.16 - 0.08 * sin(k * PI), sg * 0.35)
			else:
				var k := (u - 0.58) / 0.42
				var ks := smoothstep(0.0, 1.0, k)
				w = lie.call(lerpf(0.04, 1.26, ks), -0.04 + 0.36 * sin(k * PI), sg * (0.36 - 0.08 * ks))
				e = lie.call(lerpf(0.32, 0.96, ks), 0.28 + 0.20 * sin(k * PI), sg * 0.37)
			return [w, e]
		var rb: Array = stroke.call(ph, 1.0); var rf: Array = stroke.call(ph2, -1.0)
		pad_hands[0] = rb[0]; pad_hands[1] = rf[0]
		pad_in_water[0] = push < 0.25 and ph > 0.04 and ph < 0.50
		pad_in_water[1] = push < 0.25 and ph2 > 0.04 and ph2 < 0.50
		var roll := 0.055 * sin(ph * TAU)
		var reach_sw := 0.07 * cos(ph * TAU)
		var K := {"Hd": lie.call(0.96, 0.56, 0), "Nk": lie.call(0.82, 0.41, 0), "Sm": lie.call(0.66, 0.32, 0), "Sb": lie.call(0.65 + reach_sw, 0.31 - roll, 0.20), "Sf": lie.call(0.65 - reach_sw, 0.31 + roll, -0.20),
			"Hm": lie.call(-0.08, 0.16, 0), "Hb": lie.call(-0.08, 0.16, 0.12), "Hf": lie.call(-0.08, 0.16, -0.12), "Kb": lie.call(-0.58, 0.15, 0.09), "Kf": lie.call(-0.58, 0.15, -0.09),
			"Fb": lie.call(-1.18, 0.19, 0.07), "Ff": lie.call(-1.18, 0.19, -0.07),
			"Wb": rb[0], "Wf": rf[0], "Eb": rb[1], "Ef": rf[1]}
		if push > 0.0:
			# push-up: chest lifted on straight arms, hands flat on the board rails in front of chest
			var lift_v := nb * 0.44 * G * push
			for k in ["Sm", "Sb", "Sf", "Nk", "Hd"]: K[k] = K[k] + lift_v
			K.Hd = K.Hd + nb * 0.04 * G * push
			K.Wb = K.Wb.lerp(lie.call(0.68, 0.06, 0.21), push); K.Wf = K.Wf.lerp(lie.call(0.68, 0.06, -0.21), push)
			K.Eb = K.Sb.lerp(K.Wb, 0.5) + sd * 0.12 * G; K.Ef = K.Sf.lerp(K.Wf, 0.5) - sd * 0.12 * G
		for k in J: J[k] = J[k].lerp(K[k], pad)
	if human:
		human.apply(J, f, upv, ch, G, pad, nb, tt, lift, claim)
		return
	var R := 0.075 * G
	_limb("shB", J.Fb, J.Kb, R * 0.95); _limb("shF", J.Ff, J.Kf, R * 0.95); _limb("thB", J.Kb, J.Hb, R * 1.25); _limb("thF", J.Kf, J.Hf, R * 1.25)
	_ball("kB", J.Kb, Vector3.ONE * R * 1.2); _ball("kF", J.Kf, Vector3.ONE * R * 1.2); _ball("pelvis", J.Hm, Vector3(0.19, 0.13, 0.19) * G)
	# torso: an ellipsoid from hips to chest, wider across the shoulders (along the board)
	var tor_c: Vector3 = J.Hm.lerp(J.Sm, 0.55); var tor_up: Vector3 = (J.Sm - J.Hm); var tl := maxf(tor_up.length(), 0.01); tor_up /= tl
	var tor_x: Vector3 = (J.Sf - J.Sb).normalized(); var tor_z := tor_x.cross(tor_up).normalized(); tor_x = tor_up.cross(tor_z)
	(parts["torso"] as MeshInstance3D).transform = Transform3D(Basis(tor_x * 0.16 * G, tor_up * tl * 0.62, tor_z * 0.11 * G), tor_c)
	(parts["chest"] as MeshInstance3D).transform = Transform3D(Basis(tor_x * 0.2 * G, tor_up * 0.15 * G, tor_z * 0.13 * G), J.Sm - tor_up * 0.1 * G)
	_ball("sB", J.Sb, Vector3.ONE * R * 1.15); _ball("sF", J.Sf, Vector3.ONE * R * 1.15)
	_limb("uaB", J.Sb, J.Eb, R * 0.85); _limb("uaF", J.Sf, J.Ef, R * 0.85); _limb("faB", J.Eb, J.Wb, R * 0.75); _limb("faF", J.Ef, J.Wf, R * 0.75)
	_ball("eB", J.Eb, Vector3.ONE * R * 0.8); _ball("eF", J.Ef, Vector3.ONE * R * 0.8); _ball("hB", J.Wb, Vector3.ONE * R * 0.95); _ball("hF", J.Wf, Vector3.ONE * R * 0.95)
	_limb("neck", J.Sm, J.Nk, R * 0.8); _ball("head", J.Hd, Vector3.ONE * 0.12 * G); _ball("hair", J.Hd + (J.Hd - J.Sm).normalized() * 0.03 * G - f * 0.03 * G, Vector3.ONE * 0.115 * G)
	for k in ["ftB", "ftF"]:
		var F: Vector3 = J.Fb if k == "ftB" else J.Ff
		(parts[k] as MeshInstance3D).transform = Transform3D(Basis(f, nb, sd) * Basis.from_scale(Vector3(0.05, 0.035, 0.14) * G), F)


## Wipeouts: multi-stage ragdoll arcs + skipping bounces while the board rockets away. k goes 0..1.
func wipe_pose(kind: String, k: float, tt: float) -> Vector3:
	var c0 := base + up * 0.95 * G
	var UPV := Vector3.UP
	var body := Transform3D.IDENTITY; var brd := Transform3D.IDENTITY; var at := c0
	match kind:
		"catapulta":
			var arc1 := sin(PI * minf(k / 0.56, 1.0)) * 2.75
			var bounce := sin(PI * clampf((k - 0.56) / 0.28, 0.0, 1.0)) * 1.05
			var sink := maxf(0.0, k - 0.84) * 6.2
			at = c0 + fwd * 3.8 * k + side * (0.45 * sin(k * PI)) + UPV * (arc1 + bounce - sink)
			body = Transform3D(Basis(side, -k * TAU * 1.75) * Basis(fwd, sin(k * 9.0) * 0.65), Vector3.ZERO)
			brd = Transform3D(Basis(side, k * TAU * 2.4) * Basis(fwd, k * 5.2), fwd * 1.4 * k + UPV * (3.6 * sin(PI * k)))
		"maquina":
			var pc := Vector3(0.3, Wave.h(0.3) + 1.1, base.z)
			var lr := 4.8; var pl := Vector3(lr, 0.45, base.z - 1.1)
			if k < 0.34:
				at = c0.lerp(pc, smoothstep(0.0, 1.0, k / 0.34))
			else:
				var u := (k - 0.34) / 0.66; var m := pc + Vector3(3.4, 2.2, 0)
				var sk_b := sin(PI * clampf((u - 0.62) / 0.26, 0.0, 1.0)) * 0.95
				at = pc.lerp(m, u).lerp(m.lerp(pl, u), u) + UPV * (sk_b - maxf(0.0, u - 0.86) * 5.0)
			body = Transform3D(Basis(side, k * TAU * 2.8) * Basis(fwd, k * 4.2), Vector3.ZERO)
			var kb := maxf(0.0, k - 0.10)
			brd = Transform3D(Basis(fwd, kb * TAU * 1.9) * Basis(side, -kb * 6.2), (at - c0) * 0.88 + UPV * 1.9 * sin(PI * kb))
		"barriga":
			var k2 := minf(1.0, k * 2.1)
			var rebound := sin(PI * clampf((k - 0.46) / 0.30, 0.0, 1.0)) * 0.95
			at = c0 + fwd * 2.1 * k2 + UPV * (1.25 * sin(PI * k2) * (1.0 - k2 * 0.5) + rebound - 0.9 * k2 - maxf(0.0, k - 0.78) * 5.0)
			body = Transform3D(Basis(side, -k2 * PI * 0.62) * Basis(fwd, sin(k * 7.0) * 0.45), Vector3.ZERO)
			brd = Transform3D(Basis(side, k * TAU * 1.9) * Basis(up, k * 2.5), -fwd * 2.4 * k + UPV * 3.8 * sin(PI * k))
		"mordida_tubarao", "mordida_orca":
			var lift_m := sin(PI * clampf(k / 0.46, 0.0, 1.0)) * 0.92
			var thrash := sin(clampf((k - 0.32) / 0.40, 0.0, 1.0) * PI * 3.4) * (1.0 - smoothstep(0.65, 0.95, k))
			var submerge := smoothstep(0.64, 0.98, k) * 3.4
			at = c0 + side * (thrash * 0.38) + UPV * (lift_m - submerge)
			body = Transform3D(Basis(side, -0.35 + thrash * 0.48) * Basis(fwd, thrash * 0.62), Vector3.ZERO)
			var kb_m := clampf(k * 1.15, 0.0, 1.0)
			brd = Transform3D(Basis(side, kb_m * TAU * 2.2) * Basis(fwd, kb_m * 4.8), fwd * (2.6 * kb_m) - side * (0.85 * kb_m) + UPV * (3.4 * sin(PI * kb_m) - maxf(0.0, kb_m - 0.8) * 4.0))
	var T := Transform3D(Basis.IDENTITY, at) * body * Transform3D(Basis.IDENTITY, -c0)
	for p in parts.values(): (p as MeshInstance3D).transform = T * (p as MeshInstance3D).transform
	var Bt := Transform3D(Basis.IDENTITY, base + brd.origin) * Transform3D(brd.basis, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -base)
	board.transform = Bt * board.transform
	if human: human.transform = T * human.transform
	if mixamo:
		mixamo.transform = T * mixamo.transform
		if kind.begins_with("mordida_"):
			if leash_im: leash_im.clear_surfaces()
		else:
			_update_leash(T * mixamo.back_ankle_w, true)
	return at

func _update_leash(ankle_w: Vector3, taut: bool) -> void:
	if leash_im == null or board == null or mixamo == null: return
	leash_im.clear_surfaces()
	if not mixamo.visible: return
	var plug := board.transform * Vector3(0.0, board_th * G, board_tail_z * G)
	var dist := plug.distance_to(ankle_w)
	if dist < 0.04 or dist > 2.6: return
	var mid := plug.lerp(ankle_w, 0.5)
	var sag := (0.04 if taut else clampf(0.24 - dist * 0.14, 0.05, 0.22))
	var w_surf := Wave.h(mid.x, mid.z) + 0.02
	mid.y = maxf(w_surf, mid.y - sag)
	var chord := (ankle_w - plug).normalized()
	var n1 := chord.cross(Vector3.UP)
	if n1.length_squared() < 0.01: n1 = chord.cross(Vector3.RIGHT)
	n1 = n1.normalized()
	var n2 := chord.cross(n1).normalized()
	var r := 0.0085 * G
	leash_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	const SEG := 6
	for s_i in SEG:
		var u0 := float(s_i) / float(SEG)
		var u1 := float(s_i + 1) / float(SEG)
		var p0 := plug.lerp(mid, u0).lerp(mid.lerp(ankle_w, u0), u0)
		var p1 := plug.lerp(mid, u1).lerp(mid.lerp(ankle_w, u1), u1)
		for side_dir: Vector3 in [n1, n2, -n1, -n2]:
			leash_im.surface_add_vertex(p0 + side_dir * r)
			leash_im.surface_add_vertex(p1 + side_dir * r)
	leash_im.surface_end()

class_name Scenery
extends Node3D
## Low-poly coastlines for each tour stop:
## - Pipeline: Ehukai golden bay, pleated volcanic Koolau ridges, coconut palms.
## - Nazaré: Praia do Norte, sheer Promontório do Sítio cliff, Forte de São Miguel Arcanjo & Red Lighthouse.

const SUN_DIR := Vector3(-0.55, 0.36, 0.72)

const PALETTES := {
	"pipeline": {
		"sky_top": Color(0.30, 0.56, 0.82), "sky_hor": Color(0.80, 0.89, 0.93), "fog_col": Color(0.66, 0.81, 0.88),
		"deep_col": Color(0.01, 0.17, 0.32), "mid_col": Color(0.02, 0.40, 0.56), "top_col": Color(0.08, 0.66, 0.72),
		"glow_col": Color(0.22, 0.88, 0.80),
	},
	"nazare": {
		"sky_top": Color(0.23, 0.34, 0.46), "sky_hor": Color(0.75, 0.78, 0.80), "fog_col": Color(0.65, 0.71, 0.75),
		"deep_col": Color(0.01, 0.08, 0.14), "mid_col": Color(0.04, 0.22, 0.27), "top_col": Color(0.14, 0.39, 0.42),
		"glow_col": Color(0.28, 0.62, 0.58),
	},
}

var haze_mat: ShaderMaterial
var pipe_grp: Node3D
var naz_grp: Node3D
var beacon: MeshInstance3D
var buoys: Array[Node3D] = []
var buoy_cfg := [
	{"x": -20.5, "z0": 18.0, "c": Color("#ff6b4a")},
	{"x": -25.0, "z0": 63.0, "c": Color("#ffd35a")},
	{"x": -19.0, "z0": -27.0, "c": Color("#ff6b4a")},
]

func _ready() -> void:
	_build_sun()
	haze_mat = _haze_material()
	pipe_grp = Node3D.new(); add_child(pipe_grp)
	_build_bay_point(pipe_grp, haze_mat)
	_build_outer_headland(pipe_grp, haze_mat, Color("#3a5f68"), Color("#274954"), 38.0)
	_build_palms(pipe_grp, haze_mat)

	naz_grp = Node3D.new(); naz_grp.visible = false; naz_grp.scale = Vector3(1.0, 1.0, -1.0); add_child(naz_grp)
	_build_nazare_promontory(naz_grp, haze_mat)
	_build_nazare_fort(naz_grp, haze_mat)
	_build_outer_headland(naz_grp, haze_mat, Color("#3f4c56"), Color("#2c3842"), 24.0)

	_build_buoys()

func set_spot(spot_id: String) -> Dictionary:
	var is_naz := spot_id == "nazare"
	if pipe_grp: pipe_grp.visible = not is_naz
	if naz_grp: naz_grp.visible = is_naz
	var pal: Dictionary = PALETTES.get(spot_id, PALETTES.pipeline)
	if haze_mat: haze_mat.set_shader_parameter("fog_col", pal.fog_col)
	return pal

static func _haze_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 fog_col : source_color = vec3(0.66, 0.81, 0.88);
uniform vec3 sun_dir = vec3(-0.55, 0.36, 0.72);
varying vec3 wpos;
varying vec3 wnorm;
varying vec3 vcol;
void vertex(){
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR.rgb;
}
void fragment(){
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float dist = length(cam - wpos);
	vec3 sn = normalize(sun_dir);
	float ndl = clamp(dot(wnorm, sn) * 0.5 + 0.5, 0.0, 1.0);
	vec3 lit = vcol * mix(vec3(0.62, 0.72, 0.80), vec3(1.16, 1.10, 0.98), ndl);
	float hz = clamp(smoothstep(130.0, 620.0, dist) * 0.78, 0.0, 0.80);
	ALBEDO = mix(lit, fog_col, hz);
	ROUGHNESS = 0.92;
}"""
	var m := ShaderMaterial.new(); m.shader = sh
	return m

func _build_sun() -> void:
	var dir := SUN_DIR.normalized()
	var q := QuadMesh.new(); q.size = Vector2(310.0, 310.0)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
void fragment(){
	float r = length(UV - vec2(0.5)) * 2.0;
	float core = smoothstep(0.13, 0.075, r);
	float halo = pow(max(1.0 - r, 0.0), 3.2) * 0.55 + pow(max(1.0 - r * 1.6, 0.0), 2.0) * 0.32;
	vec3 col = vec3(1.0, 0.97, 0.86) * core + vec3(1.0, 0.78, 0.44) * halo;
	float a = clamp(core + halo, 0.0, 1.0);
	if (a < 0.008) discard;
	ALBEDO = col;
	ALPHA = a;
}"""
	var sm := ShaderMaterial.new(); sm.shader = sh
	var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = sm
	mi.look_at_from_position(dir * 900.0, Vector3.ZERO)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

static func _ridge_noise(a: float, seed_off := 0.0) -> float:
	return 0.55 * sin(a * 5.0 + seed_off) + 0.30 * sin(a * 11.0 + seed_off * 1.7) + 0.15 * cos(a * 19.0 - seed_off)

## Pipeline: Ehukai / Pupukea curved bay ahead (+Z = 205..440).
func _build_bay_point(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NA := 30
	var rings := [
		[0.0, -0.6, 0.0, Color("#d4b47c")],
		[16.0, 3.4, 0.6, Color("#e7ca96")],
		[34.0, 7.5, 2.2, Color("#4a7c52")],
		[72.0, 26.0, 12.0, Color("#2f6149")],
		[125.0, 56.0, 22.0, Color("#254f47")],
		[195.0, 12.0, 5.0, Color("#1f4244")],
	]
	var pt := func(ri: int, ai: int) -> Array:
		var u := float(ai) / float(NA)
		var ang := lerpf(-0.72, 0.85, u)
		var end_taper := sin(PI * clampf(u, 0.02, 0.98))
		var r_cfg: Array = rings[ri]
		var rad := 225.0 + float(r_cfg[0])
		var x := sin(ang) * (rad + 45.0) + 25.0
		var z := 55.0 + cos(ang) * rad
		var y := (float(r_cfg[1]) + float(r_cfg[2]) * maxf(-0.35, _ridge_noise(ang * 2.2, 1.3 + ri * 0.6))) * (0.25 + 0.75 * end_taper)
		if ri == 0: y = -0.6
		var c: Color = r_cfg[3]
		if ri >= 3 and y > 48.0: c = c.lightened(0.08)
		return [Vector3(x, y, z), c]

	for ri in rings.size() - 1:
		for ai in NA:
			var p0: Array = pt.call(ri, ai); var p1: Array = pt.call(ri + 1, ai)
			var p2: Array = pt.call(ri + 1, ai + 1); var p3: Array = pt.call(ri, ai + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Distant outer headland / Berlengas silhouette across the outer horizon (-X).
func _build_outer_headland(parent: Node3D, mat: ShaderMaterial, c_lo: Color, c_hi: Color, pk: float) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NZ := 24
	var rings := [
		[0.0, -0.8, 0.0, c_lo],
		[28.0, pk * 0.38, pk * 0.16, c_lo.darkened(0.08)],
		[74.0, pk, pk * 0.42, c_hi],
		[130.0, 6.0, 2.5, c_hi.darkened(0.1)],
	]
	var pt := func(ri: int, zi: int) -> Array:
		var u := float(zi) / float(NZ)
		var taper := pow(sin(PI * clampf(u, 0.01, 0.99)), 0.75)
		var r_cfg: Array = rings[ri]
		var z := lerpf(-340.0, 210.0, u)
		var curve := cos((u - 0.45) * 2.1) * 45.0
		var x := -365.0 - float(r_cfg[0]) + curve
		var y := (float(r_cfg[1]) + float(r_cfg[2]) * _ridge_noise(u * 3.1, 4.2 + ri)) * taper
		if ri == 0: y = -0.8
		return [Vector3(x, y, z), r_cfg[3]]

	for ri in rings.size() - 1:
		for zi in NZ:
			var p0: Array = pt.call(ri, zi); var p1: Array = pt.call(ri + 1, zi)
			var p2: Array = pt.call(ri + 1, zi + 1); var p3: Array = pt.call(ri, zi + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Coconut palm silhouettes along Ehukai beach.
func _build_palms(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk_c := Color("#6e533b")
	var leaf_c := Color("#2e6b44")
	for i in 20:
		var u := 0.14 + 0.74 * (float(i) / 19.0) + (Foam.hh(i * 7.1) - 0.5) * 0.025
		var ang := lerpf(-0.72, 0.85, u)
		var rad := 244.0 + Foam.hh(i * 3.3) * 14.0
		var base := Vector3(sin(ang) * (rad + 45.0) + 25.0, 3.6 + Foam.hh(i * 5.7) * 2.8, 55.0 + cos(ang) * rad)
		var h := 7.5 + Foam.hh(i * 11.3) * 4.5
		var lean := Vector3((Foam.hh(i * 13.1) - 0.5) * 3.2, h, -1.8 - Foam.hh(i * 17.7) * 2.0)
		var mid := base + Vector3(lean.x * 0.35, h * 0.52, lean.z * 0.35)
		var top := base + lean
		_tube_seg(st, base, mid, 0.36, 0.26, trunk_c)
		_tube_seg(st, mid, top, 0.26, 0.17, trunk_c.lightened(0.06))
		for f in 6:
			var fa := TAU * float(f) / 6.0 + Foam.hh(i * 19.0) * 2.0
			var fd := Vector3(cos(fa), 0.0, sin(fa))
			var fl := 3.4 + Foam.hh(i + f * 3.0) * 1.1
			var arch := top + fd * (fl * 0.52) + Vector3(0, 0.85, 0)
			var tip := top + fd * fl + Vector3(0, -1.35, 0)
			var side := Vector3(-fd.z, 0, fd.x) * 0.55
			var fc := leaf_c.lightened((f % 2) * 0.07)
			_tri(st, top, arch + side, arch - side, fc)
			_tri(st, arch + side, tip, arch - side, fc.darkened(0.06))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Nazaré: dramatic sheer limestone/basalt Promontório do Sítio jutting into the Atlantic + Praia do Norte sand.
func _build_nazare_promontory(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NX := 28
	# Rows from sea cliff base inland (+Z): [z_off, cliff_h, beach_h]
	var rows := [
		[0.0, -0.8, -0.8],
		[14.0, 22.0, 2.8],
		[30.0, 42.0, 6.2],
		[68.0, 56.0, 18.0],
		[140.0, 64.0, 32.0],
		[210.0, 14.0, 8.0],
	]
	var pt := func(ri: int, xi: int) -> Array:
		var u := float(xi) / float(NX)
		# x runs from the rocky promontory tip (-85) inland across Praia do Norte (+310)
		var x := lerpf(-88.0, 310.0, u)
		# Promontory juts forward to Z=202 around u=0.12 (x ≈ -40), receding along Praia do Norte
		var jut := exp(-pow((u - 0.13) / 0.18, 2.0))
		var r_cfg: Array = rows[ri]
		var z := 255.0 - 54.0 * jut + float(r_cfg[0]) * (0.65 + 0.35 * (1.0 - jut * 0.4))
		# Transition from sheer cliff on the promontory (u < 0.42) to Praia do Norte sand dunes (u > 0.52)
		var cliff_k := 1.0 - smoothstep(0.36, 0.58, u)
		var tip_taper := smoothstep(0.0, 0.08, u) * (1.0 - 0.6 * smoothstep(0.90, 1.0, u))
		var h := lerpf(float(r_cfg[2]), float(r_cfg[1]), cliff_k)
		var crag := _ridge_noise(u * 4.5, 2.1 + ri) * (5.5 * cliff_k + 2.0)
		var y := (h + crag) * tip_taper
		if ri == 0: y = -0.8
		var col: Color
		if cliff_k > 0.45:
			if ri <= 1: col = Color("#2f343b") # wet dark Atlantic basalt at wave base
			elif ri <= 2: col = Color("#8c7355") # weathered Portuguese ochre limestone cliff face
			elif ri == 3: col = Color("#a18867")
			else: col = Color("#2d4734") # Sítio pine ridge plateau
		else:
			if ri <= 2: col = Color("#d8c39e") # pale Praia do Norte sand
			else: col = Color("#3b5740") # Pinhal de Leiria dunes
		return [Vector3(x, y, z), col]

	for ri in rows.size() - 1:
		for xi in NX:
			var p0: Array = pt.call(ri, xi); var p1: Array = pt.call(ri + 1, xi)
			var p2: Array = pt.call(ri + 1, xi + 1); var p3: Array = pt.call(ri, xi + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Forte de São Miguel Arcanjo & crimson Farol da Nazaré perched on the Promontório tip.
func _build_nazare_fort(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var P := Vector3(-36.0, 39.5, 226.0)
	var stone := Color("#bba689")
	var stone_dk := Color("#8f7c63")
	var white := Color("#eef2f5")
	var red := Color("#d62828")
	var red_dk := Color("#9e1919")

	# Bastion fortress walls (tapered stone plinth overlooking the sea)
	_box(st, P + Vector3(0, 3.0, 0), Vector3(16.0, 9.5, 18.0), stone, stone_dk)
	_box(st, P + Vector3(0, 8.2, -5.0), Vector3(11.0, 3.2, 9.0), stone.lightened(0.06), stone)
	# White lighthouse pedestal & crimson-red Farol da Nazaré tower + dome
	var T0 := P + Vector3(0, 9.6, -6.5)
	_tube_seg(st, T0, T0 + Vector3(0, 3.2, 0), 2.5, 2.2, white)
	_tube_seg(st, T0 + Vector3(0, 3.2, 0), T0 + Vector3(0, 9.4, 0), 2.1, 1.75, red)
	_box(st, T0 + Vector3(0, 9.7, 0), Vector3(4.4, 0.7, 4.4), white, stone)
	_tube_seg(st, T0 + Vector3(0, 10.0, 0), T0 + Vector3(0, 12.2, 0), 1.55, 1.55, red)
	_tube_seg(st, T0 + Vector3(0, 12.2, 0), T0 + Vector3(0, 13.8, 0), 1.6, 0.15, red_dk)

	# Maritime pines along the Sítio ridge behind the fort
	var pine_c := Color("#23422c")
	var trunk_c := Color("#543d2b")
	for i in 12:
		var px := -22.0 + float(i) * 14.0 + (Foam.hh(i * 5.1) - 0.5) * 5.0
		var u := clampf((px + 88.0) / 398.0, 0.0, 1.0)
		var jut := exp(-pow((u - 0.13) / 0.18, 2.0))
		var cliff_k := 1.0 - smoothstep(0.36, 0.58, u)
		var pz := 255.0 - 54.0 * jut + 76.0 * (0.65 + 0.35 * (1.0 - jut * 0.4)) + Foam.hh(i * 8.3) * 14.0
		var py := lerpf(16.0, 52.0, cliff_k) - 2.5
		var b := Vector3(px, py, pz)
		_tube_seg(st, b, b + Vector3(0, 5.5, 0), 0.35, 0.22, trunk_c)
		_tube_seg(st, b + Vector3(0, 4.5, 0), b + Vector3(0, 9.2, 0), 3.4, 0.4, pine_c.lightened((i % 2) * 0.06))

	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	# Warm glowing lighthouse lantern beacon
	var bq := QuadMesh.new(); bq.size = Vector2(14.0, 14.0)
	var bsh := Shader.new()
	bsh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
void vertex(){
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 r = INV_VIEW_MATRIX[0].xyz, u = INV_VIEW_MATRIX[1].xyz;
	vec3 w = c + (r * VERTEX.x + u * VERTEX.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment(){
	float r = length(UV - vec2(0.5)) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 2.8);
	if (a < 0.01) discard;
	ALBEDO = vec3(1.0, 0.86, 0.45) * (1.2 * a);
	ALPHA = a;
}"""
	var bm := ShaderMaterial.new(); bm.shader = bsh
	beacon = MeshInstance3D.new(); beacon.mesh = bq; beacon.material_override = bm
	beacon.position = T0 + Vector3(0, 11.2, 0)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beacon)

func _build_buoys() -> void:
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.24; cyl.bottom_radius = 0.34; cyl.height = 0.75; cyl.radial_segments = 8
	var pole := CylinderMesh.new(); pole.top_radius = 0.035; pole.bottom_radius = 0.04; pole.height = 1.1; pole.radial_segments = 6
	var flag := BoxMesh.new(); flag.size = Vector3(0.45, 0.28, 0.04)
	for cfg in buoy_cfg:
		var root := Node3D.new()
		var bm := Surfer.mat(cfg.c, 0.45)
		var b := MeshInstance3D.new(); b.mesh = cyl; b.material_override = bm; b.position.y = 0.2; root.add_child(b)
		var p := MeshInstance3D.new(); p.mesh = pole; p.material_override = Surfer.mat(Color("#e9fbf8"), 0.5); p.position.y = 0.95; root.add_child(p)
		var fl := MeshInstance3D.new(); fl.mesh = flag; fl.material_override = bm; fl.position = Vector3(0.22, 1.35, 0); root.add_child(fl)
		add_child(root); buoys.append(root)

func update_scroll(scroll_z: float, t: float) -> void:
	var dr := Wave.dir
	for i in buoys.size():
		var cfg: Dictionary = buoy_cfg[i]
		var x: float = cfg.x
		var z := (fposmod(float(cfg.z0) - absf(scroll_z) * 0.85 + 65.0, 130.0) - 55.0) * dr
		var y := Wave.h(maxf(0.0, x), z) if x >= 0.0 else (Wave.HW * Wave.amp(z) * exp(-pow(-x / 4.2, 2.0)))
		var b: Node3D = buoys[i]
		b.position = Vector3(x, y + sin(t * 2.4 + i * 1.9) * 0.08, z)
		b.rotation = Vector3(sin(t * 2.1 + i) * 0.14, 0.3, cos(t * 1.8 + i * 1.3) * 0.16)
	if beacon and naz_grp and naz_grp.visible:
		var pulse := 0.75 + 0.45 * maxf(0.0, sin(t * 2.2))
		beacon.scale = Vector3.ONE * pulse

static func _box(st: SurfaceTool, c: Vector3, sz: Vector3, top_c: Color, side_c: Color) -> void:
	var h := sz * 0.5
	var v := [
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z),
	]
	_quad(st, v[3], v[2], v[6], v[7], top_c, top_c, top_c, top_c)
	_quad(st, v[0], v[1], v[2], v[3], side_c, side_c, side_c, side_c)
	_quad(st, v[5], v[4], v[7], v[6], side_c, side_c, side_c, side_c)
	_quad(st, v[4], v[0], v[3], v[7], side_c, side_c, side_c, side_c)
	_quad(st, v[1], v[5], v[6], v[2], side_c, side_c, side_c, side_c)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.length_squared() < 0.001: n = Vector3.UP
	st.set_color(col); st.set_normal(n); st.add_vertex(a)
	st.set_color(col); st.set_normal(n); st.add_vertex(b)
	st.set_color(col); st.set_normal(n); st.add_vertex(c)

static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c0: Color, c1: Color, c2: Color, c3: Color) -> void:
	var n1 := (p1 - p0).cross(p2 - p0).normalized()
	if n1.y < 0.0: n1 = -n1
	st.set_color(c0); st.set_normal(n1); st.add_vertex(p0)
	st.set_color(c1); st.set_normal(n1); st.add_vertex(p1)
	st.set_color(c2); st.set_normal(n1); st.add_vertex(p2)
	var n2 := (p2 - p0).cross(p3 - p0).normalized()
	if n2.y < 0.0: n2 = -n2
	st.set_color(c0); st.set_normal(n2); st.add_vertex(p0)
	st.set_color(c2); st.set_normal(n2); st.add_vertex(p2)
	st.set_color(c3); st.set_normal(n2); st.add_vertex(p3)

static func _tube_seg(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, c: Color) -> void:
	var up := (b - a).normalized()
	var s1 := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var s2 := s1.cross(up).normalized()
	for k in 5:
		var a0 := TAU * float(k) / 5.0; var a1 := TAU * float(k + 1) / 5.0
		var d0 := s1 * cos(a0) + s2 * sin(a0); var d1 := s1 * cos(a1) + s2 * sin(a1)
		_quad(st, a + d0 * r0, b + d0 * r1, b + d1 * r1, a + d1 * r0, c, c, c, c)

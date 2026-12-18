class_name Scenery
extends Node3D
## Low-poly coastlines for each tour stop:
## - Pipeline: Ehukai golden bay, pleated volcanic Koolau ridges, coconut palms.
## - Ericeira: Coxos layered limestone cliffs, dark reef shelf, whitewashed houses & viewpoint.
## - Supertubos: Praia do Medão Grande dunes & boardwalks, Molhe Leste jetty & Peniche, Berlengas.
## - Noronha: Cacimba do Padre golden cove, Morro do Pico & iconic twin Morro Dois Irmãos islets.
## - Teahupo'o: Steep fluted Tahiti Iti emerald peaks, lagoon palms & channel spectator boats.
## - J-Bay: Supertubes point sandstone shelves, aloe dunes, surf houses & Baviaanskloof ridge.
## - Nazaré: Praia do Norte dunes & sheer Promontório do Sítio cliff, rocks, Forte & Red Lighthouse.

const SUN_DIR := Vector3(-0.55, 0.36, 0.72)
const GOLDEN_SUN_DIR := Vector3(-0.78, 0.13, 0.61)

const PALETTES := {
	"pipeline": {
		"sky_top": Color(0.30, 0.56, 0.82), "sky_hor": Color(0.80, 0.89, 0.93), "fog_col": Color(0.66, 0.81, 0.88),
		"deep_col": Color(0.01, 0.17, 0.32), "mid_col": Color(0.02, 0.40, 0.56), "top_col": Color(0.08, 0.66, 0.72),
		"glow_col": Color(0.22, 0.88, 0.80),
	},
	"ericeira": {
		"sky_top": Color(0.26, 0.54, 0.82), "sky_hor": Color(0.82, 0.90, 0.93), "fog_col": Color(0.68, 0.82, 0.87),
		"deep_col": Color(0.01, 0.15, 0.26), "mid_col": Color(0.03, 0.37, 0.46), "top_col": Color(0.11, 0.60, 0.59),
		"glow_col": Color(0.32, 0.88, 0.77),
	},
	"supertubos": {
		"sky_top": Color(0.24, 0.51, 0.79), "sky_hor": Color(0.84, 0.89, 0.90), "fog_col": Color(0.71, 0.81, 0.83),
		"deep_col": Color(0.01, 0.14, 0.22), "mid_col": Color(0.03, 0.36, 0.42), "top_col": Color(0.13, 0.59, 0.56),
		"glow_col": Color(0.38, 0.88, 0.72),
	},
	"noronha": {
		"sky_top": Color(0.22, 0.60, 0.88), "sky_hor": Color(0.78, 0.93, 0.94), "fog_col": Color(0.63, 0.86, 0.88),
		"deep_col": Color(0.01, 0.20, 0.25), "mid_col": Color(0.02, 0.45, 0.48), "top_col": Color(0.10, 0.72, 0.66),
		"glow_col": Color(0.34, 0.95, 0.82),
	},
	"teahupoo": {
		"sky_top": Color(0.18, 0.47, 0.80), "sky_hor": Color(0.75, 0.87, 0.91), "fog_col": Color(0.58, 0.77, 0.84),
		"deep_col": Color(0.01, 0.11, 0.25), "mid_col": Color(0.02, 0.31, 0.47), "top_col": Color(0.06, 0.56, 0.64),
		"glow_col": Color(0.24, 0.94, 0.85),
	},
	"jbay": {
		"sky_top": Color(0.27, 0.55, 0.83), "sky_hor": Color(0.86, 0.90, 0.88), "fog_col": Color(0.73, 0.83, 0.85),
		"deep_col": Color(0.01, 0.16, 0.27), "mid_col": Color(0.03, 0.38, 0.50), "top_col": Color(0.11, 0.62, 0.64),
		"glow_col": Color(0.30, 0.89, 0.79),
	},
	"uluwatu": {
		"sky_top": Color(0.20, 0.58, 0.86), "sky_hor": Color(0.80, 0.92, 0.94), "fog_col": Color(0.64, 0.85, 0.88),
		"deep_col": Color(0.01, 0.16, 0.29), "mid_col": Color(0.02, 0.43, 0.53), "top_col": Color(0.09, 0.70, 0.68),
		"glow_col": Color(0.28, 0.94, 0.84),
	},
	"snapper": {
		"sky_top": Color(0.24, 0.60, 0.88), "sky_hor": Color(0.84, 0.93, 0.95), "fog_col": Color(0.68, 0.87, 0.90),
		"deep_col": Color(0.01, 0.18, 0.30), "mid_col": Color(0.03, 0.46, 0.58), "top_col": Color(0.12, 0.73, 0.74),
		"glow_col": Color(0.34, 0.95, 0.88),
	},
	"mavericks": {
		"sky_top": Color(0.25, 0.39, 0.54), "sky_hor": Color(0.78, 0.82, 0.84), "fog_col": Color(0.68, 0.74, 0.78),
		"deep_col": Color(0.01, 0.09, 0.17), "mid_col": Color(0.03, 0.24, 0.31), "top_col": Color(0.12, 0.43, 0.47),
		"glow_col": Color(0.26, 0.66, 0.62),
	},
	"nazare": {
		"sky_top": Color(0.23, 0.34, 0.46), "sky_hor": Color(0.75, 0.78, 0.80), "fog_col": Color(0.65, 0.71, 0.75),
		"deep_col": Color(0.01, 0.08, 0.14), "mid_col": Color(0.04, 0.22, 0.27), "top_col": Color(0.14, 0.39, 0.42),
		"glow_col": Color(0.28, 0.62, 0.58),
	},
}

var haze_mat: ShaderMaterial
var sun_mi: MeshInstance3D
var sun_sm: ShaderMaterial
var spot_groups := {}
var beacon: MeshInstance3D
var sup_beacon: MeshInstance3D
var channel_boats: Array[Node3D] = []
var boat_cfg := [
	{"x": 20.0, "z": 36.0, "yaw": -0.35},
	{"x": 27.0, "z": 58.0, "yaw": 0.22},
]
var cloud_group: Node3D
var cloud_cfg: Array[Dictionary] = []
var cloud_mats: Array[StandardMaterial3D] = []
var bird_nodes: Array[Node3D] = []
var bird_wings: Array[Array] = []
var buoys: Array[Node3D] = []
var buoy_cfg := [
	{"x": -20.5, "z0": 18.0, "c": Color("#ff6b4a")},
	{"x": -25.0, "z0": 63.0, "c": Color("#ffd35a")},
	{"x": -19.0, "z0": -27.0, "c": Color("#ff6b4a")},
]

func _ready() -> void:
	_build_sun()
	haze_mat = _haze_material()
	_build_buoys()
	_build_clouds()
	_build_birds()

func _ensure_spot(spot_id: String) -> Node3D:
	if spot_groups.has(spot_id): return spot_groups[spot_id]
	var grp := Node3D.new(); add_child(grp)
	spot_groups[spot_id] = grp
	match spot_id:
		"ericeira":
			_build_ericeira(grp, haze_mat)
			_build_outer_headland(grp, haze_mat, Color("#495966"), Color("#344452"), 28.0)
		"supertubos":
			_build_supertubos_dunes(grp, haze_mat)
			_build_supertubos_molhe(grp, haze_mat)
			_build_berlengas(grp, haze_mat)
		"noronha":
			_build_noronha(grp, haze_mat)
			_build_palms(grp, haze_mat)
		"teahupoo":
			_build_teahupoo(grp, haze_mat)
			_build_palms(grp, haze_mat)
			_build_outer_headland(grp, haze_mat, Color("#2f5856"), Color("#204145"), 34.0)
		"jbay":
			_build_jbay(grp, haze_mat)
			_build_outer_headland(grp, haze_mat, Color("#4f6178"), Color("#3c4d66"), 42.0)
		"uluwatu":
			_build_uluwatu(grp, haze_mat)
			_build_palms(grp, haze_mat)
			_build_outer_headland(grp, haze_mat, Color("#3e5d52"), Color("#29453e"), 36.0)
		"snapper":
			_build_snapper(grp, haze_mat)
			_build_palms(grp, haze_mat)
		"mavericks":
			_build_mavericks(grp, haze_mat)
			_build_outer_headland(grp, haze_mat, Color("#455460"), Color("#2e3b46"), 32.0)
		"nazare":
			_build_nazare_promontory(grp, haze_mat)
			_build_nazare_fort(grp, haze_mat)
			_build_nazare_north_dunes(grp, haze_mat)
			_build_outer_headland(grp, haze_mat, Color("#3f4c56"), Color("#2c3842"), 22.0)
		_:
			_build_bay_point(grp, haze_mat)
			_build_outer_headland(grp, haze_mat, Color("#3a5f68"), Color("#274954"), 38.0)
			_build_palms(grp, haze_mat)
	return grp

func set_spot(spot_id: String, golden := false) -> Dictionary:
	var target := _ensure_spot(spot_id)
	for k in spot_groups:
		var g: Node3D = spot_groups[k]
		g.visible = (g == target)
	var base: Dictionary = PALETTES.get(spot_id, PALETTES.pipeline)
	var pal := base.duplicate()
	var sdir := (GOLDEN_SUN_DIR if golden else SUN_DIR).normalized()
	if golden:
		pal.sky_top = (base.sky_top as Color).lerp(Color(0.24, 0.22, 0.42), 0.78)
		pal.sky_hor = Color(1.0, 0.58, 0.28)
		pal.fog_col = Color(0.94, 0.56, 0.34)
		pal.deep_col = (base.deep_col as Color).lerp(Color(0.02, 0.07, 0.16), 0.68)
		pal.mid_col = (base.mid_col as Color).lerp(Color(0.07, 0.21, 0.30), 0.62)
		pal.top_col = (base.top_col as Color).lerp(Color(0.32, 0.42, 0.40), 0.62)
		pal.glow_col = (base.glow_col as Color).lerp(Color(1.0, 0.62, 0.24), 0.80)
	pal.sun_dir = sdir
	pal.golden = golden
	if haze_mat:
		haze_mat.set_shader_parameter("fog_col", pal.fog_col)
		haze_mat.set_shader_parameter("sun_dir", sdir)
		haze_mat.set_shader_parameter("golden", 1.0 if golden else 0.0)
	if sun_mi:
		sun_mi.look_at_from_position(sdir * 900.0, Vector3.ZERO)
	if sun_sm:
		sun_sm.set_shader_parameter("golden", 1.0 if golden else 0.0)
	_tint_clouds(spot_id, golden)
	return pal

static func _haze_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 fog_col : source_color = vec3(0.66, 0.81, 0.88);
uniform vec3 sun_dir = vec3(-0.55, 0.36, 0.72);
uniform float golden = 0.0;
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
	vec3 shd = mix(vec3(0.62, 0.72, 0.80), vec3(0.42, 0.44, 0.62), golden);
	vec3 key = mix(vec3(1.16, 1.10, 0.98), vec3(1.26, 0.88, 0.56), golden);
	vec3 lit = vcol * mix(shd, key, ndl);
	float hz = clamp(smoothstep(130.0, 620.0, dist) * 0.78, 0.0, 0.80);
	ALBEDO = mix(lit, fog_col, hz);
	ROUGHNESS = 0.92;
}"""
	var m := ShaderMaterial.new(); m.shader = sh
	return m

func _build_sun() -> void:
	var dir := SUN_DIR.normalized()
	var q := QuadMesh.new(); q.size = Vector2(360.0, 360.0)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float golden = 0.0;
void fragment(){
	float r = length(UV - vec2(0.5)) * 2.0;
	float core = smoothstep(0.13, 0.075, r);
	float halo = pow(max(1.0 - r, 0.0), mix(3.2, 2.2, golden)) * mix(0.55, 0.82, golden) + pow(max(1.0 - r * 1.6, 0.0), 2.0) * 0.35;
	vec3 c_core = mix(vec3(1.0, 0.97, 0.86), vec3(1.0, 0.90, 0.64), golden);
	vec3 c_halo = mix(vec3(1.0, 0.78, 0.44), vec3(1.0, 0.46, 0.16), golden);
	vec3 col = c_core * core + c_halo * halo;
	float a = clamp(core + halo, 0.0, 1.0);
	if (a < 0.008) discard;
	ALBEDO = col;
	ALPHA = a;
}"""
	sun_sm = ShaderMaterial.new(); sun_sm.shader = sh
	sun_mi = MeshInstance3D.new(); sun_mi.mesh = q; sun_mi.material_override = sun_sm
	sun_mi.look_at_from_position(dir * 900.0, Vector3.ZERO)
	sun_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sun_mi)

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

## Ericeira (Coxos): golden-ochre limestone cliffs, dark reef shelf rocks, cliffside viewpoint & Ribamar cottages.
func _build_ericeira(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NX := 24
	var s_rows := [
		[0.0, -0.8, Color("#363d44")],
		[14.0, 12.5, Color("#c79f66")],
		[34.0, 26.5, Color("#d9b478")],
		[78.0, 34.0, Color("#567048")],
		[155.0, 16.0, Color("#40573a")],
	]
	var s_pt := func(ri: int, xi: int) -> Array:
		var u := float(xi) / float(NX)
		var x := lerpf(-165.0, 265.0, u)
		var jut := exp(-pow((u - 0.14) / 0.20, 2.0))
		var r_cfg: Array = s_rows[ri]
		var z := 195.0 - 65.0 * jut + float(r_cfg[0]) * 0.8
		var taper := smoothstep(0.0, 0.08, u) * (1.0 - 0.45 * smoothstep(0.90, 1.0, u))
		var y := (float(r_cfg[1]) + _ridge_noise(u * 4.8, 1.8 + ri) * 3.2) * taper
		if ri == 0: y = -0.8
		return [Vector3(x, y, z), r_cfg[2]]
	for ri in s_rows.size() - 1:
		for xi in NX:
			var p0: Array = s_pt.call(ri, xi); var p1: Array = s_pt.call(ri + 1, xi)
			var p2: Array = s_pt.call(ri + 1, xi + 1); var p3: Array = s_pt.call(ri, xi + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])

	# Stepped dark limestone reef platforms at Coxos point
	var rk_c := Color("#3a4046")
	for rk in [
		[Vector3(-148.0, -1.0, 122.0), Vector3(-146.0, 4.2, 121.0), 10.0, 4.5],
		[Vector3(-124.0, -1.0, 126.0), Vector3(-123.0, 5.5, 125.0), 11.5, 5.2],
	]:
		_tube_seg(st, rk[0], rk[1], float(rk[2]), float(rk[3]), rk_c)

	# Whitewashed houses with terracotta roofs + wooden miradouro on the cliff crest
	var white := Color("#f1f3f2")
	var terra := Color("#c85a3b")
	var wood := Color("#9c7246")
	_box(st, Vector3(-118.0, 27.5, 165.0), Vector3(14.0, 1.2, 8.0), wood, wood.darkened(0.2))
	for hi in 6:
		var hx := -96.0 + float(hi) * 24.0 + (hi % 2) * 5.0
		var hz := 178.0 + float(hi % 3) * 14.0
		var hc := Vector3(hx, 29.0 + (hi % 2) * 1.4, hz)
		_box(st, hc, Vector3(11.0, 5.8, 8.5), white, white.darkened(0.10))
		_box(st, hc + Vector3(0, 3.5, 0), Vector3(11.8, 1.5, 9.2), terra, terra.darkened(0.14))

	# North cliff shoreline ahead in POV (-Z)
	for ri in s_rows.size() - 1:
		for xi in NX:
			var u0 := float(xi) / float(NX); var u1 := float(xi + 1) / float(NX)
			var n_pt := func(r_i: int, u: float) -> Array:
				var r_c: Array = s_rows[r_i]
				var x := lerpf(-75.0, 275.0, u)
				var z := -205.0 - float(r_c[0]) - sin(u * 2.4) * 26.0
				var tp := smoothstep(0.0, 0.14, u) * (1.0 - 0.45 * smoothstep(0.88, 1.0, u))
				var y := (float(r_c[1]) * 0.72 + _ridge_noise(u * 3.6, 5.1 + r_i) * 2.4) * tp
				if r_i == 0: y = -0.8
				return [Vector3(x, y, z), r_c[2]]
			var p0: Array = n_pt.call(ri, u0); var p1: Array = n_pt.call(ri + 1, u0)
			var p2: Array = n_pt.call(ri + 1, u1); var p3: Array = n_pt.call(ri, u1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])

	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Fernando de Noronha (Cacimba do Padre): golden crescent cove, towering Morro do Pico & iconic twin Morro Dois Irmãos islets.
func _build_noronha(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NA := 28
	var rings := [
		[0.0, -0.6, 0.0, Color("#e4c98b")],
		[16.0, 3.2, 0.5, Color("#f2d9a0")],
		[38.0, 9.5, 2.5, Color("#3a8a4b")],
		[82.0, 26.0, 9.0, Color("#296e40")],
		[145.0, 48.0, 16.0, Color("#1f5938")],
		[210.0, 10.0, 4.0, Color("#1b4534")],
	]
	var pt := func(ri: int, ai: int) -> Array:
		var u := float(ai) / float(NA)
		var ang := lerpf(-0.72, 0.85, u)
		var end_taper := sin(PI * clampf(u, 0.02, 0.98))
		var r_cfg: Array = rings[ri]
		var rad := 225.0 + float(r_cfg[0])
		var x := sin(ang) * (rad + 45.0) + 25.0
		var z := 55.0 + cos(ang) * rad
		var y := (float(r_cfg[1]) + float(r_cfg[2]) * maxf(-0.3, _ridge_noise(ang * 2.4, 2.7 + ri * 0.5))) * (0.25 + 0.75 * end_taper)
		if ri == 0: y = -0.6
		return [Vector3(x, y, z), r_cfg[3]]
	for ri in rings.size() - 1:
		for ai in NA:
			var p0: Array = pt.call(ri, ai); var p1: Array = pt.call(ri + 1, ai)
			var p2: Array = pt.call(ri + 1, ai + 1); var p3: Array = pt.call(ri, ai + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])

	# Volcanic plug of Morro do Pico rounded shoulder inland behind Cacimba bay
	var pk_base := Vector3(165.0, 22.0, 365.0)
	_tube_seg(st, pk_base, pk_base + Vector3(-3.0, 28.0, -4.0), 30.0, 17.0, Color("#2f6841"))
	_tube_seg(st, pk_base + Vector3(-3.0, 28.0, -4.0), pk_base + Vector3(-4.0, 48.0, -6.0), 17.0, 9.0, Color("#565a50"))
	_tube_seg(st, pk_base + Vector3(-4.0, 48.0, -6.0), pk_base + Vector3(-5.0, 56.0, -7.0), 9.0, 3.5, Color("#6e675a"))

	# Unmistakable twin volcanic islets of Morro Dois Irmãos rising from the turquoise bay ahead in POV
	var basalt_dk := Color("#39403e")
	var basalt_hi := Color("#5c5f54")
	var lush := Color("#2c6e42")
	for tw in [
		[Vector3(24.0, -1.5, 195.0), 17.0, 9.5, 3.8],
		[Vector3(48.0, -1.5, 222.0), 22.5, 11.5, 4.4],
	]:
		var b: Vector3 = tw[0]; var h: float = tw[1]; var r0: float = tw[2]; var r1: float = tw[3]
		_tube_seg(st, b, b + Vector3(0, h * 0.36, 0), r0, r0 * 0.78, lush)
		_tube_seg(st, b + Vector3(0, h * 0.36, 0), b + Vector3(0, h * 0.86, 0), r0 * 0.78, r1, basalt_dk)
		_tube_seg(st, b + Vector3(0, h * 0.86, 0), b + Vector3(0, h, 0), r1, r1 * 0.42, basalt_hi)

	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Teahupo'o (Tahiti Iti): dramatic fluted emerald volcanic peaks & anchored boats in the Passe Hava'e channel.
func _build_teahupoo(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NA := 32
	var rings := [
		[0.0, -0.6, 0.0, Color("#cfbe8f")],
		[15.0, 3.0, 0.8, Color("#3a7a42")],
		[38.0, 22.0, 12.0, Color("#246337")],
		[85.0, 62.0, 30.0, Color("#1b5234")],
		[145.0, 96.0, 38.0, Color("#174435")],
		[215.0, 16.0, 6.0, Color("#183b3a")],
	]
	var pt := func(ri: int, ai: int) -> Array:
		var u := float(ai) / float(NA)
		var ang := lerpf(-0.78, 0.88, u)
		var end_taper := sin(PI * clampf(u, 0.02, 0.98))
		var r_cfg: Array = rings[ri]
		var rad := 215.0 + float(r_cfg[0])
		var x := sin(ang) * (rad + 45.0) + 25.0
		var z := 55.0 + cos(ang) * rad
		var flutes := absf(sin(ang * 11.0 + ri * 0.3)) * 0.55 + maxf(-0.2, _ridge_noise(ang * 3.0, 4.1 + ri))
		var y := (float(r_cfg[1]) + float(r_cfg[2]) * flutes) * (0.25 + 0.75 * end_taper)
		if ri == 0: y = -0.6
		var c: Color = r_cfg[3]
		if ri >= 3 and y > 72.0: c = c.lightened(0.08)
		return [Vector3(x, y, z), c]
	for ri in rings.size() - 1:
		for ai in NA:
			var p0: Array = pt.call(ri, ai); var p1: Array = pt.call(ri + 1, ai)
			var p2: Array = pt.call(ri + 1, ai + 1); var p3: Array = pt.call(ri, ai + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])

	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	# Small white/coral spectator boats floating safely in the Tahiti channel
	for bcfg in boat_cfg:
		var broot := Node3D.new()
		var bst := SurfaceTool.new(); bst.begin(Mesh.PRIMITIVE_TRIANGLES)
		_box(bst, Vector3(0, 0.45, 0), Vector3(1.9, 0.75, 4.6), Color("#f5f8fa"), Color("#214f66"))
		_box(bst, Vector3(0, 1.05, -0.4), Vector3(1.25, 0.65, 1.7), Color("#ffffff"), Color("#d2e3ea"))
		_box(bst, Vector3(0, 1.55, 0.8), Vector3(1.4, 0.12, 2.0), Color("#ff6b4a"), Color("#cf4e32"))
		var bmi := MeshInstance3D.new(); bmi.mesh = bst.commit(); bmi.material_override = mat
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		broot.add_child(bmi); broot.rotation.y = float(bcfg.yaw)
		parent.add_child(broot); channel_boats.append(broot)

## Jeffreys Bay (Supertubes, South Africa): warm sandstone point shelves, golden coastal scrub & surf houses.
func _build_jbay(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NX := 24
	var rows := [
		[0.0, -0.8, Color("#8f6246")],
		[16.0, 4.2, Color("#dfc28d")],
		[40.0, 11.5, Color("#708249")],
		[92.0, 22.0, Color("#576b40")],
		[170.0, 34.0, Color("#495c46")],
	]
	for part_z in [1.0, -1.0]:
		for ri in rows.size() - 1:
			for xi in NX:
				var j_pt := func(r_i: int, x_i: int) -> Array:
					var u := float(x_i) / float(NX)
					var x := lerpf(-135.0 if part_z > 0.0 else -90.0, 270.0, u)
					var r_c: Array = rows[r_i]
					var jut := exp(-pow((u - 0.16) / 0.22, 2.0)) if part_z > 0.0 else cos((u - 0.3) * 2.1) * 0.3
					var z := (195.0 - 52.0 * jut + float(r_c[0]) * 0.85) if part_z > 0.0 else (-195.0 - float(r_c[0]) * 0.9 - jut * 38.0)
					var tp := smoothstep(0.0, 0.10, u) * (1.0 - 0.45 * smoothstep(0.90, 1.0, u))
					var y := (float(r_c[1]) + _ridge_noise(u * 4.5, 2.9 + r_i + part_z) * 2.6) * tp
					if r_i == 0: y = -0.8
					return [Vector3(x, y, z), r_c[2]]
				var p0: Array = j_pt.call(ri, xi); var p1: Array = j_pt.call(ri + 1, xi)
				var p2: Array = j_pt.call(ri + 1, xi + 1); var p3: Array = j_pt.call(ri, xi + 1)
				_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])

	# Timber surf houses overlooking the Supertubes point
	for hi in 6:
		var hx := -55.0 + float(hi) * 26.0
		var hz := -225.0 - float(hi % 2) * 16.0
		var hc := Vector3(hx, 11.5 + (hi % 2) * 1.6, hz)
		_box(st, hc, Vector3(11.0, 4.8, 8.2), Color("#e5d5bc"), Color("#a38361"))
		_box(st, hc + Vector3(0, 3.0, 0), Vector3(12.2, 1.2, 9.2), Color("#46535c"), Color("#2e373e"))

	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Nazaré (South / +Z, Left on screen): Promontório do Sítio & basalt sea rocks behind the peak (surfer rides -> away from them).
func _build_nazare_promontory(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NX := 28
	var rows := [
		[0.0, -0.8, -0.8],
		[14.0, 22.0, 3.0],
		[30.0, 42.0, 6.8],
		[68.0, 56.0, 18.0],
		[140.0, 64.0, 32.0],
		[210.0, 14.0, 8.0],
	]
	var pt := func(ri: int, xi: int) -> Array:
		var u := float(xi) / float(NX)
		# x runs from the seaward rocky promontory tip (-192, visible in lateral FOV!) inland (+260)
		var x := lerpf(-192.0, 260.0, u)
		# Promontory juts forward to Z=+126 around u=0.11 (x ≈ -142), receding inland along Sítio
		var jut := exp(-pow((u - 0.11) / 0.17, 2.0))
		var r_cfg: Array = rows[ri]
		var z := 210.0 - 84.0 * jut + float(r_cfg[0]) * (0.65 + 0.35 * (1.0 - jut * 0.4))
		var cliff_k := 1.0 - smoothstep(0.38, 0.62, u)
		var tip_taper := smoothstep(0.0, 0.07, u) * (1.0 - 0.6 * smoothstep(0.90, 1.0, u))
		var h := lerpf(float(r_cfg[2]), float(r_cfg[1]), cliff_k)
		var crag := _ridge_noise(u * 4.5, 2.1 + ri) * (5.5 * cliff_k + 2.0)
		var y := (h + crag) * tip_taper
		if ri == 0: y = -0.8
		var col: Color
		if cliff_k > 0.45:
			if ri <= 1: col = Color("#2b3138")
			elif ri <= 2: col = Color("#8c7355")
			elif ri == 3: col = Color("#a18867")
			else: col = Color("#2d4734")
		else:
			if ri <= 2: col = Color("#d8c39e")
			else: col = Color("#3b5740")
		return [Vector3(x, y, z), col]

	for ri in rows.size() - 1:
		for xi in NX:
			var p0: Array = pt.call(ri, xi); var p1: Array = pt.call(ri + 1, xi)
			var p2: Array = pt.call(ri + 1, xi + 1); var p3: Array = pt.call(ri, xi + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])

	# Jagged dark basalt sea stacks / farilhões at the foot of the Promontório
	var rock_dk := Color("#262c33")
	var rock_hi := Color("#3a424a")
	for rk in [
		[Vector3(-172.0, -1.5, 118.0), Vector3(-170.0, 9.5, 117.0), 9.5, 1.4],
		[Vector3(-152.0, -1.5, 112.0), Vector3(-154.0, 13.5, 113.0), 12.0, 1.8],
		[Vector3(-132.0, -1.5, 119.0), Vector3(-130.0, 8.2, 118.0), 8.2, 1.3],
		[Vector3(-185.0, -1.5, 126.0), Vector3(-184.0, 5.8, 125.0), 6.8, 1.1],
	]:
		_tube_seg(st, rk[0], rk[0].lerp(rk[1], 0.55), float(rk[2]), float(rk[2]) * 0.58, rock_dk)
		_tube_seg(st, rk[0].lerp(rk[1], 0.55), rk[1], float(rk[2]) * 0.58, float(rk[3]), rock_hi)

	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Forte de São Miguel Arcanjo & crimson Farol da Nazaré perched on the South Promontório tip.
func _build_nazare_fort(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var P := Vector3(-142.0, 39.5, 150.0)
	var stone := Color("#bba689")
	var stone_dk := Color("#8f7c63")
	var white := Color("#eef2f5")
	var red := Color("#d62828")
	var red_dk := Color("#9e1919")

	_box(st, P + Vector3(0, 3.0, 0), Vector3(16.0, 9.5, 18.0), stone, stone_dk)
	_box(st, P + Vector3(0, 8.2, -5.0), Vector3(11.0, 3.2, 9.0), stone.lightened(0.06), stone)
	var T0 := P + Vector3(0, 9.6, -6.5)
	_tube_seg(st, T0, T0 + Vector3(0, 3.2, 0), 2.5, 2.2, white)
	_tube_seg(st, T0 + Vector3(0, 3.2, 0), T0 + Vector3(0, 9.4, 0), 2.1, 1.75, red)
	_box(st, T0 + Vector3(0, 9.7, 0), Vector3(4.4, 0.7, 4.4), white, stone)
	_tube_seg(st, T0 + Vector3(0, 10.0, 0), T0 + Vector3(0, 12.2, 0), 1.55, 1.55, red)
	_tube_seg(st, T0 + Vector3(0, 12.2, 0), T0 + Vector3(0, 13.8, 0), 1.6, 0.15, red_dk)

	var pine_c := Color("#23422c")
	var trunk_c := Color("#543d2b")
	for i in 12:
		var px := -122.0 + float(i) * 16.0 + (Foam.hh(i * 5.1) - 0.5) * 5.0
		var u := clampf((px + 192.0) / 452.0, 0.0, 1.0)
		var jut := exp(-pow((u - 0.11) / 0.17, 2.0))
		var cliff_k := 1.0 - smoothstep(0.38, 0.62, u)
		var pz := 210.0 - 84.0 * jut + 76.0 * (0.65 + 0.35 * (1.0 - jut * 0.4)) + Foam.hh(i * 8.3) * 14.0
		var py := lerpf(16.0, 52.0, cliff_k) - 2.5
		var b := Vector3(px, py, pz)
		_tube_seg(st, b, b + Vector3(0, 5.5, 0), 0.35, 0.22, trunk_c)
		_tube_seg(st, b + Vector3(0, 4.5, 0), b + Vector3(0, 9.2, 0), 3.4, 0.4, pine_c.lightened((i % 2) * 0.06))

	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	beacon = _make_beacon(T0 + Vector3(0, 11.2, 0), Vector3(1.0, 0.86, 0.45), 14.0)
	parent.add_child(beacon)

## Nazaré (North / -Z, ahead in POV): sweeping golden beach & Pinhal de Leiria dunes along Praia do Norte.
func _build_nazare_north_dunes(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NX := 20
	var rows := [
		[0.0, -0.8, Color("#cbb48c")],
		[22.0, 4.5, Color("#dfd0ae")],
		[56.0, 13.5, Color("#bfa980")],
		[110.0, 26.0, Color("#33503a")],
		[185.0, 9.0, Color("#263e2e")],
	]
	var pt := func(ri: int, xi: int) -> Array:
		var u := float(xi) / float(NX)
		var x := lerpf(-65.0, 275.0, u)
		var r_cfg: Array = rows[ri]
		var taper := smoothstep(0.0, 0.14, u) * (1.0 - 0.5 * smoothstep(0.88, 1.0, u))
		var z := -205.0 - float(r_cfg[0]) - sin(u * 2.6) * 28.0
		var y := (float(r_cfg[1]) + _ridge_noise(u * 4.0, 3.7 + ri) * 3.2) * taper
		if ri == 0: y = -0.8
		return [Vector3(x, y, z), r_cfg[2]]
	for ri in rows.size() - 1:
		for xi in NX:
			var p0: Array = pt.call(ri, xi); var p1: Array = pt.call(ri + 1, xi)
			var p2: Array = pt.call(ri + 1, xi + 1); var p3: Array = pt.call(ri, xi + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Supertubos (Peniche): Praia do Medão Grande golden sandbar dunes, marram grass & raised wooden boardwalks (passadiços).
func _build_supertubos_dunes(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NX := 24
	var rows := [
		[0.0, -0.8, Color("#d8be8e")],
		[18.0, 3.6, Color("#ecd6a8")],
		[44.0, 10.5, Color("#dfc492")],
		[82.0, 15.5, Color("#5f7a4b")],
		[145.0, 21.0, Color("#49633e")],
		[210.0, 7.0, Color("#3a5036")],
	]
	var pt := func(ri: int, xi: int) -> Array:
		var u := float(xi) / float(NX)
		var x := lerpf(-125.0, 265.0, u)
		var r_cfg: Array = rows[ri]
		var bay_curve := cos((u - 0.25) * 2.2) * 34.0
		var z := -185.0 - float(r_cfg[0]) + bay_curve
		var taper := smoothstep(0.0, 0.10, u) * (1.0 - 0.45 * smoothstep(0.88, 1.0, u))
		var y := (float(r_cfg[1]) + _ridge_noise(u * 5.2, 1.4 + ri) * 2.8) * taper
		if ri == 0: y = -0.8
		return [Vector3(x, y, z), r_cfg[2]]
	for ri in rows.size() - 1:
		for xi in NX:
			var p0: Array = pt.call(ri, xi); var p1: Array = pt.call(ri + 1, xi)
			var p2: Array = pt.call(ri + 1, xi + 1); var p3: Array = pt.call(ri, xi + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])

	# Iconic raised wooden boardwalk (passadiço de madeira) along the Medão Grande dune crest + 3 distant wind turbines
	var wood_top := Color("#b68d5c")
	var wood_sd := Color("#87633b")
	for i in 14:
		var u0 := 0.18 + float(i) * 0.045
		var x0 := lerpf(-125.0, 265.0, u0)
		var z0 := -226.0 + cos((u0 - 0.25) * 2.2) * 34.0
		var y0 := 11.4 + _ridge_noise(u0 * 5.2, 3.4) * 2.2
		_box(st, Vector3(x0, y0 + 1.4, z0), Vector3(11.5, 0.45, 2.4), wood_top, wood_sd)
		_box(st, Vector3(x0 - 4.2, y0 + 0.5, z0), Vector3(0.5, 2.2, 0.5), wood_sd, wood_sd)
		_box(st, Vector3(x0 + 4.2, y0 + 0.5, z0), Vector3(0.5, 2.2, 0.5), wood_sd, wood_sd)

	var wt_c := Color("#eef4f6")
	for wi in 3:
		var wb := Vector3(45.0 + float(wi) * 68.0, 18.0, -310.0 - float(wi) * 14.0)
		_tube_seg(st, wb, wb + Vector3(0, 26.0, 0), 0.75, 0.38, wt_c)
		var hub := wb + Vector3(0, 26.0, 0)
		for bi in 3:
			var ba := float(bi) * TAU / 3.0 + float(wi) * 0.6
			_tube_seg(st, hub, hub + Vector3(cos(ba) * 10.5, sin(ba) * 10.5, 0.6), 0.36, 0.08, wt_c)

	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Supertubos: Molhe Leste granite breakwater jetty + green/white harbour beacon + Peniche peninsula silhouette.
func _build_supertubos_molhe(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gran_top := Color("#5b636b")
	var gran_sd := Color("#394047")
	var white := Color("#f0f5f7")
	var green := Color("#199a5b")
	var terra := Color("#c96b4b")

	# Long armoured stone breakwater (Molhe Leste) jutting out from the beach (+X=105) to sea (X=-38, Z=-162)
	var NSEG := 11
	for i in NSEG:
		var t0 := float(i) / float(NSEG)
		var p_c := Vector3(lerpf(105.0, -36.0, t0), 2.2, lerpf(-196.0, -162.0, t0))
		_box(st, p_c, Vector3(15.5, 5.4, 8.8), gran_top, gran_sd)
	# Seaward roundhead plinth & green/white harbour beacon tower (Farolim do Molhe Leste)
	var tip := Vector3(-42.0, 4.8, -160.0)
	_box(st, tip - Vector3(0, 1.5, 0), Vector3(11.0, 6.4, 11.0), gran_top.lightened(0.06), gran_sd)
	_tube_seg(st, tip, tip + Vector3(0, 4.4, 0), 1.7, 1.45, white)
	_tube_seg(st, tip + Vector3(0, 4.4, 0), tip + Vector3(0, 8.6, 0), 1.45, 1.25, green)
	_box(st, tip + Vector3(0, 8.9, 0), Vector3(3.2, 0.6, 3.2), white, gran_top)
	_tube_seg(st, tip + Vector3(0, 9.2, 0), tip + Vector3(0, 11.0, 0), 1.05, 0.25, green.darkened(0.15))

	# Peniche peninsula rocky headland & Fortaleza walls + whitewashed coastal town blocks behind Molhe Leste
	_box(st, Vector3(36.0, 7.5, -252.0), Vector3(96.0, 16.0, 46.0), Color("#7a6b58"), Color("#564a3d"))
	_box(st, Vector3(-26.0, 6.0, -244.0), Vector3(58.0, 13.0, 36.0), Color("#6a5c4c"), Color("#483e34"))
	for hi in 8:
		var hc := Vector3(-8.0 + float(hi) * 15.5, 16.5 + (hi % 2) * 1.1, -246.0 - float(hi % 3) * 8.0)
		_box(st, hc, Vector3(10.5, 5.5, 8.5), white, white.darkened(0.12))
		_box(st, hc + Vector3(0, 3.3, 0), Vector3(11.2, 1.4, 9.2), terra, terra.darkened(0.15))

	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	sup_beacon = _make_beacon(tip + Vector3(0, 9.5, 0), Vector3(0.32, 1.0, 0.62), 12.0)
	parent.add_child(sup_beacon)

## Supertubos: Ilha das Berlengas (Berlenga Grande + Farol Duque de Bragança + Estelas) on the Atlantic horizon (-X).
func _build_berlengas(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_rock := Color("#6e5348")
	var c_top := Color("#5c6349")
	var NZ := 18
	var rings := [
		[0.0, -0.8, 0.0, c_rock],
		[18.0, 14.0, 3.5, c_rock.lightened(0.06)],
		[44.0, 24.0, 5.0, c_top],
		[78.0, 4.0, 1.5, c_rock.darkened(0.1)],
	]
	var pt := func(ri: int, zi: int) -> Array:
		var u := float(zi) / float(NZ)
		# Twin mesa silhouette of Berlenga Grande + Farilhões/Estelas
		var isl := exp(-pow((u - 0.36) / 0.20, 2.0)) + 0.48 * exp(-pow((u - 0.78) / 0.11, 2.0))
		var r_cfg: Array = rings[ri]
		var z := lerpf(-20.0, 195.0, u)
		var x := -360.0 - float(r_cfg[0])
		var y := (float(r_cfg[1]) + float(r_cfg[2]) * _ridge_noise(u * 4.2, 2.6 + ri)) * clampf(isl, 0.0, 1.0)
		if ri == 0: y = -0.8
		return [Vector3(x, y, z), r_cfg[3]]
	for ri in rings.size() - 1:
		for zi in NZ:
			var p0: Array = pt.call(ri, zi); var p1: Array = pt.call(ri + 1, zi)
			var p2: Array = pt.call(ri + 1, zi + 1); var p3: Array = pt.call(ri, zi + 1)
			_quad(st, p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])
	# Farol Duque de Bragança white tower on Berlenga Grande summit
	var fb := Vector3(-402.0, 23.0, 58.0)
	_tube_seg(st, fb, fb + Vector3(0, 8.5, 0), 1.6, 1.1, Color("#f2f6f7"))
	_tube_seg(st, fb + Vector3(0, 8.5, 0), fb + Vector3(0, 10.2, 0), 1.2, 0.2, Color("#d62828"))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

static func _make_beacon(pos: Vector3, col: Vector3, sz: float) -> MeshInstance3D:
	var bq := QuadMesh.new(); bq.size = Vector2(sz, sz)
	var bsh := Shader.new()
	bsh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 bcol = vec3(1.0, 0.86, 0.45);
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
	ALBEDO = bcol * (1.25 * a);
	ALPHA = a;
}"""
	var bm := ShaderMaterial.new(); bm.shader = bsh; bm.set_shader_parameter("bcol", col)
	var b := MeshInstance3D.new(); b.mesh = bq; b.material_override = bm
	b.position = pos
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return b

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
		var y := Wave.h(x, z)
		var b: Node3D = buoys[i]
		b.position = Vector3(x, y + sin(t * 2.4 + i * 1.9) * 0.08, z)
		b.rotation = Vector3(sin(t * 2.1 + i) * 0.14, 0.3, cos(t * 1.8 + i * 1.3) * 0.16)
	if beacon and beacon.is_visible_in_tree():
		var pulse := 0.75 + 0.45 * maxf(0.0, sin(t * 2.2))
		beacon.scale = Vector3.ONE * pulse
	if sup_beacon and sup_beacon.is_visible_in_tree():
		var spulse := 0.72 + 0.48 * maxf(0.0, sin(t * 2.7))
		sup_beacon.scale = Vector3.ONE * spulse
	for i in channel_boats.size():
		var b: Node3D = channel_boats[i]
		if not b.is_visible_in_tree(): continue
		var bc: Dictionary = boat_cfg[i]
		var x: float = bc.x
		var z := float(bc.z) * dr + sin(t * 0.7 + i * 2.1) * 1.4
		b.position = Vector3(x, Wave.h(x, z) + 0.05, z)
		b.rotation.x = sin(t * 1.9 + i) * 0.06
		b.rotation.z = cos(t * 1.6 + i * 1.4) * 0.08
	for i in cloud_cfg.size():
		var cc: Dictionary = cloud_cfg[i]
		var cn: Node3D = cc.node
		var z0 := fposmod(float(cc.z0) + t * float(cc.spd) + 460.0, 920.0) - 460.0
		cn.position = Vector3(float(cc.x), float(cc.y) + sin(t * 0.25 + i * 1.7) * 0.6, z0)
	for i in bird_nodes.size():
		var bd: Node3D = bird_nodes[i]
		var ph := float(i) * 2.15
		var ang := t * (0.28 + 0.05 * i) + ph
		var bx := -48.0 - 16.0 * i + cos(ang) * (14.0 + 4.0 * i)
		var bz := sin(ang) * (24.0 + 8.0 * i) + 12.0 * dr
		var by := 12.5 + 3.2 * i + sin(t * 0.9 + ph) * 1.1
		var nx := -48.0 - 16.0 * i + cos(ang + 0.06) * (14.0 + 4.0 * i)
		var nz := sin(ang + 0.06) * (24.0 + 8.0 * i) + 12.0 * dr
		bd.position = Vector3(bx, by, bz)
		bd.look_at(Vector3(nx, by, nz), Vector3.UP)
		var flap := sin(t * (7.2 + 0.8 * i) + ph * 3.0) * 0.42
		if bird_wings[i].size() == 2:
			(bird_wings[i][0] as Node3D).rotation.z = flap
			(bird_wings[i][1] as Node3D).rotation.z = -flap

func _build_uluwatu(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cliff := Color("#c4b79b"); var dark_rock := Color("#6a645a"); var lush := Color("#2f6841"); var temple := Color("#4b3e35")
	_box(st, Vector3(68.0, 26.0, 285.0), Vector3(84.0, 56.0, 210.0), lush, cliff)
	_box(st, Vector3(24.0, 12.0, 250.0), Vector3(36.0, 26.0, 145.0), dark_rock, dark_rock.darkened(0.18))
	_box(st, Vector3(44.0, 55.0, 215.0), Vector3(12.0, 8.0, 12.0), temple, cliff.darkened(0.12))
	_box(st, Vector3(44.0, 62.0, 215.0), Vector3(9.0, 6.0, 9.0), temple.darkened(0.15), temple)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _build_snapper(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sand := Color("#ecd8a4"); var green := Color("#3b734e"); var rock := Color("#5d625e")
	_box(st, Vector3(82.0, 3.0, -245.0), Vector3(110.0, 8.0, 260.0), sand, sand.darkened(0.14))
	_box(st, Vector3(44.0, 10.0, -320.0), Vector3(72.0, 22.0, 95.0), green, rock)
	for ri in 6:
		_box(st, Vector3(14.0 - ri * 5.0, 1.5, -185.0 - ri * 8.0), Vector3(8.5, 3.8, 9.0), rock.lightened(0.06), rock.darkened(0.15))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _build_mavericks(parent: Node3D, mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bluff := Color("#6a665b"); var grass := Color("#4f5d42"); var cauldron := Color("#2a3238")
	_box(st, Vector3(88.0, 20.0, -260.0), Vector3(95.0, 44.0, 230.0), grass, bluff)
	for i in 5:
		var sx := 22.0 + float(i) * 9.5
		var sz := -165.0 - float(i % 2) * 24.0
		_box(st, Vector3(sx, 2.2 + float(i % 3) * 1.4, sz), Vector3(7.0, 6.0 + float(i % 2) * 3.5, 8.0), cauldron.lightened(0.08), cauldron)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _build_clouds() -> void:
	cloud_group = Node3D.new()
	add_child(cloud_group)
	var puff_m := SphereMesh.new(); puff_m.radius = 1.0; puff_m.height = 1.65; puff_m.radial_segments = 11; puff_m.rings = 7
	for layer in 2:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.97, 0.98, 1.0) if layer == 0 else Color(0.84, 0.90, 0.95)
		m.roughness = 0.95; m.metallic = 0.0
		m.emission_enabled = true; m.emission = Color(1.0, 0.98, 0.95); m.emission_energy_multiplier = 0.16 if layer == 0 else 0.08
		cloud_mats.append(m)
	var specs := [
		{"x": -360.0, "y": 72.0, "z0": -300.0, "spd": 2.1, "sc": 20.0},
		{"x": -410.0, "y": 86.0, "z0": -120.0, "spd": 1.6, "sc": 26.0},
		{"x": -350.0, "y": 64.0, "z0": 70.0, "spd": 2.3, "sc": 19.0},
		{"x": -430.0, "y": 92.0, "z0": 250.0, "spd": 1.5, "sc": 29.0},
		{"x": -340.0, "y": 58.0, "z0": 390.0, "spd": 2.0, "sc": 18.0},
		{"x": -395.0, "y": 78.0, "z0": -420.0, "spd": 1.8, "sc": 24.0},
	]
	var puffs := [
		{"dz": -1.45, "dy": -0.18, "dx": 0.25, "r": 0.72, "sy": 0.56, "sz": 0.95, "mat": 1},
		{"dz": -0.68, "dy": 0.16,  "dx": -0.18, "r": 0.92, "sy": 0.78, "sz": 1.05, "mat": 0},
		{"dz": 0.0,   "dy": 0.34,  "dx": 0.12, "r": 1.05, "sy": 0.92, "sz": 1.10, "mat": 0},
		{"dz": 0.72,  "dy": 0.12,  "dx": -0.22, "r": 0.88, "sy": 0.72, "sz": 1.02, "mat": 0},
		{"dz": 1.50,  "dy": -0.16, "dx": 0.20, "r": 0.70, "sy": 0.54, "sz": 0.94, "mat": 1},
		{"dz": -0.15, "dy": -0.22, "dx": 0.48, "r": 0.84, "sy": 0.52, "sz": 1.28, "mat": 1},
	]
	for idx in specs.size():
		var sp: Dictionary = specs[idx]
		var cl := Node3D.new()
		var sc: float = float(sp.sc)
		for po in puffs:
			var mi := MeshInstance3D.new(); mi.mesh = puff_m
			mi.material_override = cloud_mats[int(po.mat)]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var r: float = float(po.r)
			mi.scale = Vector3(sc * r * 0.78, sc * float(po.sy) * 0.62, sc * float(po.sz))
			mi.position = Vector3(float(po.dx) * sc * 0.55, float(po.dy) * sc * 0.48, float(po.dz) * sc * 0.95)
			cl.add_child(mi)
		cloud_group.add_child(cl)
		cloud_cfg.append({"node": cl, "x": sp.x, "y": sp.y, "z0": sp.z0, "spd": sp.spd})

func _tint_clouds(spot_id: String, golden: bool) -> void:
	if cloud_mats.size() < 2: return
	if golden:
		cloud_mats[0].albedo_color = Color(1.0, 0.80, 0.56)
		cloud_mats[0].emission = Color(1.0, 0.64, 0.34)
		cloud_mats[0].emission_energy_multiplier = 0.34
		cloud_mats[1].albedo_color = Color(0.96, 0.66, 0.56)
		cloud_mats[1].emission = Color(0.88, 0.48, 0.36)
		cloud_mats[1].emission_energy_multiplier = 0.28
	elif spot_id == "nazare":
		cloud_mats[0].albedo_color = Color(0.85, 0.89, 0.93)
		cloud_mats[0].emission = Color(0.80, 0.85, 0.90)
		cloud_mats[0].emission_energy_multiplier = 0.24
		cloud_mats[1].albedo_color = Color(0.74, 0.79, 0.84)
		cloud_mats[1].emission = Color(0.68, 0.74, 0.80)
		cloud_mats[1].emission_energy_multiplier = 0.18
	else:
		cloud_mats[0].albedo_color = Color(0.98, 0.99, 1.0)
		cloud_mats[0].emission = Color(1.0, 0.99, 0.96)
		cloud_mats[0].emission_energy_multiplier = 0.28
		cloud_mats[1].albedo_color = Color(0.90, 0.94, 0.98)
		cloud_mats[1].emission = Color(0.84, 0.90, 0.96)
		cloud_mats[1].emission_energy_multiplier = 0.22

func _build_birds() -> void:
	var bm := Surfer.mat(Color(0.95, 0.96, 0.98), 0.7)
	var body_m := BoxMesh.new(); body_m.size = Vector3(0.16, 0.14, 0.52)
	var wing_m := BoxMesh.new(); wing_m.size = Vector3(0.72, 0.04, 0.22)
	for i in 3:
		var root := Node3D.new()
		var body := MeshInstance3D.new(); body.mesh = body_m; body.material_override = bm; root.add_child(body)
		var lw_piv := Node3D.new(); lw_piv.position = Vector3(-0.06, 0.02, 0.02)
		var lw := MeshInstance3D.new(); lw.mesh = wing_m; lw.material_override = bm; lw.position = Vector3(-0.34, 0.0, 0.0); lw_piv.add_child(lw); root.add_child(lw_piv)
		var rw_piv := Node3D.new(); rw_piv.position = Vector3(0.06, 0.02, 0.02)
		var rw := MeshInstance3D.new(); rw.mesh = wing_m; rw.material_override = bm; rw.position = Vector3(0.34, 0.0, 0.0); rw_piv.add_child(rw); root.add_child(rw_piv)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(root); bird_nodes.append(root); bird_wings.append([lw_piv, rw_piv])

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

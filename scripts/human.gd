class_name Human
extends Node3D
## A real human model (Quaternius Universal Base Characters, CC0) posed procedurally every frame:
## the body is placed and oriented from the surfer's joints, legs and arms solved with two-bone IK,
## the upper body bent towards the chest target. Fingers and face keep their rest pose.

const SCENE := "res://assets/surfer/Superhero_Male_FullBody.gltf"
const SCENE_F := "res://assets/surfer_f/Superhero_Female_FullBody.gltf"
const MODEL_H := 1.82

var sk: Skeleton3D
var B := {}          # bone name -> index
var rest := {}       # bone index -> global rest (skeleton space)
var restl := {}      # bone index -> local rest
var female := false
var is_pony := false
var first_person := 0
var hair_tail: Node3D
var head_nodes: Array[Node3D] = []
var hair_mat: StandardMaterial3D
var hair_tip_mat: StandardMaterial3D
var tie_mat: StandardMaterial3D
var swim_mat: ShaderMaterial

static var _body_meshes := {}
static var _swim_shader: Shader

static func _get_swim_shader() -> Shader:
	if _swim_shader == null:
		_swim_shader = Shader.new()
		_swim_shader.code = """shader_type spatial;
uniform sampler2D tex_alb : source_color, filter_linear_mipmap;
uniform sampler2D tex_nrm : hint_normal, filter_linear_mipmap;
uniform sampler2D tex_rgh : filter_linear_mipmap;
uniform vec3 swim_col : source_color = vec3(1.0, 0.35, 0.24);
uniform vec3 trim_col : source_color = vec3(0.96, 0.98, 0.98);
uniform vec3 tube_tint : source_color = vec3(0.22, 0.88, 0.80);
uniform float tube_sh = 0.0;
uniform float is_fem = 0.0;
uniform float fp_hide = 0.0;
varying highp vec2 bxy;
varying float bz;

void vertex() {
	bxy = UV2;
	bz = COLOR.r * 2.0 - 1.0;
}

void fragment() {
	if (fp_hide > 1.5 && bxy.y > 1.08 && abs(bxy.x) < 0.50) discard;
	if (fp_hide > 0.5 && bxy.y > 1.14 && abs(bxy.x) < 0.22) discard;
	vec4 alb = texture(tex_alb, UV);
	float rgh = texture(tex_rgh, UV).g;
	float neutral_dark = (1.0 - smoothstep(0.02, 0.08, alb.r - alb.b)) * (1.0 - smoothstep(0.28, 0.43, alb.r));
	float mask = 0.0;
	float trim = 0.0;
	float shade = 1.0;

	if (is_fem > 0.5) {
		float in_zone = step(0.83, bxy.y) * step(bxy.y, 1.41);
		mask = neutral_dark * in_zone;
		shade = clamp(0.74 + alb.g * 1.32, 0.70, 1.16);
		// Sporty surf-bikini halter straps over shoulders from upper cups (y=1.335) to neck (y=1.468)
		if ((bz > 0.01 || bxy.y > 1.43) && bxy.y >= 1.335 && bxy.y <= 1.468) {
			float t_s = clamp((bxy.y - 1.335) / 0.133, 0.0, 1.0);
			float want_x = mix(0.068, 0.048, t_s);
			float strap = 1.0 - smoothstep(0.0075, 0.0108, abs(abs(bxy.x) - want_x));
			if (strap > mask) { mask = strap; shade = 0.98; }
		}
	} else {
		if (abs(bxy.x) < 0.24) {
			float hem_y = 0.585 + 0.018 * clamp(abs(bxy.x) / 0.16, 0.0, 1.0);
			float leg_m = smoothstep(hem_y - 0.006, hem_y + 0.006, bxy.y) * (1.0 - smoothstep(1.030, 1.044, bxy.y));
			float tex_m = neutral_dark * step(0.82, bxy.y) * (1.0 - smoothstep(1.030, 1.044, bxy.y));
			mask = max(leg_m, tex_m);
			float skin_lum = dot(alb.rgb, vec3(0.33, 0.45, 0.22));
			shade = neutral_dark > 0.4 ? clamp(0.75 + alb.g * 1.30, 0.72, 1.14) : clamp(0.70 + skin_lum * 0.60, 0.74, 1.12);
			float waist = smoothstep(1.004, 1.012, bxy.y) * (1.0 - smoothstep(1.032, 1.042, bxy.y));
			float thigh_band = smoothstep(hem_y + 0.022, hem_y + 0.027, bxy.y) * (1.0 - smoothstep(hem_y + 0.050, hem_y + 0.055, bxy.y));
			float side_seam = (1.0 - smoothstep(0.010, 0.016, abs(bz))) * step(0.10, abs(bxy.x)) * step(hem_y + 0.01, bxy.y) * step(bxy.y, 1.01);
			trim = max(waist, max(thigh_band, side_seam * 0.85)) * mask;
		}
	}

	vec3 cloth = mix(swim_col, trim_col, clamp(trim, 0.0, 1.0)) * shade;
	// Erase carved comic-book chest cross & sallow grey-olive shadows into healthy sun-kissed bronze
	vec3 skin_rgb = alb.rgb;
	float s_lum = dot(skin_rgb, vec3(0.299, 0.587, 0.114));
	vec3 bronze = vec3(0.75, 0.51, 0.37);
	vec3 skin_warm = mix(bronze, skin_rgb * vec3(1.08, 0.99, 0.91) + vec3(0.04, 0.02, 0.01), 0.72);
	float dark_groove = smoothstep(0.48, 0.18, s_lum);
	float cool_olive = smoothstep(0.15, 0.02, skin_rgb.r - skin_rgb.b);
	float fix_k = clamp(max(dark_groove * 0.82, cool_olive * 0.50), 0.0, 0.92);
	if (is_fem < 0.5 && bz > -0.04 && bxy.y > 1.04 && bxy.y < 1.46 && abs(bxy.x) < 0.24) {
		float chest_w = smoothstep(1.04, 1.12, bxy.y) * (1.0 - smoothstep(1.38, 1.46, bxy.y));
		fix_k = max(fix_k, chest_w * (0.64 + 0.30 * smoothstep(0.56, 0.22, s_lum)));
	}
	skin_rgb = mix(skin_warm, bronze * (0.86 + 0.20 * smoothstep(0.14, 0.58, s_lum)), fix_k);
	float m_clamp = clamp(mask, 0.0, 1.0);
	vec3 base_c = mix(skin_rgb, cloth, m_clamp);
	if (tube_sh > 0.01) {
		vec3 canopy = base_c * mix(vec3(0.56, 0.80, 0.84), tube_tint * 0.96 + vec3(0.18), 0.45);
		base_c = mix(base_c, canopy, tube_sh * 0.58);
	}
	ALBEDO = base_c;
	vec3 nrm_tex = texture(tex_nrm, UV).rgb;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), nrm_tex, mix(0.08, 0.72, m_clamp));
	NORMAL_MAP_DEPTH = mix(0.10, 0.85, m_clamp);
	ROUGHNESS = mix(max(rgh * 0.74, 0.46), 0.62, m_clamp);
	SPECULAR = 0.48;
	RIM = 0.24 + 0.26 * tube_sh;
	RIM_TINT = 0.48;
	EMISSION = skin_rgb * vec3(0.09, 0.045, 0.025) * (1.0 - m_clamp) * (1.0 - tube_sh * 0.65);
	METALLIC = 0.0;
}"""
	return _swim_shader

static func _get_body_mesh(orig: ArrayMesh, is_fem: bool) -> ArrayMesh:
	var key := "f" if is_fem else "m"
	if _body_meshes.has(key): return _body_meshes[key]
	var arr := orig.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var nv := verts.size()
	var uv2 := PackedVector2Array(); uv2.resize(nv)
	var cols := PackedColorArray(); cols.resize(nv)
	for i in nv:
		var v := verts[i]
		uv2[i] = Vector2(v.x, v.y)
		cols[i] = Color(clampf(v.z * 2.0 + 0.5, 0.0, 1.0), 0.0, 0.0, 1.0)
		if not is_fem:
			# Trim excessive comic-book superhero deltoid/bicep bulk & soften front pectoral bulge for a lean surfer athletic build
			if absf(v.x) > 0.175 and absf(v.x) < 0.54 and v.y > 1.24 and v.y < 1.54:
				var arm_k := smoothstep(0.175, 0.25, absf(v.x)) * (1.0 - smoothstep(0.46, 0.54, absf(v.x)))
				var ay := 1.40; var az := -0.025
				v.y = lerpf(v.y, ay + (v.y - ay) * 0.83, arm_k)
				v.z = lerpf(v.z, az + (v.z - az) * 0.85, arm_k)
			elif absf(v.x) < 0.17 and v.y > 1.12 and v.y < 1.42 and v.z > 0.055:
				var ch_k := (1.0 - smoothstep(0.08, 0.17, absf(v.x))) * smoothstep(1.12, 1.20, v.y) * (1.0 - smoothstep(1.36, 1.42, v.y))
				v.z = lerpf(v.z, 0.088, ch_k * 0.24)
			if absf(v.x) < 0.24 and v.y > 0.575 and v.y < 1.045:
				var hem := 0.585 + 0.018 * clampf(absf(v.x) / 0.16, 0.0, 1.0)
				var wk := smoothstep(hem - 0.008, hem + 0.012, v.y) * (1.0 - smoothstep(1.028, 1.046, v.y))
				v = v + nrms[i] * (0.0045 * wk)
			verts[i] = v
	var out_arr := []; out_arr.resize(Mesh.ARRAY_MAX)
	out_arr[Mesh.ARRAY_VERTEX] = verts
	out_arr[Mesh.ARRAY_NORMAL] = nrms
	if arr[Mesh.ARRAY_TANGENT] != null: out_arr[Mesh.ARRAY_TANGENT] = arr[Mesh.ARRAY_TANGENT]
	out_arr[Mesh.ARRAY_COLOR] = cols
	if arr[Mesh.ARRAY_TEX_UV] != null: out_arr[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
	out_arr[Mesh.ARRAY_TEX_UV2] = uv2
	if arr[Mesh.ARRAY_BONES] != null: out_arr[Mesh.ARRAY_BONES] = arr[Mesh.ARRAY_BONES]
	if arr[Mesh.ARRAY_WEIGHTS] != null: out_arr[Mesh.ARRAY_WEIGHTS] = arr[Mesh.ARRAY_WEIGHTS]
	if arr[Mesh.ARRAY_INDEX] != null: out_arr[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones.size() == nv * 8 else 0
	var nm := ArrayMesh.new()
	nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr, [], {}, flags)
	_body_meshes[key] = nm
	return nm

func _init(path := SCENE, long_hair := false) -> void:
	female = path == SCENE_F
	var sc: PackedScene = load(path)
	var n := sc.instantiate(); add_child(n)
	sk = n.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count():
		B[sk.get_bone_name(i)] = i; rest[i] = sk.get_bone_global_rest(i); restl[i] = sk.get_bone_rest(i)
	hair_mat = StandardMaterial3D.new(); hair_mat.albedo_color = Color("#6b4a2b")
	hair_mat.vertex_color_use_as_albedo = true; hair_mat.roughness = 0.48; hair_mat.metallic_specular = 0.52; hair_mat.cull_mode = BaseMaterial3D.CULL_BACK
	hair_tip_mat = StandardMaterial3D.new(); hair_tip_mat.albedo_color = Color("#b08a55")
	hair_tip_mat.vertex_color_use_as_albedo = true; hair_tip_mat.roughness = 0.50; hair_tip_mat.cull_mode = BaseMaterial3D.CULL_BACK
	tie_mat = StandardMaterial3D.new(); tie_mat.albedo_color = Color("#ff5a3c"); tie_mat.roughness = 0.65
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.name == "Eyebrows" or m3.name == "Face":
			m3.material_override = hair_mat
			head_nodes.append(m3)
		elif m3.name in ["Eyes", "Face.001"]:
			head_nodes.append(m3)
		elif m3.name in ["SuperHero_Male", "Superhero_Female"] and m3.mesh is ArrayMesh:
			var orig_m := m3.get_active_material(0)
			if orig_m is BaseMaterial3D:
				var bm := orig_m as BaseMaterial3D
				swim_mat = ShaderMaterial.new(); swim_mat.shader = _get_swim_shader()
				swim_mat.set_shader_parameter("tex_alb", bm.albedo_texture)
				swim_mat.set_shader_parameter("tex_nrm", bm.normal_texture)
				swim_mat.set_shader_parameter("tex_rgh", bm.roughness_texture)
				swim_mat.set_shader_parameter("is_fem", 1.0 if female else 0.0)
				swim_mat.set_shader_parameter("swim_col", Color("#ff5a3c"))
				swim_mat.set_shader_parameter("trim_col", Color("#f4faf9"))
				m3.mesh = _get_body_mesh(m3.mesh as ArrayMesh, female)
				m3.material_override = swim_mat
	if long_hair: _add_long_hair()
	else: _add_short_hair()

func set_first_person(fp_mode: int) -> void:
	if first_person == fp_mode: return
	first_person = fp_mode
	visible = fp_mode != 2
	var show_hd := fp_mode == 0
	for hn in head_nodes:
		if hn != null: hn.visible = show_hd
	if swim_mat:
		swim_mat.set_shader_parameter("fp_hide", 1.0 if fp_mode == 1 else 0.0)

func set_barrel_shade(sh: float, glow_c: Color) -> void:
	if swim_mat:
		swim_mat.set_shader_parameter("tube_sh", sh)
		swim_mat.set_shader_parameter("tube_tint", glow_c)

func set_style(swim_col: Color, hair_col: Color) -> void:
	var trim := Color("#102530") if swim_col.get_luminance() > 0.62 else Color("#f4faf9")
	tie_mat.albedo_color = swim_col
	if swim_mat:
		swim_mat.set_shader_parameter("swim_col", swim_col)
		swim_mat.set_shader_parameter("trim_col", trim)
	hair_mat.albedo_color = hair_col
	hair_tip_mat.albedo_color = hair_col.lightened(0.28)

## Cubic Bezier point & tangent for sculpted 3D hair locks
static func _bz(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3

static func _bzt(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return (3.0 * u * u * (p1 - p0) + 6.0 * u * t * (p2 - p1) + 3.0 * t * t * (p3 - p2)).normalized()

## Emits a guaranteed front-facing triangle aligned with its outward smooth vertex normals.
static func _tri_out(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	var p0: Vector3 = a[0]; var p1: Vector3 = b[0]; var p2: Vector3 = c[0]
	var n_avg: Vector3 = (a[1] as Vector3) + (b[1] as Vector3) + (c[1] as Vector3)
	var seq := [a, b, c] if (p2 - p0).cross(p1 - p0).dot(n_avg) >= 0.0 else [a, c, b]
	for v in seq:
		st.set_color(v[2]); st.set_normal(v[1]); st.add_vertex(v[0])

## Sweeps a volumetric 4-sided lenticular 3D hair lock along a Bezier curve with sun-kissed tip shading.
static func _add_lock(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, w0: float, th0: float, out_hint: Vector3, twist := 0.25, bleach := 0.22, segs := 8) -> void:
	var rings := []
	for i in segs + 1:
		var t := float(i) / float(segs)
		var pos := _bz(p0, p1, p2, p3, t)
		var tan_v := _bzt(p0, p1, p2, p3, t)
		var nrm := (out_hint - tan_v * out_hint.dot(tan_v))
		nrm = nrm.normalized() if nrm.length_squared() > 0.0001 else tan_v.cross(Vector3.RIGHT).normalized()
		nrm = nrm.rotated(tan_v, twist * t)
		var side := tan_v.cross(nrm).normalized()
		var root_k := smoothstep(0.0, 0.18, t) * 0.24 + 0.76
		var tip_w := 1.0 - 0.90 * pow(t, 1.75)
		var tip_th := 1.0 - 0.86 * pow(t, 1.45)
		var w := maxf(0.0012, w0 * root_k * tip_w)
		var th := maxf(0.0009, th0 * root_k * tip_th)
		var shade := lerpf(0.78, 1.0 + bleach, pow(t, 0.85))
		var col_top := Color(minf(1.30, shade * 1.06), minf(1.26, shade * 1.01), minf(1.18, shade * 0.94))
		var col_in := Color(shade * 0.78, shade * 0.76, shade * 0.73)
		var col_sd := Color(shade * 0.93, shade * 0.91, shade * 0.87)
		var pts := [
			[pos + side * w, (side * 0.82 + nrm * 0.38).normalized(), col_sd],
			[pos + nrm * th, nrm, col_top],
			[pos - side * w, (-side * 0.82 + nrm * 0.38).normalized(), col_sd],
			[pos - nrm * (th * 0.55), -nrm, col_in],
		]
		rings.append(pts)
	for i in segs:
		var r0: Array = rings[i]; var r1: Array = rings[i + 1]
		for s in 4:
			var sn := (s + 1) % 4
			_tri_out(st, r0[s], r1[s], r1[sn])
			_tri_out(st, r0[s], r1[sn], r0[sn])

## Point on the fitted skull ellipsoid in Head-bone space (`phi` from crown, `az` from +Z face, `lift` radial offset).
func _head_pt(phi: float, az: float, lift := 0.0) -> Vector3:
	var C0 := Vector3(0.0, 0.128, -0.002) if female else Vector3(0.0, 0.123, 0.007)
	var rx := (0.090 if female else 0.083) + lift
	var ry := (0.098 if female else 0.096) + lift
	var rz := (0.111 if female else 0.107) + lift
	return C0 + Vector3(sin(phi) * sin(az) * rx, cos(phi) * ry, sin(phi) * cos(az) * rz)

## Outward normal on the fitted skull ellipsoid at `(phi, az)`.
static func _head_nrm(phi: float, az: float) -> Vector3:
	return Vector3(sin(phi) * sin(az), cos(phi), sin(phi) * cos(az)).normalized()

## Contoured anatomical scalp fitted to the exact Male & Female Head-bone skull geometry.
func _build_scalp(st: SurfaceTool, part_x := -0.024, vol := 1.025) -> void:
	var C0 := Vector3(0.0, 0.128, -0.002) if female else Vector3(0.0, 0.123, 0.007)
	var base_rx := (0.090 if female else 0.083) * vol
	var base_ry := (0.098 if female else 0.096) * vol
	var base_rz := (0.111 if female else 0.107) * vol
	var NU := 32; var NV := 18
	var grid := []
	for iv in NV + 1:
		var v := float(iv) / float(NV)
		var phi := lerpf(0.03, PI * 0.74, v)
		var row := []
		for iu in NU + 1:
			var az := TAU * float(iu % NU) / float(NU)
			var front_k := clampf((cos(az) - 0.05) / 0.95, 0.0, 1.0)
			var ear_k := exp(-pow((cos(az) + 0.10) / 0.28, 2.0)) * clampf(absf(sin(az)) - 0.72, 0.0, 1.0)
			var max_phi := lerpf(PI * 0.73, PI * 0.30, pow(front_k, 1.35)) - ear_k * 0.42
			var p_cl := minf(phi, max_phi)
			var sx := sin(p_cl) * sin(az); var sy := cos(p_cl); var sz := sin(p_cl) * cos(az)
			var ridge := 0.0024 * sin(az * 16.0 + p_cl * 3.5) + 0.0014 * cos(az * 10.0 - p_cl * 4.0)
			var part_dip := -0.0035 * exp(-pow((sx * base_rx - part_x) / 0.015, 2.0)) * clampf(1.0 - p_cl / 1.15, 0.0, 1.0)
			var rx := base_rx + ridge + part_dip
			var ry := base_ry + ridge * 0.8 + part_dip
			var rz := base_rz + ridge
			var pt := C0 + Vector3(sx * rx, sy * ry, sz * rz)
			var nrm := Vector3(sx / rx, sy / ry, sz / rz).normalized()
			var sh := clampf(0.82 + 0.18 * sy + ridge * 22.0 + part_dip * 16.0, 0.64, 1.14)
			row.append([pt, nrm, Color(sh * 1.03, sh, sh * 0.95)])
		grid.append(row)
	for iv in NV:
		for iu in NU:
			var a0: Array = grid[iv][iu]; var b0: Array = grid[iv + 1 - 1][iu + 1]
			var a1: Array = grid[iv + 1][iu]; var b1: Array = grid[iv + 1][iu + 1]
			if (a0[0] as Vector3).distance_squared_to(a1[0] as Vector3) < 0.0000012: continue
			_tri_out(st, a0, b0, b1)
			_tri_out(st, a0, b1, a1)

## Long wavy sun-bleached surfer hair: parted scalp, face-framing side curtains, and full wrap-around wavy mane.
func _add_long_hair() -> void:
	is_pony = false
	var att := BoneAttachment3D.new(); att.bone_name = "Head"; sk.add_child(att); head_nodes.append(att)
	var st_head := SurfaceTool.new(); st_head.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_scalp(st_head, -0.022, 1.028)
	# Airy parted curtain bangs & temple locks leaving center forehead & eyebrows open while framing the face
	for sg: float in [-1.0, 1.0]:
		var part_az: float = -0.22 + sg * 0.16
		_add_lock(st_head,
			_head_pt(0.26, part_az, 0.004),
			_head_pt(0.62, sg * 0.58, 0.012),
			_head_pt(1.08, sg * 1.02, 0.013),
			_head_pt(1.58, sg * 1.24, 0.014) + Vector3(sg * 0.006, -0.036, 0.006),
			0.030, 0.0065, _head_nrm(0.88, sg * 0.85), sg * 0.24, 0.24, 9)
		_add_lock(st_head,
			_head_pt(0.34, sg * 0.64, 0.004),
			_head_pt(0.82, sg * 1.12, 0.011),
			_head_pt(1.34, sg * 1.36, 0.012),
			_head_pt(1.76, sg * 1.48, 0.015) + Vector3(sg * 0.010, -0.072, 0.004),
			0.028, 0.0065, _head_nrm(1.10, sg * 1.28), -sg * 0.18, 0.26, 9)
	var cap := MeshInstance3D.new(); cap.mesh = st_head.commit(); cap.material_override = hair_mat
	att.add_child(cap)

	hair_tail = Node3D.new(); hair_tail.position = Vector3(0.0, 0.136, -0.036 if not female else -0.042); att.add_child(hair_tail)
	var st_tail := SurfaceTool.new(); st_tail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rx_b := 0.092 if female else 0.085
	var rz_b := 0.074 if female else 0.070
	for tier in 2:
		var n_locks := 13 if tier == 0 else 11
		for k in n_locks:
			var u := (float(k) / float(n_locks - 1)) * 2.0 - 1.0
			var a := u * 1.48 # wraps 170 deg around back AND sides right up to both ears
			var side_k := absf(u)
			var L := (0.28 if female else 0.26) - 0.025 * side_k + 0.032 * sin(float(k) * 2.1 + float(tier) * 1.5) + (0.018 if tier == 1 else 0.0)
			var wave_s := 0.016 * (1.0 if (k + tier) % 2 == 0 else -1.0)
			var r_out := 0.008 * float(tier)
			var sx := sin(a); var cz := cos(a)
			var p0 := Vector3(sx * (rx_b + r_out * 0.4), 0.022 - side_k * 0.014, -cz * rz_b)
			var p1 := Vector3(sx * (rx_b + 0.014 + r_out) + wave_s * 0.4, -L * 0.30, -cz * (rz_b + 0.014 + r_out) + side_k * 0.014)
			var p2 := Vector3(sx * (rx_b + 0.022 + r_out) - wave_s * 0.9, -L * 0.66, -cz * (rz_b + 0.012 + r_out) + side_k * 0.020)
			var p3 := Vector3(sx * (rx_b + 0.016 + r_out) + wave_s * 0.6, -L, -cz * (rz_b + 0.004) + side_k * 0.022)
			var out_n := Vector3(sx, 0.14, -cz).normalized()
			_add_lock(st_tail, p0, p1, p2, p3, 0.029 if tier == 0 else 0.023, 0.0085 if tier == 0 else 0.0068, out_n, u * 0.32, 0.18 if tier == 0 else 0.32, 9)
	var tail_mi := MeshInstance3D.new(); tail_mi.mesh = st_tail.commit(); tail_mi.material_override = hair_mat
	hair_tail.add_child(tail_mi)

## Textured tousled short surfer cut (male) or swept-back wavy surfer ponytail (female).
func _add_short_hair() -> void:
	var att := BoneAttachment3D.new(); att.bone_name = "Head"; sk.add_child(att); head_nodes.append(att)
	var st_head := SurfaceTool.new(); st_head.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_scalp(st_head, -0.024 if not female else -0.012, 1.026)
	if female:
		is_pony = true
		for sg: float in [-1.0, 1.0]:
			# Soft parted temple sweep + delicate face-framing sideburn wisp (forehead & brows open)
			_add_lock(st_head,
				_head_pt(0.26, sg * 0.20, 0.003),
				_head_pt(0.58, sg * 0.68, 0.008),
				_head_pt(0.98, sg * 1.18, 0.007),
				_head_pt(1.28, sg * 1.66, 0.004),
				0.027, 0.0052, _head_nrm(0.78, sg * 0.92), sg * 0.18, 0.18, 8)
			_add_lock(st_head,
				_head_pt(0.68, sg * 0.96, 0.004),
				_head_pt(1.06, sg * 1.14, 0.006),
				_head_pt(1.42, sg * 1.22, 0.007),
				_head_pt(1.70, sg * 1.26, 0.008) + Vector3(0.0, -0.016, 0.005),
				0.015, 0.0038, _head_nrm(1.20, sg * 1.18), sg * 0.15, 0.24, 7)
		var cap_f := MeshInstance3D.new(); cap_f.mesh = st_head.commit(); cap_f.material_override = hair_mat
		att.add_child(cap_f)
		hair_tail = Node3D.new(); hair_tail.position = Vector3(0.0, 0.152, -0.110); att.add_child(hair_tail)
		var tie := MeshInstance3D.new(); var tm := TorusMesh.new()
		tm.inner_radius = 0.011; tm.outer_radius = 0.024; tm.rings = 16; tm.ring_segments = 10; tie.mesh = tm
		tie.material_override = tie_mat; tie.rotation.x = 1.22; hair_tail.add_child(tie)
		var st_pony := SurfaceTool.new(); st_pony.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 11:
			var ang := TAU * float(k) / 11.0
			var rad := 0.013 if k < 8 else 0.005
			var L := 0.24 + 0.024 * sin(float(k) * 1.9)
			var cs := cos(ang); var sn := sin(ang)
			var p0 := Vector3(cs * rad, sn * rad * 0.8, -0.004)
			var p1 := Vector3(cs * (rad + 0.015), 0.024 + sn * 0.014, -0.062)
			var p2 := Vector3(cs * 0.024 + 0.009 * sin(float(k)), -L * 0.52, -0.106)
			var p3 := Vector3(cs * 0.012 - 0.007 * cos(float(k)), -L, -0.088)
			var out_n := Vector3(cs * 0.7, 0.45 + sn * 0.45, -0.5).normalized()
			_add_lock(st_pony, p0, p1, p2, p3, 0.023, 0.0085, out_n, cs * 0.32, 0.28, 9)
		var pony_mi := MeshInstance3D.new(); pony_mi.mesh = st_pony.commit(); pony_mi.material_override = hair_mat
		hair_tail.add_child(pony_mi)
	else:
		is_pony = false
		# 7 tousled wind-swept surfer locks with airy crown lift, keeping eyebrows & forehead open
		for i in 7:
			var u := float(i) / 6.0 * 2.0 - 1.0
			var az0 := u * 0.55 - 0.18
			var az1 := u * 0.68 + 0.26
			var tip_phi := 0.98 - 0.08 * absf(u) + 0.06 * sin(float(i) * 2.3)
			var lift_m := 0.016 + 0.005 * cos(float(i) * 1.7)
			_add_lock(st_head,
				_head_pt(0.20 + 0.06 * absf(u), az0, 0.004),
				_head_pt(0.50, lerpf(az0, az1, 0.45), lift_m),
				_head_pt(0.78, lerpf(az0, az1, 0.82), lift_m * 0.92),
				_head_pt(tip_phi, az1, 0.011),
				0.026, 0.0072, _head_nrm(0.65, az1), 0.28, 0.26, 8)
		# 5 textured top-crown tousled surfer tufts for natural 3D silhouette
		for i in 5:
			var u := float(i) / 4.0 * 2.0 - 1.0
			var azc := u * 1.15 + 0.20
			_add_lock(st_head,
				_head_pt(0.10, azc - 0.35, 0.004),
				_head_pt(0.32, azc, 0.018),
				_head_pt(0.58, azc + 0.22, 0.016),
				_head_pt(0.82, azc + 0.34, 0.010),
				0.025, 0.0068, _head_nrm(0.45, azc), 0.30, 0.28, 7)
		# 14 textured temple, sideburn, and surfer-nape locks around the sides & back
		for i in 14:
			var az := lerpf(-2.80, 2.80, float(i) / 13.0)
			if absf(az) < 0.68: continue
			var is_back := absf(az) > 1.85
			var is_ear := absf(absf(az) - 1.52) < 0.32
			var end_phi := 2.28 if is_back else (1.30 if is_ear else 1.52)
			var flare := 0.013 if is_back else 0.009
			_add_lock(st_head,
				_head_pt(0.36, az * 0.92, 0.004),
				_head_pt(0.82, az, 0.012),
				_head_pt(lerpf(0.82, end_phi, 0.58), az + 0.08 * signf(az), 0.012),
				_head_pt(end_phi, az + 0.14 * signf(az), flare),
				0.025, 0.0062, _head_nrm(1.10, az), signf(az) * 0.22, 0.22, 7)
		var cap_m := MeshInstance3D.new(); cap_m.mesh = st_head.commit(); cap_m.material_override = hair_mat
		att.add_child(cap_m)

func _g(name: String) -> Transform3D: return rest[B[name]]

static func _aim(b: Basis, to: Vector3) -> Basis:
	var y := b.y.normalized(); var t := to.normalized()
	if y.dot(t) > 0.99999: return b
	if y.dot(t) < -0.99999: return Basis(b.x.normalized(), PI) * b
	return Basis(Quaternion(y, t)) * b

## two-bone IK: returns [mid joint, end joint]
static func _ik(a: Vector3, target: Vector3, pole: Vector3, l1: float, l2: float) -> Array:
	var d := target - a; var L := clampf(d.length(), 0.05, l1 + l2 - 0.001); var dir := d.normalized()
	var ca := clampf((l1 * l1 + L * L - l2 * l2) / (2.0 * l1 * L), -1.0, 1.0)
	var along := l1 * ca; var hgt := sqrt(maxf(0.0, l1 * l1 - along * along))
	var p := pole - a; var perp := p - dir * p.dot(dir)
	perp = perp.normalized() if perp.length() > 0.0001 else dir.cross(Vector3.RIGHT).normalized()
	return [a + dir * along + perp * hgt, a + dir * L]

## J: world joints from Surfer.pose; f along the board, up, ch = chest direction; G = surfer scale
func apply(J: Dictionary, f: Vector3, up0: Vector3, ch0: Vector3, G: float, pad := 0.0, nb := Vector3.UP, tt := 0.0, lift := 0.0, claim := 0.0) -> void:
	if hair_tail:
		# ponytail kicks out more dynamically; loose long surfer hair drapes over shoulders & sways
		var kick := (0.14 + 0.26 * (1.0 - pad)) if is_pony else (0.05 + 0.11 * (1.0 - pad))
		hair_tail.rotation = Vector3(kick + 0.22 * minf(lift, 1.0) + 0.05 * sin(tt * 3.1), 0.10 * sin(tt * 2.3), 0.05 * sin(tt * 1.7))
	var s := G * 1.03
	# lying on the board: the body's up runs along the board and the chest faces the board
	var up := (up0 * (1.0 - pad) + f * pad).normalized()
	var ch := ch0 * (1.0 - pad) - nb * pad; ch = (ch - up * ch.dot(up)).normalized()
	var left := up.cross(ch).normalized()
	var R := Basis(left, up, ch)
	var P0 := _g("pelvis").origin
	transform = Transform3D(R * Basis.from_scale(Vector3.ONE * s), J.Hm - R * (P0 * s))
	var inv := transform.affine_inverse()
	var T := func(k: String) -> Vector3: return inv * (J[k] as Vector3)
	var front_left := left.dot(f) > 0.0
	sk.reset_bone_poses()
	var glob := {}
	glob[B.root] = rest[B.root]; glob[B.pelvis] = rest[B.pelvis]
	# legs
	for side in ["l", "r"]:
		var is_front: bool = (side == "l") == front_left
		var th: int = B["thigh_" + side]; var ca: int = B["calf_" + side]; var fo: int = B["foot_" + side]
		var hip: Vector3 = rest[th].origin
		var l1: float = (rest[ca].origin - hip).length(); var l2: float = (rest[fo].origin - rest[ca].origin).length()
		var foot_t: Vector3 = T.call("Ff" if is_front else "Fb") + Vector3(0, 0.09 * (1.0 - pad), 0)
		var pole: Vector3 = T.call("Kf" if is_front else "Kb") + Vector3(0, 0, 0.15 - 0.3 * pad)
		var r := _ik(hip, foot_t, pole, l1, l2)
		var bt := _aim(rest[th].basis, r[0] - hip)
		glob[th] = Transform3D(bt, hip)
		var carry: Basis = bt * rest[th].basis.inverse()
		var bc := _aim(carry * rest[ca].basis, r[1] - r[0])
		glob[ca] = Transform3D(bc, r[0])
		glob[fo] = Transform3D(rest[fo].basis, r[1])
	# upper body: bend the spine rigidly towards the chest target
	var pivot: Vector3 = rest[B.spine_01].origin
	var rest_dir: Vector3 = (rest[B.neck_01].origin - pivot).normalized()
	var want_dir: Vector3 = (T.call("Sm") - pivot).normalized()
	var q := Basis(Quaternion(rest_dir, want_dir)) if rest_dir.dot(want_dir) < 0.99999 else Basis.IDENTITY
	var rig := Transform3D(Basis.IDENTITY, pivot) * Transform3D(q, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot)
	for nm in ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r"]:
		glob[B[nm]] = rig * rest[B[nm]]
	# head looks a little towards where the board goes
	var hd: int = B.Head
	glob[hd] = Transform3D(_aim(glob[hd].basis, (T.call("Hd") - T.call("Nk")).normalized()), glob[hd].origin)
	# arms (with relaxed wrist cant & finger curl, plus victory fist-pump on wave completion)
	for side in ["l", "r"]:
		var is_front: bool = (side == "l") == front_left
		var ua: int = B["upperarm_" + side]; var la: int = B["lowerarm_" + side]; var ha: int = B["hand_" + side]
		var sh: Vector3 = (rig * rest[ua]).origin
		var l1: float = (rest[la].origin - rest[ua].origin).length(); var l2: float = (rest[ha].origin - rest[la].origin).length()
		var r := _ik(sh, T.call("Wf" if is_front else "Wb"), T.call("Ef" if is_front else "Eb"), l1, l2)
		var bu := _aim(q * rest[ua].basis, r[0] - sh)
		glob[ua] = Transform3D(bu, sh)
		var carry: Basis = bu * rest[ua].basis.inverse()
		var bl := _aim(carry * rest[la].basis, r[1] - r[0])
		glob[la] = Transform3D(bl, r[0])
		var h_ph := tt * 2.2 + (0.0 if is_front else 1.8)
		var wrist_rot := Basis(Vector3.RIGHT, lerpf(0.04 + 0.06 * sin(h_ph), 0.02, pad)) * Basis(Vector3.UP, ((0.06 if side == "l" else -0.06) + 0.07 * cos(h_ph * 0.85)) * (1.0 - pad))
		glob[ha] = Transform3D(bl * rest[la].basis.inverse() * rest[ha].basis * wrist_rot, r[1])
		var fist := claim * (1.0 if is_front else 0.15)
		var f_wave := 0.04 * sin(h_ph * 1.15) * (1.0 - pad)
		var c1 := lerpf(0.14, 0.12, pad) + f_wave + fist * 0.84
		var c2 := lerpf(0.20, 0.16, pad) + f_wave * 1.2 + fist * 0.92
		var c3 := lerpf(0.14, 0.10, pad) + f_wave + fist * 0.72
		for fn in ["index", "middle", "ring", "pinky"]:
			var sp := 0.06 if fn == "pinky" else (0.03 if fn == "ring" else 0.0)
			for ji in 3:
				var jnm := "%s_0%d_%s" % [fn, ji + 1, side]
				if B.has(jnm):
					var bi: int = B[jnm]
					var ang: float = float([c1 + sp, c2 + sp, c3][ji])
					sk.set_bone_pose_rotation(bi, (restl[bi].basis * Basis(Vector3.RIGHT, ang)).get_rotation_quaternion())
		var t_ang := fist * 0.38
		var t_sgn := 1.0 if side == "l" else -1.0
		for ji in 3:
			var tnm := "thumb_0%d_%s" % [ji + 1, side]
			if B.has(tnm):
				var ti: int = B[tnm]
				var rot_b := Basis(Vector3.BACK, t_sgn * t_ang * (0.65 if ji == 0 else 0.45)) if t_ang > 0.01 else Basis.IDENTITY
				sk.set_bone_pose_rotation(ti, (restl[ti].basis * rot_b).get_rotation_quaternion())
	# write local poses, parents first (indices are already in that order)
	var ids := glob.keys(); ids.sort()
	for i in ids:
		var p := sk.get_bone_parent(i)
		var pg: Transform3D = glob[p] if glob.has(p) else (sk.get_bone_global_pose(p) if p >= 0 else Transform3D.IDENTITY)
		var loc: Transform3D = pg.affine_inverse() * glob[i]
		sk.set_bone_pose_rotation(i, loc.basis.get_rotation_quaternion())
		sk.set_bone_pose_position(i, loc.origin)

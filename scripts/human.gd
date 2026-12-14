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
var hair_tail: Node3D
var hair_mat: StandardMaterial3D
var hair_tip_mat: StandardMaterial3D
var jersey_mat: StandardMaterial3D
var stripe_mat: StandardMaterial3D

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
	jersey_mat = StandardMaterial3D.new(); jersey_mat.albedo_color = Color("#ff5a3c"); jersey_mat.roughness = 0.72; jersey_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	stripe_mat = StandardMaterial3D.new(); stripe_mat.albedo_color = Color("#f4faf9"); stripe_mat.roughness = 0.72; stripe_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Eyebrows" or mi.name == "Face":
			(mi as MeshInstance3D).material_override = hair_mat
	if long_hair: _add_long_hair()
	else: _add_short_hair()
	_add_jersey()

func set_style(top_col: Color, hair_col: Color) -> void:
	jersey_mat.albedo_color = top_col
	stripe_mat.albedo_color = Color("#102530") if top_col.get_luminance() > 0.62 else Color("#f4faf9")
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
	var att := BoneAttachment3D.new(); att.bone_name = "Head"; sk.add_child(att)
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
	var att := BoneAttachment3D.new(); att.bone_name = "Head"; sk.add_child(att)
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
		tie.material_override = jersey_mat; tie.rotation.x = 1.22; hair_tail.add_child(tie)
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

## WSL-style competition lycra singlet contoured to the bind-pose torso on spine_02
func _add_jersey() -> void:
	var att := BoneAttachment3D.new(); att.bone_name = "spine_02"; sk.add_child(att)
	var inv_sp: Transform3D = rest[B.spine_02].affine_inverse()
	# y rings in skeleton bind space: [y, rx, z_back, z_front] — superellipse contour clears lateral chest mounds
	var prof := (
		[[1.06, 0.166, -0.126, 0.104], [1.13, 0.138, -0.092, 0.112], [1.20, 0.136, -0.096, 0.126],
		[1.25, 0.154, -0.114, 0.148], [1.30, 0.174, -0.130, 0.170], [1.35, 0.198, -0.142, 0.168], [1.395, 0.176, -0.142, 0.148]]
		if female else
		[[1.06, 0.166, -0.148, 0.116], [1.13, 0.160, -0.116, 0.118], [1.20, 0.150, -0.122, 0.122],
		[1.25, 0.172, -0.146, 0.132], [1.30, 0.200, -0.166, 0.138], [1.35, 0.206, -0.172, 0.136], [1.395, 0.180, -0.168, 0.128]]
	)
	var NA := 24
	var ring_pt := func(ri: int, ai: int) -> Array:
		var r: Array = prof[ri]
		var y: float = r[0]; var rx: float = r[1]; var zb: float = r[2]; var zf: float = r[3]
		var cz := (zb + zf) * 0.5; var rz := (zf - zb) * 0.5
		var a := TAU * float(ai % NA) / float(NA)
		var ca := cos(a); var sa := sin(a)
		var ex := 0.74 if (sa > 0.0 and ri >= 3) else 0.90
		var sx := signf(ca) * pow(absf(ca), ex)
		var sz := signf(sa) * pow(absf(sa), ex)
		var p_sk := Vector3(sx * rx, y, cz + sz * rz)
		var n_sk := Vector3(ca / maxf(rx, 0.01), 0.0, sa / maxf(rz, 0.01)).normalized()
		return [inv_sp * p_sk, (inv_sp.basis * n_sk).normalized()]

	var m := ArrayMesh.new()
	for pass_idx in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ri in prof.size() - 1:
			var is_stripe := ri == 3
			if (pass_idx == 1) != is_stripe: continue
			for ai in NA:
				var q0: Array = ring_pt.call(ri, ai); var q1: Array = ring_pt.call(ri + 1, ai)
				var q2: Array = ring_pt.call(ri + 1, ai + 1); var q3: Array = ring_pt.call(ri, ai + 1)
				for q in [q0, q1, q2, q0, q2, q3]:
					st.set_normal(q[1]); st.add_vertex(q[0])
		if pass_idx == 0:
			# shoulder straps from upper chest over the clavicles
			var sy := 1.448 if female else 1.468
			var sx := 0.098 if female else 0.112
			var szf := 0.144 if female else 0.124
			var szb := -0.138 if female else -0.156
			for sg in [-1.0, 1.0]:
				var pts := [
					inv_sp * Vector3(sg * (sx - 0.028), 1.392, szf), inv_sp * Vector3(sg * (sx + 0.028), 1.392, szf - 0.006),
					inv_sp * Vector3(sg * (sx + 0.026), sy, -0.024), inv_sp * Vector3(sg * (sx - 0.026), sy, -0.024),
					inv_sp * Vector3(sg * (sx + 0.028), 1.392, szb), inv_sp * Vector3(sg * (sx - 0.028), 1.392, szb)]
				var up_n := (inv_sp.basis * Vector3(0, 1, 0)).normalized()
				for idx in [0, 1, 2, 0, 2, 3, 3, 2, 4, 3, 4, 5]:
					st.set_normal(up_n); st.add_vertex(pts[idx])
		st.commit(m)
	var jmi := MeshInstance3D.new(); jmi.mesh = m
	jmi.set_surface_override_material(0, jersey_mat)
	jmi.set_surface_override_material(1, stripe_mat)
	att.add_child(jmi)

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
func apply(J: Dictionary, f: Vector3, up0: Vector3, ch0: Vector3, G: float, pad := 0.0, nb := Vector3.UP, tt := 0.0, lift := 0.0) -> void:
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
	# arms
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
		glob[ha] = Transform3D(bl * rest[la].basis.inverse() * rest[ha].basis, r[1])
	# write local poses, parents first (indices are already in that order)
	var ids := glob.keys(); ids.sort()
	for i in ids:
		var p := sk.get_bone_parent(i)
		var pg: Transform3D = glob[p] if glob.has(p) else (sk.get_bone_global_pose(p) if p >= 0 else Transform3D.IDENTITY)
		var loc: Transform3D = pg.affine_inverse() * glob[i]
		sk.set_bone_pose_rotation(i, loc.basis.get_rotation_quaternion())
		sk.set_bone_pose_position(i, loc.origin)

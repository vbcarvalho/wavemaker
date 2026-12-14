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
	hair_mat = StandardMaterial3D.new(); hair_mat.albedo_color = Color("#6b4a2b"); hair_mat.roughness = 0.85
	hair_tip_mat = StandardMaterial3D.new(); hair_tip_mat.albedo_color = Color("#b08a55"); hair_tip_mat.roughness = 0.85
	jersey_mat = StandardMaterial3D.new(); jersey_mat.albedo_color = Color("#ff5a3c"); jersey_mat.roughness = 0.72; jersey_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	stripe_mat = StandardMaterial3D.new(); stripe_mat.albedo_color = Color("#f4faf9"); stripe_mat.roughness = 0.72; stripe_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Eyebrows":
			(mi as MeshInstance3D).material_override = hair_mat
	if long_hair: _add_long_hair()
	else: _add_short_hair()
	_add_jersey()

func set_style(top_col: Color, hair_col: Color) -> void:
	jersey_mat.albedo_color = top_col
	stripe_mat.albedo_color = Color("#102530") if top_col.get_luminance() > 0.62 else Color("#f4faf9")
	hair_mat.albedo_color = hair_col
	hair_tip_mat.albedo_color = hair_col.lightened(0.28)

## long sun-bleached hair: a cap over the skull and locks that fall down the back and flow with speed
func _add_long_hair() -> void:
	var att := BoneAttachment3D.new(); att.bone_name = "Head"; sk.add_child(att)
	var cap := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.104; sm.height = 0.208; cap.mesh = sm
	cap.material_override = hair_mat; cap.position = Vector3(0, 0.13, -0.03); cap.scale = Vector3(1.0, 0.92, 1.1); att.add_child(cap)
	hair_tail = Node3D.new(); hair_tail.position = Vector3(0, 0.15, -0.085); att.add_child(hair_tail)
	# flat strands fanned around the back of the head, down to the shoulder blades
	for k in 11:
		var lock := MeshInstance3D.new(); var bm := BoxMesh.new()
		var L := 0.3 + 0.05 * float(k % 3); bm.size = Vector3(0.05, L, 0.014); lock.mesh = bm
		lock.material_override = hair_mat if k % 3 != 1 else hair_tip_mat
		var a := (float(k) - 5.0) * 0.28
		lock.position = Vector3(sin(a) * 0.1, -L * 0.5, -cos(a) * 0.03 + 0.03); lock.rotation = Vector3(0, a * 0.9, -a * 0.12)
		hair_tail.add_child(lock)

## cropped surfer hair (with a sporty ponytail for female surfers) so rivals look distinct
func _add_short_hair() -> void:
	var att := BoneAttachment3D.new(); att.bone_name = "Head"; sk.add_child(att)
	var cap := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.103; sm.height = 0.195; cap.mesh = sm
	cap.material_override = hair_mat; cap.position = Vector3(0, 0.132, -0.028); cap.scale = Vector3(1.0, 0.88, 1.08); att.add_child(cap)
	if female:
		hair_tail = Node3D.new(); hair_tail.position = Vector3(0, 0.13, -0.105); att.add_child(hair_tail)
		var pony := MeshInstance3D.new(); var pm := CylinderMesh.new()
		pm.top_radius = 0.036; pm.bottom_radius = 0.016; pm.height = 0.22; pm.radial_segments = 8; pony.mesh = pm
		pony.material_override = hair_tip_mat; pony.position = Vector3(0, -0.10, -0.02); pony.rotation.x = 0.25
		hair_tail.add_child(pony)

## WSL-style competition lycra singlet contoured to the bind-pose torso on spine_02
func _add_jersey() -> void:
	var att := BoneAttachment3D.new(); att.bone_name = "spine_02"; sk.add_child(att)
	var inv_sp: Transform3D = rest[B.spine_02].affine_inverse()
	# y rings in skeleton bind space: [y, rx, z_back, z_front]
	var prof := (
		[[1.06, 0.168, -0.142, 0.098], [1.13, 0.148, -0.115, 0.112], [1.20, 0.134, -0.088, 0.120],
		[1.245, 0.162, -0.112, 0.140], [1.295, 0.194, -0.132, 0.150], [1.355, 0.194, -0.136, 0.136], [1.395, 0.166, -0.132, 0.112]]
		if female else
		[[1.06, 0.164, -0.144, 0.114], [1.13, 0.155, -0.134, 0.118], [1.20, 0.152, -0.130, 0.122],
		[1.245, 0.175, -0.148, 0.128], [1.295, 0.198, -0.164, 0.134], [1.355, 0.198, -0.168, 0.130], [1.395, 0.174, -0.162, 0.118]]
	)
	var NA := 20
	var ring_pt := func(ri: int, ai: int) -> Array:
		var r: Array = prof[ri]
		var y: float = r[0]; var rx: float = r[1]; var zb: float = r[2]; var zf: float = r[3]
		var cz := (zb + zf) * 0.5; var rz := (zf - zb) * 0.5
		var a := TAU * float(ai % NA) / float(NA)
		var p_sk := Vector3(cos(a) * rx, y, cz + sin(a) * rz)
		var n_sk := Vector3(cos(a) / maxf(rx, 0.01), 0.0, sin(a) / maxf(rz, 0.01)).normalized()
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
			var sy := 1.445 if female else 1.468
			var sx := 0.098 if female else 0.112
			for sg in [-1.0, 1.0]:
				var pts := [
					inv_sp * Vector3(sg * (sx - 0.028), 1.385, 0.108), inv_sp * Vector3(sg * (sx + 0.028), 1.385, 0.102),
					inv_sp * Vector3(sg * (sx + 0.026), sy, -0.028), inv_sp * Vector3(sg * (sx - 0.026), sy, -0.028),
					inv_sp * Vector3(sg * (sx + 0.028), 1.385, -0.148), inv_sp * Vector3(sg * (sx - 0.028), 1.385, -0.148)]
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
		# the hair streams back with speed and sways
		hair_tail.rotation = Vector3(0.12 + 0.3 * (1.0 - pad) + 0.25 * minf(lift, 1.0) + 0.06 * sin(tt * 3.1), 0.12 * sin(tt * 2.3), 0.06 * sin(tt * 1.7))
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

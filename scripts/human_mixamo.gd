class_name HumanMixamo
extends Node3D
## Mixamo humanoid surfers powered by Godot AnimationPlayer + AnimationTree (real motion-capture
## clips blended dynamically), converted into barefoot / neoprene-wetsuit / boardshorts surfers.

const MODELS := {
	"remy": "res://assets/mixamo/remy.glb",
	"bryce": "res://assets/mixamo/bryce.glb",
	"sophie": "res://assets/mixamo/sophie.glb",
	"kate": "res://assets/mixamo/kate.glb",
	"adam": "res://assets/mixamo/adam.glb",
}
const SKIN_TONES := {
	"remy": Color("#d6a382"),
	"bryce": Color("#d29b79"),
	"sophie": Color("#cfa082"),
	"kate": Color("#cfa082"),
	"adam": Color("#c89574"),
}
const ANIMS_PATH := "res://assets/mixamo/anims.res"
const TARGET_H := 1.76

static var _base_lib: AnimationLibrary
static var _scenes := {}
static var _scaled_libs := {}
static var _surf_shader: Shader
static var _tight_meshes := {}

var char_id := "remy"
var pivot: Node3D
var model: Node3D
var sk: Skeleton3D
var ap: AnimationPlayer
var at: AnimationTree

var B := {}
var cloth_mats: Array[ShaderMaterial] = []
var hair_mats: Array[BaseMaterial3D] = []
var skin_mats: Array[BaseMaterial3D] = []
var foot_mats: Array[StandardMaterial3D] = []
var head_meshes: Array[MeshInstance3D] = []
var base_colors := {} # mat -> Color

var model_scale := 1.0
var last_tt := -1.0
var cur_state := ""
var first_person := 0

static func _get_surf_shader() -> Shader:
	if _surf_shader == null:
		_surf_shader = Shader.new()
		_surf_shader.code = """shader_type spatial;
uniform vec3 accent : source_color = vec3(1.0, 0.35, 0.24);
uniform vec3 neo_col : source_color = vec3(0.08, 0.11, 0.14);
uniform vec3 trim_col : source_color = vec3(0.95, 0.98, 0.98);
uniform vec3 tube_tint : source_color = vec3(0.22, 0.88, 0.80);
uniform float tube_sh = 0.0;
uniform float ms = 1.0;
uniform float mode = 0.0; // 0 = full/top neoprene wetsuit, 1 = surf rashguard top, 2 = boardshorts
varying highp vec3 mp;
varying vec3 mn;

void vertex() {
	mp = VERTEX * ms;
	mn = NORMAL;
}

void fragment() {
	// Subtle neoprene / lycra micro-knit weave texture
	highp float knit = sin(mp.x * 240.0) * sin(mp.y * 240.0) * 0.018;
	vec3 col = neo_col + vec3(knit);
	float is_accent = 0.0;

	if (mode > 1.5) {
		// Boardshorts: vibrant surf color with contrast waistband, side surf stripe & bottom thigh trim
		col = accent + vec3(knit * 0.8);
		float hem_y = 0.565 + 0.018 * clamp(abs(mp.x) / 0.17, 0.0, 1.0);
		float hem = smoothstep(hem_y - 0.008, hem_y + 0.006, mp.y) * (1.0 - smoothstep(hem_y + 0.028, hem_y + 0.036, mp.y));
		float waist = smoothstep(0.915, 0.928, mp.y) * (1.0 - smoothstep(0.975, 0.990, mp.y));
		float side = (1.0 - smoothstep(0.012, 0.024, abs(mp.z))) * step(0.11, abs(mp.x)) * step(hem_y, mp.y) * step(mp.y, 0.94);
		float pat = clamp(max(waist, max(hem, side * 0.88)), 0.0, 1.0);
		col = mix(col, trim_col, pat);
	} else if (mode > 0.5) {
		// Fitted surf rashguard / Lycra top: charcoal or bright accent torso + raglan shoulder sleeves
		float sleeve = smoothstep(0.17, 0.23, abs(mp.x));
		float collar = smoothstep(1.44, 1.47, mp.y) * (1.0 - smoothstep(1.49, 1.51, mp.y));
		float seam = (1.0 - smoothstep(0.008, 0.015, abs(abs(mp.x) - 0.175))) * step(1.24, mp.y);
		float side_p = (1.0 - smoothstep(0.014, 0.028, abs(mp.z))) * step(0.12, abs(mp.x)) * step(mp.y, 1.38);
		col = mix(neo_col * 1.15, accent, clamp(max(sleeve * 0.88, side_p * 0.90), 0.0, 1.0));
		col = mix(col, trim_col, clamp(max(seam * 0.85, collar * 0.80), 0.0, 1.0));
	} else {
		// Full or shorty neoprene wetsuit: matte dark rubber + sporty shoulder/side stripes + collar & knee pads
		float sleeve_k = smoothstep(0.18, 0.25, abs(mp.x)) * step(1.26, mp.y);
		float shoulder = (1.0 - smoothstep(0.015, 0.032, abs(mp.z))) * step(0.12, abs(mp.x)) * step(1.02, mp.y);
		float chest_v = (1.0 - smoothstep(0.010, 0.018, abs(mp.y - (1.28 + abs(mp.x) * 0.65)))) * step(-0.02, mp.z);
		float side_leg = (1.0 - smoothstep(0.012, 0.026, abs(mp.z))) * step(0.12, abs(mp.x)) * step(0.40, mp.y) * (1.0 - step(0.95, mp.y));
		float knee_pad = smoothstep(0.32, 0.36, mp.y) * (1.0 - smoothstep(0.47, 0.50, mp.y)) * smoothstep(0.01, 0.04, mp.z);
		is_accent = clamp(max(sleeve_k * 0.82, max(shoulder, side_leg * 0.85)), 0.0, 1.0);
		col = mix(col, accent, is_accent);
		col = mix(col, trim_col, clamp(chest_v * 0.65, 0.0, 1.0));
		col = mix(col, neo_col * 0.72, knee_pad * 0.80);
	}

	if (tube_sh > 0.01) {
		col = mix(col, col * mix(vec3(0.56, 0.80, 0.84), tube_tint * 0.96 + vec3(0.18), 0.45), tube_sh * 0.56);
	}
	ALBEDO = col;
	ROUGHNESS = mode > 1.5 ? 0.62 : 0.66;
	SPECULAR = mode > 1.5 ? 0.34 : 0.30;
	RIM = 0.16 + 0.22 * tube_sh;
	RIM_TINT = 0.32;
	METALLIC = 0.0;
}"""
	return _surf_shader

static func _get_tight_mesh(orig: Mesh, key: String, cid: String, ms: float) -> Mesh:
	if _tight_meshes.has(key):
		return _tight_meshes[key]
	if not (orig is ArrayMesh):
		return orig
	var am := orig as ArrayMesh
	var arr := am.surface_get_arrays(0)
	if arr.is_empty():
		return orig
	var verts := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var nv := verts.size()
	var changed := false
	for i in nv:
		var v := verts[i]
		var mv := v * ms
		if cid == "remy" and "Bottom" in key:
			# Trim Remy's baggy cargo pockets smoothly into straight boardshorts cut
			var rx := absf(mv.x)
			if rx > 0.175 and mv.y < 0.90:
				v.x = signf(v.x) * lerpf(absf(v.x), 0.165 / ms, smoothstep(0.175, 0.24, rx))
				changed = true
		elif cid == "sophie" and "Cloth" in key:
			# Pull in Sophie's bloused sweater overhang cleanly around waist into a fitted springsuit
			if mv.y > 0.86 and mv.y < 1.12:
				var wk := sin(PI * clampf((mv.y - 0.86) / 0.26, 0.0, 1.0))
				v.x *= 1.0 - 0.14 * wk
				v.z = lerpf(v.z, -0.01 / ms + (v.z + 0.01 / ms) * 0.82, wk)
				changed = true
		elif cid == "adam":
			# Flatten Adam's hoodie collar/pouch & baggy sweatpants slightly into a tight 4/3mm wetsuit
			if "Hoodie" in key:
				if mv.y > 1.44 and mv.z < -0.04:
					v.z = lerpf(v.z, -0.05 / ms, smoothstep(-0.04, -0.14, mv.z) * 0.72)
					changed = true
				elif mv.y < 1.18:
					var hk := 1.0 - smoothstep(1.00, 1.18, mv.y)
					v.x *= 1.0 - 0.11 * hk
					v.z *= 1.0 - 0.13 * hk
					changed = true
			elif "Pants" in key and mv.y < 0.88:
				var pk := smoothstep(0.15, 0.55, mv.y)
				v.x = signf(v.x) * lerpf(absf(v.x), 0.095 / ms + maxf(0.0, absf(mv.x) - 0.095) * 0.65, 0.45 * pk)
				v.z *= 1.0 - 0.12 * pk
				changed = true
		verts[i] = v
	if not changed:
		_tight_meshes[key] = orig
		return orig
	var out_arr := []; out_arr.resize(Mesh.ARRAY_MAX)
	for sl in Mesh.ARRAY_MAX:
		if sl < arr.size() and arr[sl] != null:
			out_arr[sl] = arr[sl]
	out_arr[Mesh.ARRAY_VERTEX] = verts
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones.size() == nv * 8 else 0
	var nm := ArrayMesh.new()
	nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr, [], {}, flags)
	nm.surface_set_material(0, am.surface_get_material(0))
	_tight_meshes[key] = nm
	return nm

static func _get_lib_for(key: String, hip_scale: float) -> AnimationLibrary:
	if _base_lib == null:
		_base_lib = ResourceLoader.load(ANIMS_PATH) as AnimationLibrary
	if _scaled_libs.has(key):
		return _scaled_libs[key]
	var lib := AnimationLibrary.new()
	for ak: StringName in _base_lib.get_animation_list():
		var anim := (_base_lib.get_animation(ak) as Animation).duplicate(true) as Animation
		for ti in anim.get_track_count():
			var tp := str(anim.track_get_path(ti))
			if anim.track_get_type(ti) == Animation.TYPE_POSITION_3D and tp.ends_with(":mixamorig_Hips"):
				var k0_y: float = float((anim.track_get_key_value(ti, 0) as Vector3).y)
				for ki in anim.track_get_key_count(ti):
					var kv: Vector3 = anim.track_get_key_value(ti, ki)
					if ak == &"fall":
						kv.y -= (k0_y - 0.95)
					anim.track_set_key_value(ti, ki, kv * hip_scale)
		lib.add_animation(ak, anim)
	_scaled_libs[key] = lib
	return lib

func _init(cid := "remy") -> void:
	char_id = cid if MODELS.has(cid) else "remy"
	if not _scenes.has(char_id):
		_scenes[char_id] = ResourceLoader.load(MODELS[char_id]) as PackedScene
	var sc: PackedScene = _scenes[char_id]
	pivot = Node3D.new()
	add_child(pivot)
	model = sc.instantiate()
	pivot.add_child(model)
	sk = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for bi in sk.get_bone_count():
		B[sk.get_bone_name(bi)] = bi

	var head_i: int = B.get("mixamorig_HeadTop_End", B.get("mixamorig_Head", -1))
	var hips_i: int = B.get("mixamorig_Hips", 0)
	var head_y := sk.get_bone_global_rest(head_i).origin.y if head_i >= 0 else 1.76
	var hips_y := sk.get_bone_global_rest(hips_i).origin.y
	model_scale = TARGET_H / maxf(head_y, 0.5)
	pivot.scale = Vector3.ONE
	var hip_scale := maxf(hips_y, 0.3) / 0.97

	_setup_surf_gear()

	ap = AnimationPlayer.new()
	pivot.add_child(ap)
	ap.root_node = ap.get_path_to(sk.get_parent())
	ap.add_animation_library("", _get_lib_for(char_id, hip_scale))

	var bt := AnimationNodeBlendTree.new()
	for ak: String in ["idle", "crouch", "swim", "jump", "victory", "fall"]:
		var nd := AnimationNodeAnimation.new()
		nd.animation = ak
		bt.add_node("a_" + ak, nd)
	var b_st := AnimationNodeBlend2.new()
	bt.add_node("stance", b_st)
	bt.connect_node("stance", 0, "a_idle")
	bt.connect_node("stance", 1, "a_crouch")

	var s_ts := AnimationNodeTimeScale.new()
	bt.add_node("swim_spd", s_ts)
	bt.connect_node("swim_spd", 0, "a_swim")

	var v_ts := AnimationNodeTimeScale.new()
	bt.add_node("vic_spd", v_ts)
	bt.connect_node("vic_spd", 0, "a_victory")

	var tr := AnimationNodeTransition.new()
	tr.xfade_time = 0.22
	tr.input_count = 5
	for i in 5:
		tr.set_input_name(i, ["ride", "swim", "air", "victory", "wipe"][i])
	bt.add_node("state", tr)
	bt.connect_node("state", 0, "stance")
	bt.connect_node("state", 1, "swim_spd")
	bt.connect_node("state", 2, "a_jump")
	bt.connect_node("state", 3, "vic_spd")
	bt.connect_node("state", 4, "a_fall")
	bt.connect_node("output", 0, "state")

	at = AnimationTree.new()
	pivot.add_child(at)
	at.tree_root = bt
	at.anim_player = at.get_path_to(ap)
	at.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	at.active = true
	cur_state = "ride"
	at.set("parameters/state/transition_request", "ride")
	at.set("parameters/stance/blend_amount", 0.25)
	at.set("parameters/swim_spd/scale", 1.0)
	at.set("parameters/vic_spd/scale", 2.35)
	at.advance(0.05)

func _add_surf_feet(is_bootie: bool) -> void:
	var fmat := StandardMaterial3D.new()
	if is_bootie:
		fmat.albedo_color = Color("#161d24"); fmat.roughness = 0.62; fmat.metallic_specular = 0.34
	else:
		fmat.albedo_color = SKIN_TONES.get(char_id, Color("#d09b78")); fmat.roughness = 0.60; fmat.metallic_specular = 0.42
	fmat.rim_enabled = true; fmat.rim = 0.18; fmat.rim_tint = 0.35
	foot_mats.append(fmat)

	for side: String in ["Left", "Right"]:
		var fi: int = B.get("mixamorig_%sFoot" % side, -1)
		var ti: int = B.get("mixamorig_%sToeBase" % side, -1)
		var ei: int = B.get("mixamorig_%sToe_End" % side, -1)
		if fi < 0 or ti < 0: continue
		var fg := sk.get_bone_global_rest(fi)
		var inv := fg.affine_inverse()
		var p_ank := fg.origin
		var p_toe := sk.get_bone_global_rest(ti).origin
		var p_end := sk.get_bone_global_rest(ei).origin if ei >= 0 else (p_toe + Vector3(0.0, 0.0, 0.08 / model_scale))
		var fwd_f := Vector3(p_end.x - p_ank.x, 0.0, p_end.z - p_ank.z).normalized()
		if fwd_f.length_squared() < 0.01: fwd_f = Vector3.BACK
		var right_f := fwd_f.cross(Vector3.UP).normalized()
		var sc := 1.0 / model_scale
		var sole_y := minf(p_toe.y, p_end.y) - 0.012 * sc
		var rad := (0.052 if is_bootie else 0.038) * sc
		var ank_y := p_ank.y + (0.035 * sc if is_bootie else -0.005 * sc)
		var heel_p := Vector3(p_ank.x, sole_y + rad * 0.58, p_ank.z) - fwd_f * (0.048 * sc)
		var ank_p := Vector3(p_ank.x, ank_y, p_ank.z)
		var mid_p := Vector3(lerpf(p_ank.x, p_toe.x, 0.52), sole_y + rad * 0.68, lerpf(p_ank.z, p_toe.z, 0.52))
		var ball_p := Vector3(p_toe.x, sole_y + rad * 0.50, p_toe.z)
		var tip_p := Vector3(p_end.x, sole_y + rad * 0.35, p_end.z) + fwd_f * (0.018 * sc)

		var slices := [
			[ank_p, rad * 0.92, rad * 0.95],
			[heel_p.lerp(ank_p, 0.5), rad * 1.02, rad * 1.15],
			[mid_p, rad * 1.05, rad * 0.85],
			[ball_p, rad * 1.12, rad * 0.52],
			[tip_p, rad * 0.72, rad * 0.30],
		]
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings := []
		for sl_i in slices.size():
			var sl: Array = slices[sl_i]
			var ctr: Vector3 = sl[0]; var rx: float = float(sl[1]); var ry: float = float(sl[2])
			var ring := []
			for k in 10:
				var a := TAU * float(k) / 10.0
				var up_k := sin(a) * ry
				var sd_k := cos(a) * rx
				var wpt := ctr + right_f * sd_k + Vector3.UP * (maxf(up_k, -ry * 0.62) if sl_i > 1 else up_k)
				ring.append(inv * wpt)
			rings.append(ring)
		for ri in rings.size() - 1:
			var r0: Array = rings[ri]; var r1: Array = rings[ri + 1]
			for k in 10:
				var kn := (k + 1) % 10
				st.add_vertex(r0[k]); st.add_vertex(r1[k]); st.add_vertex(r1[kn])
				st.add_vertex(r0[k]); st.add_vertex(r1[kn]); st.add_vertex(r0[kn])
		var tip_v: Vector3 = inv * (tip_p + fwd_f * (0.008 * sc))
		var rl: Array = rings[rings.size() - 1]
		for k in 10:
			var kn := (k + 1) % 10
			st.add_vertex(rl[k]); st.add_vertex(tip_v); st.add_vertex(rl[kn])
		st.generate_normals()
		var att := BoneAttachment3D.new(); att.bone_name = "mixamorig_%sFoot" % side; sk.add_child(att)
		var fmi := MeshInstance3D.new(); fmi.mesh = st.commit(); fmi.material_override = fmat
		att.add_child(fmi)

func _setup_surf_gear() -> void:
	var seen := {}
	var surf_sh := _get_surf_shader()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		var nm := m3.name
		if "Shoe" in nm or "Sneaker" in nm or "Sock" in nm or "Belt" in nm or "Tie" in nm:
			m3.visible = false
			continue
		if "Head" in nm or "Hair" in nm or "Eyelash" in nm or "Eye" in nm or "Beard" in nm:
			head_meshes.append(m3)

		var is_apparel := ("Top" in nm or "Shirt" in nm or "Cloth" in nm or "Hoodie" in nm or "Pant" in nm or "Bottom" in nm or "Short" in nm)
		if is_apparel:
			m3.mesh = _get_tight_mesh(m3.mesh, char_id + "_" + nm, char_id, model_scale)
			var sm := ShaderMaterial.new(); sm.shader = surf_sh
			var mode_v := 0.0
			if "Short" in nm or "Bottom" in nm: mode_v = 2.0
			elif "Shirt" in nm or "Top" in nm:
				mode_v = 0.0 if char_id == "kate" else 1.0
			sm.set_shader_parameter("ms", model_scale)
			sm.set_shader_parameter("mode", mode_v)
			sm.set_shader_parameter("accent", Color("#ff5a3c"))
			sm.set_shader_parameter("neo_col", Color("#141b22"))
			sm.set_shader_parameter("trim_col", Color("#f3faf9"))
			m3.material_override = sm
			cloth_mats.append(sm)
			continue

		for si in m3.mesh.get_surface_count():
			var orig := m3.get_active_material(si)
			if orig == null: continue
			if not seen.has(orig):
				var dup := orig.duplicate() as BaseMaterial3D
				seen[orig] = dup
				if dup:
					if "Eyelash" in nm or "Hair" in nm:
						dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					dup.metallic = minf(dup.metallic, 0.06)
					dup.roughness = clampf(dup.roughness, 0.44, 0.88)
					base_colors[dup] = dup.albedo_color
					if "Hair" in nm or "Beard" in nm:
						hair_mats.append(dup)
					else:
						skin_mats.append(dup)
			if seen.has(orig):
				m3.set_surface_override_material(si, seen[orig])

	# Replace street sneakers/socks cleanly with bare feet (Remy, Bryce, Sophie) or 3mm neoprene reef booties (Adam); Kate already has bare toes
	if char_id != "kate":
		_add_surf_feet(char_id == "adam")

func set_style(swim_col: Color, hair_col: Color) -> void:
	var orig_hair := hair_col.is_equal_approx(Color.WHITE)
	var trim := Color("#102530") if swim_col.get_luminance() > 0.62 else Color("#f3faf9")
	for sm in cloth_mats:
		sm.set_shader_parameter("accent", swim_col)
		sm.set_shader_parameter("trim_col", trim)
	for hm in hair_mats:
		var hc: Color = base_colors.get(hm, Color.WHITE)
		hm.albedo_color = hc if orig_hair else hc * Color.WHITE.lerp(hair_col, 0.76)

func set_barrel_shade(sh: float, glow_c := Color(0.22, 0.88, 0.80)) -> void:
	var sk_sh := clampf((sh - 0.16) / 0.84, 0.0, 1.0)
	var tint := Color.WHITE.lerp(glow_c * 0.88 + Color(0.22, 0.28, 0.30), sk_sh * 0.54)
	for sm in cloth_mats:
		sm.set_shader_parameter("tube_sh", sk_sh)
		sm.set_shader_parameter("tube_tint", glow_c)
	for bm in skin_mats:
		var bc: Color = base_colors.get(bm, Color.WHITE)
		bm.albedo_color = bc * tint

func set_first_person(fp_mode: int) -> void:
	if first_person == fp_mode: return
	first_person = fp_mode
	visible = fp_mode != 2
	var show_hd := fp_mode == 0
	for hm in head_meshes:
		if hm != null: hm.visible = show_hd

## Applies a subtle skeleton-space delta rotation on top of Mixamo's evaluated clip.
func _rot_bone(bn: String, skel_axis: Vector3, angle: float) -> void:
	if absf(angle) < 0.0005 or not B.has(bn): return
	var bi: int = B[bn]
	var pi := sk.get_bone_parent(bi)
	var pg: Basis = sk.get_bone_global_pose(pi).basis if pi >= 0 else Basis.IDENTITY
	var g: Basis = sk.get_bone_global_pose(bi).basis
	var want_loc := pg.inverse() * Basis(skel_axis.normalized(), angle) * g
	sk.set_bone_pose_rotation(bi, want_loc.get_rotation_quaternion())

func apply_pose(base: Vector3, f: Vector3, nb: Vector3, upv: Vector3, ch: Vector3, G: float, tt: float, pad: float, push: float, air: float, carve: float, comp: float, crouch_in: float, wall_touch: float, claim: float, strk_k: float, wiping: bool) -> Array[Vector3]:
	var dt := 0.016 if last_tt < 0.0 else clampf(tt - last_tt, 0.0, 0.05)
	last_tt = tt

	var want_st := "ride"
	if wiping:
		want_st = "wipe"
	elif pad > 0.35 and push < 0.35:
		want_st = "swim"
	elif claim > 0.02:
		want_st = "victory"
	elif air > 0.35 or (pad > 0.05 and push >= 0.35):
		want_st = "air"
	if want_st != cur_state:
		cur_state = want_st
		at.set("parameters/state/transition_request", cur_state)

	if cur_state == "swim":
		at.set("parameters/swim_spd/scale", lerpf(0.75, 2.35, strk_k))
	elif cur_state == "ride":
		var cb := clampf(crouch_in * 0.42 + comp * 0.30, 0.0, 0.58)
		at.set("parameters/stance/blend_amount", cb)

	at.advance(dt)

	var char_fwd := (ch * 0.88 + f * 0.48).normalized()
	var stand_z := (char_fwd - upv * char_fwd.dot(upv)).normalized()
	var stand_x := upv.cross(stand_z).normalized()
	var stand_b := Basis(stand_x, upv, stand_z).orthonormalized()
	var pad_x := nb.cross(f).normalized()
	var pad_b := Basis(pad_x, nb, f).orthonormalized()
	var use_pad := clampf(pad * (1.0 - push * 0.85), 0.0, 1.0)
	var p_basis := stand_b.slerp(pad_b, use_pad).orthonormalized()
	var board_lift := nb * (0.045 * G)
	var swim_sink := -nb * (0.48 * use_pad * G)
	var stance_drop := -upv * (0.045 * (1.0 - use_pad) * G)
	transform = Transform3D(p_basis * Basis.from_scale(Vector3.ONE * (model_scale * G)), base + board_lift + swim_sink + stance_drop)

	if not wiping and use_pad < 0.85:
		var w := 1.0 - use_pad
		var front_left := stand_x.dot(f) > 0.0
		var fl := 1.0 if front_left else -1.0
		var front_side := "Left" if front_left else "Right"
		var back_side := "Right" if front_left else "Left"
		var stagger := 0.24 * w * (1.0 - 0.35 * claim)
		_rot_bone("mixamorig_%sUpLeg" % front_side, Vector3.BACK, fl * stagger)
		_rot_bone("mixamorig_%sLeg" % front_side, Vector3.BACK, -fl * stagger * 0.55)
		_rot_bone("mixamorig_%sUpLeg" % back_side, Vector3.BACK, -fl * stagger * 1.15)
		_rot_bone("mixamorig_%sLeg" % back_side, Vector3.BACK, fl * stagger * 0.60)
		var dk := clampf(crouch_in * 0.22 + maxf(-carve, 0.0) * 0.20, 0.0, 0.36) * w * (1.0 - claim)
		_rot_bone("mixamorig_%sUpLeg" % back_side, Vector3.RIGHT, dk)
		var torso_turn := (fl * (0.16 + 0.18 * carve)) * w * (1.0 - claim)
		_rot_bone("mixamorig_Spine1", Vector3.UP, torso_turn * 0.55)
		_rot_bone("mixamorig_Spine2", Vector3.UP, torso_turn * 0.45)
		_rot_bone("mixamorig_Spine2", Vector3.RIGHT, (0.12 * crouch_in - 0.08 * carve) * w * (1.0 - claim))
		_rot_bone("mixamorig_Neck", Vector3.UP, (fl * 0.24 + 0.12 * carve) * w * (1.0 - claim * 0.6))
		_rot_bone("mixamorig_Head", Vector3.UP, (fl * 0.28 + 0.14 * carve) * w * (1.0 - claim * 0.6))
		if cur_state == "ride":
			var lift_f := (0.76 + 0.18 * maxf(carve, 0.0)) * w
			var lift_b := (0.74 + 0.20 * maxf(-carve, 0.0) + crouch_in * 0.18) * w
			_rot_bone("mixamorig_%sArm" % front_side, Vector3.BACK, fl * lift_f)
			_rot_bone("mixamorig_%sArm" % front_side, Vector3.UP, -fl * (0.34 + 0.14 * sin(tt * 1.4)))
			_rot_bone("mixamorig_%sArm" % back_side, Vector3.BACK, -fl * lerpf(lift_b, 0.22, wall_touch))
			_rot_bone("mixamorig_%sArm" % back_side, Vector3.UP, fl * lerpf(0.16 + 0.14 * cos(tt * 1.3), -0.45, wall_touch))
		if first_person == 1 and B.has("mixamorig_Head"):
			sk.set_bone_pose_scale(B["mixamorig_Head"], Vector3.ONE * 0.001)
		sk.force_update_all_bone_transforms()
	elif first_person == 1 and B.has("mixamorig_Head"):
		sk.set_bone_pose_scale(B["mixamorig_Head"], Vector3.ONE * 0.001)
		sk.force_update_all_bone_transforms()

	var lh_i: int = B.get("mixamorig_LeftHand", -1)
	var rh_i: int = B.get("mixamorig_RightHand", -1)
	var lh_w: Vector3 = transform * sk.get_bone_global_pose(lh_i).origin if lh_i >= 0 else base
	var rh_w: Vector3 = transform * sk.get_bone_global_pose(rh_i).origin if rh_i >= 0 else base
	return [lh_w, rh_w]

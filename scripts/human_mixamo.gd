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
## Distinct pro-surfing posture profiles per character so each surfer rides with their own silhouette & rhythm.
## Note: Mixamo 'idle' already hangs arms ~65 deg down from T-pose, so arm_up offsets relative to that relaxed hang.
const SURF_STYLES := {
	"remy":   {"stagger": 0.21, "crouch_b": 0.04, "crouch_k": 0.42, "spine_fwd": 0.04, "arm_up": -0.06, "arm_fwd": 0.22, "elbow": 0.44, "flow": 0.90}, # vertical & braços mais junto ao corpo
	"bryce":  {"stagger": 0.31, "crouch_b": 0.20, "crouch_k": 0.85, "spine_fwd": 0.22, "arm_up": 0.48,  "arm_fwd": 0.24, "elbow": 0.48, "flow": 1.35}, # agressivo, largo & ativo
	"kate":   {"stagger": 0.27, "crouch_b": 0.36, "crouch_k": 0.98, "spine_fwd": 0.26, "arm_up": 0.28,  "arm_fwd": 0.28, "elbow": 0.66, "flow": 1.15}, # agachada, compacta & tubo baixo
	"sophie": {"stagger": 0.25, "crouch_b": 0.12, "crouch_k": 0.68, "spine_fwd": 0.10, "arm_up": 0.42,  "arm_fwd": 0.20, "elbow": 0.36, "flow": 1.25}, # fluida, braços abertos & expressiva
	"adam":   {"stagger": 0.35, "crouch_b": 0.30, "crouch_k": 0.90, "spine_fwd": 0.18, "arm_up": 0.22,  "arm_fwd": 0.22, "elbow": 0.52, "flow": 0.95}, # base larga & plantada (big-wave)
}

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
var foot_rest_y := 0.09
var toe_rest_y := 0.025
var last_tt := -1.0
var cur_state := ""
var first_person := 0
var back_ankle_w := Vector3.ZERO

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
		// Full or shorty neoprene wetsuit: matte ocean rubber + subtle athletic seams & knee pads
		float sleeve_k = smoothstep(0.19, 0.26, abs(mp.x)) * step(1.28, mp.y);
		float shoulder = (1.0 - smoothstep(0.012, 0.025, abs(mp.z))) * step(0.13, abs(mp.x)) * step(1.06, mp.y);
		float side_leg = (1.0 - smoothstep(0.010, 0.022, abs(mp.z))) * step(0.13, abs(mp.x)) * step(0.42, mp.y) * (1.0 - step(0.95, mp.y));
		float knee_pad = smoothstep(0.32, 0.36, mp.y) * (1.0 - smoothstep(0.47, 0.50, mp.y)) * smoothstep(0.01, 0.04, mp.z);
		is_accent = clamp(max(sleeve_k * 0.68, max(shoulder * 0.78, side_leg * 0.72)), 0.0, 1.0);
		col = mix(col, accent, is_accent);
		col = mix(col, neo_col * 0.68, knee_pad * 0.85);
	}

	if (tube_sh > 0.01) {
		col = mix(col, col * mix(vec3(0.56, 0.80, 0.84), tube_tint * 0.96 + vec3(0.18), 0.45), tube_sh * 0.56);
	}
	ALBEDO = col;
	ROUGHNESS = mode > 1.5 ? 0.54 : 0.48;
	SPECULAR = mode > 1.5 ? 0.42 : 0.48;
	RIM = 0.20 + 0.24 * tube_sh;
	RIM_TINT = 0.36;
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
			# Trim Sophie's upper garment tightly around torso, waist & upper arms into a sleek feminine springsuit
			if mv.y > 0.86 and mv.y < 1.24:
				var wk := sin(PI * clampf((mv.y - 0.86) / 0.38, 0.0, 1.0))
				v.x *= 1.0 - 0.18 * wk
				v.z = lerpf(v.z, -0.01 / ms + (v.z + 0.01 / ms) * 0.78, wk)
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

	var lfi: int = B.get("mixamorig_LeftFoot", -1)
	var lti: int = B.get("mixamorig_LeftToeBase", -1)
	var lei: int = B.get("mixamorig_LeftToe_End", -1)
	var fy_r := sk.get_bone_global_rest(lfi).origin.y * model_scale if lfi >= 0 else 0.088
	var ty_r := sk.get_bone_global_rest(lti).origin.y * model_scale if lti >= 0 else 0.028
	var ey_r := sk.get_bone_global_rest(lei).origin.y * model_scale if lei >= 0 else ty_r
	var sole_base := (minf(ty_r, ey_r) - (0.015 if char_id == "adam" else 0.010)) if char_id != "kate" else 0.0
	foot_rest_y = maxf(0.055, fy_r - sole_base)
	toe_rest_y = maxf(0.016, ty_r - sole_base)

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
					dup.metallic = minf(dup.metallic, 0.04)
					if "Hair" in nm or "Beard" in nm:
						dup.roughness = clampf(dup.roughness, 0.38, 0.68)
						dup.metallic_specular = 0.46
						hair_mats.append(dup)
					else:
						# Healthy sun-kissed wet skin sheen without heavy cyan rim tint
						dup.roughness = clampf(dup.roughness, 0.42, 0.66)
						dup.metallic_specular = 0.44
						dup.rim_enabled = true; dup.rim = 0.08; dup.rim_tint = 0.14
						skin_mats.append(dup)
					base_colors[dup] = dup.albedo_color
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
	var tint := Color.WHITE.lerp(glow_c * 0.52 + Color(0.46, 0.44, 0.42), sk_sh * 0.38)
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

## Aims a bone's vector toward child_bn along want_dir in skeleton space.
func _aim_bone(bn: String, child_bn: String, want_dir: Vector3, weight := 1.0) -> void:
	if weight <= 0.001 or not B.has(bn) or not B.has(child_bn): return
	var bi: int = B[bn]; var ci: int = B[child_bn]
	var p0: Vector3 = sk.get_bone_global_pose(bi).origin
	var p1: Vector3 = sk.get_bone_global_pose(ci).origin
	var cur_d := (p1 - p0)
	if cur_d.length_squared() < 1e-6 or want_dir.length_squared() < 1e-6: return
	cur_d = cur_d.normalized()
	var wd := want_dir.normalized()
	var dt := cur_d.dot(wd)
	var q: Quaternion
	if dt < -0.999:
		var ax := cur_d.cross(Vector3.UP if absf(cur_d.y) < 0.9 else Vector3.RIGHT).normalized()
		q = Quaternion(ax, PI * weight)
	else:
		q = Quaternion.IDENTITY.slerp(Quaternion(cur_d, wd), weight)
	var pi := sk.get_bone_parent(bi)
	var pg: Basis = sk.get_bone_global_pose(pi).basis if pi >= 0 else Basis.IDENTITY
	var g: Basis = sk.get_bone_global_pose(bi).basis
	var want_loc := pg.inverse() * Basis(q) * g
	sk.set_bone_pose_rotation(bi, want_loc.get_rotation_quaternion())

## Aims hand fingers toward want_fingers and twists forearm + wrist so palm faces want_palm in skeleton space.
func _align_hand(sn: String, sg: float, want_fingers: Vector3, want_palm: Vector3) -> void:
	var h_bn := "mixamorig_%sHand" % sn
	var m_bn := "mixamorig_%sHandMiddle1" % sn
	var t_bn := "mixamorig_%sHandThumb1" % sn
	var p_bn := "mixamorig_%sHandPinky1" % sn
	var f_bn := "mixamorig_%sForeArm" % sn
	_aim_bone(h_bn, m_bn, want_fingers, 0.96)
	sk.force_update_all_bone_transforms()
	if not B.has(h_bn) or not B.has(m_bn) or not B.has(t_bn) or not B.has(p_bn): return
	var p_h: Vector3 = sk.get_bone_global_pose(B[h_bn]).origin
	var p_m: Vector3 = sk.get_bone_global_pose(B[m_bn]).origin
	var p_t: Vector3 = sk.get_bone_global_pose(B[t_bn]).origin
	var p_p: Vector3 = sk.get_bone_global_pose(B[p_bn]).origin
	var f_v := (p_m - p_h).normalized()
	var w_v := (p_t - p_p).normalized()
	var cur_palm := (f_v.cross(w_v) * sg).normalized()
	var cp := cur_palm - f_v * cur_palm.dot(f_v)
	var wp := want_palm.normalized() - f_v * want_palm.normalized().dot(f_v)
	if cp.length_squared() < 0.002 or wp.length_squared() < 0.002: return
	var ang := cp.normalized().signed_angle_to(wp.normalized(), f_v)
	if B.has(f_bn):
		var fa_dir := (p_h - sk.get_bone_global_pose(B[f_bn]).origin).normalized()
		_rot_bone(f_bn, fa_dir, ang * 0.48)
		sk.force_update_all_bone_transforms()
		p_h = sk.get_bone_global_pose(B[h_bn]).origin
		p_m = sk.get_bone_global_pose(B[m_bn]).origin
		p_t = sk.get_bone_global_pose(B[t_bn]).origin
		p_p = sk.get_bone_global_pose(B[p_bn]).origin
		f_v = (p_m - p_h).normalized()
		cur_palm = (f_v.cross((p_t - p_p).normalized()) * sg).normalized()
		cp = cur_palm - f_v * cur_palm.dot(f_v)
		wp = want_palm.normalized() - f_v * want_palm.normalized().dot(f_v)
		if cp.length_squared() > 0.002 and wp.length_squared() > 0.002:
			ang = cp.normalized().signed_angle_to(wp.normalized(), f_v)
		else:
			ang = 0.0
	_rot_bone(h_bn, f_v, ang)

func apply_pose(base: Vector3, f: Vector3, nb: Vector3, upv: Vector3, ch: Vector3, G: float, tt: float, pad: float, push: float, air: float, carve: float, comp: float, crouch_in: float, wall_touch: float, claim: float, strk_k: float, wiping: bool, pad_ph := -1.0, air_k := 0.0, kick_k := 0.0, kick_alt := 0, grab_k := 0.0) -> Array[Vector3]:
	var dt := 0.016 if last_tt < 0.0 else clampf(tt - last_tt, 0.0, 0.05)
	last_tt = tt
	var st: Dictionary = SURF_STYLES.get(char_id, SURF_STYLES.remy)

	var want_st := "ride"
	if wiping:
		want_st = "wipe"
	elif claim > 0.02 and pad < 0.25:
		want_st = "victory"
	elif air > 0.35 and pad < 0.25:
		want_st = "air"
	if want_st != cur_state:
		cur_state = want_st
		at.set("parameters/state/transition_request", cur_state)

	if cur_state == "ride":
		var base_cb := float(st.crouch_b) + crouch_in * 0.45 * float(st.crouch_k) + comp * 0.32 * float(st.crouch_k)
		var ride_cb := clampf(base_cb, 0.0, 0.72)
		# Smooth deep pop-up crouch as surfer rises off the wax (pad <= 0.62)
		var cb := lerpf(ride_cb, 0.92, clampf(pad * 1.35, 0.0, 1.0)) if pad <= 0.62 else 0.02
		at.set("parameters/stance/blend_amount", cb)

	at.advance(dt)

	var char_fwd := (ch * 0.88 + f * 0.48).normalized()
	var stand_z := (char_fwd - upv * char_fwd.dot(upv)).normalized()
	var stand_x := upv.cross(stand_z).normalized()
	var stand_b := Basis(stand_x, upv, stand_z).orthonormalized()
	var pad_x := nb.cross(f).normalized()
	# Belly-down (Z = -nb), head forward along board nose (Y = +f)
	var pad_b := Basis(pad_x, f, -nb).orthonormalized()
	var use_pad := smoothstep(0.55, 0.95, pad)
	var p_basis := stand_b.slerp(pad_b, use_pad).orthonormalized()
	var scaled_b := p_basis * Basis.from_scale(Vector3.ONE * (model_scale * G))

	if not wiping and pad > 0.62:
		# Athletic prone surfboard freestyle crawl cleanly outside rails (legs flush near board tail)
		var arch := lerpf(-0.24, -0.44, push)
		_rot_bone("mixamorig_Spine", Vector3.RIGHT, arch * 0.35)
		_rot_bone("mixamorig_Spine1", Vector3.RIGHT, arch * 0.35)
		_rot_bone("mixamorig_Spine2", Vector3.RIGHT, arch * 0.30)
		_rot_bone("mixamorig_Neck", Vector3.RIGHT, -0.26)
		_rot_bone("mixamorig_Head", Vector3.RIGHT, -0.28)
		_rot_bone("mixamorig_LeftLeg", Vector3.RIGHT, 0.10 * (1.0 - push * 0.4))
		_rot_bone("mixamorig_RightLeg", Vector3.RIGHT, 0.10 * (1.0 - push * 0.4))
		_rot_bone("mixamorig_LeftFoot", Vector3.RIGHT, 0.20)
		_rot_bone("mixamorig_RightFoot", Vector3.RIGHT, 0.20)

		var ph0 := pad_ph if pad_ph >= 0.0 else tt * 0.95
		var act_k := clampf(ph0 * 4.5, 0.0, 1.0)
		var torso_roll := (sin(ph0 * TAU) * 0.22 * act_k + sin(tt * 1.4) * 0.04 * (1.0 - act_k)) * (1.0 - push)
		_rot_bone("mixamorig_Spine", Vector3.UP, torso_roll * 0.22)
		_rot_bone("mixamorig_Spine1", Vector3.UP, torso_roll * 0.42)
		_rot_bone("mixamorig_Spine2", Vector3.UP, torso_roll * 0.46)
		sk.force_update_all_bone_transforms()

		for side_i in 2:
			var sn := "Left" if side_i == 0 else "Right"
			var sg := 1.0 if side_i == 0 else -1.0
			var u := fposmod(ph0 + (0.0 if side_i == 0 else 0.5), 1.0)
			var u_arm: Vector3; var u_fore: Vector3; var u_hand: Vector3; var u_palm: Vector3
			if u < 0.56:
				# Freestyle underwater catch & deep high-elbow pull (palm facing back & down into water)
				var k := u / 0.56
				u_arm = Vector3(sg * (0.44 + 0.14 * sin(k * PI)), lerpf(0.90, -0.68, k), 0.14 + 0.58 * sin(k * PI))
				u_fore = Vector3(sg * (0.32 + 0.10 * sin(k * PI)), lerpf(0.86, -0.82, k), lerpf(0.30, 0.18, k) + 0.80 * sin(k * PI))
				u_hand = Vector3(sg * 0.22, lerpf(0.55, -0.95, k), 0.45 + 0.35 * sin(k * PI))
				u_palm = Vector3(0.0, -0.62, 0.78)
			else:
				# True bent-elbow S-recovery above water (elbow high -Z, forearm & palm relaxed down toward nose)
				var k := (u - 0.56) / 0.44
				var ks := smoothstep(0.0, 1.0, k)
				u_arm = Vector3(sg * (0.76 + 0.16 * sin(k * PI)), lerpf(-0.62, 0.78, ks), -0.14 - 0.68 * sin(k * PI))
				u_fore = Vector3(sg * (0.34 + 0.10 * sin(k * PI)), lerpf(-0.36, 0.90, ks), 0.18 - 0.06 * sin(k * PI))
				u_hand = Vector3(sg * 0.28, lerpf(0.10, 0.88, ks), 0.35)
				u_palm = Vector3(0.0, -0.10, 0.99)
			if act_k < 0.999:
				# Poised floating rest beside rails before first tap
				u_arm = Vector3(sg * 0.40, 0.66, 0.28).lerp(u_arm, act_k)
				u_fore = Vector3(sg * 0.28, 0.80, 0.34).lerp(u_fore, act_k)
				u_hand = Vector3(sg * 0.24, 0.84, 0.30).lerp(u_hand, act_k)
				u_palm = Vector3(0.0, -0.08, 1.0).lerp(u_palm, act_k).normalized()
			if push > 0.02:
				var pk := clampf(push, 0.0, 1.0)
				u_arm = u_arm.lerp(Vector3(sg * 0.44, -0.20, 0.60), pk)
				u_fore = u_fore.lerp(Vector3(sg * -0.20, 0.08, 0.94), pk)
				u_hand = u_hand.lerp(Vector3(sg * 0.08, 0.92, 0.08), pk)
				u_palm = u_palm.lerp(Vector3(0.0, 0.0, 1.0), pk).normalized()
			var sh_reach := (0.22 + 0.32 * cos(u * TAU)) * act_k * (1.0 - push)
			_aim_bone("mixamorig_%sShoulder" % sn, "mixamorig_%sArm" % sn, Vector3(sg * 0.88, sh_reach, 0.05 * sin(u * TAU) * act_k), 0.75)
			sk.force_update_all_bone_transforms()
			_aim_bone("mixamorig_%sArm" % sn, "mixamorig_%sForeArm" % sn, u_arm, 0.95)
			sk.force_update_all_bone_transforms()
			_aim_bone("mixamorig_%sForeArm" % sn, "mixamorig_%sHand" % sn, u_fore, 0.95)
			sk.force_update_all_bone_transforms()
			_align_hand(sn, sg, u_hand, u_palm)

		if first_person == 1 and B.has("mixamorig_Head"):
			sk.set_bone_pose_scale(B["mixamorig_Head"], Vector3.ONE * 0.001)
		sk.force_update_all_bone_transforms()
		var pad_off := nb * (0.145 * G) - f * (0.94 * G)
		transform = Transform3D(scaled_b, base + pad_off)

	elif not wiping:
		var w := 1.0 - use_pad
		var fl_w := float(st.flow)
		var front_left := stand_x.dot(f) > 0.0
		var fl := 1.0 if front_left else -1.0
		var front_side := "Left" if front_left else "Right"
		var back_side := "Right" if front_left else "Left"
		var stagger := float(st.stagger) * w * (1.0 - 0.35 * claim)
		var breathe := sin(tt * 2.1 * fl_w) * 0.05 + cos(tt * 3.4 * fl_w) * 0.025
		var knee_flex := (0.10 + clampf(crouch_in * 0.28 + comp * 0.26, 0.0, 0.42)) * w * (1.0 - 0.7 * claim)
		var air_tuck := clampf(maxf(air_k * 0.56, grab_k), 0.0, 1.0) if cur_state == "air" else 0.0
		var layback := clampf((absf(carve) - 0.48) / 0.52, 0.0, 1.0) * (1.0 - wall_touch) * (1.0 - air_tuck) * (1.0 - claim)
		var pigdog := clampf(wall_touch, 0.0, 1.0) * (1.0 - air_tuck) * (1.0 - claim)

		# Stance width, pigdog drop-knee in barrels & athletic knee-tuck on aerials
		_rot_bone("mixamorig_%sUpLeg" % front_side, Vector3.BACK, fl * stagger * (1.0 - 0.25 * air_tuck))
		_rot_bone("mixamorig_%sLeg" % front_side, Vector3.BACK, -fl * stagger * 0.55)
		_rot_bone("mixamorig_%sUpLeg" % back_side, Vector3.BACK, -fl * stagger * (1.15 - 0.25 * pigdog))
		_rot_bone("mixamorig_%sLeg" % back_side, Vector3.BACK, fl * stagger * 0.60)
		var dk := clampf(crouch_in * 0.24 + maxf(-carve, 0.0) * 0.22 + 0.34 * pigdog, 0.0, 0.68) * w * (1.0 - claim)
		_rot_bone("mixamorig_%sUpLeg" % back_side, Vector3.RIGHT, dk + knee_flex * 0.35 - 1.02 * air_tuck)
		_rot_bone("mixamorig_%sLeg" % back_side, Vector3.RIGHT, knee_flex * 0.65 + 0.45 * pigdog + 1.52 * air_tuck)
		_rot_bone("mixamorig_%sUpLeg" % front_side, Vector3.RIGHT, -knee_flex * 0.45 - 1.08 * air_tuck + 0.22 * layback)
		_rot_bone("mixamorig_%sLeg" % front_side, Vector3.RIGHT, knee_flex * 0.80 * (1.0 - 0.45 * layback) + 1.58 * air_tuck)

		# Fluid hip / spine counter-twist, pigdog barrel tuck & layback carve lean
		var torso_turn := (fl * (0.18 + 0.26 * carve + 0.22 * layback * signf(carve)) + 0.16 * sin(tt * 1.85 * fl_w)) * w * (1.0 - claim)
		_rot_bone("mixamorig_Hips", Vector3.UP, -torso_turn * 0.22)
		_rot_bone("mixamorig_Spine", Vector3.UP, torso_turn * 0.30)
		_rot_bone("mixamorig_Spine1", Vector3.UP, torso_turn * 0.48)
		_rot_bone("mixamorig_Spine2", Vector3.UP, torso_turn * 0.46)
		var fwd_lean := (float(st.spine_fwd) + 0.14 * crouch_in + 0.24 * pigdog - 0.10 * carve - 0.26 * layback + 0.42 * air_tuck + breathe) * w * (1.0 - claim)
		_rot_bone("mixamorig_Spine1", Vector3.RIGHT, fwd_lean * 0.45)
		_rot_bone("mixamorig_Spine2", Vector3.RIGHT, fwd_lean * 0.55)
		_rot_bone("mixamorig_Neck", Vector3.UP, (fl * 0.24 + 0.14 * carve) * w * (1.0 - claim * 0.6))
		_rot_bone("mixamorig_Head", Vector3.UP, (fl * 0.28 + 0.16 * carve) * w * (1.0 - claim * 0.6))

		if cur_state == "air" and air_tuck > 0.05:
			# Pro rail-grab aerial (NOW DAYS / SNAPT 5): lead hand reaches down onto the rail by the front knee, trailing arm flares out for balance
			var gr := air_tuck
			_rot_bone("mixamorig_%sArm" % back_side, Vector3.BACK, -fl * (1.08 * gr))
			_rot_bone("mixamorig_%sForeArm" % back_side, Vector3.UP, fl * 0.22 * gr)
			sk.force_update_all_bone_transforms()
			_aim_bone("mixamorig_%sArm" % front_side, "mixamorig_%sForeArm" % front_side, Vector3(fl * 0.14, -0.82, 0.55), 0.94 * gr)
			sk.force_update_all_bone_transforms()
			_aim_bone("mixamorig_%sForeArm" % front_side, "mixamorig_%sHand" % front_side, Vector3(fl * 0.04, -0.95, 0.30), 0.94 * gr)
			_align_hand(front_side, fl, Vector3(0.0, -0.88, 0.46), Vector3(-fl * 0.78, -0.42, 0.45))
			_align_hand(back_side, -fl, Vector3(-fl * 0.85, -0.15, 0.3), Vector3(0.0, -0.95, 0.3))
		elif cur_state == "ride":
			var a_up := float(st.arm_up)
			var a_fw := float(st.arm_fwd)
			var el_b := float(st.elbow)
			var groove_f := sin(tt * 1.9 * fl_w) * 0.14 + cos(tt * 3.1 * fl_w) * 0.06
			var groove_b := cos(tt * 1.75 * fl_w) * 0.16 + sin(tt * 2.8 * fl_w) * 0.06
			var lift_f := (a_up + 0.24 * maxf(carve, 0.0) + 0.28 * layback + groove_f * 0.45) * w
			var lift_b := (a_up * 0.92 + 0.24 * maxf(-carve, 0.0) + crouch_in * 0.16 + 0.32 * layback + groove_b * 0.45) * w
			_rot_bone("mixamorig_%sArm" % front_side, Vector3.BACK, fl * lerpf(lift_f, -0.35, pigdog * 0.85))
			_rot_bone("mixamorig_%sArm" % front_side, Vector3.UP, -fl * lerpf(a_fw + 0.16 * carve + groove_f, 0.55, pigdog * 0.8))
			_rot_bone("mixamorig_%sForeArm" % front_side, Vector3.UP, -fl * lerpf(el_b + 0.16 * sin(tt * 2.4 * fl_w), 0.82, pigdog * 0.8))
			_rot_bone("mixamorig_%sArm" % back_side, Vector3.BACK, -fl * lerpf(lift_b, -0.18, wall_touch))
			_rot_bone("mixamorig_%sArm" % back_side, Vector3.UP, fl * lerpf(a_fw * 0.7 + groove_b, -0.45, wall_touch))
			_rot_bone("mixamorig_%sForeArm" % back_side, Vector3.UP, fl * lerpf(el_b * 0.85 + 0.14 * cos(tt * 2.1 * fl_w), 0.16, wall_touch))
			# Align surfer forearms & wrists so palms face downward/relaxed toward the wave (or grab rail in pigdog)
			sk.force_update_all_bone_transforms()
			for hpair in [[front_side, 1.0 if front_left else -1.0, Vector3(0.0, -0.16 - 0.55 * pigdog, 0.08 + 0.42 * pigdog), Vector3(-fl * 0.5 * pigdog, -0.92, 0.38)],
					[back_side, -1.0 if front_left else 1.0, Vector3(0.0, -0.16 - 0.14 * wall_touch, 0.06), Vector3(0.0, -0.90, 0.42)]]:
				var hsn: String = hpair[0]; var hsg: float = float(hpair[1]); var h_bias: Vector3 = hpair[2]; var h_palm: Vector3 = hpair[3]
				var fi_b: int = B.get("mixamorig_%sForeArm" % hsn, -1)
				var hi_b: int = B.get("mixamorig_%sHand" % hsn, -1)
				if fi_b >= 0 and hi_b >= 0:
					var f_dir := (sk.get_bone_global_pose(hi_b).origin - sk.get_bone_global_pose(fi_b).origin).normalized()
					_align_hand(hsn, hsg, (f_dir + h_bias).normalized(), h_palm)

		if kick_k > 0.02:
			var kkr := clampf(kick_k, 0.0, 1.0)
			if kick_alt == 0:
				# Roundhouse surfer kick straight out over the front rail/nose
				_aim_bone("mixamorig_%sUpLeg" % front_side, "mixamorig_%sLeg" % front_side, Vector3(fl * 0.90, 0.12, 0.40), 0.94 * kkr)
				sk.force_update_all_bone_transforms()
				_aim_bone("mixamorig_%sLeg" % front_side, "mixamorig_%sFoot" % front_side, Vector3(fl * 0.94, 0.24, 0.24), 0.94 * kkr)
				_rot_bone("mixamorig_Spine1", Vector3.BACK, -fl * 0.38 * kkr)
				_rot_bone("mixamorig_Spine2", Vector3.UP, -fl * 0.42 * kkr)
				_rot_bone("mixamorig_%sArm" % front_side, Vector3.BACK, fl * 1.15 * kkr)
				_rot_bone("mixamorig_%sArm" % back_side, Vector3.BACK, -fl * 1.05 * kkr)
			else:
				# Explosive front-rail lunge + straight power punch toward the shark/threat
				_rot_bone("mixamorig_Spine1", Vector3.BACK, fl * 0.42 * kkr)
				_rot_bone("mixamorig_Spine2", Vector3.UP, fl * 0.65 * kkr)
				_rot_bone("mixamorig_%sUpLeg" % front_side, Vector3.RIGHT, -0.45 * kkr)
				_rot_bone("mixamorig_%sLeg" % front_side, Vector3.RIGHT, 0.62 * kkr)
				_rot_bone("mixamorig_%sArm" % back_side, Vector3.BACK, -fl * 1.15 * kkr)
				sk.force_update_all_bone_transforms()
				_aim_bone("mixamorig_%sArm" % front_side, "mixamorig_%sForeArm" % front_side, Vector3(fl * 0.92, 0.16, 0.36), 0.96 * kkr)
				sk.force_update_all_bone_transforms()
				_aim_bone("mixamorig_%sForeArm" % front_side, "mixamorig_%sHand" % front_side, Vector3(fl * 0.94, 0.12, 0.30), 0.96 * kkr)

		if first_person == 1 and B.has("mixamorig_Head"):
			sk.set_bone_pose_scale(B["mixamorig_Head"], Vector3.ONE * 0.001)
		sk.force_update_all_bone_transforms()

		# Exact per-frame sole grounding directly onto the 0.068*G surfboard wax (zero hovering air gap!)
		var stand_sb := stand_b * Basis.from_scale(Vector3.ONE * (model_scale * G))
		var min_sole_nb := 999.0
		var boot_pad := 0.009 if char_id == "adam" else 0.002
		for sp_pair in [
			[B.get("mixamorig_LeftFoot", -1), foot_rest_y + boot_pad * 0.6],
			[B.get("mixamorig_RightFoot", -1), foot_rest_y + boot_pad * 0.6],
			[B.get("mixamorig_LeftToeBase", -1), toe_rest_y + boot_pad],
			[B.get("mixamorig_RightToeBase", -1), toe_rest_y + boot_pad],
		]:
			var bi: int = sp_pair[0]; var sh: float = float(sp_pair[1])
			if bi < 0: continue
			var rel_w: Vector3 = stand_sb * sk.get_bone_global_pose(bi).origin
			min_sole_nb = minf(min_sole_nb, rel_w.dot(nb) - sh * G)
		if min_sole_nb > 100.0: min_sole_nb = 0.0
		min_sole_nb = clampf(min_sole_nb, -0.16 * G, 0.28 * G)
		var deck_lift := nb * (0.068 * G - min_sole_nb)
		var stand_off := deck_lift.lerp(nb * (0.145 * G) - f * (0.94 * G), use_pad)
		transform = Transform3D(scaled_b, base + stand_off)
		var ba_i: int = B.get("mixamorig_%sFoot" % back_side, -1)
		back_ankle_w = (transform * sk.get_bone_global_pose(ba_i).origin) if ba_i >= 0 else (base - f * (0.65 * G))
	else:
		# Dramatic animated ragdoll flail (windmilling arms + bicycling legs) during wipeout tumble
		_rot_bone("mixamorig_LeftArm", Vector3.BACK, 0.85 + sin(tt * 14.5) * 0.85)
		_rot_bone("mixamorig_RightArm", Vector3.BACK, -0.85 + cos(tt * 13.8) * 0.85)
		_rot_bone("mixamorig_LeftArm", Vector3.RIGHT, cos(tt * 11.2) * 0.75)
		_rot_bone("mixamorig_RightArm", Vector3.RIGHT, sin(tt * 12.1) * 0.75)
		_rot_bone("mixamorig_LeftForeArm", Vector3.RIGHT, 0.55 + sin(tt * 16.0) * 0.45)
		_rot_bone("mixamorig_RightForeArm", Vector3.RIGHT, 0.55 + cos(tt * 15.2) * 0.45)
		_rot_bone("mixamorig_LeftUpLeg", Vector3.RIGHT, -0.55 + sin(tt * 15.5) * 0.75)
		_rot_bone("mixamorig_RightUpLeg", Vector3.RIGHT, -0.55 - sin(tt * 15.5) * 0.75)
		_rot_bone("mixamorig_LeftLeg", Vector3.RIGHT, 0.75 + cos(tt * 15.5) * 0.55)
		_rot_bone("mixamorig_RightLeg", Vector3.RIGHT, 0.75 - cos(tt * 15.5) * 0.55)
		_rot_bone("mixamorig_Spine1", Vector3.UP, sin(tt * 9.5) * 0.45)
		_rot_bone("mixamorig_Spine2", Vector3.RIGHT, cos(tt * 8.5) * 0.35)
		if first_person == 1 and B.has("mixamorig_Head"):
			sk.set_bone_pose_scale(B["mixamorig_Head"], Vector3.ONE * 0.001)
		sk.force_update_all_bone_transforms()
		transform = Transform3D(scaled_b, base + nb * (0.068 * G))
		var wa_i: int = B.get("mixamorig_RightFoot", -1)
		back_ankle_w = (transform * sk.get_bone_global_pose(wa_i).origin) if wa_i >= 0 else base

	var lh_i: int = B.get("mixamorig_LeftHand", -1)
	var rh_i: int = B.get("mixamorig_RightHand", -1)
	var lh_w: Vector3 = transform * sk.get_bone_global_pose(lh_i).origin if lh_i >= 0 else base
	var rh_w: Vector3 = transform * sk.get_bone_global_pose(rh_i).origin if rh_i >= 0 else base
	return [lh_w, rh_w]

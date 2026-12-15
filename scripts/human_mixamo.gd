class_name HumanMixamo
extends Node3D
## Mixamo humanoid character powered by Godot AnimationPlayer + AnimationTree (real motion-capture
## clips blended dynamically) with a subtle procedural surf-stance skeleton adjustment layer.

const MODELS := {
	"remy": "res://assets/mixamo/remy.glb",
	"bryce": "res://assets/mixamo/bryce.glb",
	"sophie": "res://assets/mixamo/sophie.glb",
	"kate": "res://assets/mixamo/kate.glb",
	"adam": "res://assets/mixamo/adam.glb",
	"joe": "res://assets/mixamo/joe.glb",
}
const ANIMS_PATH := "res://assets/mixamo/anims.res"
const TARGET_H := 1.76

static var _base_lib: AnimationLibrary
static var _scenes := {}
static var _scaled_libs := {}

var char_id := "remy"
var pivot: Node3D
var model: Node3D
var sk: Skeleton3D
var ap: AnimationPlayer
var at: AnimationTree

var B := {}
var cloth_mats: Array[BaseMaterial3D] = []
var hair_mats: Array[BaseMaterial3D] = []
var all_mats: Array[BaseMaterial3D] = []
var head_meshes: Array[MeshInstance3D] = []
var base_colors := {} # mat -> Color

var model_scale := 1.0
var last_tt := -1.0
var cur_state := ""
var first_person := 0
var _jump_t := 0.0
var _wipe_t := 0.0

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

	_collect_materials()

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

func _collect_materials() -> void:
	var seen := {}
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		var nm := m3.name
		if "Head" in nm or "Hair" in nm or "Eyelash" in nm or "Eye" in nm or "Beard" in nm:
			head_meshes.append(m3)
		for si in m3.mesh.get_surface_count():
			var orig := m3.get_active_material(si)
			if orig == null: continue
			if not seen.has(orig):
				var dup := orig.duplicate() as BaseMaterial3D
				seen[orig] = dup
				if dup:
					if "Eyelash" in nm or "Hair" in nm:
						dup.cull_mode = BaseMaterial3D.CULL_DISABLED
						if dup.albedo_texture and dup.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and ("Eyelash" in nm or "Hair" in nm):
							pass
					dup.metallic = minf(dup.metallic, 0.08)
					dup.roughness = clampf(dup.roughness, 0.42, 0.90)
					base_colors[dup] = dup.albedo_color
					all_mats.append(dup)
					if "Hair" in nm or "Beard" in nm:
						hair_mats.append(dup)
					elif "Bottom" in nm or "Short" in nm or "Pant" in nm or "Cloth" in nm or "Suit" in nm:
						cloth_mats.append(dup)
			if seen.has(orig):
				m3.set_surface_override_material(si, seen[orig])

func set_style(swim_col: Color, hair_col: Color) -> void:
	var orig_cloth := swim_col.is_equal_approx(Color.WHITE)
	var orig_hair := hair_col.is_equal_approx(Color.WHITE)
	for bm in cloth_mats:
		var bc: Color = base_colors.get(bm, Color.WHITE)
		bm.albedo_color = bc if orig_cloth else bc * Color.WHITE.lerp(swim_col, 0.78)
	for hm in hair_mats:
		var hc: Color = base_colors.get(hm, Color.WHITE)
		hm.albedo_color = hc if orig_hair else hc * Color.WHITE.lerp(hair_col, 0.76)

func set_barrel_shade(sh: float, glow_c := Color(0.22, 0.88, 0.80)) -> void:
	var sk_sh := clampf((sh - 0.16) / 0.84, 0.0, 1.0)
	var tint := Color.WHITE.lerp(glow_c * 0.88 + Color(0.22, 0.28, 0.30), sk_sh * 0.54)
	for bm in all_mats:
		if bm in cloth_mats or bm in hair_mats: continue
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

	# 1. Choose AnimationTree state & blends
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
		if cur_state == "air": _jump_t = 0.0
		if cur_state == "wipe": _wipe_t = 0.0

	if cur_state == "swim":
		at.set("parameters/swim_spd/scale", lerpf(0.75, 2.35, strk_k))
	elif cur_state == "ride":
		var cb := clampf(crouch_in * 0.42 + comp * 0.30, 0.0, 0.58)
		at.set("parameters/stance/blend_amount", cb)

	at.advance(dt)
	_jump_t += dt; _wipe_t += dt

	# 2. Align character pivot onto the surfboard deck (sideways surf stance vs prone paddle)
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

	# 3. Additive surf-stance bone layer (spreads feet along board stringer, twists chest & looks down the line)
	if not wiping and use_pad < 0.85:
		var w := 1.0 - use_pad
		var front_left := stand_x.dot(f) > 0.0
		var fl := 1.0 if front_left else -1.0
		var front_side := "Left" if front_left else "Right"
		var back_side := "Right" if front_left else "Left"
		# Stagger feet cleanly forward/back along board stringer
		var stagger := 0.24 * w * (1.0 - 0.35 * claim)
		_rot_bone("mixamorig_%sUpLeg" % front_side, Vector3.BACK, fl * stagger)
		_rot_bone("mixamorig_%sLeg" % front_side, Vector3.BACK, -fl * stagger * 0.55)
		_rot_bone("mixamorig_%sUpLeg" % back_side, Vector3.BACK, -fl * stagger * 1.15)
		_rot_bone("mixamorig_%sLeg" % back_side, Vector3.BACK, fl * stagger * 0.60)
		# Drop back knee slightly inward (authentic drop-knee style during turns/barrels)
		var dk := clampf(crouch_in * 0.22 + maxf(-carve, 0.0) * 0.20, 0.0, 0.36) * w * (1.0 - claim)
		_rot_bone("mixamorig_%sUpLeg" % back_side, Vector3.RIGHT, dk)
		# Subtle upper-body twist toward the wave line (+fl rotates +Z chest toward +fl*X nose) + head scanning ahead
		var torso_turn := (fl * (0.16 + 0.18 * carve)) * w * (1.0 - claim)
		_rot_bone("mixamorig_Spine1", Vector3.UP, torso_turn * 0.55)
		_rot_bone("mixamorig_Spine2", Vector3.UP, torso_turn * 0.45)
		_rot_bone("mixamorig_Spine2", Vector3.RIGHT, (0.12 * crouch_in - 0.08 * carve) * w * (1.0 - claim))
		_rot_bone("mixamorig_Neck", Vector3.UP, (fl * 0.24 + 0.12 * carve) * w * (1.0 - claim * 0.6))
		_rot_bone("mixamorig_Head", Vector3.UP, (fl * 0.28 + 0.14 * carve) * w * (1.0 - claim * 0.6))
		# Open arms gracefully from Mixamo idle into surf-balance wings (while preserving Mixamo breathing/fingers!)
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

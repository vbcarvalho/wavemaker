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
	"remy": Color("#c98e6b"),
	"bryce": Color("#c68c69"),
	"sophie": Color("#cc9372"),
	"kate": Color("#ca9272"),
	"adam": Color("#c28867"),
}
const FACE_CFG := {
	"remy":   {"eye_y": 1.645, "neck_y": 1.515, "fz": 0.024, "fw": 0.080, "fh": 0.102},
	"bryce":  {"eye_y": 1.614, "neck_y": 1.478, "fz": 0.024, "fw": 0.074, "fh": 0.108},
	"sophie": {"eye_y": 1.632, "neck_y": 1.508, "fz": 0.008, "fw": 0.070, "fh": 0.098},
	"kate":   {"eye_y": 1.625, "neck_y": 1.505, "fz": 0.062, "fw": 0.070, "fh": 0.096},
	"adam":   {"eye_y": 1.622, "neck_y": 1.492, "fz": 0.022, "fw": 0.075, "fh": 0.104},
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
static var _bikini_shader: Shader
static var _body_skin_shader: Shader
static var _tight_meshes := {}
static var _face_body_meshes := {}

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
var bikini_mats: Array[ShaderMaterial] = []
var bikini_top_mats: Array[StandardMaterial3D] = []
var body_skin_mats: Array[ShaderMaterial] = []
var face_overlay_meshes: Array[MeshInstance3D] = []
var has_custom_face := false
var custom_skin_col := Color.WHITE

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
uniform vec3 skin_col : source_color = vec3(0.79, 0.56, 0.42);
uniform vec3 tube_tint : source_color = vec3(0.22, 0.88, 0.80);
uniform float tube_sh = 0.0;
uniform float ms = 1.0;
uniform float mode = 0.0; // 0 = full/top neoprene wetsuit, 1 = surf rashguard top, 2 = boardshorts, 3 = shirtless athletic skin

void fragment() {
	// Rest-pose coordinates baked in UV2 (x, y) & COLOR.a (z) so garments & muscles never slide when crouching or paddling!
	highp vec3 mp = vec3(UV2.x, UV2.y, COLOR.a * 2.0 - 0.5);
	// Subtle neoprene / lycra micro-knit weave texture
	highp float knit = sin(mp.x * 240.0) * sin(mp.y * 240.0) * 0.016;
	vec3 col = neo_col + vec3(knit);
	float is_accent = 0.0;
	float is_skin = 0.0;

	if (mode > 2.5) {
		// Sculpted shirtless sun-bronzed male surfer torso matched seamlessly to Body skin luminance
		is_skin = 1.0;
		float pec_line = exp(-pow((mp.y - 1.245) / 0.022, 2.0)) * smoothstep(0.018, 0.12, abs(mp.x)) * (1.0 - smoothstep(0.12, 0.17, abs(mp.x))) * step(0.02, mp.z);
		float sternum = exp(-pow(mp.x / 0.016, 2.0)) * smoothstep(1.02, 1.32, mp.y) * (1.0 - smoothstep(1.34, 1.42, mp.y)) * step(0.02, mp.z);
		float abs_groove = sin((mp.y - 1.02) * 52.0) * 0.5 + 0.5;
		float abs_k = abs_groove * exp(-pow((abs(mp.x) - 0.045) / 0.035, 2.0)) * smoothstep(0.98, 1.05, mp.y) * (1.0 - smoothstep(1.18, 1.23, mp.y)) * step(0.03, mp.z);
		float micro = sin(mp.x * 95.0 + mp.y * 70.0) * 0.010;
		float shade = 0.85 + micro - 0.07 * pec_line - 0.04 * sternum - 0.035 * abs_k;
		col = skin_col * shade;
	} else if (mode > 1.5) {
		// Boardshorts: vibrant surf color with contrast waistband, side surf stripe & bottom thigh trim
		col = accent + vec3(knit * 0.8);
		float hem_y = 0.565 + 0.018 * clamp(abs(mp.x) / 0.17, 0.0, 1.0);
		float hem = smoothstep(hem_y - 0.008, hem_y + 0.006, mp.y) * (1.0 - smoothstep(hem_y + 0.028, hem_y + 0.036, mp.y));
		float waist = smoothstep(0.915, 0.928, mp.y);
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
	ROUGHNESS = is_skin > 0.5 ? 0.44 : (mode > 1.5 ? 0.54 : 0.46);
	SPECULAR = is_skin > 0.5 ? 0.46 : (mode > 1.5 ? 0.42 : 0.50);
	RIM = (is_skin > 0.5 ? 0.12 : 0.20) + 0.22 * tube_sh;
	RIM_TINT = 0.32;
	METALLIC = 0.0;
}"""
	return _surf_shader

static func _get_bikini_shader() -> Shader:
	if _bikini_shader == null:
		_bikini_shader = Shader.new()
		_bikini_shader.code = """shader_type spatial;
uniform vec3 skin_col : source_color = vec3(0.80, 0.58, 0.45);
uniform vec3 accent : source_color = vec3(1.0, 0.35, 0.24);
uniform vec3 trim_col : source_color = vec3(0.95, 0.98, 0.98);
uniform vec3 tube_tint : source_color = vec3(0.22, 0.88, 0.80);
uniform float tube_sh = 0.0;
uniform float ms = 1.0;

void fragment() {
	// Rest-pose coordinates baked in UV2 (x, y) & COLOR.a (z) so bikini cups, straps & bottoms stay 100% locked to the body!
	highp vec3 mp = vec3(UV2.x, UV2.y, COLOR.a * 2.0 - 0.5);
	if (mp.y < 0.752) discard;
	highp float knit = sin(mp.x * 260.0) * sin(mp.y * 260.0) * 0.014;
	float ax = abs(mp.x);

	// 1. Athletic V-cut bikini bottoms covering hips & inner briefs completely (y = 0.755..0.892)
	float hip_v = 0.026 * smoothstep(0.02, 0.12, ax);
	float bot_top = 0.874 + hip_v;
	float is_bot = (1.0 - smoothstep(bot_top - 0.005, bot_top + 0.005, mp.y)) * step(ax, 0.19);
	float bot_trim = smoothstep(bot_top - 0.015, bot_top - 0.005, mp.y) * is_bot;

	// 2. Sculpted triangle halter bikini top + thin shoulder straps + back clasp band
	float cup_cx = 0.056;
	float cup_w = clamp(1.0 - (mp.y - 1.215) / 0.135, 0.14, 1.0) * 0.064;
	float in_cup = (1.0 - smoothstep(cup_w - 0.007, cup_w + 0.005, abs(ax - cup_cx)))
		* smoothstep(1.208, 1.218, mp.y) * (1.0 - smoothstep(1.345, 1.355, mp.y)) * step(-0.01, mp.z);
	float center_tie = (1.0 - smoothstep(0.020, 0.028, ax)) * smoothstep(1.218, 1.226, mp.y) * (1.0 - smoothstep(1.244, 1.252, mp.y)) * step(0.02, mp.z);
	float strap_x = mix(0.054, 0.042, clamp((mp.y - 1.34) / 0.12, 0.0, 1.0));
	float halter = (1.0 - smoothstep(0.010, 0.015, abs(ax - strap_x))) * smoothstep(1.335, 1.345, mp.y) * (1.0 - smoothstep(1.465, 1.475, mp.y)) * step(-0.045, mp.z);
	float back_band = smoothstep(1.228, 1.236, mp.y) * (1.0 - smoothstep(1.262, 1.270, mp.y)) * step(mp.z, 0.015) * step(ax, 0.155);
	float is_top = clamp(max(max(in_cup, center_tie), max(halter, back_band)), 0.0, 1.0);
	float top_trim = clamp(in_cup * smoothstep(cup_w - 0.014, cup_w - 0.004, abs(ax - cup_cx)), 0.0, 1.0);

	float fabric = clamp(max(is_bot, is_top), 0.0, 1.0);
	float trim_k = clamp(max(bot_trim, top_trim), 0.0, 1.0);
	vec3 fab_col = mix(accent + vec3(knit), trim_col, trim_k * 0.88);

	// Smooth athletic midriff toning matched seamlessly to Ch02_Body skin brightness
	float linea = exp(-pow(mp.x / 0.014, 2.0)) * smoothstep(0.95, 1.03, mp.y) * (1.0 - smoothstep(1.17, 1.21, mp.y)) * step(0.02, mp.z);
	vec3 sk_col = skin_col * (0.84 - 0.035 * linea);
	vec3 col = mix(sk_col, fab_col, fabric);

	if (tube_sh > 0.01) {
		col = mix(col, col * mix(vec3(0.56, 0.80, 0.84), tube_tint * 0.96 + vec3(0.18), 0.45), tube_sh * 0.50);
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.44, 0.46, fabric);
	SPECULAR = 0.46;
	RIM = mix(0.12, 0.22, fabric) + 0.20 * tube_sh;
	RIM_TINT = 0.34;
	METALLIC = 0.0;
}"""
	return _bikini_shader

static func _get_body_skin_shader() -> Shader:
	if _body_skin_shader == null:
		_body_skin_shader = Shader.new()
		_body_skin_shader.code = """shader_type spatial;
uniform sampler2D orig_tex : source_color, filter_linear_mipmap;
uniform sampler2D face_tex : source_color, filter_linear_mipmap;
uniform vec3 skin_tone : source_color = vec3(0.79, 0.56, 0.42);
uniform vec3 swim_accent : source_color = vec3(1.0, 0.35, 0.24);
uniform vec3 swim_trim : source_color = vec3(0.95, 0.98, 0.98);
uniform vec3 tube_tint : source_color = vec3(0.22, 0.88, 0.80);
uniform float is_bikini_body = 0.0;
uniform float is_eye_mesh = 0.0;
uniform float has_orig = 1.0;
uniform float has_face = 0.0;
uniform float eye_y = 1.635;
uniform float face_h = 0.100;
uniform float tube_sh = 0.0;

void fragment() {
	vec3 base_t = has_orig > 0.5 ? texture(orig_tex, UV).rgb : vec3(0.86, 0.72, 0.62);
	if (is_eye_mesh > 0.5 && has_face < 0.5) {
		ALBEDO = base_t;
		ROUGHNESS = 0.18;
		SPECULAR = 0.65;
		RIM = 0.06;
		RIM_TINT = 0.10;
		METALLIC = 0.0;
	} else {
		float rest_y = eye_y - (UV2.y - 0.38) * (face_h * 2.0);
		float lum = dot(base_t, vec3(0.299, 0.587, 0.114));
		float detail = clamp(lum / 0.72, 0.34, 1.06);
		vec3 bronzed = mix(base_t * vec3(0.88, 0.77, 0.70), skin_tone * detail, 0.72);
		float is_pelvis_brief = step(0.71, rest_y) * step(rest_y, 0.96) * (1.0 - smoothstep(0.32, 0.48, lum));
		float ink = (1.0 - smoothstep(0.18, 0.46, lum)) * (1.0 - is_pelvis_brief);
		vec3 col = is_eye_mesh > 0.5 ? skin_tone : mix(bronzed, base_t * 0.85, ink);
		if (is_eye_mesh < 0.5 && is_pelvis_brief > 0.02) {
			if (is_bikini_body > 0.5) {
				float b_trim = smoothstep(0.865, 0.882, rest_y);
				vec3 b_col = mix(swim_accent, swim_trim, b_trim * 0.85);
				col = mix(col, b_col, is_pelvis_brief);
			} else {
				col = mix(col, skin_tone * 0.88, is_pelvis_brief);
			}
		}

		// Rest-pose baked UV2 + COLOR.a keeps the player's selfie 100% locked to the 3D skull across every crouch, turn & wipeout!
		if (has_face > 0.5 && COLOR.a > 0.002) {
			float u = UV2.x;
			float v = UV2.y;
			if (u > 0.004 && u < 0.996 && v > 0.004 && v < 0.996) {
				vec3 f_col = texture(face_tex, clamp(UV2, vec2(0.006), vec2(0.994))).rgb;
				float rx = (u - 0.5) / 0.46;
				float ry = (v - 0.52) / 0.47;
				float r2 = rx * rx + ry * ry;
				float oval = 1.0 - smoothstep(0.68, 1.02, r2);
				float f_mask = clamp(COLOR.a * oval, 0.0, 1.0);
				vec3 clean_skin = skin_tone * (is_eye_mesh > 0.5 ? 0.98 : clamp(detail, 0.78, 1.03));
				col = mix(col, clean_skin, smoothstep(0.04, 0.42, f_mask));
				col = mix(col, f_col, f_mask);
			}
		}

		if (tube_sh > 0.01) {
			col = mix(col, col * mix(vec3(0.56, 0.80, 0.84), tube_tint * 0.96 + vec3(0.18), 0.45), tube_sh * 0.46);
		}
		ALBEDO = col;
		ROUGHNESS = 0.42;
		SPECULAR = 0.44;
		RIM = 0.11 + 0.18 * tube_sh;
		RIM_TINT = 0.28;
		METALLIC = 0.0;
	}
}"""
	return _body_skin_shader

static func _seg_closest(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-6: return a
	return a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0)

static func _clamp_to_seg(p: Vector3, a: Vector3, b: Vector3, r0: float, r1: float, blend: float) -> Vector3:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-6: return p
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	var c := a + ab * t
	var d := p - c
	var dist := d.length()
	var target_r := lerpf(r0, r1, t)
	if dist > target_r and dist > 1e-5:
		return c + (d / dist) * lerpf(dist, target_r, blend)
	return p

static func _get_tight_mesh(orig: Mesh, key: String, cid: String, ms: float, sk_ref: Skeleton3D = null) -> Mesh:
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
	var bp := {}
	if sk_ref != null:
		for bn: String in ["LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand", "Neck", "Head", "LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg"]:
			var bi := sk_ref.find_bone("mixamorig_" + bn)
			if bi >= 0: bp[bn] = sk_ref.get_bone_global_rest(bi).origin * ms
	for i in nv:
		var v := verts[i]
		var mv := v * ms
		if cid == "sophie" and "Cloth" in key:
			# Sculpt baggy poncho sweater tightly onto anatomical female spine, hourglass waist, bust & toned arms
			var arm_zone := absf(mv.x) > 0.155 and mv.y > 1.26
			if arm_zone and bp.has("LeftArm") and bp.has("RightHand"):
				var s_pre := "Left" if mv.x > 0.0 else "Right"
				if (mv.x * (bp[s_pre + "Arm"] as Vector3).x) < 0.0:
					s_pre = "Right" if s_pre == "Left" else "Left"
				var p_a: Vector3 = bp[s_pre + "Arm"]
				var p_f: Vector3 = bp[s_pre + "ForeArm"]
				var p_h: Vector3 = bp[s_pre + "Hand"]
				var d_upper := (mv - _seg_closest(mv, p_a, p_f)).length()
				var d_fore := (mv - _seg_closest(mv, p_f, p_h)).length()
				if d_upper <= d_fore:
					mv = _clamp_to_seg(mv, p_a, p_f, 0.041, 0.033, 0.96)
				else:
					mv = _clamp_to_seg(mv, p_f, p_h, 0.033, 0.0235, 0.96)
				changed = true
			else:
				# Spine-centered anatomical female surfer torso profile (erases wide poncho batwings completely!)
				var sp_z := lerpf(-0.012, -0.048, clampf((mv.y - 0.90) / 0.56, 0.0, 1.0))
				if mv.y > 1.42 and absf(mv.x) < 0.105 and bp.has("Neck"):
					var nk: Vector3 = bp["Neck"]
					var r_nk := Vector2(mv.x - nk.x, mv.z - nk.z).length()
					if r_nk > 0.048:
						var sc_n := lerpf(1.0, 0.048 / r_nk, smoothstep(1.41, 1.48, mv.y) * 0.94)
						mv.x = nk.x + (mv.x - nk.x) * sc_n
						mv.z = nk.z + (mv.z - nk.z) * sc_n
				else:
					var waist_u := sin(PI * clampf((mv.y - 0.88) / 0.36, 0.0, 1.0))
					var bust_u := sin(PI * clampf((mv.y - 1.20) / 0.19, 0.0, 1.0))
					var shld_u := smoothstep(1.30, 1.41, mv.y)
					var max_rx := lerpf(0.128, 0.106, waist_u) + 0.016 * bust_u + 0.036 * shld_u
					var max_rz_f := lerpf(0.082, 0.072, waist_u) + 0.034 * bust_u
					var max_rz_b := lerpf(0.080, 0.068, waist_u) + 0.010 * shld_u
					var dz := mv.z - sp_z
					var rz_lim := max_rz_f if dz >= 0.0 else max_rz_b
					var ell := sqrt(pow(mv.x / max_rx, 2.0) + pow(dz / rz_lim, 2.0))
					if ell > 1.0:
						var k_pull := lerpf(1.0, 1.0 / ell, 0.94)
						mv.x *= k_pull
						mv.z = sp_z + dz * k_pull
					if mv.y < 0.86:
						var drop_k := 1.0 - smoothstep(0.81, 0.86, mv.y)
						mv.y -= 0.052 * drop_k
						mv.x *= 1.0 + 0.22 * drop_k
						mv.z *= 1.0 + 0.16 * drop_k
				changed = true
			v = mv / ms
		elif cid == "remy":
			if "Top" in key:
				# Sculpt baggy T-shirt into athletic V-tapered shirtless male surfer torso & biceps
				if absf(mv.x) > 0.175 and bp.has("LeftArm"):
					var s_pre := "Left" if (mv.x * (bp["LeftArm"] as Vector3).x) >= 0.0 else "Right"
					mv = _clamp_to_seg(mv, bp[s_pre + "Arm"], bp[s_pre + "ForeArm"], 0.050, 0.041, 0.92)
				elif mv.y > 1.42 and absf(mv.x) < 0.125 and bp.has("Neck"):
					var nk_r: Vector3 = bp["Neck"]
					var rn := Vector2(mv.x - nk_r.x, mv.z - nk_r.z).length()
					if rn > 0.058:
						var sn := lerpf(1.0, 0.058 / rn, smoothstep(1.42, 1.50, mv.y) * 0.90)
						mv.x = nk_r.x + (mv.x - nk_r.x) * sn
						mv.z = nk_r.z + (mv.z - nk_r.z) * sn
				else:
					var waist_k := 1.0 - smoothstep(0.90, 1.32, mv.y)
					mv.x *= 1.0 - (0.07 + 0.15 * waist_k)
					mv.z *= 1.0 - (0.08 + 0.18 * waist_k)
				v = mv / ms
				changed = true
			elif "Bottom" in key:
				# Tailored athletic surf boardshorts hugging thighs + slightly raised waistband covering dark inner briefs
				if mv.y < 0.88 and bp.has("LeftUpLeg"):
					var s_pre := "Left" if (mv.x * (bp["LeftUpLeg"] as Vector3).x) >= 0.0 else "Right"
					mv = _clamp_to_seg(mv, bp[s_pre + "UpLeg"], bp[s_pre + "Leg"], 0.084, 0.068, 0.85)
				else:
					mv.x *= 0.93; mv.z *= 0.92
					mv.y += 0.026 * smoothstep(0.88, 0.95, mv.y)
				v = mv / ms
				changed = true
		elif cid == "bryce":
			if "Shirt" in key:
				if absf(mv.x) > 0.18 and bp.has("LeftArm"):
					var s_pre := "Left" if (mv.x * (bp["LeftArm"] as Vector3).x) >= 0.0 else "Right"
					mv = _clamp_to_seg(mv, bp[s_pre + "Arm"], bp[s_pre + "ForeArm"], 0.049, 0.040, 0.88)
				else:
					var wk_b := 1.0 - smoothstep(0.90, 1.30, mv.y)
					mv.x *= 1.0 - (0.05 + 0.12 * wk_b)
					mv.z *= 1.0 - (0.06 + 0.14 * wk_b)
				v = mv / ms; changed = true
			elif "Short" in key and mv.y < 0.88 and bp.has("LeftUpLeg"):
				var s_pre := "Left" if (mv.x * (bp["LeftUpLeg"] as Vector3).x) >= 0.0 else "Right"
				mv = _clamp_to_seg(mv, bp[s_pre + "UpLeg"], bp[s_pre + "Leg"], 0.082, 0.066, 0.82)
				v = mv / ms; changed = true
		elif cid == "kate":
			if "Shirt" in key:
				# Erase bulky rolled-up street blouse elbow cuffs and cinch female 3/2 wetsuit waist
				if absf(mv.x) > 0.165 and bp.has("LeftArm"):
					var s_pre := "Left" if (mv.x * (bp["LeftArm"] as Vector3).x) >= 0.0 else "Right"
					var p_a2: Vector3 = bp[s_pre + "Arm"]; var p_f2: Vector3 = bp[s_pre + "ForeArm"]; var p_h2: Vector3 = bp[s_pre + "Hand"]
					if (mv - _seg_closest(mv, p_a2, p_f2)).length() <= (mv - _seg_closest(mv, p_f2, p_h2)).length():
						mv = _clamp_to_seg(mv, p_a2, p_f2, 0.043, 0.034, 0.94)
					else:
						mv = _clamp_to_seg(mv, p_f2, p_h2, 0.034, 0.025, 0.94)
				else:
					var wk_k := sin(PI * clampf((mv.y - 0.90) / 0.36, 0.0, 1.0))
					mv.x *= 1.0 - (0.07 + 0.13 * wk_k)
					mv.z *= 1.0 - (0.08 + 0.15 * wk_k)
				v = mv / ms; changed = true
			elif "Pant" in key and mv.y < 0.88 and bp.has("LeftUpLeg"):
				var s_pre := "Left" if (mv.x * (bp["LeftUpLeg"] as Vector3).x) >= 0.0 else "Right"
				var p_ul: Vector3 = bp[s_pre + "UpLeg"]; var p_lg: Vector3 = bp[s_pre + "Leg"]
				if mv.y >= p_lg.y:
					mv = _clamp_to_seg(mv, p_ul, p_lg, 0.078, 0.056, 0.78)
				v = mv / ms; changed = true
		elif cid == "adam":
			if "Hoodie" in key:
				# Eliminate street hoodie lump strictly around neck (|x| < 0.145) so T-pose shoulders/arms never pinch!
				if mv.y > 1.42 and absf(mv.x) < 0.145 and bp.has("Neck"):
					var nk_a: Vector3 = bp["Neck"]
					mv.y = minf(mv.y, 1.50)
					var ra := Vector2(mv.x - nk_a.x, mv.z - nk_a.z).length()
					if ra > 0.056:
						var sa := lerpf(1.0, 0.056 / ra, smoothstep(1.42, 1.47, mv.y) * 0.95)
						mv.x = nk_a.x + (mv.x - nk_a.x) * sa
						mv.z = nk_a.z + (mv.z - nk_a.z) * sa
				elif absf(mv.x) >= 0.18 and bp.has("LeftArm"):
					var s_pre := "Left" if (mv.x * (bp["LeftArm"] as Vector3).x) >= 0.0 else "Right"
					var pa3: Vector3 = bp[s_pre + "Arm"]; var pf3: Vector3 = bp[s_pre + "ForeArm"]; var ph3: Vector3 = bp[s_pre + "Hand"]
					if (mv - _seg_closest(mv, pa3, pf3)).length() <= (mv - _seg_closest(mv, pf3, ph3)).length():
						mv = _clamp_to_seg(mv, pa3, pf3, 0.052, 0.042, 0.88)
					else:
						mv = _clamp_to_seg(mv, pf3, ph3, 0.042, 0.030, 0.90)
				else:
					var hk := 1.0 - smoothstep(0.98, 1.24, mv.y)
					mv.x *= 1.0 - (0.06 + 0.12 * hk)
					mv.z *= 1.0 - (0.07 + 0.14 * hk)
				v = mv / ms; changed = true
			elif "Pants" in key and mv.y < 0.88:
				var pk := smoothstep(0.15, 0.55, mv.y)
				v.x = signf(v.x) * lerpf(absf(v.x), 0.088 / ms + maxf(0.0, absf(mv.x) - 0.088) * 0.58, 0.52 * pk)
				v.z *= 1.0 - 0.14 * pk
				changed = true
		verts[i] = v
	var uv2_t := PackedVector2Array(); uv2_t.resize(nv)
	var col_t := PackedColorArray(); col_t.resize(nv)
	for i in nv:
		var mvt := verts[i] * ms
		uv2_t[i] = Vector2(mvt.x, mvt.y)
		col_t[i] = Color(1.0, 1.0, 1.0, clampf((mvt.z + 0.5) * 0.5, 0.0, 1.0))
	var out_arr := []; out_arr.resize(Mesh.ARRAY_MAX)
	for sl in Mesh.ARRAY_MAX:
		if sl < arr.size() and arr[sl] != null:
			out_arr[sl] = arr[sl]
	out_arr[Mesh.ARRAY_VERTEX] = verts
	out_arr[Mesh.ARRAY_TEX_UV2] = uv2_t
	out_arr[Mesh.ARRAY_COLOR] = col_t
	# Recompute true outward smooth welded vertex normals when sculpting skin-tight torsos!
	if (cid == "sophie" and "Cloth" in key) or (cid == "remy" and "Top" in key) or (cid == "kate" and "Shirt" in key) or (cid == "adam" and "Hoodie" in key):
		var idx_arr: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx_arr.size() >= 3:
			var nrms := PackedVector3Array(); nrms.resize(nv)
			for ni in nv: nrms[ni] = Vector3.ZERO
			var nt := idx_arr.size() / 3
			for ti in nt:
				var i0 := idx_arr[ti * 3]; var i1 := idx_arr[ti * 3 + 1]; var i2 := idx_arr[ti * 3 + 2]
				var fn := (verts[i2] - verts[i0]).cross(verts[i1] - verts[i0])
				nrms[i0] += fn; nrms[i1] += fn; nrms[i2] += fn
			# Weld seam normals across coincident UV-split vertices (quantized to ~1.5mm)
			var weld := {}
			for ni in nv:
				var vp := verts[ni] * ms
				var wk := Vector3i(roundi(vp.x * 650.0), roundi(vp.y * 650.0), roundi(vp.z * 650.0))
				weld[wk] = (weld.get(wk, Vector3.ZERO) as Vector3) + nrms[ni]
			for ni in nv:
				var vp := verts[ni] * ms
				var wk := Vector3i(roundi(vp.x * 650.0), roundi(vp.y * 650.0), roundi(vp.z * 650.0))
				var wn: Vector3 = weld[wk]
				nrms[ni] = wn.normalized() if wn.length_squared() > 1e-10 else Vector3.UP
			out_arr[Mesh.ARRAY_NORMAL] = nrms
			out_arr[Mesh.ARRAY_TANGENT] = null
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones.size() == nv * 8 else 0
	var nm := ArrayMesh.new()
	nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr, [], {}, flags)
	nm.surface_set_material(0, am.surface_get_material(0))
	_tight_meshes[key] = nm
	return nm

static func _get_face_mapped_body_mesh(orig: Mesh, key: String, cid: String, ms: float, is_eyes: bool) -> Mesh:
	if _face_body_meshes.has(key):
		return _face_body_meshes[key]
	var am := orig as ArrayMesh
	if am == null or am.get_surface_count() == 0:
		_face_body_meshes[key] = orig
		return orig
	var fcfg: Dictionary = FACE_CFG.get(cid, FACE_CFG.remy)
	var eye_y := float(fcfg.eye_y)
	var neck_y := float(fcfg.neck_y)
	var fz := float(fcfg.fz)
	var fw := float(fcfg.fw)
	var fh := float(fcfg.fh)
	var nm := ArrayMesh.new()
	for si in am.get_surface_count():
		var arr := am.surface_get_arrays(si)
		var verts: PackedVector3Array = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		var nv := verts.size()
		var nrms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uv2 := PackedVector2Array(); uv2.resize(nv)
		var cols := PackedColorArray(); cols.resize(nv)
		for i in nv:
			var mv := verts[i] * ms
			if cid == "remy" and not is_eyes and mv.y > 0.88 and mv.y < 1.38 and absf(mv.x) < 0.16:
				verts[i].z -= 0.020 / ms
				mv = verts[i] * ms
			var mn := nrms[i] if i < nrms.size() else Vector3.BACK
			var u := 0.5 + mv.x / (fw * 2.0)
			var v_uv := 0.38 - (mv.y - eye_y) / (fh * 2.0)
			var z_w := smoothstep(fz, fz + 0.026, mv.z)
			var y_w := smoothstep(neck_y, neck_y + 0.030, mv.y)
			var n_w := smoothstep(-0.08, 0.22, mn.z) if is_eyes else smoothstep(0.04, 0.38, mn.z)
			var front_w := clampf(z_w * y_w * n_w, 0.0, 1.0)
			uv2[i] = Vector2(u, v_uv)
			cols[i] = Color(1.0, 1.0, 1.0, front_w)
		var out_arr := []; out_arr.resize(Mesh.ARRAY_MAX)
		for sl in Mesh.ARRAY_MAX:
			if sl < arr.size() and arr[sl] != null:
				out_arr[sl] = arr[sl]
		out_arr[Mesh.ARRAY_TEX_UV2] = uv2
		out_arr[Mesh.ARRAY_COLOR] = cols
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES] if arr[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones.size() == nv * 8 else 0
		nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr, [], {}, flags)
		nm.surface_set_material(si, am.surface_get_material(si))
	_face_body_meshes[key] = nm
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
		var sole_y := minf(p_toe.y, p_end.y) - 0.010 * sc
		var rad := (0.044 if is_bootie else 0.036) * sc
		var ank_y := p_ank.y + (0.082 * sc if is_bootie else 0.012 * sc)
		var heel_p := Vector3(p_ank.x, sole_y + rad * 0.56, p_ank.z) - fwd_f * (0.038 * sc)
		var ank_p := Vector3(p_ank.x, ank_y, p_ank.z)
		var mid_p := Vector3(lerpf(p_ank.x, p_toe.x, 0.50), sole_y + rad * 0.66, lerpf(p_ank.z, p_toe.z, 0.50))
		var ball_p := Vector3(p_toe.x, sole_y + rad * 0.46, p_toe.z)
		var tip_p := Vector3(p_toe.lerp(p_end, 0.72).x, sole_y + rad * 0.34, p_toe.lerp(p_end, 0.72).z) + fwd_f * (0.005 * sc)

		var slices := [
			[ank_p, rad * (1.22 if is_bootie else 0.92), rad * (1.25 if is_bootie else 0.95)],
			[heel_p.lerp(ank_p, 0.5), rad * 1.06, rad * 1.15],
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
		if "Head" in nm or "Hair" in nm or "Eyelas" in nm or "Eye" in nm or "Beard" in nm:
			head_meshes.append(m3)
		if "Eyelas" in nm or "Beard" in nm:
			face_overlay_meshes.append(m3)

		var is_apparel := ("Top" in nm or "Shirt" in nm or "Cloth" in nm or "Hoodie" in nm or "Pant" in nm or "Bottom" in nm or "Short" in nm)
		if is_apparel:
			m3.mesh = _get_tight_mesh(m3.mesh, char_id + "_" + nm, char_id, model_scale, sk)
			var def_skin: Color = SKIN_TONES.get(char_id, Color("#c98e6b"))
			if char_id == "sophie":
				var bm := ShaderMaterial.new(); bm.shader = _get_bikini_shader()
				bm.set_shader_parameter("skin_col", def_skin)
				bm.set_shader_parameter("ms", model_scale)
				bm.set_shader_parameter("accent", Color("#ff5a3c"))
				bm.set_shader_parameter("trim_col", Color("#f3faf9"))
				m3.material_override = bm
				cloth_mats.append(bm); bikini_mats.append(bm)
				continue
			var sm := ShaderMaterial.new(); sm.shader = surf_sh
			var mode_v := 0.0
			if "Short" in nm or "Bottom" in nm: mode_v = 2.0
			elif "Shirt" in nm or "Top" in nm:
				mode_v = 3.0 if char_id == "remy" else (0.0 if char_id == "kate" else 1.0)
			sm.set_shader_parameter("ms", model_scale)
			sm.set_shader_parameter("mode", mode_v)
			sm.set_shader_parameter("skin_col", def_skin)
			sm.set_shader_parameter("accent", Color("#ff5a3c"))
			sm.set_shader_parameter("neo_col", Color("#141b22"))
			sm.set_shader_parameter("trim_col", Color("#f3faf9"))
			m3.material_override = sm
			cloth_mats.append(sm)
			continue

		if "Body" in nm or nm == "Eyes":
			var is_eyes_m := nm == "Eyes"
			var orig_m := m3.get_active_material(0)
			var orig_tex: Texture2D = null
			if orig_m is BaseMaterial3D:
				orig_tex = (orig_m as BaseMaterial3D).albedo_texture
			m3.mesh = _get_face_mapped_body_mesh(m3.mesh, char_id + "_face_" + nm, char_id, model_scale, is_eyes_m)
			var bsm := ShaderMaterial.new(); bsm.shader = _get_body_skin_shader()
			bsm.set_shader_parameter("has_orig", 1.0 if orig_tex != null else 0.0)
			if orig_tex != null:
				bsm.set_shader_parameter("orig_tex", orig_tex)
			var fcfg: Dictionary = FACE_CFG.get(char_id, FACE_CFG.remy)
			bsm.set_shader_parameter("skin_tone", SKIN_TONES.get(char_id, Color("#c98e6b")))
			bsm.set_shader_parameter("is_bikini_body", 1.0 if char_id == "sophie" else 0.0)
			bsm.set_shader_parameter("is_eye_mesh", 1.0 if is_eyes_m else 0.0)
			bsm.set_shader_parameter("swim_accent", Color("#ff5a3c"))
			bsm.set_shader_parameter("swim_trim", Color("#f3faf9"))
			bsm.set_shader_parameter("eye_y", float(fcfg.eye_y))
			bsm.set_shader_parameter("face_h", float(fcfg.fh))
			m3.material_override = bsm
			body_skin_mats.append(bsm)
			continue

		for si in m3.mesh.get_surface_count():
			var orig := m3.get_active_material(si)
			if orig == null: continue
			if not seen.has(orig):
				var dup := orig.duplicate() as BaseMaterial3D
				seen[orig] = dup
				if dup:
					if "Eyelas" in nm or "Hair" in nm:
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

func set_custom_face(face_tex: Texture2D, skin_col: Color) -> void:
	has_custom_face = face_tex != null
	var use_skin: Color = skin_col if has_custom_face else SKIN_TONES.get(char_id, Color("#c98e6b"))
	custom_skin_col = use_skin
	for bsm in body_skin_mats:
		bsm.set_shader_parameter("has_face", 1.0 if has_custom_face else 0.0)
		bsm.set_shader_parameter("skin_tone", use_skin)
		if has_custom_face:
			bsm.set_shader_parameter("face_tex", face_tex)
	for sm in cloth_mats:
		sm.set_shader_parameter("skin_col", use_skin)
	if char_id != "adam":
		for fm in foot_mats:
			fm.albedo_color = use_skin
	var show_ov := (first_person == 0) and not has_custom_face
	for om in face_overlay_meshes:
		if om != null: om.visible = show_ov

func _emit_ring_quad(st: SurfaceTool, c_ref: Vector3, p00: Vector3, p01: Vector3, p10: Vector3, p11: Vector3) -> void:
	var out_d := ((p00 + p01 + p10 + p11) * 0.25 - c_ref)
	if (p10 - p00).cross(p11 - p00).dot(out_d) >= 0.0:
		st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p11)
		st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p01)
	else:
		st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p10)
		st.add_vertex(p00); st.add_vertex(p01); st.add_vertex(p11)

func _add_bone_loft_world(bn: String, rings_w: Array, mat_o: Material, segs := 18) -> void:
	var bi: int = B.get(bn, -1)
	if bi < 0: return
	var inv := 1.0 / model_scale
	var b_inv := sk.get_bone_global_rest(bi).affine_inverse()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in rings_w.size() - 1:
		var c0: Vector3 = rings_w[ri][0]; var rx0: float = float(rings_w[ri][1]) * inv; var rz0: float = float(rings_w[ri][2]) * inv
		var c1: Vector3 = rings_w[ri + 1][0]; var rx1: float = float(rings_w[ri + 1][1]) * inv; var rz1: float = float(rings_w[ri + 1][2]) * inv
		var c_loc := b_inv * c0.lerp(c1, 0.5)
		for si in segs:
			var a0 := float(si) / float(segs) * TAU
			var a1 := float(si + 1) / float(segs) * TAU
			var p00: Vector3 = b_inv * (c0 + Vector3(cos(a0) * rx0, 0.0, sin(a0) * rz0))
			var p01: Vector3 = b_inv * (c0 + Vector3(cos(a1) * rx0, 0.0, sin(a1) * rz0))
			var p10: Vector3 = b_inv * (c1 + Vector3(cos(a0) * rx1, 0.0, sin(a0) * rz1))
			var p11: Vector3 = b_inv * (c1 + Vector3(cos(a1) * rx1, 0.0, sin(a1) * rz1))
			_emit_ring_quad(st, c_loc, p00, p01, p10, p11)
	st.generate_normals()
	var att := BoneAttachment3D.new(); att.bone_name = bn; sk.add_child(att)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat_o
	att.add_child(mi)

func _add_sophie_bikini_body() -> void:
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("#c89f89")
	smat.roughness = 0.76; smat.metallic_specular = 0.14
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.rim_enabled = true; smat.rim = 0.05; smat.rim_tint = 0.12
	skin_mats.append(smat); base_colors[smat] = smat.albedo_color

	var top_mat := StandardMaterial3D.new(); top_mat.albedo_color = Color("#ff5a3c")
	top_mat.roughness = 0.44; top_mat.metallic_specular = 0.44
	top_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	top_mat.rim_enabled = true; top_mat.rim = 0.22; top_mat.rim_tint = 0.36
	bikini_top_mats.append(top_mat); base_colors[top_mat] = top_mat.albedo_color

	# Smooth anatomical female pelvis -> slim waist -> ribcage -> tapered neck/shoulders (recessed cleanly under bikini bottoms & bra)
	_add_bone_loft_world("mixamorig_Hips", [
		[Vector3(0.0, 0.88, -0.008), 0.128, 0.072],
		[Vector3(0.0, 0.96, -0.010), 0.122, 0.078],
		[Vector3(0.0, 1.06, -0.014), 0.112, 0.078],
	], smat, 18)
	_add_bone_loft_world("mixamorig_Spine", [
		[Vector3(0.0, 1.04, -0.012), 0.114, 0.079],
		[Vector3(0.0, 1.13, -0.020), 0.116, 0.082],
		[Vector3(0.0, 1.22, -0.030), 0.128, 0.086],
	], smat, 18)
	_add_bone_loft_world("mixamorig_Spine1", [
		[Vector3(0.0, 1.20, -0.028), 0.126, 0.085],
		[Vector3(0.0, 1.29, -0.038), 0.132, 0.086],
		[Vector3(0.0, 1.38, -0.048), 0.146, 0.082],
	], smat, 18)
	_add_bone_loft_world("mixamorig_Spine2", [
		[Vector3(0.0, 1.36, -0.048), 0.146, 0.082],
		[Vector3(0.0, 1.42, -0.056), 0.130, 0.068],
		[Vector3(0.0, 1.48, -0.060), 0.058, 0.052],
	], smat, 18)

	# Sculpted 3D two-piece bikini bra strictly forward/outside ribcage + twin halter shoulder straps
	_add_bone_loft_world("mixamorig_Spine1", [
		[Vector3(0.0, 1.240, -0.022), 0.144, 0.116],
		[Vector3(0.0, 1.298, -0.014), 0.154, 0.132],
		[Vector3(0.0, 1.358, -0.026), 0.148, 0.114],
	], top_mat, 18)
	for sx: float in [-0.066, 0.066]:
		_add_bone_loft_world("mixamorig_Spine2", [
			[Vector3(sx, 1.348, -0.032), 0.014, 0.104],
			[Vector3(sx * 0.86, 1.440, -0.048), 0.013, 0.070],
		], top_mat, 10)

	# Seamless rounded shoulders, upper arms & upper forearms bridging Shoulder -> Arm -> ForeArm -> Ch02_Body wrists
	var inv := 1.0 / model_scale
	var add_seg_limb := func(bn: String, p0_w: Vector3, p1_w: Vector3, r0_w: float, r1_w: float) -> void:
		var bi: int = B.get(bn, -1)
		if bi < 0: return
		var b_inv := sk.get_bone_global_rest(bi).affine_inverse()
		var d := (p1_w - p0_w).normalized()
		var u := d.cross(Vector3.BACK).normalized()
		if u.length_squared() < 0.01: u = Vector3.UP
		var s_v := d.cross(u).normalized()
		var st_a := SurfaceTool.new(); st_a.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs := 14
		var pts := [
			[p0_w, r0_w * inv],
			[p0_w.lerp(p1_w, 0.50), lerpf(r0_w, r1_w, 0.50) * inv],
			[p1_w, r1_w * inv],
		]
		for ri in pts.size() - 1:
			var q0: Vector3 = pts[ri][0]; var qr0: float = float(pts[ri][1])
			var q1: Vector3 = pts[ri + 1][0]; var qr1: float = float(pts[ri + 1][1])
			var c_loc := b_inv * q0.lerp(q1, 0.5)
			for si in segs:
				var th0 := float(si) / float(segs) * TAU; var th1 := float(si + 1) / float(segs) * TAU
				var o00 := (u * cos(th0) + s_v * sin(th0)) * qr0
				var o01 := (u * cos(th1) + s_v * sin(th1)) * qr0
				var o10 := (u * cos(th0) + s_v * sin(th0)) * qr1
				var o11 := (u * cos(th1) + s_v * sin(th1)) * qr1
				_emit_ring_quad(st_a, c_loc, b_inv * (q0 + o00), b_inv * (q0 + o01), b_inv * (q1 + o10), b_inv * (q1 + o11))
		st_a.generate_normals()
		var att := BoneAttachment3D.new(); att.bone_name = bn; sk.add_child(att)
		var ami := MeshInstance3D.new(); ami.mesh = st_a.commit(); ami.material_override = smat
		att.add_child(ami)

	for sg_s: String in ["Left", "Right"]:
		var shi: int = B.get("mixamorig_%sShoulder" % sg_s, -1)
		var ai: int = B.get("mixamorig_%sArm" % sg_s, -1)
		var fi: int = B.get("mixamorig_%sForeArm" % sg_s, -1)
		var hi: int = B.get("mixamorig_%sHand" % sg_s, -1)
		if ai < 0 or fi < 0 or hi < 0: continue
		var sh_w := sk.get_bone_global_rest(shi).origin if shi >= 0 else sk.get_bone_global_rest(ai).origin
		var a_w := sk.get_bone_global_rest(ai).origin
		var f_w := sk.get_bone_global_rest(fi).origin
		var h_w := sk.get_bone_global_rest(hi).origin
		var da := (f_w - a_w).normalized()
		var df := (h_w - f_w).normalized()
		add_seg_limb.call("mixamorig_%sShoulder" % sg_s, sh_w.lerp(a_w, 0.15), a_w + da * 0.015 * inv, 0.046, 0.042)
		add_seg_limb.call("mixamorig_%sArm" % sg_s, a_w - da * 0.005 * inv, f_w + da * 0.020 * inv, 0.042, 0.033)
		add_seg_limb.call("mixamorig_%sForeArm" % sg_s, f_w - df * 0.020 * inv, f_w.lerp(h_w, 0.72), 0.033, 0.026)
		var deltoid_sph := SphereMesh.new(); deltoid_sph.radius = 0.044 * inv; deltoid_sph.height = 0.088 * inv; deltoid_sph.radial_segments = 10; deltoid_sph.rings = 6
		var d_att := BoneAttachment3D.new(); d_att.bone_name = "mixamorig_%sArm" % sg_s; sk.add_child(d_att)
		var dmi := MeshInstance3D.new(); dmi.mesh = deltoid_sph; dmi.material_override = smat; d_att.add_child(dmi)

func set_style(swim_col: Color, hair_col: Color) -> void:
	var orig_hair := hair_col.is_equal_approx(Color.WHITE)
	var trim := Color("#102530") if swim_col.get_luminance() > 0.62 else Color("#f3faf9")
	for sm in cloth_mats:
		sm.set_shader_parameter("accent", swim_col)
		sm.set_shader_parameter("trim_col", trim)
	for bsm in body_skin_mats:
		bsm.set_shader_parameter("swim_accent", swim_col)
		bsm.set_shader_parameter("swim_trim", trim)
	for bm in bikini_top_mats:
		bm.albedo_color = swim_col
		base_colors[bm] = swim_col
	for hm in hair_mats:
		var hc: Color = base_colors.get(hm, Color.WHITE)
		hm.albedo_color = hc if orig_hair else hc * Color.WHITE.lerp(hair_col, 0.76)

func set_barrel_shade(sh: float, glow_c := Color(0.22, 0.88, 0.80)) -> void:
	var sk_sh := clampf((sh - 0.16) / 0.84, 0.0, 1.0)
	var tint := Color.WHITE.lerp(glow_c * 0.52 + Color(0.46, 0.44, 0.42), sk_sh * 0.38)
	for sm in cloth_mats:
		sm.set_shader_parameter("tube_sh", sk_sh)
		sm.set_shader_parameter("tube_tint", glow_c)
	for bsm in body_skin_mats:
		bsm.set_shader_parameter("tube_sh", sk_sh)
		bsm.set_shader_parameter("tube_tint", glow_c)
	for bm in skin_mats:
		var bc: Color = base_colors.get(bm, Color.WHITE)
		bm.albedo_color = bc * tint
	for tm in bikini_top_mats:
		var tc: Color = base_colors.get(tm, Color("#ff5a3c"))
		tm.albedo_color = tc * tint

func set_first_person(fp_mode: int) -> void:
	first_person = fp_mode
	visible = fp_mode != 2
	var show_hd := fp_mode == 0
	for hm in head_meshes:
		if hm != null:
			if has_custom_face and hm in face_overlay_meshes:
				hm.visible = false
			else:
				hm.visible = show_hd
	if sk:
		var hs := 0.001 if fp_mode == 1 else 1.0
		var ns := 0.25 if fp_mode == 1 else 1.0
		if B.has("mixamorig_Head"): sk.set_bone_pose_scale(B["mixamorig_Head"], Vector3.ONE * hs)
		if B.has("mixamorig_Neck"): sk.set_bone_pose_scale(B["mixamorig_Neck"], Vector3.ONE * ns)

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

func apply_pose(base: Vector3, f: Vector3, nb: Vector3, upv: Vector3, ch: Vector3, G: float, tt: float, pad: float, push: float, air: float, carve: float, comp: float, crouch_in: float, wall_touch: float, claim: float, strk_k: float, wiping: bool, pad_ph := -1.0, air_k := 0.0, kick_k := 0.0, kick_alt := 0, grab_k := 0.0, studio_k := 0.0) -> Array[Vector3]:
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
	var pop_k := clampf(push * (1.0 - maxf(0.0, pad - 0.85) * 3.0), 0.0, 1.0)
	var use_pad := smoothstep(0.45, 0.85, pad)
	var p_basis := stand_b.slerp(pad_b, use_pad).orthonormalized()
	var scaled_b := p_basis * Basis.from_scale(Vector3.ONE * (model_scale * G))

	if not wiping and pad > 0.62:
		# Athletic prone freestyle crawl -> dynamic rails push-up into pop-up crouch
		var arch := lerpf(-0.24, -0.52, push)
		_rot_bone("mixamorig_Spine", Vector3.RIGHT, arch * 0.35 + 0.35 * pop_k)
		_rot_bone("mixamorig_Spine1", Vector3.RIGHT, arch * 0.35 + 0.45 * pop_k)
		_rot_bone("mixamorig_Spine2", Vector3.RIGHT, arch * 0.30 + 0.30 * pop_k)
		_rot_bone("mixamorig_Neck", Vector3.RIGHT, -0.26 - 0.25 * pop_k)
		_rot_bone("mixamorig_Head", Vector3.RIGHT, -0.28 - 0.20 * pop_k)
		var tuck_leg := maxf(0.0, push - 0.25) / 0.75
		_rot_bone("mixamorig_LeftUpLeg", Vector3.RIGHT, -1.05 * tuck_leg)
		_rot_bone("mixamorig_RightUpLeg", Vector3.RIGHT, -0.68 * tuck_leg)
		_rot_bone("mixamorig_LeftLeg", Vector3.RIGHT, 0.10 + 1.55 * tuck_leg)
		_rot_bone("mixamorig_RightLeg", Vector3.RIGHT, 0.10 + 1.25 * tuck_leg)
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

		var hs_p := 0.001 if first_person == 1 else 1.0
		var ns_p := 0.25 if first_person == 1 else 1.0
		if B.has("mixamorig_Head"): sk.set_bone_pose_scale(B["mixamorig_Head"], Vector3.ONE * hs_p)
		if B.has("mixamorig_Neck"): sk.set_bone_pose_scale(B["mixamorig_Neck"], Vector3.ONE * ns_p)
		sk.force_update_all_bone_transforms()
		var pop_lift := nb * (lerpf(0.145, 0.16, push) * G) - f * (lerpf(0.94, 0.24, push) * G)
		transform = Transform3D(scaled_b, base + pop_lift)
		var pf_i: int = B.get("mixamorig_RightFoot", -1)
		back_ankle_w = (transform * sk.get_bone_global_pose(pf_i).origin) if pf_i >= 0 else (base - f * (0.9 * G))

	elif not wiping:
		var w := 1.0 - use_pad
		var fl_w := float(st.flow)
		var front_left := stand_x.dot(f) > 0.0
		var fl := 1.0 if front_left else -1.0
		var front_side := "Left" if front_left else "Right"
		var back_side := "Right" if front_left else "Left"
		var st_m := 1.0 - studio_k
		var stagger := float(st.stagger) * w * (1.0 - 0.35 * claim) * lerpf(1.0, 0.72, studio_k)
		var breathe := (sin(tt * 2.1 * fl_w) * 0.05 + cos(tt * 3.4 * fl_w) * 0.025) * lerpf(1.0, 0.25, studio_k)
		var knee_flex := (0.10 + clampf(crouch_in * 0.28 + comp * 0.26, 0.0, 0.42) * st_m) * w * (1.0 - 0.7 * claim)
		var air_tuck := clampf(maxf(air_k * 0.56, grab_k), 0.0, 1.0) if cur_state == "air" else 0.0
		var layback := clampf((absf(carve) - 0.48) / 0.52, 0.0, 1.0) * (1.0 - wall_touch) * (1.0 - air_tuck) * (1.0 - claim) * st_m
		var pigdog := clampf(wall_touch, 0.0, 1.0) * (1.0 - air_tuck) * (1.0 - claim) * st_m

		# Stance width, pigdog drop-knee in barrels & athletic knee-tuck on aerials
		_rot_bone("mixamorig_%sUpLeg" % front_side, Vector3.BACK, fl * stagger * (1.0 - 0.25 * air_tuck))
		_rot_bone("mixamorig_%sLeg" % front_side, Vector3.BACK, -fl * stagger * 0.55)
		_rot_bone("mixamorig_%sUpLeg" % back_side, Vector3.BACK, -fl * stagger * (1.15 - 0.25 * pigdog))
		_rot_bone("mixamorig_%sLeg" % back_side, Vector3.BACK, fl * stagger * 0.60)
		var dk := clampf(crouch_in * 0.24 * st_m + maxf(-carve, 0.0) * 0.26 * st_m + 0.34 * pigdog, 0.0, 0.72) * w * (1.0 - claim)
		var comp_k := comp * st_m * w * (1.0 - claim)
		_rot_bone("mixamorig_%sUpLeg" % back_side, Vector3.RIGHT, dk + knee_flex * 0.40 + 0.22 * comp_k - 1.02 * air_tuck)
		_rot_bone("mixamorig_%sLeg" % back_side, Vector3.RIGHT, knee_flex * 0.72 + 0.45 * pigdog + 0.32 * comp_k + 1.52 * air_tuck)
		_rot_bone("mixamorig_%sUpLeg" % front_side, Vector3.RIGHT, -knee_flex * 0.48 - 0.18 * comp_k - 1.08 * air_tuck + 0.22 * layback)
		_rot_bone("mixamorig_%sLeg" % front_side, Vector3.RIGHT, knee_flex * 0.85 * (1.0 - 0.45 * layback) + 0.26 * comp_k + 1.58 * air_tuck)

		# Kinetic hip-to-shoulder surfing chain: hips lead into the carve, upper spine & arms counter-rotate cleanly
		var swing := sin(tt * 1.85 * fl_w) * st_m
		var torso_turn := (fl * (0.16 + 0.38 * carve + 0.24 * layback * signf(carve)) + 0.13 * swing) * w * (1.0 - claim)
		_rot_bone("mixamorig_Hips", Vector3.UP, -torso_turn * 0.28)
		_rot_bone("mixamorig_Spine", Vector3.UP, torso_turn * 0.36)
		_rot_bone("mixamorig_Spine1", Vector3.UP, torso_turn * 0.52)
		_rot_bone("mixamorig_Spine2", Vector3.UP, torso_turn * 0.50)
		var fwd_lean := (float(st.spine_fwd) * lerpf(1.0, 0.45, studio_k) + 0.16 * crouch_in * st_m + 0.18 * comp_k + 0.24 * pigdog - 0.12 * carve * st_m - 0.28 * layback + 0.42 * air_tuck + breathe) * w * (1.0 - claim)
		_rot_bone("mixamorig_Spine1", Vector3.RIGHT, fwd_lean * 0.45)
		_rot_bone("mixamorig_Spine2", Vector3.RIGHT, fwd_lean * 0.55)
		_rot_bone("mixamorig_Neck", Vector3.UP, (fl * 0.24 + 0.18 * carve * st_m) * w * (1.0 - claim * 0.6))
		_rot_bone("mixamorig_Head", Vector3.UP, (fl * 0.28 + 0.20 * carve * st_m) * w * (1.0 - claim * 0.6))
		if studio_k > 0.05:
			_rot_bone("mixamorig_Head", Vector3.RIGHT, -fwd_lean * 0.92 * studio_k)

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
			var a_up := float(st.arm_up) * lerpf(1.0, 0.75, studio_k)
			var a_fw := float(st.arm_fwd) * lerpf(1.0, 0.70, studio_k)
			var el_b := float(st.elbow) * lerpf(1.0, 0.85, studio_k)
			var groove_f := (sin(tt * 1.9 * fl_w) * 0.12 + cos(tt * 3.1 * fl_w) * 0.05) * st_m
			var groove_b := (cos(tt * 1.75 * fl_w) * 0.14 + sin(tt * 2.8 * fl_w) * 0.05) * st_m
			var lift_f := (a_up + (0.28 * maxf(carve, 0.0) + 0.14 * comp_k) * st_m + 0.28 * layback + groove_f * 0.45) * w
			var lift_b := (a_up * 0.92 + (0.28 * maxf(-carve, 0.0) + crouch_in * 0.16 + 0.12 * comp_k) * st_m + 0.32 * layback + groove_b * 0.45) * w
			_rot_bone("mixamorig_%sArm" % front_side, Vector3.BACK, fl * lerpf(lift_f, -0.35, pigdog * 0.85))
			_rot_bone("mixamorig_%sArm" % front_side, Vector3.UP, -fl * lerpf(a_fw + 0.30 * carve * st_m + groove_f, 0.55, pigdog * 0.8))
			_rot_bone("mixamorig_%sForeArm" % front_side, Vector3.UP, -fl * lerpf(el_b + 0.14 * sin(tt * 2.4 * fl_w) * st_m, 0.82, pigdog * 0.8))
			_rot_bone("mixamorig_%sArm" % back_side, Vector3.BACK, -fl * lerpf(lift_b, -0.18, wall_touch))
			_rot_bone("mixamorig_%sArm" % back_side, Vector3.UP, fl * lerpf(a_fw * 0.7 - 0.22 * carve * st_m + groove_b, -0.45, wall_touch))
			_rot_bone("mixamorig_%sForeArm" % back_side, Vector3.UP, fl * lerpf(el_b * 0.85 + 0.12 * cos(tt * 2.1 * fl_w) * st_m, 0.16, wall_touch))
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

		var hs_r := 0.001 if first_person == 1 else 1.0
		var ns_r := 0.25 if first_person == 1 else 1.0
		if B.has("mixamorig_Head"): sk.set_bone_pose_scale(B["mixamorig_Head"], Vector3.ONE * hs_r)
		if B.has("mixamorig_Neck"): sk.set_bone_pose_scale(B["mixamorig_Neck"], Vector3.ONE * ns_r)
		sk.force_update_all_bone_transforms()

		# Exact per-frame dual-foot sole leveling + grounding directly onto 0.068*G surfboard wax
		var stand_sb := stand_b * Basis.from_scale(Vector3.ONE * (model_scale * G))
		var boot_pad := 0.009 if char_id == "adam" else 0.002
		if use_pad < 0.15 and air_tuck < 0.15 and kick_k < 0.05:
			var lfi: int = B.get("mixamorig_LeftFoot", -1); var rfi: int = B.get("mixamorig_RightFoot", -1)
			if lfi >= 0 and rfi >= 0:
				var ly: float = (stand_sb * sk.get_bone_global_pose(lfi).origin).dot(nb)
				var ry: float = (stand_sb * sk.get_bone_global_pose(rfi).origin).dot(nb)
				var dh := absf(ly - ry)
				if dh > 0.008 * G:
					var hi_s := "Left" if ly > ry else "Right"
					var lo_s := "Right" if ly > ry else "Left"
					var ext := clampf(dh * 1.15, 0.0, 0.20)
					_rot_bone("mixamorig_%sLeg" % hi_s, Vector3.RIGHT, -ext)
					_rot_bone("mixamorig_%sLeg" % lo_s, Vector3.RIGHT, ext * 0.45)
					sk.force_update_all_bone_transforms()
		var min_sole_nb := 999.0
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
		var hs_w := 0.001 if first_person == 1 else 1.0
		var ns_w := 0.25 if first_person == 1 else 1.0
		if B.has("mixamorig_Head"): sk.set_bone_pose_scale(B["mixamorig_Head"], Vector3.ONE * hs_w)
		if B.has("mixamorig_Neck"): sk.set_bone_pose_scale(B["mixamorig_Neck"], Vector3.ONE * ns_w)
		sk.force_update_all_bone_transforms()
		transform = Transform3D(scaled_b, base + nb * (0.068 * G))
		var wa_i: int = B.get("mixamorig_RightFoot", -1)
		back_ankle_w = (transform * sk.get_bone_global_pose(wa_i).origin) if wa_i >= 0 else base

	var lh_i: int = B.get("mixamorig_LeftHand", -1)
	var rh_i: int = B.get("mixamorig_RightHand", -1)
	var lh_w: Vector3 = transform * sk.get_bone_global_pose(lh_i).origin if lh_i >= 0 else base
	var rh_w: Vector3 = transform * sk.get_bone_global_pose(rh_i).origin if rh_i >= 0 else base
	return [lh_w, rh_w]

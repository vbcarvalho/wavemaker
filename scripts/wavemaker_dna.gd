class_name WaveDNA
extends RefCounted
## Custom Wave Shaper ("Tu És o Wavemaker"), Deterministic Daily Swell, and Zero-Server 3D Ghost Challenge Codec.

const HEIGHTS := [
	{"n": "Média · 5m", "hw": 5.2, "xw": 6.3, "face": 222.0, "grav": 6.0, "climb": 1.06, "mspd": 352.0},
	{"n": "Forte · 7m", "hw": 6.8, "xw": 7.0, "face": 234.0, "grav": 14.0, "climb": 1.00, "mspd": 364.0},
	{"n": "Pesada · 10m", "hw": 9.8, "xw": 10.6, "face": 296.0, "grav": 42.0, "climb": 0.86, "mspd": 376.0},
	{"n": "Gigante · 14m", "hw": 13.8, "xw": 15.2, "face": 385.0, "grav": 86.0, "climb": 0.72, "mspd": 388.0},
	{"n": "Mutante · 18m", "hw": 17.4, "xw": 18.8, "face": 438.0, "grav": 122.0, "climb": 0.62, "mspd": 398.0},
]

const TUBES := [
	{"n": "Parede de Manobras", "exp": 3.35, "curl": 0.94, "tm": 0.95, "am": 1.12},
	{"n": "Tubo Clássico", "exp": 4.45, "curl": 1.04, "tm": 1.10, "am": 1.04},
	{"n": "Slab Quadrado", "exp": 5.25, "curl": 1.18, "tm": 1.24, "am": 0.98},
	{"n": "Caverna Mutante", "exp": 5.75, "curl": 1.28, "tm": 1.35, "am": 0.94},
]

const SPEEDS := [
	{"n": "Fluida · Longa", "ws": 26.0, "cr": 146.0, "pmp": 1.02},
	{"n": "Rápida · Pro", "ws": 23.0, "cr": 156.0, "pmp": 1.00},
	{"n": "Feroz · Laje", "ws": 20.5, "cr": 166.0, "pmp": 0.94},
]

const HAZARDS := [
	{"n": "Pico Limpo", "pool": ["surfista"], "arcade": false},
	{"n": "Recife & Rochas", "pool": ["rocha", "rocha", "surfista"], "arcade": false},
	{"n": "Baía dos Tubarões", "pool": ["tubarao", "tubarao", "rocha", "anel"], "arcade": true},
	{"n": "Estreito das Orcas", "pool": ["orca", "tubarao", "boia", "anel"], "arcade": true},
	{"n": "Caos Arcade Total", "pool": ["tubarao", "orca", "boia", "rocha", "anel"], "arcade": true},
]

const SAMPLE_DT := 0.22
static var _ghost_shader: Shader

static func fnv1a_32(txt: String) -> int:
	var h: int = 2166136261
	var buf := txt.to_utf8_buffer()
	for b in buf:
		h = int((h ^ int(b)) * 16777619) & 0x7fffffff
	return h if h != 0 else 1337

static func daily_key() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.get("year", 2026)), int(d.get("month", 1)), int(d.get("day", 1))]

static func daily_label() -> String:
	var d := Time.get_date_dict_from_system()
	return "%02d/%02d" % [int(d.get("day", 1)), int(d.get("month", 1))]

static func default_spec() -> Dictionary:
	return {
		"biome": 4,
		"height": 2,
		"tube": 2,
		"dir": 0,
		"speed": 1,
		"hazard": 2,
		"tod": 1,
		"name": "Laje Secreta",
	}

static func clamp_spec(sp: Dictionary) -> Dictionary:
	return {
		"biome": clampi(int(sp.get("biome", 0)), 0, Game.SPOT_ORDER.size() - 1),
		"height": clampi(int(sp.get("height", 1)), 0, HEIGHTS.size() - 1),
		"tube": clampi(int(sp.get("tube", 1)), 0, TUBES.size() - 1),
		"dir": clampi(int(sp.get("dir", 0)), 0, 1),
		"speed": clampi(int(sp.get("speed", 1)), 0, SPEEDS.size() - 1),
		"hazard": clampi(int(sp.get("hazard", 0)), 0, HAZARDS.size() - 1),
		"tod": clampi(int(sp.get("tod", 0)), 0, 1),
		"name": str(sp.get("name", "Onda Criada")).strip_edges().substr(0, 20),
	}

static func random_spec(seed_val := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_val != 0: rng.seed = seed_val
	else: rng.randomize()
	var adj := ["Laje", "Fúria", "Crista", "Abismo", "Recife", "Muralha", "Tubo", "Canhão"]
	var suf := ["Esmeralda", "do Diabo", "Dourada", "Fantasma", "Selvagem", "Mutante", "do Norte", "Solar"]
	var nm := "%s %s" % [adj[rng.randi_range(0, adj.size() - 1)], suf[rng.randi_range(0, suf.size() - 1)]]
	return {
		"biome": rng.randi_range(0, Game.SPOT_ORDER.size() - 1),
		"height": rng.randi_range(1, HEIGHTS.size() - 1),
		"tube": rng.randi_range(1, TUBES.size() - 1),
		"dir": rng.randi_range(0, 1),
		"speed": rng.randi_range(0, SPEEDS.size() - 1),
		"hazard": rng.randi_range(1, HAZARDS.size() - 1),
		"tod": rng.randi_range(0, 1),
		"name": nm,
	}

static func daily_spec(dkey := "") -> Dictionary:
	var k := dkey if dkey != "" else daily_key()
	var sp := random_spec(fnv1a_32("WAVEMAKER_DAILY_" + k))
	sp.name = "Swell " + daily_label()
	return sp

static func spec_summary(sp_in: Dictionary) -> String:
	var sp := clamp_spec(sp_in)
	var b_id: String = Game.SPOT_ORDER[int(sp.biome)]
	var b_nm: String = str(Game.SPOTS[b_id].name)
	var d_s := "Dir" if int(sp.dir) == 0 else "Esq"
	var h_s: String = str(HEIGHTS[int(sp.height)].n)
	var t_s: String = str(TUBES[int(sp.tube)].n)
	var hz_s: String = str(HAZARDS[int(sp.hazard)].n)
	return "%s · %s · %s · %s (%s)" % [d_s, h_s, t_s, hz_s, b_nm]

static func spec_to_cfg(sp_in: Dictionary, is_daily := false) -> Dictionary:
	var sp := clamp_spec(sp_in)
	var b_id: String = Game.SPOT_ORDER[int(sp.biome)]
	var base_cfg: Dictionary = Game.SPOTS[b_id]
	var h_d: Dictionary = HEIGHTS[int(sp.height)]
	var t_d: Dictionary = TUBES[int(sp.tube)]
	var s_d: Dictionary = SPEEDS[int(sp.speed)]
	var hz_d: Dictionary = HAZARDS[int(sp.hazard)]
	var dir_f := -1.0 if int(sp.dir) == 0 else 1.0
	var d_tag := "Dir" if dir_f < 0.0 else "Esq"
	var nm := str(sp.name) if str(sp.name) != "" else "Onda Custom"
	return {
		"id": b_id,
		"biome_id": b_id,
		"name": nm,
		"sub": spec_summary(sp),
		"tag": "%s · %s" % [d_tag, str(t_d.n)],
		"champ": "MESTRE DO SWELL DO DIA!" if is_daily else ("REI DE %s!" % nm.to_upper()),
		"hw": float(h_d.hw),
		"xw": float(h_d.xw),
		"exp": float(t_d.exp),
		"dir": dir_f,
		"face": float(h_d.face),
		"wave_s": float(s_d.ws),
		"cruise": float(s_d.cr),
		"pump": float(s_d.pmp),
		"curl": float(t_d.curl),
		"grav": float(h_d.grav),
		"climb_k": float(h_d.climb),
		"max_spd": float(h_d.mspd),
		"tube_m": float(t_d.tm),
		"air_m": float(t_d.am),
		"mu0": 4.05,
		"rivals": base_cfg.rivals,
		"intro": "%s — arrisca na parede e salta pela crista antes do fecho para bancar tudo!" % nm,
		"custom_pool": (hz_d.pool as Array).duplicate(),
		"custom_arcade": bool(hz_d.arcade),
		"tod": "golden" if int(sp.tod) == 1 else "day",
	}

## Packs a single ghost sample (normalized face position u in [-0.45..1.45] + state flags) into 2 bytes.
static func pack_ghost_step(u_face: float, tube: bool, air: bool, spin360: bool, wiping: bool, saida: bool, ang: float) -> Vector2i:
	var b0 := clampi(roundi((u_face + 0.45) / 1.90 * 255.0), 0, 255)
	var ang_q := clampi(roundi((ang + 1.1) / 2.2 * 7.0), 0, 7)
	var b1 := (1 if tube else 0) | (2 if air else 0) | (4 if spin360 else 0) | (8 if wiping else 0) | (16 if saida else 0) | (ang_q << 5)
	return Vector2i(b0, b1)

static func unpack_ghost_step(pt: Vector2i) -> Dictionary:
	var u := (float(pt.x) / 255.0) * 1.90 - 0.45
	var b1 := pt.y
	var ang := (float((b1 >> 5) & 7) / 7.0) * 2.2 - 1.1
	return {
		"u": u,
		"tube": (b1 & 1) != 0,
		"air": (b1 & 2) != 0,
		"spin": (b1 & 4) != 0,
		"wipe": (b1 & 8) != 0,
		"saida": (b1 & 16) != 0,
		"ang": ang,
	}

static func sample_ghost(frames: Array, ride_t: float) -> Dictionary:
	if frames.is_empty(): return {}
	var f_idx := clampf(ride_t / SAMPLE_DT, 0.0, float(frames.size() - 1))
	var i0 := clampi(int(floor(f_idx)), 0, frames.size() - 1)
	var i1 := mini(i0 + 1, frames.size() - 1)
	var fr := f_idx - float(i0)
	var a := unpack_ghost_step(frames[i0])
	var b := unpack_ghost_step(frames[i1])
	a.u = lerpf(float(a.u), float(b.u), fr)
	a.ang = lerpf(float(a.ang), float(b.ang), fr)
	a.done = ride_t > float(frames.size()) * SAMPLE_DT + 0.35
	return a

static func encode_challenge(sp_in: Dictionary, author: String, score: float, arc_pts: int, ghost_frames: Array, is_daily := false) -> String:
	var sp := clamp_spec(sp_in)
	var raw := PackedByteArray()
	raw.append(1) # version 1
	var flg := (1 if is_daily else 0) | ((int(sp.dir) & 1) << 1) | ((int(sp.tod) & 1) << 2)
	raw.append(flg)
	raw.append((int(sp.biome) & 15) | ((int(sp.height) & 15) << 4))
	raw.append((int(sp.tube) & 7) | ((int(sp.speed) & 7) << 3) | ((int(sp.hazard) & 3) << 6))
	raw.append((int(sp.hazard) >> 2) & 7)
	var sc_i := clampi(roundi(score * 100.0), 0, 65535)
	raw.append(sc_i & 255); raw.append((sc_i >> 8) & 255)
	var ap_i := clampi(arc_pts, 0, 16777215)
	raw.append(ap_i & 255); raw.append((ap_i >> 8) & 255); raw.append((ap_i >> 16) & 255)
	var nm_b := str(sp.name).substr(0, 20).to_utf8_buffer()
	raw.append(nm_b.size()); raw.append_array(nm_b)
	var au_b := author.strip_edges().substr(0, 14).to_utf8_buffer()
	raw.append(au_b.size()); raw.append_array(au_b)
	var g_cnt := mini(ghost_frames.size(), 180)
	raw.append(g_cnt)
	for i in g_cnt:
		var pt: Vector2i = ghost_frames[i]
		raw.append(pt.x & 255); raw.append(pt.y & 255)
	var comp := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var payload := PackedByteArray()
	var orig_len := raw.size()
	payload.append(orig_len & 255); payload.append((orig_len >> 8) & 255)
	payload.append_array(comp)
	var b64 := Marshalls.raw_to_base64(payload).replace("+", "-").replace("/", "_").trim_suffix("=")
	return "WM1-" + b64

static func decode_challenge(txt: String) -> Dictionary:
	var idx := txt.find("WM1-")
	if idx < 0: return {}
	var sub := txt.substr(idx + 4)
	var clean := ""
	for i in sub.length():
		var ch := sub[i]
		if (ch >= "A" and ch <= "Z") or (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "-" or ch == "_":
			clean += ch
		else:
			break
	if clean.length() < 6: return {}
	var b64 := clean.replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0: b64 += "="
	var payload := Marshalls.base64_to_raw(b64)
	if payload.size() < 4: return {}
	var orig_len := int(payload[0]) | (int(payload[1]) << 8)
	if orig_len <= 10 or orig_len > 2048: return {}
	var comp := payload.slice(2)
	var raw := comp.decompress(orig_len, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() < 12 or int(raw[0]) != 1: return {}
	var flg := int(raw[1])
	var b2 := int(raw[2]); var b3 := int(raw[3]); var b4 := int(raw[4])
	var sc := float(int(raw[5]) | (int(raw[6]) << 8)) / 100.0
	var ap := int(raw[7]) | (int(raw[8]) << 8) | (int(raw[9]) << 16)
	var p := 10
	if p >= raw.size(): return {}
	var nm_l := int(raw[p]); p += 1
	if p + nm_l > raw.size(): return {}
	var nm := raw.slice(p, p + nm_l).get_string_from_utf8(); p += nm_l
	if p >= raw.size(): return {}
	var au_l := int(raw[p]); p += 1
	if p + au_l > raw.size(): return {}
	var au := raw.slice(p, p + au_l).get_string_from_utf8(); p += au_l
	var frames := []
	if p < raw.size():
		var g_cnt := int(raw[p]); p += 1
		for i in g_cnt:
			if p + 1 >= raw.size(): break
			frames.append(Vector2i(int(raw[p]), int(raw[p + 1])))
			p += 2
	var sp := clamp_spec({
		"biome": b2 & 15,
		"height": (b2 >> 4) & 15,
		"tube": b3 & 7,
		"speed": (b3 >> 3) & 7,
		"hazard": ((b3 >> 6) & 3) | ((b4 & 7) << 2),
		"dir": (flg >> 1) & 1,
		"tod": (flg >> 2) & 1,
		"name": nm,
	})
	return {
		"ok": true,
		"is_daily": (flg & 1) != 0,
		"spec": sp,
		"author": au if au != "" else "Rival",
		"score": sc,
		"arc_pts": ap,
		"ghost": frames,
		"code": "WM1-" + clean,
	}

static func apply_ghost_look(node: Node) -> void:
	if _ghost_shader == null:
		_ghost_shader = Shader.new()
		_ghost_shader.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;
void fragment() {
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.65);
	vec3 c = mix(vec3(0.18, 0.88, 0.82), vec3(1.0, 0.86, 0.42), fr * 0.65);
	ALBEDO = c * (0.42 + 0.95 * fr);
	ALPHA = clamp(0.24 + 0.62 * fr, 0.0, 0.92);
}"""
	var sm := ShaderMaterial.new()
	sm.shader = _ghost_shader
	_apply_mat_rec(node, sm)

static func _apply_mat_rec(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_apply_mat_rec(ch, mat)

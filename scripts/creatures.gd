class_name Creatures
extends Object
## Sculpted procedural 3D sharks, orcas, and dolphins with airfoil fins, wet skin shader, and S-curve body undulation.

const SHK := 2.85   # Great white / oceanic shark (~2.85 m vs 1.76 m surfer)
const ORC := 4.95   # Killer whale (~4.95 m apex)
const DOL := 2.25   # Bottlenose dolphin (~2.25 m)

static var _cache := {}
static var _shader: Shader
static var _eye_mat: StandardMaterial3D
static var _orca_shadow_mat: ShaderMaterial

static func _get_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """shader_type spatial;
uniform float mode = 0.0;     // 0 = shark, 1 = orca, 2 = dolphin
uniform float swim_t = 0.0;   // continuous swim phase
uniform float bend_k = 0.22;  // S-wave amplitude
uniform float lat_mode = 1.0; // 1 = lateral tail sweep (shark), 0 = dorso-ventral (cetacean)
uniform float body_len = 2.85;
uniform float jaw_open = 0.0; // lower jaw hinge angle in radians (bite wipeout)
varying vec3 mp;
varying vec3 mn;
varying float mu;
varying float mside;

void vertex() {
	mp = VERTEX;
	mn = NORMAL;
	mu = UV.y;
	mside = UV.x; // signed side/azimuth in [-1..1] for fins/eyes, raw angle fraction on body
	// Smooth traveling S-wave across the rear 56% of body and tail fin
	float k = clamp((0.56 - mu) / 0.56, 0.0, 1.35);
	float bend = sin(swim_t + k * 2.25) * (k * k) * bend_k * body_len * 0.11;
	if (lat_mode > 0.5) {
		VERTEX.x += bend;
	} else {
		VERTEX.y += bend;
	}
	if (jaw_open > 0.01 && mode < 1.5 && mu > 0.79 && mp.y < -0.01 && mside < 1.5) {
		float ju = smoothstep(0.79, 0.85, mu) * smoothstep(-0.01, -0.05, mp.y);
		VERTEX.y += clamp(jaw_open, 0.0, 0.9) * ju * 0.14;
		VERTEX.x *= (1.0 - 0.22 * clamp(jaw_open, 0.0, 0.9) * ju);
	}
}

void fragment() {
	float u = clamp(mu, 0.0, 1.0);
	vec3 n = normalize(mn);
	float up_n = n.y;
	float side_n = abs(n.x);
	vec3 col = vec3(0.20, 0.26, 0.32);

	if (mode < 0.5) {
		// ---- SHARK (Great White / Pelagic Blue countershading + gills + jaw crease) ----
		vec3 dorsal = vec3(0.11, 0.16, 0.22);
		vec3 flank = vec3(0.28, 0.35, 0.41);
		vec3 belly = vec3(0.90, 0.92, 0.93);
		float mottled = sin(u * 34.0 + mside * 9.0) * 0.035 + sin(u * 78.0) * 0.018;
		float split_y = -0.04 + 0.08 * smoothstep(0.55, 0.92, u) + mottled;
		float is_belly = smoothstep(split_y + 0.12, split_y - 0.12, up_n);
		// Keep fins slightly darker toward tips and upper surfaces
		if (mu < 0.02 || mside > 1.5) {
			is_belly *= 0.22;
		}
		col = mix(mix(dorsal, flank, smoothstep(0.45, -0.08, up_n) * 0.55), belly, is_belly);

		// Five crisp diagonal gill slits right behind the head (u = 0.70..0.79)
		if (mside < 1.5 && u > 0.70 && u < 0.795 && side_n > 0.48 && up_n > -0.22 && up_n < 0.52) {
			float gp = (u - 0.70) * 54.0 - up_n * 0.42;
			float gf = abs(fract(gp) - 0.5);
			float gill = 1.0 - smoothstep(0.08, 0.20, gf);
			float edge = smoothstep(0.70, 0.712, u) * (1.0 - smoothstep(0.783, 0.795, u));
			col = mix(col, vec3(0.03, 0.05, 0.07), gill * edge * 0.92);
		}
		// Underslung crescent mouth & tooth-line glint (u = 0.835..0.905)
		if (mside < 1.5 && u > 0.825 && u < 0.92 && up_n < -0.12) {
			float jaw_u = (u - 0.875) / 0.042;
			float jaw_d = abs(jaw_u * jaw_u * 0.65 + (up_n + 0.46) * 2.0);
			float mouth = 1.0 - smoothstep(0.08, 0.24, jaw_d);
			col = mix(col, vec3(0.05, 0.04, 0.05), mouth * 0.88);
		}
	} else if (mode < 1.5) {
		// ---- ORCA (Glossy jet-black, crisp ivory belly flare, eye patch, grey dorsal saddle) ----
		vec3 black = vec3(0.032, 0.042, 0.055);
		vec3 white = vec3(0.93, 0.95, 0.96);
		vec3 saddle = vec3(0.30, 0.35, 0.40);
		col = black;
		if (mside < 1.5 && u > 0.06) {
			// Crisp white throat/chin, narrow ventral band, and bold rear flank sweep (u = 0.22..0.42)
			float du = (u - 0.32) / 0.075;
			float flare = exp(-(du * du)) * 0.68;
			float v_lim = -0.22 - 0.14 * smoothstep(0.45, 0.62, u) + flare + 0.38 * smoothstep(0.68, 0.90, u);
			float is_w = smoothstep(v_lim + 0.045, v_lim - 0.045, up_n);
			// Crisp oval white eye-patch tilted slightly back above the eye (u = 0.77..0.855)
			float ep_u = (u - 0.812) / 0.042;
			float ep_y = (up_n - 0.22 - ep_u * 0.08) / 0.14;
			float eye_patch = (1.0 - smoothstep(0.78, 1.02, ep_u * ep_u + ep_y * ep_y)) * step(0.58, side_n);
			// Crescent pale grey saddle patch draping cleanly over the upper back behind the dorsal (u = 0.40..0.51)
			float sd_u = (u - 0.445 + (1.0 - clamp(up_n, 0.0, 1.0)) * 0.035) / 0.052;
			float sd_y = (up_n - 0.86) / 0.34;
			float sad_k = (1.0 - smoothstep(0.60, 1.02, sd_u * sd_u + sd_y * sd_y)) * smoothstep(0.42, 0.62, up_n);
			col = mix(col, saddle, sad_k * 0.72);
			col = mix(col, white, clamp(max(is_w, eye_patch), 0.0, 1.0));
		}
	} else {
		// ---- DOLPHIN (Sleek bottlenose: slate-blue cape, silver flank blaze, pearly belly) ----
		vec3 cape = vec3(0.21, 0.31, 0.41);
		vec3 flank = vec3(0.44, 0.54, 0.63);
		vec3 belly = vec3(0.87, 0.90, 0.93);
		float w_cape = smoothstep(0.32, -0.02, up_n);
		float w_bel = smoothstep(0.05, -0.32, up_n) * smoothstep(0.08, 0.30, u);
		if (mside > 1.5 || mu < 0.03) {
			w_bel *= 0.15;
		}
		col = mix(cape, flank, w_cape * 0.75);
		col = mix(col, belly, w_bel);
		// Dark beak tip & subtle eye-bridle accent
		if (mside < 1.5 && u > 0.915) {
			col = mix(col, vec3(0.16, 0.22, 0.29), smoothstep(-0.25, 0.35, up_n) * 0.75);
		}
	}

	ALBEDO = col;
	ROUGHNESS = 0.16;
	SPECULAR = 0.84;
	RIM = 0.22;
	RIM_TINT = 0.35;
}"""
	return _shader

static func _get_eye_mat() -> StandardMaterial3D:
	if _eye_mat == null:
		_eye_mat = StandardMaterial3D.new()
		_eye_mat.albedo_color = Color(0.02, 0.025, 0.035)
		_eye_mat.roughness = 0.06
		_eye_mat.metallic_specular = 0.92
	return _eye_mat

static func orca_shadow_mat() -> ShaderMaterial:
	if _orca_shadow_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float alpha_k = 0.32;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Subtle killer-whale silhouette ellipse tapering at nose (+Y UV) and tail (-Y UV)
	p.x /= mix(0.28, 0.88, smoothstep(-0.95, 0.25, p.y));
	float d = dot(p, p);
	float a = exp(-d * 3.4) * smoothstep(1.0, 0.35, d) * alpha_k;
	ALBEDO = vec3(0.01, 0.04, 0.08);
	ALPHA = a;
}"""
		_orca_shadow_mat = ShaderMaterial.new()
		_orca_shadow_mat.shader = sh
	return _orca_shadow_mat

## Sculpted anatomical body along +Z with dorsal/ventral asymmetry & spine camber.
## prof(u) returns [rx, ry_top, ry_bot, y_off] in fractions of L.
static func _build_body(L: float, prof: Callable, NU := 44, NA := 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for i in NU + 1:
		var u := float(i) / float(NU)
		var pr: Array = prof.call(u)
		var rx: float = maxf(0.001, float(pr[0])) * L
		var ryt: float = maxf(0.001, float(pr[1])) * L
		var ryb: float = maxf(0.001, float(pr[2])) * L
		var y_off: float = float(pr[3]) * L
		var z := (u - 0.5) * L
		var ring := []
		for j in NA + 1:
			var a := TAU * float(j) / float(NA)
			var ca := cos(a); var sa := sin(a)
			var ry := ryt if sa >= 0.0 else ryb
			var p := Vector3(ca * rx, sa * ry + y_off, z)
			ring.append([p, u, ca])
		rings.append(ring)
	for i in NU:
		for j in NA:
			var a0: Array = rings[i][j]
			var a1: Array = rings[i + 1][j]
			var a2: Array = rings[i + 1][j + 1]
			var a3: Array = rings[i][j + 1]
			for v: Array in [a0, a1, a2, a0, a2, a3]:
				st.set_uv(Vector2(float(v[2]), float(v[1])))
				st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()

static func _merge_meshes(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pm: ArrayMesh in parts:
		var arr := pm.surface_get_arrays(0)
		var vtx: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx_v: Variant = arr[Mesh.ARRAY_INDEX]
		if idx_v == null:
			for i in vtx.size():
				st.set_normal(nrm[i]); st.set_uv(uvs[i]); st.add_vertex(vtx[i])
		else:
			var idx: PackedInt32Array = idx_v
			for ii in idx:
				st.set_normal(nrm[ii]); st.set_uv(uvs[ii]); st.add_vertex(vtx[ii])
	return st.commit()

## Appends a smooth 3D lofted NACA-airfoil fin mesh directly into an existing SurfaceTool.
## Each station in stations is [origin: Vector3, chord: float, thick: float, dir_z: Vector3, dir_up: Vector3].
## Set uv_flag = 2.0 for fixed body fins, or <= 1.0 for tail lobes using dynamic UV.y along Z.
static func _append_loft_fin(st: SurfaceTool, stations: Array, body_len: float, uv_flag: float) -> void:
	const SEC := 14
	var rings := []
	var ctrs := []
	for si in stations.size():
		var s: Array = stations[si]
		var o: Vector3 = s[0]
		var ch: float = float(s[1])
		var th: float = float(s[2])
		var dz: Vector3 = (s[3] as Vector3).normalized()
		var dn: Vector3 = (s[4] as Vector3).normalized() # perpendicular normal axis for thickness
		var ring := []
		var sum_p := Vector3.ZERO
		for k in SEC + 1:
			var phi := TAU * float(k) / float(SEC)
			var c_p := cos(phi)
			var x_le := 0.5 * (c_p + 1.0) # 1 at LE, 0 at TE
			var yt := 0.5 * th * (1.42 * sqrt(maxf(0.002, x_le)) - 0.62 * x_le - 0.58 * x_le * x_le + 0.14 * x_le * x_le * x_le)
			if si == stations.size() - 1: yt *= 0.45
			var side_s := sin(phi)
			var w_pos := o + dz * ((x_le - 0.48) * ch) + dn * (side_s * yt)
			var u_val := clampf(w_pos.z / body_len + 0.5, -0.25, 1.05)
			ring.append([w_pos, u_val])
			if k < SEC: sum_p += w_pos
		rings.append(ring)
		ctrs.append(sum_p / float(SEC))
	for i in rings.size() - 1:
		var ctr: Vector3 = (ctrs[i] + ctrs[i + 1]) * 0.5
		for k in SEC:
			var v0: Array = rings[i][k]
			var v1: Array = rings[i + 1][k]
			var v2: Array = rings[i + 1][k + 1]
			var v3: Array = rings[i][k + 1]
			var p0: Vector3 = v0[0]; var p1: Vector3 = v1[0]; var p2: Vector3 = v2[0]; var p3: Vector3 = v3[0]
			var fn := (p2 - p0).cross(p1 - p0)
			var out_v := (p0 + p1 + p2 + p3) * 0.25 - ctr
			var quad := [v0, v1, v2, v0, v2, v3] if fn.dot(out_v) >= 0.0 else [v0, v3, v2, v0, v2, v1]
			for v: Array in quad:
				st.set_uv(Vector2(uv_flag, float(v[1])))
				st.add_vertex(v[0])

static func _shark_mesh() -> ArrayMesh:
	if _cache.has("shk_m"):
		return _cache.shk_m
	var L := SHK
	var base := _build_body(L, func(u: float) -> Array:
		var rx := 0.112 * pow(sin(PI * pow(u, 0.78)), 0.72)
		var ryt := 0.128 * pow(sin(PI * pow(u, 0.75)), 0.74)
		var ryb := 0.098 * pow(sin(PI * pow(u, 0.78)), 0.78)
		var y_off := 0.006 * sin(u * PI * 1.4)
		# Crisp lateral caudal keel near tail stock (u = 0.06..0.22)
		if u > 0.05 and u < 0.24:
			rx += 0.022 * sin(PI * (u - 0.05) / 0.19)
		# Powerfully conical Great White snout & carved underslung jaw recess (u = 0.80..1.0)
		if u > 0.80:
			var k := (u - 0.80) / 0.20
			rx *= lerpf(1.0, 0.24, pow(k, 1.15))
			ryt *= lerpf(1.0, 0.26, pow(k, 1.25))
			ryb *= lerpf(1.0, 0.18, pow(k, 1.08))
			y_off += 0.012 * sin(k * PI)
			if u > 0.82 and u < 0.915:
				var jw := sin(PI * (u - 0.82) / 0.095)
				ryb *= 1.0 - 0.30 * jw
		elif u < 0.07:
			rx = maxf(rx, 0.014); ryt = maxf(ryt, 0.022); ryb = maxf(ryb, 0.018)
		return [rx, ryt, ryb, y_off]
	)
	var sfin := SurfaceTool.new()
	sfin.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Tall 1st dorsal fin (swept airfoil)
	_append_loft_fin(sfin, [
		[Vector3(0, 0.26, 0.08), 0.56, 0.075, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.44, 0.01), 0.44, 0.058, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.63, -0.09), 0.28, 0.036, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.78, -0.19), 0.12, 0.018, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.83, -0.23), 0.035, 0.008, Vector3.FORWARD, Vector3.RIGHT],
	], L, 2.0)
	# Small 2nd dorsal fin + pelvic fins + anal fin near rear peduncle
	_append_loft_fin(sfin, [
		[Vector3(0, 0.10, -0.82), 0.18, 0.028, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.20, -0.88), 0.10, 0.016, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.24, -0.92), 0.03, 0.006, Vector3.FORWARD, Vector3.RIGHT],
	], L, 2.0)
	for sg: float in [-1.0, 1.0]:
		# Swept pelagic pectoral wings set low behind gills (u ~ 0.67)
		_append_loft_fin(sfin, [
			[Vector3(sg * 0.22, -0.11, 0.42), 0.42, 0.056, Vector3.FORWARD, Vector3(0.18 * sg, 0.98, 0)],
			[Vector3(sg * 0.42, -0.17, 0.30), 0.33, 0.042, Vector3.FORWARD, Vector3(0.20 * sg, 0.98, 0)],
			[Vector3(sg * 0.64, -0.24, 0.14), 0.20, 0.026, Vector3.FORWARD, Vector3(0.22 * sg, 0.97, 0)],
			[Vector3(sg * 0.78, -0.28, 0.03), 0.07, 0.012, Vector3.FORWARD, Vector3(0.22 * sg, 0.97, 0)],
		], L, 2.0)
		# Small pelvic stabilizer fins
		_append_loft_fin(sfin, [
			[Vector3(sg * 0.08, -0.11, -0.44), 0.20, 0.028, Vector3.FORWARD, Vector3(0.32 * sg, 0.94, 0)],
			[Vector3(sg * 0.22, -0.16, -0.54), 0.08, 0.012, Vector3.FORWARD, Vector3(0.32 * sg, 0.94, 0)],
		], L, 2.0)
	# Heterocercal crescent caudal fin (tall upper lobe + strong lower lobe, flexes continuously with UV.y!)
	_append_loft_fin(sfin, [
		[Vector3(0, 0.02, -L * 0.47), 0.26, 0.048, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.24, -L * 0.54), 0.22, 0.034, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.48, -L * 0.62), 0.15, 0.022, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.65, -L * 0.68), 0.05, 0.010, Vector3.FORWARD, Vector3.RIGHT],
	], L, 0.25)
	_append_loft_fin(sfin, [
		[Vector3(0, -0.02, -L * 0.47), 0.24, 0.044, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, -0.20, -L * 0.53), 0.17, 0.028, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, -0.39, -L * 0.59), 0.07, 0.012, Vector3.FORWARD, Vector3.RIGHT],
	], L, 0.25)
	sfin.generate_normals()
	_cache.shk_m = _merge_meshes([base, sfin.commit()])
	return _cache.shk_m

static func _orca_mesh() -> ArrayMesh:
	if _cache.has("orc_m"):
		return _cache.orc_m
	var L := ORC
	var base := _build_body(L, func(u: float) -> Array:
		var rx := 0.138 * pow(sin(PI * pow(u, 0.64)), 0.68)
		var ryt := 0.152 * pow(sin(PI * pow(u, 0.62)), 0.66)
		var ryb := 0.118 * pow(sin(PI * pow(u, 0.66)), 0.72)
		var y_off := 0.008 * sin(u * PI)
		if u > 0.80:
			var k := (u - 0.80) / 0.20
			rx *= lerpf(1.0, 0.32, pow(k, 1.8))
			ryt *= lerpf(1.0, 0.28, pow(k, 1.85))
			ryb *= lerpf(1.0, 0.22, pow(k, 1.55))
			y_off -= 0.010 * pow(k, 1.6)
		elif u < 0.07:
			rx = maxf(rx, 0.018); ryt = maxf(ryt, 0.032); ryb = maxf(ryb, 0.024)
		return [rx, ryt, ryb, y_off]
	)
	var sfin := SurfaceTool.new()
	sfin.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Tall falcate killer-whale dorsal fin (~1.1 m)
	_append_loft_fin(sfin, [
		[Vector3(0, 0.62, 0.20), 0.78, 0.11, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.98, 0.08), 0.56, 0.078, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 1.36, -0.06), 0.34, 0.048, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 1.64, -0.18), 0.16, 0.024, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 1.74, -0.24), 0.05, 0.010, Vector3.FORWARD, Vector3.RIGHT],
	], L, 2.0)
	# Broad rounded paddle-shaped 3D pectoral flippers
	for sg: float in [-1.0, 1.0]:
		_append_loft_fin(sfin, [
			[Vector3(sg * 0.48, -0.28, 1.02), 0.50, 0.095, Vector3.FORWARD, Vector3(0.30 * sg, 0.95, 0)],
			[Vector3(sg * 0.78, -0.44, 0.90), 0.56, 0.082, Vector3.FORWARD, Vector3(0.32 * sg, 0.94, 0)],
			[Vector3(sg * 1.05, -0.58, 0.72), 0.48, 0.058, Vector3.FORWARD, Vector3(0.32 * sg, 0.94, 0)],
			[Vector3(sg * 1.24, -0.66, 0.54), 0.28, 0.032, Vector3.FORWARD, Vector3(0.32 * sg, 0.94, 0)],
		], L, 2.0)
	# Broad horizontal tail flukes (two swept horizontal lobes flexing continuously!)
	for sg: float in [-1.0, 1.0]:
		_append_loft_fin(sfin, [
			[Vector3(sg * 0.03, 0.0, -L * 0.47), 0.46, 0.078, Vector3.FORWARD, Vector3.UP],
			[Vector3(sg * 0.34, 0.0, -L * 0.50), 0.40, 0.055, Vector3.FORWARD, Vector3.UP],
			[Vector3(sg * 0.68, 0.0, -L * 0.55), 0.26, 0.032, Vector3.FORWARD, Vector3.UP],
			[Vector3(sg * 0.88, 0.0, -L * 0.59), 0.09, 0.012, Vector3.FORWARD, Vector3.UP],
		], L, 0.25)
	sfin.generate_normals()
	_cache.orc_m = _merge_meshes([base, sfin.commit()])
	return _cache.orc_m

static func _dolphin_mesh() -> ArrayMesh:
	if _cache.has("dol_m"):
		return _cache.dol_m
	var L := DOL
	var base := _build_body(L, func(u: float) -> Array:
		var rx := 0.096 * pow(sin(PI * pow(u, 0.72)), 0.72)
		var ryt := 0.106 * pow(sin(PI * pow(u, 0.70)), 0.70)
		var ryb := 0.088 * pow(sin(PI * pow(u, 0.74)), 0.76)
		var y_off := 0.005 * sin(u * PI)
		# Classic bottlenose melon (u = 0.76..0.90) curving smoothly without any pinch into slender beak (u = 0.88..1.0)
		if u > 0.76:
			var ml := sin(PI * clampf((u - 0.76) / 0.14, 0.0, 1.0))
			ryt += 0.022 * ml
			rx += 0.008 * ml
			var bk := smoothstep(0.86, 0.94, u)
			var b_tap := lerpf(1.0, 0.34, clampf((u - 0.90) / 0.10, 0.0, 1.0))
			rx = lerpf(rx, 0.026 * b_tap, bk)
			ryt = lerpf(ryt, 0.021 * b_tap, bk)
			ryb = lerpf(ryb, 0.017 * b_tap, bk)
			y_off = lerpf(y_off, -0.022, bk)
		elif u < 0.07:
			rx = maxf(rx, 0.012); ryt = maxf(ryt, 0.020); ryb = maxf(ryb, 0.016)
		return [rx, ryt, ryb, y_off]
	)
	var sfin := SurfaceTool.new()
	sfin.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sleek curved falcate dorsal fin
	_append_loft_fin(sfin, [
		[Vector3(0, 0.19, 0.06), 0.30, 0.038, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.31, -0.02), 0.21, 0.026, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.42, -0.10), 0.11, 0.014, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3(0, 0.46, -0.15), 0.035, 0.006, Vector3.FORWARD, Vector3.RIGHT],
	], L, 2.0)
	# Real swept pectoral flippers (previously completely missing!)
	for sg: float in [-1.0, 1.0]:
		_append_loft_fin(sfin, [
			[Vector3(sg * 0.15, -0.08, 0.34), 0.22, 0.028, Vector3.FORWARD, Vector3(0.28 * sg, 0.96, 0)],
			[Vector3(sg * 0.28, -0.14, 0.25), 0.16, 0.020, Vector3.FORWARD, Vector3(0.28 * sg, 0.96, 0)],
			[Vector3(sg * 0.39, -0.20, 0.14), 0.07, 0.010, Vector3.FORWARD, Vector3(0.28 * sg, 0.96, 0)],
		], L, 2.0)
	# Notched horizontal tail flukes
	for sg: float in [-1.0, 1.0]:
		_append_loft_fin(sfin, [
			[Vector3(sg * 0.015, 0.0, -L * 0.47), 0.20, 0.034, Vector3.FORWARD, Vector3.UP],
			[Vector3(sg * 0.15, 0.0, -L * 0.50), 0.16, 0.022, Vector3.FORWARD, Vector3.UP],
			[Vector3(sg * 0.30, 0.0, -L * 0.54), 0.08, 0.010, Vector3.FORWARD, Vector3.UP],
		], L, 0.25)
	sfin.generate_normals()
	_cache.dol_m = _merge_meshes([base, sfin.commit()])
	return _cache.dol_m

static func _jaw_parts(is_orca: bool) -> Dictionary:
	var k := "orc_jaw" if is_orca else "shk_jaw"
	if _cache.has(k):
		return _cache[k]
	var jl := 0.90 if is_orca else 0.56
	var jw := 0.41 if is_orca else 0.22
	var jd := 0.20 if is_orca else 0.11
	var th := 0.11 if is_orca else 0.092
	var tw := 0.052 if is_orca else 0.038
	const ARC := 12
	var st_jaw := SurfaceTool.new(); st_jaw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gum := SurfaceTool.new(); st_gum.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_lt := SurfaceTool.new(); st_lt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_ut := SurfaceTool.new(); st_ut.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := []
	var tip_pts := []
	for i in ARC + 1:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / float(ARC))
		var ca := maxf(0.0, cos(a))
		var sx := sin(a) * jw
		var sz := pow(ca, 0.72) * jl
		rim.append(Vector3(sx, 0.0, sz))
		tip_pts.append(Vector3(sx * 0.80, -jd * pow(ca, 0.9), sz * 0.88))
	var hinge_c := Vector3(0.0, -jd * 0.28, 0.04)
	var palate_c := Vector3(0.0, 0.01, jl * 0.12)
	for i in ARC:
		var r0: Vector3 = rim[i]; var r1: Vector3 = rim[i + 1]
		var b0: Vector3 = tip_pts[i]; var b1: Vector3 = tip_pts[i + 1]
		for v: Vector3 in [r0, b0, b1, r0, b1, r1]: st_jaw.add_vertex(v)
		for v: Vector3 in [hinge_c, r1, r0]: st_jaw.add_vertex(v)
		for v: Vector3 in [hinge_c, b0, b1]: st_jaw.add_vertex(v)
		var g0 := Vector3(r0.x * 0.68, -0.005, r0.z * 0.66)
		var g1 := Vector3(r1.x * 0.68, -0.005, r1.z * 0.66)
		for v: Vector3 in [palate_c, g0, g1]: st_gum.add_vertex(v)
		if i > 0 and i < ARC:
			var t0 := r0.lerp(r1, 0.22); var t1 := r0.lerp(r1, 0.78)
			var tm := r0.lerp(r1, 0.5)
			var in_dir := Vector3(-tm.x, 0.0, -tm.z * 0.4).normalized() * (tw * 0.65)
			var l_tip := tm + Vector3(0.0, th, 0.0) + in_dir * 0.30
			var l_in := tm + in_dir
			for v: Vector3 in [t0, t1, l_tip, t1, l_in, l_tip, l_in, t0, l_tip]:
				st_lt.add_vertex(v)
			var u0 := Vector3(r0.x * 0.94, 0.0, r0.z * 0.94)
			var u1 := Vector3(r1.x * 0.94, 0.0, r1.z * 0.94)
			var ut0 := u0.lerp(u1, 0.22); var ut1 := u0.lerp(u1, 0.78)
			var utm := u0.lerp(u1, 0.5)
			var u_tip := utm + Vector3(0.0, -th * 1.12, 0.0) + in_dir * 0.30
			var u_in := utm + in_dir
			for v: Vector3 in [ut1, ut0, u_tip, ut0, u_in, u_tip, u_in, ut1, u_tip]:
				st_ut.add_vertex(v)
	for st_i: SurfaceTool in [st_jaw, st_gum, st_lt, st_ut]:
		st_i.generate_normals()
	var outer_m := StandardMaterial3D.new()
	outer_m.albedo_color = Color("#161e28") if is_orca else Color("#d2dce3")
	outer_m.roughness = 0.22; outer_m.metallic = 0.05; outer_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gum_m := StandardMaterial3D.new()
	gum_m.albedo_color = Color("#6b1d28"); gum_m.roughness = 0.35; gum_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tooth_m := StandardMaterial3D.new()
	tooth_m.albedo_color = Color("#fafcfd"); tooth_m.roughness = 0.14; tooth_m.metallic = 0.06; tooth_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var res := {
		"jaw": st_jaw.commit(), "gum": st_gum.commit(),
		"lt": st_lt.commit(), "ut": st_ut.commit(),
		"outer_m": outer_m, "gum_m": gum_m, "tooth_m": tooth_m,
	}
	_cache[k] = res
	return res

static func _make_creature(mesh: ArrayMesh, mode_v: float, body_len: float, lat_v: float, bend_k: float, kind: String, eyes: Array) -> Node3D:
	var root := Node3D.new()
	var sm := ShaderMaterial.new()
	sm.shader = _get_shader()
	sm.set_shader_parameter("mode", mode_v)
	sm.set_shader_parameter("body_len", body_len)
	sm.set_shader_parameter("lat_mode", lat_v)
	sm.set_shader_parameter("bend_k", bend_k)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = sm
	root.add_child(mi)
	if kind == "s" or kind == "o":
		var jp := _jaw_parts(kind == "o")
		var jaw_piv := Node3D.new(); jaw_piv.name = "jaw_piv"
		jaw_piv.position = Vector3(0.0, -0.09 if kind == "o" else -0.045, body_len * (0.295 if kind == "o" else 0.305))
		var jm := MeshInstance3D.new(); jm.mesh = jp.jaw; jm.material_override = jp.outer_m; jaw_piv.add_child(jm)
		var ltm := MeshInstance3D.new(); ltm.mesh = jp.lt; ltm.material_override = jp.tooth_m; jaw_piv.add_child(ltm)
		jaw_piv.visible = false
		root.add_child(jaw_piv)
		var ut_n := Node3D.new(); ut_n.name = "upper_teeth"
		ut_n.position = Vector3(0.0, -0.04 if kind == "o" else -0.015, body_len * (0.310 if kind == "o" else 0.318))
		var um := MeshInstance3D.new(); um.mesh = jp.ut; um.material_override = jp.tooth_m; ut_n.add_child(um)
		var gm := MeshInstance3D.new(); gm.mesh = jp.gum; gm.material_override = jp.gum_m; ut_n.add_child(gm)
		ut_n.visible = false
		root.add_child(ut_n)
	if not _cache.has("eye_sph"):
		var sp := SphereMesh.new(); sp.radius = 1.0; sp.height = 2.0; sp.radial_segments = 10; sp.rings = 6
		_cache.eye_sph = sp
	var emat := _get_eye_mat()
	for ep in eyes:
		var ep_v: Vector3 = ep[0]
		var er: float = float(ep[1])
		for sg: float in [-1.0, 1.0]:
			var eye := MeshInstance3D.new()
			eye.mesh = _cache.eye_sph
			eye.material_override = emat
			eye.scale = Vector3(er * 0.72, er, er)
			eye.position = Vector3(sg * ep_v.x, ep_v.y, ep_v.z)
			root.add_child(eye)
	root.set_meta("sm", sm)
	root.set_meta("kind", kind)
	return root

static func set_jaw(g: Node3D, open_rad: float) -> void:
	var a := clampf(open_rad, 0.0, 0.92)
	if g.has_meta("sm"):
		(g.get_meta("sm") as ShaderMaterial).set_shader_parameter("jaw_open", a)
	var jp: Node3D = g.get_node_or_null("jaw_piv")
	var ut: Node3D = g.get_node_or_null("upper_teeth")
	var show_j := a > 0.02
	if jp:
		jp.visible = show_j
		if show_j: jp.rotation.x = a
	if ut:
		ut.visible = show_j

static func shark() -> Node3D:
	return _make_creature(_shark_mesh(), 0.0, SHK, 1.0, 0.24, "s", [
		[Vector3(0.082, 0.045, SHK * 0.375), 0.024],
	])

static func orca() -> Node3D:
	return _make_creature(_orca_mesh(), 1.0, ORC, 0.0, 0.20, "o", [
		[Vector3(0.195, 0.035, ORC * 0.365), 0.038],
	])

static func dolphin() -> Node3D:
	return _make_creature(_dolphin_mesh(), 2.0, DOL, 0.0, 0.26, "d", [
		[Vector3(0.068, 0.022, DOL * 0.345), 0.018],
	])

static func buoy_gate() -> Node3D:
	var root := Node3D.new()
	var om := Surfer.mat(Color("#ff5a3c"), 0.35)
	var wm := Surfer.mat(Color("#f7fbfa"), 0.35)
	var gm := Surfer.mat(Color("#ffd35a"), 0.30, 0.15)
	var hull := CylinderMesh.new(); hull.top_radius = 0.26; hull.bottom_radius = 0.40; hull.height = 0.86; hull.radial_segments = 10
	var b := MeshInstance3D.new(); b.mesh = hull; b.material_override = om; b.position.y = 0.28; root.add_child(b)
	var band := CylinderMesh.new(); band.top_radius = 0.31; band.bottom_radius = 0.35; band.height = 0.22; band.radial_segments = 10
	var wb := MeshInstance3D.new(); wb.mesh = band; wb.material_override = wm; wb.position.y = 0.34; root.add_child(wb)
	var pole := CylinderMesh.new(); pole.top_radius = 0.04; pole.bottom_radius = 0.045; pole.height = 1.15; pole.radial_segments = 6
	var p := MeshInstance3D.new(); p.mesh = pole; p.material_override = wm; p.position.y = 1.05; root.add_child(p)
	var flag := BoxMesh.new(); flag.size = Vector3(0.54, 0.34, 0.05)
	var fl := MeshInstance3D.new(); fl.mesh = flag; fl.material_override = gm; fl.position = Vector3(0.28, 1.44, 0); root.add_child(fl)
	return root

static func reef_rock() -> Node3D:
	var root := Node3D.new()
	var rm := Surfer.mat(Color("#434b52"), 0.88)
	var dm := Surfer.mat(Color("#2a3238"), 0.90)
	var sp := SphereMesh.new(); sp.radial_segments = 7; sp.rings = 4
	for cfg in [
		[Vector3(0.0, 0.10, 0.0), Vector3(0.75, 0.48, 0.85), 0],
		[Vector3(-0.38, 0.05, 0.24), Vector3(0.48, 0.32, 0.52), 1],
		[Vector3(0.36, 0.18, -0.20), Vector3(0.42, 0.54, 0.44), 0],
	]:
		var mi := MeshInstance3D.new(); mi.mesh = sp; mi.material_override = rm if int(cfg[2]) == 0 else dm
		mi.position = cfg[0]; mi.scale = cfg[1]; root.add_child(mi)
	return root

static func bonus_ring() -> Node3D:
	var root := Node3D.new()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#ffd35a"); gm.metallic = 0.25; gm.roughness = 0.22
	gm.emission_enabled = true; gm.emission = Color("#ffb32c"); gm.emission_energy_multiplier = 0.85
	var tm := TorusMesh.new(); tm.inner_radius = 0.72; tm.outer_radius = 0.94; tm.rings = 16; tm.ring_segments = 10
	var mi := MeshInstance3D.new(); mi.mesh = tm; mi.material_override = gm
	mi.rotation.x = PI * 0.5; mi.position.y = 1.05
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root

static func swim(g: Node3D, t: float, ph: float, amp: float) -> void:
	if not g.has_meta("sm"): return
	var sm: ShaderMaterial = g.get_meta("sm")
	var k := str(g.get_meta("kind", "s"))
	var spd := 5.8 if k == "s" else (4.2 if k == "o" else 6.4)
	sm.set_shader_parameter("swim_t", t * spd + ph)
	sm.set_shader_parameter("bend_k", (0.24 if k == "s" else (0.20 if k == "o" else 0.26)) * clampf(amp, 0.2, 1.4))

## put g on the wave surface at (X, Z), offset dy along the surface normal
static func on_surface(g: Node3D, X: float, Z: float, dy: float, yaw: float, roll := 0.0, pitch := 0.0) -> void:
	var n := Wave.normal(X, Z); var hp := Wave.slope(X, Z)
	var f := Vector3(sin(yaw), hp * sin(yaw), cos(yaw) * Wave.dir).normalized()
	var s := n.cross(f).normalized(); f = s.cross(n).normalized()
	var b := Basis(s, n, f)
	if pitch != 0.0: b = b * Basis(Vector3.RIGHT, -pitch)
	if roll != 0.0: b = b * Basis(Vector3.FORWARD, roll)
	g.transform = Transform3D(b, Vector3(X, Wave.h(X, Z), Z) + n * dy)

shader_type spatial;
render_mode unshaded, cull_disabled;

// Wave shape (kept in sync with Wave.gd, which the game logic uses)
uniform float HW = 11.0;        // full wave height
uniform float XW = 12.0;       // face width, crest (X=0) to trough
uniform float exp_p = 4.5;     // face steepness exponent (4.5 hollow reef, ~2.65 giant Nazaré ramp)
uniform float zdir = 1.0;      // +1 or -1 travel direction along Z
uniform float hk = 1.0;        // 0..1 how formed the wave is
uniform float lipk = 1.0;      // 0..1 how much the lip throws
uniform float brkk = 1.0;      // 0..1 how much has broken behind the curl
uniform float zf = -4.0;       // Z of the curl / foam front
uniform int part = 0;          // 0 face+lip, 1 back of the wave, 2 flat ocean
uniform highp float scroll = 0.0;    // water moving past the surfer
uniform highp float tim = 0.0;
uniform vec3 sun = vec3(-0.55, 0.42, 0.72);
uniform vec3 sky_top : source_color = vec3(0.30, 0.56, 0.82);
uniform vec3 sky_hor : source_color = vec3(0.80, 0.89, 0.93);
uniform vec3 fog_col : source_color = vec3(0.66, 0.81, 0.88);
uniform vec3 deep_col : source_color = vec3(0.01, 0.17, 0.32);
uniform vec3 mid_col : source_color = vec3(0.02, 0.40, 0.56);
uniform vec3 top_col : source_color = vec3(0.08, 0.66, 0.72);
uniform vec3 glow_col : source_color = vec3(0.22, 0.88, 0.80);
uniform float golden = 0.0;

varying highp vec3 wp;
varying vec3 attr; // x lipness, y foam, z tube shade

float brk(float Z){ float D = (Z - zf) * zdir; return clamp(-D / 4.2, 0.0, 1.0) * brkk; }
float eff_exp(float Z){ return mix(exp_p, 1.48, brk(Z) * 0.70); }
float hgt(float X, float A, float ep){ return X >= XW ? 0.0 : HW * A * pow(1.0 - max(X, 0.0) / XW, ep); }
float thr(float Z){ float D = (Z - zf) * zdir; return (D < 0.0 ? 1.0 : pow(clamp(1.0 - D / 6.5, 0.0, 1.0), 1.4)) * lipk; }
float billow(highp float Z, float b){
	highp float s = Z + scroll * 0.55;
	return b * (0.036 * sin(s * 0.38 + tim * 1.4) + 0.024 * sin(s * 0.87 - tim * 2.1) + 0.015 * cos(s * 1.63 + tim * 2.7));
}
float amp(highp float Z){
	float D = (Z - zf) * zdir;
	float b = brk(Z);
	float peak = 1.0 + 0.035 * exp(-pow((D - 2.5) / 12.0, 2.0));
	float sd = max(D - 12.0, 0.0) / 86.0;
	float sh = 1.0 - 0.68 * (sd * sd) / (1.0 + 0.42 * sd * sd);
	float bk = 1.0 - (0.06 * b + 0.24 * clamp((-D - 4.0) / 88.0, 0.0, 1.0) * brkk) + billow(Z, b);
	return peak * sh * bk * hk * clamp((Z + 150.0) / 36.0, 0.02, 1.0) * clamp((150.0 - Z) / 36.0, 0.02, 1.0);
}
vec2 bez(vec2 a, vec2 b, vec2 c, vec2 d, float t){ float v = 1.0 - t; return v*v*v*a + 3.0*v*v*t*b + 3.0*v*t*t*c + t*t*t*d; }

// profile: u in [0,0.72] = face from far flat to crest, (0.72,1] = lip; part==1 = broad ocean back of swell
vec3 prof(float u, highp float Z){
	float A = amp(Z), H = HW * A, ep = eff_exp(Z);
	if (part == 1) {
		float span = max(42.0, XW * 3.5);
		float ax = span * pow(u, 1.45);
		float swell = 0.22 * (1.0 - smoothstep(0.30, 0.92, u)) + 0.78 * exp(-pow(ax / (XW * 1.15), 1.75));
		float fade = 1.0 - smoothstep(0.72, 1.0, u);
		return vec3(-ax, mix(-0.058, H * swell, fade), Z);
	}
	if (u <= 0.72) { float t = u / 0.72; float X = max(70.0, XW * 3.4) * pow(1.0 - t, 3.0); return vec3(X, hgt(X, A, ep), Z); }
	float w = thr(Z) * (1.0 - 0.55 * brk(Z));
	float Lr = 0.4 + 6.6 * (HW / 11.0) * w;
	float ty = H - 0.4 - (H - 0.4 - (hgt(Lr, A, ep) + 0.1)) * w;
	vec2 a = vec2(0.0, H), b = vec2(Lr * 0.55, H + 1.1 * w + 0.2), c = vec2(Lr * 1.12, H - (H - ty) * 0.2), d = vec2(Lr, ty);
	if (u <= 0.88) return vec3(bez(a, b, c, d, (u - 0.72) / 0.16), Z);
	// inside of the lip, offset towards the barrel: the lip has thickness
	float s = 1.0 - (u - 0.88) / 0.12;
	vec2 p = bez(a, b, c, d, s);
	vec2 cen = vec2(Lr * 0.45, mix(ty, H, 0.45));
	float th = (0.25 + 1.0 * w) * smoothstep(1.0, 0.75, s) * smoothstep(0.0, 0.35, s);
	return vec3(p - normalize(p - cen) * th, Z);
}

void vertex(){
	if (part == 2) { wp = VERTEX; attr = vec3(0.0); }
	else {
		float u = UV.x, Z = VERTEX.z;
		vec3 p = prof(u, Z);
		vec3 pu = prof(min(u + 0.004, 1.0), Z) - prof(max(u - 0.004, 0.0), Z);
		vec3 pz = prof(u, Z + 0.25) - prof(u, Z - 0.25);
		vec3 n = normalize(cross(pz, pu));
		if (n.y < 0.0 && (part == 1 || u < 0.72)) n = -n;
		VERTEX = p; NORMAL = n;
		wp = p;
		// foam and shading attributes
		float D = (Z - zf) * zdir, w = thr(Z), b = brk(Z), Lr = 0.4 + 6.6 * (HW / 11.0) * w * (1.0 - 0.55 * b);
		float fo = b * 0.96, lip = 0.0, sh = 0.0;
		if (u <= 0.72) {
			float X = p.x;
			fo *= 1.0 - 0.20 * clamp(X / max(XW * 1.15, 1.0), 0.0, 1.0);
			if (X >= XW) fo *= exp(-(X - XW) / 4.5);
			if (D >= 0.0 && D < 4.5 && X < Lr) fo += (1.0 - D / 4.5) * 0.55 * (1.0 - X / (Lr + 0.01));
			if (D > -1.5 && D < 2.5) { float dx = abs(X - Lr); if (dx < 2.0) fo += 0.95 * (1.0 - dx / 2.0) * w; }
			if (X < 0.6 && w > 0.2 && w < 0.95) fo += 0.25 * (1.0 - X / 0.6);
			if (X < Lr && w > 0.15) sh = clamp(w * (1.0 - 0.6 * X / (Lr + 0.01)), 0.0, 0.85) * (1.0 - b);
		} else {
			float s = u <= 0.88 ? (u - 0.72) / 0.16 : 1.0 - (u - 0.88) / 0.12; lip = 0.3 + 0.7 * s;
			fo += clamp((s - 0.78) * 4.5, 0.0, 1.0) * 0.75 * w + (D > -1.0 && D < 1.5 ? 0.4 * s : 0.0);
		}
		if (part == 1) { lip = UV.x < 0.12 ? 0.45 : 0.0; fo = b * (1.0 - smoothstep(0.03, 0.24, u)) * 0.92; sh = 0.0; }
		attr = vec3(lip, min(fo, 1.0), sh);
	}
}

highp float h2(highp vec2 p){
	highp vec2 m = mod(p, 289.0);
	return fract(sin(dot(m, vec2(127.1, 311.7))) * 43758.5453);
}
highp float vn(highp vec2 p){
	highp vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
highp float fbm(highp vec2 p){
	highp float s = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++){ s += a * vn(p); p *= 2.03; a *= 0.5; }
	return s;
}
highp float ridge(highp vec2 p){
	return 1.0 - abs(vn(p) * 2.0 - 1.0);
}
highp float lace_web(highp vec2 p){
	highp float r1 = ridge(p);
	highp float r2 = ridge(p * 2.17 + vec2(3.7, 1.9));
	return pow(clamp(r1 * 0.64 + r2 * 0.36, 0.0, 1.0), 3.4);
}
vec3 skyc(vec3 d, vec3 sn){
	float t = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(sky_hor, sky_top, pow(t, 0.55));
	vec3 s_col = mix(vec3(1.0, 0.88, 0.64), vec3(1.0, 0.52, 0.22), golden);
	c += s_col * pow(max(dot(d, sn), 0.0), mix(12.0, 7.5, golden)) * mix(0.38, 0.78, golden);
	return c;
}

void fragment(){
	highp vec3 cam = (INV_VIEW_MATRIX * vec4(0,0,0,1)).xyz;
	highp vec3 n_geom = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (part == 2) n_geom = vec3(0,1,0);
	highp vec3 v = normalize(cam - wp);
	float ins = 0.0; if (dot(n_geom, v) < 0.0) { n_geom = -n_geom; ins = 1.0; }
	highp float dist = length(cam - wp);
	float det = 1.0 - smoothstep(38.0, 165.0, dist);
	float det_fine = 1.0 - smoothstep(18.0, 78.0, dist);
	vec3 sn = normalize(sun);

	// Dual-scale animated ocean normals: water visibly draws up the face (-tim along X) + fine wind capillaries
	highp vec2 q = vec2(wp.x * 1.05 - tim * 0.48 + wp.y * 0.58, (wp.z + scroll) * 0.40 + tim * 0.14);
	highp float e = 0.11, b0 = fbm(q), bx = fbm(q + vec2(e, 0.0)), bz = fbm(q + vec2(0.0, e));
	highp vec2 qf = vec2(wp.x * 4.2 - tim * 1.15, (wp.z + scroll) * 1.85 - tim * 0.55);
	highp float f0 = vn(qf), fx = vn(qf + vec2(0.18, 0.0)), fz = vn(qf + vec2(0.0, 0.18));
	float rough = mix(0.46, 1.25, smoothstep(2.4, 0.15, wp.y));
	highp vec3 n = normalize(n_geom + vec3(b0 - bx, 0.0, b0 - bz) * rough * det + vec3(f0 - fx, 0.0, f0 - fz) * (0.24 * rough * det_fine));
	highp vec3 n_glint = normalize(n + vec3(f0 - fx, 0.0, f0 - fz) * (0.48 * det_fine));

	float ndv = max(dot(n, v), 0.0), F = 0.025 + 0.975 * pow(1.0 - ndv, 4.8);
	vec3 refl = skyc(reflect(-v, n), sn);
	float hr = clamp(wp.y / max(HW * hk, 3.0), 0.0, 1.3);
	vec3 base = mix(deep_col, mid_col, smoothstep(0.01, 0.34, hr));
	base = mix(base, top_col, smoothstep(0.32, 0.98, hr));

	// Subsurface scattering through the pitching lip & crest + saturated emerald Green Room inside the barrel
	float thin = max(attr.x * 0.94, smoothstep(0.50, 1.0, hr) * 0.38);
	float back = pow(clamp(dot(-v, sn) * 0.5 + 0.5, 0.0, 1.0), 2.4);
	float sun_thru = pow(max(dot(-v, sn), 0.0), 3.6);
	vec3 sss = (glow_col * (0.30 + 0.74 * back) + vec3(0.16, 0.26, 0.14) * sun_thru + vec3(1.0, 0.56, 0.20) * (golden * 0.36 * (0.4 + 0.6 * back))) * thin;
	vec3 col = base + sss;
	if (ins > 0.5) {
		col = mix(col * 0.72, glow_col * 0.65 + mid_col * 0.40, 0.48);
	}
	if (attr.z > 0.01) {
		vec3 room_c = mix(deep_col * 0.58 + mid_col * 0.36, glow_col * 0.68, 0.38 + 0.42 * hr);
		float ribs = pow(ridge(vec2(wp.x * 2.8 + wp.y * 1.4, (wp.z + scroll) * 0.65)), 2.8) * 0.20 * det;
		col = mix(col, room_c + glow_col * ribs, attr.z * 0.65);
	}

	// Subtle sunlit shallow-water shimmer only at the very bottom trough (clean, film-like wave wall above)
	if (part == 0 && hr < 0.16 && attr.y < 0.40) {
		highp vec2 cq = vec2(wp.x * 1.65 - tim * 0.55, (wp.z + scroll) * 0.90 + tim * 0.30);
		float caust = lace_web(cq) * (1.0 - smoothstep(0.02, 0.16, hr)) * (1.0 - attr.z) * det;
		col += (glow_col * 0.62 + vec3(0.18, 0.24, 0.22)) * caust * 0.20;
	}

	// Fresnel sky reflection + sleek glassy liquid sheen & crisp sun glitter
	col = mix(col, refl, F * (0.80 - 0.22 * attr.z));
	highp vec3 hv = normalize(sn + v);
	float spec_broad = pow(max(dot(n, hv), 0.0), mix(54.0, 32.0, golden)) * mix(0.26, 0.44, golden);
	float spec_glint = pow(max(dot(n_glint, hv), 0.0), 260.0) * mix(2.15, 2.75, golden) * det;
	vec3 glint_col = mix(vec3(0.97, 0.99, 1.0), vec3(1.0, 0.76, 0.40), golden);
	col += glint_col * (spec_broad + spec_glint) * (1.0 - 0.65 * attr.z);

	// Fine stretched liquid water draw-lines flowing smoothly up the wave face (film-like, zero boxy caustic grid)
	if (part != 2 && attr.y < 0.85) {
		highp vec2 dq = vec2(wp.x * 4.8 - tim * 0.88 + b0 * 0.65, (wp.z + scroll) * 0.26 + wp.y * 0.22);
		float draw_streak = smoothstep(0.56, 0.88, vn(dq)) * smoothstep(0.32, 0.78, vn(dq * vec2(0.55, 2.2) + vec2(1.7, 4.3)));
		float lip_foam_bleed = smoothstep(0.76, 1.02, hr) * ridge(vec2(wp.x * 2.8, (wp.z + scroll) * 1.15 - tim * 0.35)) * 0.34;
		float draw_mask = smoothstep(0.04, 0.22, hr) * det * (1.0 - 0.50 * attr.z);
		float streak_a = clamp((draw_streak * 0.17 + lip_foam_bleed * 0.42) * draw_mask, 0.0, 0.44);
		col = mix(col, mix(top_col * 1.18 + vec3(0.18), vec3(0.92, 0.98, 1.0), 0.55), streak_a);
	}

	// Volumetric 3D self-shadowed pure-white billowing whitewater & crisp aerated foam margin
	highp vec2 fq = vec2(wp.x * 2.1 + tim * 0.22, (wp.z + scroll) * 1.30 + wp.y * 1.40 - tim * 0.68);
	highp float fnz = fbm(fq);
	highp float flace = ridge(fq * 2.4);
	float fm_raw = attr.y + (fnz - 0.48) * 0.68 + (flace - 0.5) * 0.22;
	float fm = smoothstep(0.36, 0.58, fm_raw);
	float fm_edge = smoothstep(0.22, 0.40, fm_raw) * (1.0 - fm) * flace * det;
	float pillow_lit = clamp(0.46 + 0.54 * max(dot(n, sn), 0.0) + (fnz - 0.45) * 0.65, 0.0, 1.15);
	vec3 foam_shadow = mix(mid_col * 0.45 + vec3(0.44, 0.58, 0.66), vec3(0.78, 0.90, 0.96), 0.66);
	foam_shadow = mix(foam_shadow, vec3(0.38, 0.35, 0.48), golden * 0.45);
	vec3 foam_sun = mix(vec3(1.0, 1.0, 1.0), vec3(1.0, 0.88, 0.72), golden * 0.85);
	vec3 fc = mix(foam_shadow, foam_sun, clamp(pillow_lit, 0.0, 1.0)) + vec3(0.05, 0.06, 0.07) * flace * attr.y;
	col = mix(col, vec3(0.92, 0.98, 1.0), fm_edge * 0.72);
	col = mix(col, fc, fm);
	// Soft highlight shoulder compression so sunlit crests stay rich turquoise instead of clamping to flat white
	col = col / (vec3(1.0) + max(col - vec3(0.70), vec3(0.0)) * 0.62);
	col = mix(col, fog_col, smoothstep(85.0, 430.0, dist));
	ALBEDO = col;
}

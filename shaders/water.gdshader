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
vec3 skyc(vec3 d){ float t = clamp(d.y, 0.0, 1.0); return mix(sky_hor, sky_top, pow(t, 0.55)); }

void fragment(){
	highp vec3 cam = (INV_VIEW_MATRIX * vec4(0,0,0,1)).xyz;
	highp vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (part == 2) n = vec3(0,1,0);
	highp vec3 v = normalize(cam - wp);
	float ins = 0.0; if (dot(n, v) < 0.0) { n = -n; ins = 1.0; }
	highp float dist = length(cam - wp);
	float det = 1.0 - smoothstep(35.0, 140.0, dist);
	highp vec2 q = vec2(wp.x * 1.1 + wp.y * 0.6, (wp.z + scroll) * 0.42);
	highp float e = 0.12, b0 = fbm(q), bx = fbm(q + vec2(e, 0.0)), bz = fbm(q + vec2(0.0, e));
	float rough = mix(0.55, 1.3, smoothstep(2.0, 0.2, wp.y)); n = normalize(n + vec3(b0 - bx, 0.0, b0 - bz) * rough * det);
	float ndv = max(dot(n, v), 0.0), F = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	vec3 refl = skyc(reflect(-v, n));
	float hr = clamp(wp.y / max(HW * hk, 3.0), 0.0, 1.3);
	vec3 base = mix(deep_col, mid_col, smoothstep(0.02, 0.35, hr)); base = mix(base, top_col, smoothstep(0.35, 1.0, hr));
	vec3 sn = normalize(sun);
	float thin = max(attr.x, smoothstep(0.5, 1.0, hr) * 0.55), back = pow(clamp(dot(-v, sn) * 0.5 + 0.5, 0.0, 1.0), 2.0);
	vec3 col = base + glow_col * thin * (0.35 + 1.1 * back);
	col *= 1.0 - 0.45 * ins;
	col *= 1.0 - 0.55 * attr.z;
	col = mix(col, refl, F * 0.8);
	highp vec3 hv = normalize(sn + v); col += vec3(1.0, 0.96, 0.88) * pow(max(dot(n, hv), 0.0), 160.0) * 1.4 * det;
	float str = smoothstep(0.66, 0.74, vn(vec2(wp.x * 5.0, (wp.z + scroll) * 0.22))) * det * (1.0 - step(0.5, attr.y));
	col += vec3(0.07, 0.1, 0.1) * str;
	highp float lane = wp.x * 2.6 + fbm(vec2(wp.x * 0.7, (wp.z + scroll) * 0.08)) * 3.5 + wp.y * 0.4;
	float lines = smoothstep(0.86, 0.97, sin(lane * 3.14159)) * smoothstep(0.08, 0.45, hr) * (1.0 - smoothstep(0.85, 1.05, hr)) * det;
	col = mix(col, vec3(0.86, 0.95, 0.96), lines * 0.28 * (1.0 - attr.z) * (1.0 - smoothstep(0.2, 0.5, attr.x)));
	highp float fnz = fbm(vec2(wp.x * 2.1 + tim * 0.25, (wp.z + scroll) * 1.3 + wp.y * 1.4 - tim * 0.7));
	float fm = smoothstep(0.42, 0.6, attr.y + (fnz - 0.5) * 0.75);
	vec3 fc = vec3(0.92, 0.96, 0.98) * (0.78 + 0.22 * max(dot(n, sn), 0.0) + 0.12 * fnz);
	col = mix(col, fc, fm);
	col = mix(col, fog_col, smoothstep(80.0, 420.0, dist));
	ALBEDO = col;
}

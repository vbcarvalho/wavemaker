class_name Foam
extends MultiMeshInstance3D
## Soft white billboards for whitewater, the curl explosion, lip spray and rail spray.

const MAX := 3000
var n := 0
var spray := []   # rail spray particles {p, v, l, sz}
var wake_pts := [] # persistent carved water trail {p, age, sz}

func _init() -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.instance_count = MAX
	var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q
	multimesh = mm
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
varying vec4 vc;
varying highp vec2 seed_uv;
varying float p_sz;
void vertex(){
	vc = COLOR;
	highp vec3 c = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz);
	p_sz = s;
	seed_uv = mod(c.xz * 1.37 + vec2(c.y * 0.91, s * 3.1), 113.0);
	float ang = fract(sin(dot(seed_uv, vec2(12.9898, 78.233))) * 43758.5453) * 6.283185;
	float ca = cos(ang), sa = sin(ang);
	vec2 rv = vec2(VERTEX.x * ca - VERTEX.y * sa, VERTEX.x * sa + VERTEX.y * ca);
	vec3 r = INV_VIEW_MATRIX[0].xyz, u = INV_VIEW_MATRIX[1].xyz;
	vec3 w = c + (r * rv.x + u * rv.y) * s;
	highp vec3 cp = INV_VIEW_MATRIX[3].xyz;
	float near_f = s > 1.1 ? smoothstep(3.0 + s, 8.2 + s * 1.35, length(c - cp)) : smoothstep(0.28, 0.90, length(c - cp));
	vc.a *= near_f;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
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
void fragment(){
	vec2 c = UV - 0.5;
	float r = length(c) * 2.0;
	if (r > 1.0) discard;
	highp vec2 np = UV * (p_sz < 1.1 ? 5.6 : 3.6) + seed_uv;
	float nz = vn(np) * 0.65 + vn(np * 2.3 + 4.1) * 0.35;
	// Small spray breaks into crisp liquid droplets & wispy streaks; large foam forms billowing sea-cloud tufts
	float edge = p_sz < 1.1 ? (1.0 - r * r) * smoothstep(0.24, 0.76, nz + 0.25 * (1.0 - r)) : smoothstep(1.0, 0.22, r + (nz - 0.52) * 0.48);
	float al = edge * vc.a;
	if (al < 0.012) discard;
	float sun_lit = clamp(0.48 + c.y * 1.15 + (nz - 0.45) * 0.45, 0.0, 1.0);
	vec3 shd_col = vec3(0.76, 0.89, 0.96);
	vec3 sun_col = vec3(1.02, 1.02, 1.03);
	ALBEDO = vc.rgb * mix(shd_col, sun_col, sun_lit);
	ALPHA = al;
}"""
	var m := ShaderMaterial.new(); m.shader = sh; material_override = m
	custom_aabb = AABB(Vector3(-50, -10, -200), Vector3(150, 60, 400))

func begin() -> void:
	n = 0

func add(p: Vector3, size: float, alpha: float, tint := Color.WHITE) -> void:
	if n >= MAX: return
	multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * size), p))
	multimesh.set_instance_color(n, Color(tint.r, tint.g, tint.b, alpha)); n += 1

func finish() -> void:
	for i in range(n, mini(n + 400, MAX)):
		multimesh.set_instance_color(i, Color(1, 1, 1, 0))
	multimesh.visible_instance_count = n

static func hh(i: float) -> float:
	var x := sin(i * 127.1 + 311.7) * 43758.5453
	return x - floor(x)

static func lip_at(z: float) -> Dictionary:
	var d := (z - Wave.zf) * Wave.dir
	var w := (1.0 if d < 0.0 else pow(clampf(1.0 - d / 6.5, 0.0, 1.0), 1.4)) * Wave.lipk
	var b := Wave.brk(z); var A := Wave.amp(z); var H := Wave.HW * A
	var wl := w * (1.0 - 0.55 * b); var Lr := 0.4 + 6.6 * (Wave.HW / 11.0) * wl
	var ty := H - 0.4 - (H - 0.4 - (Wave.h(Lr, z) + 0.1)) * wl
	return {"w": w, "b": b, "H": H, "Lr": Lr, "ty": ty}

## procedural whitewater every frame (deterministic, no state)
func wave_foam(t: float) -> void:
	var zf := Wave.zf; var dr := Wave.dir
	var hs := Wave.HW / 7.2
	var hs_l := Wave.HW / 11.0
	for i in 320:
		var zi := zf + (-3.2 + 4.6 * hh(i)) * dr
		var L := lip_at(zi)
		if L.w < 0.6: continue
		var p := fposmod(t * 0.75 + hh(i + 7), 1.0)
		add(Vector3(L.Lr + (hh(i + 3) - 0.5) * 2.4 * hs * (0.6 + p), L.ty + p * (1.8 + 4.0 * hh(i + 5)) * hs_l * (1.1 - 0.5 * p) + 0.16, zi), (1.1 + 2.5 * p) * lerpf(1.0, hs, 0.55), 0.9 * (1.0 - p * p))
	var nw := int(440 * Wave.brkk)
	var xspan := maxf(6.4, Wave.XW - 0.4)
	for i in nw:
		var d := pow(hh(i + 101), 1.25) * 58.0; var zi := zf - (0.4 + d) * dr; var X := -0.45 * hs + (xspan + 0.45 * hs) * hh(i + 202)
		var w_y := Wave.h(X, zi)
		add(Vector3(X + sin(t * 1.6 + i) * 0.20, w_y + 0.25 + 1.55 * hs * hh(i + 303) * (1.0 - clampf(X / Wave.XW, 0.0, 1.0)) * (1.0 - d / 78.0) + 0.22 * sin(t * 2.2 + i * 1.7), zi), (1.4 + 2.0 * hh(i + 404)) * lerpf(1.0, hs, 0.52), 0.58 + 0.22 * hh(i + 505))
	var nc := int(160 * Wave.brkk)
	for i in nc:
		var d := pow(hh(i + 1401), 1.15) * 54.0; var zi := zf - (0.3 + d) * dr
		var p := fposmod(t * 0.65 + hh(i + 1413), 1.0)
		var Xc := lerpf(-0.9, 2.0, hh(i + 1427)) * hs
		add(Vector3(Xc, Wave.h(Xc, zi) + (0.32 + 1.8 * p * (1.0 - 0.45 * p)) * hs * (1.0 - d / 80.0), zi), (1.7 + 2.2 * hh(i + 1439)) * lerpf(1.0, hs, 0.55), (0.62 + 0.22 * hh(i + 1451)) * (1.0 - p * 0.65))
	for i in 200:
		var zi := zf + (0.3 + 9.0 * hh(i + 606)) * dr; var L := lip_at(zi)
		if L.w < 0.25: continue
		var u := 0.82 + 0.18 * hh(i + 707); var q := _bez(L, u)
		add(Vector3(q.x + (hh(i + 808) - 0.5) * 0.3, q.y + (hh(i + 909) - 0.3) * 0.3, zi), 0.32 + 0.48 * hh(i), 0.55 * L.w)
	for i in 520:
		var zi := zf + (-6.0 + 52.0 * hh(i + 1001)) * dr; var L := lip_at(zi); var p := fposmod(t * 0.45 + hh(i + 1102), 1.0)
		var near := clampf(1.0 - ((zi - zf) * dr) / 32.0, 0.25, 1.0)
		add(Vector3(-0.18 - p * 6.5 + (hh(i + 1203) - 0.5) * 1.5, L.H + 0.14 + p * 1.9 * near, zi + (hh(i + 1304) - 0.5) * 1.0), (0.65 + 1.85 * p) * lerpf(1.0, hs, 0.35), 0.26 * (1.0 - p) * near)
	# Barrel spit ("bafo do tubo"): pressurized pure-white mist jetting forward out of the hollow tube mouth
	if Wave.lipk > 0.45 and Wave.brkk > 0.25:
		var spit_k := clampf((Wave.lipk - 0.45) / 0.55, 0.0, 1.0) * Wave.brkk
		for i in 105:
			var p := fposmod(t * 1.35 + hh(i + 2201), 1.0)
			var zi := zf + (0.4 + p * 9.0 + hh(i + 2213) * 2.0) * dr
			var L0 := lip_at(zf + 0.8 * dr)
			var ang_s := hh(i + 2229) * TAU
			var rad_s := (0.3 + 1.45 * p) * hs * hh(i + 2243)
			var sx: float = float(L0.Lr) * 0.52 + cos(ang_s) * rad_s
			var sy: float = maxf(Wave.h(maxf(0.0, sx), zi) + 0.25, float(L0.H) * 0.46 + sin(ang_s) * rad_s * 0.75 + p * 0.65 * hs)
			add(Vector3(sx, sy, zi), (0.85 + 2.1 * p) * lerpf(1.0, hs, 0.45), 0.40 * spit_k * (1.0 - p * p))

func _bez(L: Dictionary, u: float) -> Vector2:
	var H: float = L.H; var Lr: float = L.Lr; var ty: float = L.ty; var w: float = L.w * (1.0 - 0.55 * L.b)
	var a := Vector2(0, H); var b := Vector2(Lr * 0.55, H + 1.1 * w + 0.2); var c := Vector2(Lr * 1.12, H - (H - ty) * 0.2); var d := Vector2(Lr, ty)
	var v := 1.0 - u
	return v * v * v * a + 3.0 * v * v * u * b + 3.0 * v * u * u * c + u * u * u * d

func rail_spray(dt: float, emit: int, from: Vector3, vel: Vector3, tint := Color.WHITE) -> void:
	var dr := Wave.dir
	for i in emit:
		spray.append({"p": from, "v": vel * randf_range(0.55, 1.25) + Vector3(randf_range(-0.9, 0.9), randf_range(0.2, 2.2), randf_range(-1.6, 0.1) * dr), "l": randf_range(0.45, 0.85), "c": tint, "sz": randf_range(0.26, 0.44)})
	var keep := []
	for s in spray:
		s.l -= dt
		if s.l <= 0.0: continue
		s.v.y -= 9.2 * dt; s.p += s.v * dt
		var sz0: float = float(s.get("sz", 0.35))
		add(s.p, sz0 + (0.85 - s.l) * 0.42, minf(0.88, s.l * 1.65), s.get("c", Color.WHITE)); keep.append(s)
	spray = keep.slice(maxi(0, keep.size() - 480))

## Persistent carved wake ribbon left behind the board fins directly on the moving wave surface.
func step_wake(dt: float, on_water: bool, tail_p: Vector3, scroll_dz: float, spd_k: float, carve_k: float) -> void:
	if on_water and tail_p != Vector3.ZERO:
		var wy := Wave.h(maxf(0.0, tail_p.x), tail_p.z) + 0.04
		wake_pts.append({"p": Vector3(tail_p.x, wy, tail_p.z), "age": 0.0, "sz": 0.24 + 0.28 * spd_k + 0.22 * carve_k})
	var keep := []
	for w in wake_pts:
		w.age += dt
		if w.age > 1.85: continue
		var p: Vector3 = w.p
		p.z -= scroll_dz
		if absf(p.z) > 65.0: continue
		p.y = Wave.h(maxf(0.0, p.x), p.z) + 0.04 + 0.05 * minf(1.0, float(w.age))
		w.p = p
		var u: float = float(w.age) / 1.85
		add(p, float(w.sz) * (0.85 + 1.45 * u), (1.0 - u) * (1.0 - u) * 0.56, Color(0.95, 0.99, 1.0))
		keep.append(w)
	wake_pts = keep.slice(maxi(0, keep.size() - 120))

## Wide fan-shaped rooster-tail spray sheet thrown off aggressive carves, snaps, and cutbacks.
func fan_spray(at: Vector3, up_v: Vector3, fwd_v: Vector3, side_v: Vector3, power: float, count := 16) -> void:
	for i in count:
		var f_u := float(i) / maxf(1.0, float(count - 1)) - 0.35
		var v := up_v * randf_range(2.6, 5.2) * (0.65 + 0.6 * power) + side_v * randf_range(2.2, 6.2) * (0.7 + f_u) - fwd_v * randf_range(1.2, 3.8)
		spray.append({"p": at + side_v * (f_u * 0.25), "v": v, "l": randf_range(0.45, 0.85), "c": Color(0.96, 0.99, 1.0), "sz": randf_range(0.24, 0.42)})

## Pressurized 3D barrel spit mist jetting forward out of a heavy closing tube mouth.
func spit_burst(lip_x: float, lip_h: float, z0: float, count := 48) -> void:
	var dr := Wave.dir
	for i in count:
		var ang := randf() * TAU; var rad := randf_range(0.1, 1.0)
		var p := Vector3(maxf(0.2, lip_x * 0.55 + cos(ang) * rad * 0.8), lip_h * 0.52 + sin(ang) * rad * 0.55, z0 + 0.6 * dr)
		var v := Vector3(cos(ang) * randf_range(1.2, 4.0), sin(ang) * randf_range(0.6, 3.2) + 1.4, dr * randf_range(10.0, 17.5))
		spray.append({"p": p, "v": v, "l": randf_range(0.55, 1.05), "c": Color.WHITE, "sz": randf_range(0.48, 0.88)})

## a splash: white water thrown up and out
func burst(at: Vector3, count: int) -> void:
	for i in count:
		var a := randf() * TAU; var sp := randf_range(1.5, 6.0)
		spray.append({"p": at + Vector3(cos(a), 0, sin(a)) * randf() * 0.5, "v": Vector3(cos(a) * sp, randf_range(3.0, 9.0), sin(a) * sp), "l": randf_range(0.6, 1.3)})

## fine spray thrown back off a hand dragging in the wave wall
func hand_spray(at: Vector3, vel: Vector3, count := 2) -> void:
	var dr := Wave.dir
	for i in count:
		spray.append({"p": at + Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), randf_range(-0.1, 0.1)),
			"v": vel + Vector3(randf_range(-0.6, 0.6), randf_range(0.8, 2.4), randf_range(-2.2, -0.6) * dr), "l": randf_range(0.3, 0.55)})

## 3D peripheral whitewater & overhead mist overtaking the GoPro POV lens as the foam closes in behind you.
func pov_chasing_spray(t: float, base_p: Vector3, fwd_v: Vector3, up_v: Vector3, gap: float) -> void:
	if gap >= 115.0: return
	var prox := clampf(1.0 - (gap - 20.0) / 95.0, 0.0, 1.0)
	var wall_in := Vector3(-1.0, 0.25, 0.0).normalized()
	var n_boil := int(10.0 + 34.0 * prox * prox)
	for i in n_boil:
		var p := fposmod(t * (1.8 + 1.4 * prox) + hh(i + 1501), 1.0)
		var fwd_d := lerpf(0.7, 4.2 - 1.4 * prox, hh(i + 1602)) + p * 1.4
		var side_d := lerpf(0.55, 2.4, hh(i + 1703)) * (1.25 - 0.55 * prox)
		var wp := base_p + fwd_v * fwd_d + wall_in * side_d + up_v * (0.15 + hh(i + 1804) * (1.6 * prox))
		wp.y = maxf(wp.y, Wave.h(maxf(0.0, wp.x), wp.z) + 0.15)
		add(wp, (0.45 + 1.15 * prox) * (0.6 + 0.6 * p), (0.28 + 0.52 * prox) * (1.0 - p * 0.7))
	if prox > 0.35:
		var n_over := int(16.0 * (prox - 0.35) / 0.65)
		for i in n_over:
			var p := fposmod(t * 2.6 + hh(i + 1905), 1.0)
			var op := base_p + fwd_v * (1.1 + p * 3.2) + up_v * lerpf(1.25, 2.3, hh(i + 2006)) + Vector3(lerpf(-0.9, 1.2, hh(i + 2107)), -p * 0.8, 0.0)
			add(op, 0.32 + 0.65 * prox, 0.42 * prox * (1.0 - p))

class_name Foam
extends MultiMeshInstance3D
## Soft white billboards for whitewater, the curl explosion, lip spray and rail spray.

const MAX := 2600
var n := 0
var spray := []   # rail spray particles {p, v, l}

func _init() -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.instance_count = MAX
	var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q
	multimesh = mm
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
varying vec4 vc;
void vertex(){
	vc = COLOR;
	vec3 c = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz);
	vec3 r = INV_VIEW_MATRIX[0].xyz, u = INV_VIEW_MATRIX[1].xyz;
	vec3 w = c + (r * VERTEX.x + u * VERTEX.y) * s;
	vec3 cp = INV_VIEW_MATRIX[3].xyz;
	float near_f = s > 1.1 ? smoothstep(3.2 + s, 8.5 + s * 1.4, length(c - cp)) : smoothstep(0.32, 0.95, length(c - cp));
	vc.a *= near_f;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment(){
	vec2 c = UV - 0.5; float r = length(c);
	float al = (1.0 - smoothstep(0.12, 0.5, r)) * vc.a;
	if (al < 0.01) discard;
	ALBEDO = vc.rgb * vec3(0.95, 0.98, 1.0) * (0.82 + 0.18 * clamp(0.5 + c.y * 1.4, 0.0, 1.0));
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
	var hs := Wave.HW / 11.0
	for i in 320:
		var zi := zf + (-3.2 + 4.6 * hh(i)) * dr
		var L := lip_at(zi)
		if L.w < 0.6: continue
		var p := fposmod(t * 0.75 + hh(i + 7), 1.0)
		add(Vector3(L.Lr + (hh(i + 3) - 0.5) * 3.0 * hs * (0.6 + p), L.ty + p * (2.0 + 5.0 * hh(i + 5)) * hs * (1.1 - 0.5 * p) + 0.2, zi), (1.4 + 3.2 * p) * lerpf(1.0, hs, 0.6), 0.9 * (1.0 - p * p))
	var nw := int(440 * Wave.brkk)
	var xspan := maxf(11.0, Wave.XW - 0.6)
	for i in nw:
		var d := pow(hh(i + 101), 1.25) * 62.0; var zi := zf - (0.4 + d) * dr; var X := -0.6 * hs + (xspan + 0.6 * hs) * hh(i + 202)
		var w_y := Wave.h(X, zi)
		add(Vector3(X + sin(t * 1.6 + i) * 0.25, w_y + 0.35 + 2.1 * hs * hh(i + 303) * (1.0 - clampf(X / Wave.XW, 0.0, 1.0)) * (1.0 - d / 78.0) + 0.30 * sin(t * 2.2 + i * 1.7), zi), (1.9 + 2.5 * hh(i + 404)) * lerpf(1.0, hs, 0.55), 0.58 + 0.22 * hh(i + 505))
	var nc := int(160 * Wave.brkk)
	for i in nc:
		var d := pow(hh(i + 1401), 1.15) * 58.0; var zi := zf - (0.3 + d) * dr
		var p := fposmod(t * 0.65 + hh(i + 1413), 1.0)
		var Xc := lerpf(-1.2, 2.6, hh(i + 1427)) * hs
		add(Vector3(Xc, Wave.h(Xc, zi) + (0.4 + 2.4 * p * (1.0 - 0.45 * p)) * hs * (1.0 - d / 80.0), zi), (2.2 + 2.8 * hh(i + 1439)) * lerpf(1.0, hs, 0.58), (0.62 + 0.22 * hh(i + 1451)) * (1.0 - p * 0.65))
	for i in 200:
		var zi := zf + (0.3 + 9.0 * hh(i + 606)) * dr; var L := lip_at(zi)
		if L.w < 0.25: continue
		var u := 0.82 + 0.18 * hh(i + 707); var q := _bez(L, u)
		add(Vector3(q.x + (hh(i + 808) - 0.5) * 0.4, q.y + (hh(i + 909) - 0.3) * 0.4, zi), 0.4 + 0.6 * hh(i), 0.55 * L.w)
	for i in 520:
		var zi := zf + (-6.0 + 52.0 * hh(i + 1001)) * dr; var L := lip_at(zi); var p := fposmod(t * 0.4 + hh(i + 1102), 1.0)
		var near := clampf(1.0 - ((zi - zf) * dr) / 30.0, 0.25, 1.0)
		add(Vector3(-0.2 - p * 7.0 + (hh(i + 1203) - 0.5) * 2.0, L.H + 0.2 + p * 2.2 * near, zi + (hh(i + 1304) - 0.5) * 1.2), 0.7 + 2.0 * p, 0.2 * (1.0 - p) * near)

func _bez(L: Dictionary, u: float) -> Vector2:
	var H: float = L.H; var Lr: float = L.Lr; var ty: float = L.ty; var w: float = L.w * (1.0 - 0.55 * L.b)
	var a := Vector2(0, H); var b := Vector2(Lr * 0.55, H + 1.1 * w + 0.2); var c := Vector2(Lr * 1.12, H - (H - ty) * 0.2); var d := Vector2(Lr, ty)
	var v := 1.0 - u
	return v * v * v * a + 3.0 * v * v * u * b + 3.0 * v * u * u * c + u * u * u * d

func rail_spray(dt: float, emit: int, from: Vector3, vel: Vector3, tint := Color.WHITE) -> void:
	var dr := Wave.dir
	for i in emit:
		spray.append({"p": from, "v": vel * randf_range(0.5, 1.2) + Vector3(randf_range(-1, 1), randf_range(0, 2), randf_range(-1.5, 0) * dr), "l": randf_range(0.5, 0.9), "c": tint})
	var keep := []
	for s in spray:
		s.l -= dt
		if s.l <= 0.0: continue
		s.v.y -= 9.0 * dt; s.p += s.v * dt
		add(s.p, 0.35 + (0.9 - s.l) * 0.5, minf(0.85, s.l * 1.6), s.get("c", Color.WHITE)); keep.append(s)
	spray = keep.slice(maxi(0, keep.size() - 400))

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

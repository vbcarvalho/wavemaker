class_name Creatures
## Procedural meshes for sharks, orcas, dolphins and rocks (bodies of revolution with fins).

const SHK := 5.4
const ORC := 8.4
const DOL := 3.2

static var _cache := {}

static func vc_mat() -> StandardMaterial3D:
	if not _cache.has("vc"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.45; _cache.vc = m
	return _cache.vc

static func col_mat(c: Color) -> StandardMaterial3D:
	var k := "c" + c.to_html()
	if not _cache.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.5; m.cull_mode = BaseMaterial3D.CULL_DISABLED; _cache[k] = m
	return _cache[k]

## body of revolution along +Z; rf(u) radius profile (u=0 tail, 1 nose); colf(u, normal) -> Color
static func body(L: float, rf: Callable, sy: float, colf: Callable) -> ArrayMesh:
	var NU := 28; var NA := 20
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(i: int, j: int) -> Array:
		var u := float(i) / NU; var a := TAU * j / NA; var r: float = maxf(0.001, rf.call(u)) * L
		var p := Vector3(cos(a) * r, sin(a) * r * sy, (u - 0.5) * L)
		var n := Vector3(cos(a), sin(a) / sy, 0).normalized()
		return [p, n, u]
	for i in NU:
		for j in NA:
			var q := [ring.call(i, j), ring.call(i + 1, j), ring.call(i + 1, j + 1), ring.call(i, j + 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				var v: Array = q[k]
				st.set_color(colf.call(v[2], v[1])); st.set_normal(v[1]); st.add_vertex(v[0])
	var m := st.commit(); m.surface_set_material(0, vc_mat()); return m

## flat fin in the YZ plane: points (back, up); thickness th
static func fin(pts: Array, th: float, c: Color, horizontal := false) -> MeshInstance3D:
	var poly := PackedVector2Array()
	for p in pts: poly.append(Vector2(p[0], p[1]))
	var tri := Geometry2D.triangulate_polygon(poly)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		for i in range(0, tri.size(), 3):
			for id in ([tri[i], tri[i + 1], tri[i + 2]] if s > 0 else [tri[i], tri[i + 2], tri[i + 1]]):
				var p: Vector2 = poly[id]
				var v := Vector3(s * th * 0.5, p.y, p.x)
				if horizontal: v = Vector3(p.y, s * th * 0.5, p.x)
				st.set_normal(Vector3(s, 0, 0) if not horizontal else Vector3(0, s, 0)); st.add_vertex(v)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = col_mat(c); return mi

static func ell(sx: float, sy: float, sz: float, c: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	if not _cache.has("sph"):
		var s := SphereMesh.new(); s.radius = 1; s.height = 2; s.radial_segments = 14; s.rings = 8; _cache.sph = s
	var mi := MeshInstance3D.new(); mi.mesh = _cache.sph; mi.material_override = col_mat(c); mi.scale = Vector3(sx, sy, sz); mi.position = pos; return mi

static func shark() -> Node3D:
	if not _cache.has("shb"):
		_cache.shb = body(SHK, func(u: float) -> float: return 0.105 * pow(sin(PI * pow(u, 0.78)), 0.85) + (0.012 if u < 0.08 else 0.0), 1.15,
			func(_u: float, n: Vector3) -> Color: var b := clampf((-n.y - 0.05) * 3.0, 0.0, 1.0); return Color(0.36 + 0.5 * b, 0.44 + 0.43 * b, 0.5 + 0.38 * b))
	var g := Node3D.new(); var mb := MeshInstance3D.new(); mb.mesh = _cache.shb; g.add_child(mb)
	var gc := Color(0.34, 0.41, 0.48)
	var d := fin([[0.25, 0], [-0.4, 0], [-0.45, 0.4], [-0.55, 0.95], [-0.1, 0.5]], 0.07, gc); d.position = Vector3(0, 0.5, 0.3); g.add_child(d)
	for sg in [-1.0, 1.0]:
		var p := fin([[0.12, 0], [-0.32, 0], [-0.62, -0.72], [-0.1, -0.3]], 0.04, gc); p.position = Vector3(sg * 0.4, -0.18, 0.55); p.rotation = Vector3(0, sg * 0.25, sg * 0.9); g.add_child(p)
	var tail := Node3D.new(); tail.position = Vector3(0, 0, -SHK * 0.47); g.add_child(tail)
	tail.add_child(fin([[0, 0.05], [-0.5, 0.6], [-0.95, 0.95], [-0.62, 0.02], [-0.68, -0.45], [-0.3, -0.12], [0, -0.05]], 0.04, gc))
	return _wrap(g, tail, "s", 0.65)

static func orca() -> Node3D:
	if not _cache.has("orb"):
		_cache.orb = body(ORC, func(u: float) -> float: return 0.135 * pow(sin(PI * pow(u, 0.62)), 0.62) + (0.01 if u < 0.06 else 0.0), 1.0,
			func(u: float, n: Vector3) -> Color:
				var w := clampf((-n.y - 0.15) * 3.0, 0.0, 1.0) * (1.0 if u > 0.3 else clampf((u - 0.12) * 6.0, 0.0, 1.0))
				if u > 0.74 and u < 0.86 and absf(n.x) > 0.55 and n.y > -0.1 and n.y < 0.55: w = 1.0
				if u > 0.4 and u < 0.52 and n.y > 0.75: return Color(0.55, 0.58, 0.6)
				return Color(0.05 + 0.9 * w, 0.06 + 0.9 * w, 0.07 + 0.88 * w))
	var g := Node3D.new(); var mb := MeshInstance3D.new(); mb.mesh = _cache.orb; g.add_child(mb)
	var bk := Color(0.055, 0.067, 0.08)
	var d := fin([[0.25, 0], [-0.45, 0], [-0.3, 0.8], [-0.25, 1.6], [0.0, 0.7]], 0.09, bk); d.position = Vector3(0, 0.95, 0.6); g.add_child(d)
	for sg in [-1.0, 1.0]:
		var p := ell(0.42, 0.06, 0.62, bk, Vector3(sg * 1.0, -0.55, 1.9)); p.rotation = Vector3(0, sg * 0.4, sg * 0.6); g.add_child(p)
	var tail := Node3D.new(); tail.position = Vector3(0, 0, -ORC * 0.48); g.add_child(tail)
	tail.add_child(fin([[0, 0], [-0.55, 0.75], [-0.85, 1.05], [-0.5, 0.05], [-0.5, -0.05], [-0.85, -1.05], [-0.55, -0.75]], 0.07, bk, true))
	return _wrap(g, tail, "o", 0.7)

static func dolphin() -> Node3D:
	if not _cache.has("dlb"):
		_cache.dlb = body(DOL, func(u: float) -> float: return 0.022 if u > 0.93 else 0.09 * pow(sin(PI * pow(u / 0.93, 0.8)), 0.8) + (0.008 if u < 0.06 else 0.0), 1.05,
			func(_u: float, n: Vector3) -> Color: var b := clampf((-n.y + 0.1) * 2.5, 0.0, 1.0); return Color(0.42 + 0.4 * b, 0.5 + 0.36 * b, 0.58 + 0.32 * b))
	var g := Node3D.new(); var mb := MeshInstance3D.new(); mb.mesh = _cache.dlb; g.add_child(mb)
	var gc := Color(0.37, 0.46, 0.53)
	var d := fin([[0.1, 0], [-0.3, 0], [-0.42, 0.42], [-0.15, 0.25]], 0.04, gc); d.position = Vector3(0, 0.26, 0.05); g.add_child(d)
	var tail := Node3D.new(); tail.position = Vector3(0, 0, -DOL * 0.48); g.add_child(tail)
	tail.add_child(fin([[0, 0], [-0.3, 0.3], [-0.42, 0.45], [-0.25, 0.02], [-0.25, -0.02], [-0.42, -0.45], [-0.3, -0.3]], 0.035, gc, true))
	g.set_meta("tail", tail); g.set_meta("kind", "d"); return g

static func rock(r: float) -> Node3D:
	var g := Node3D.new()
	for k in 2:
		var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 1; s.height = 2; s.radial_segments = 7; s.rings = 4; m.mesh = s
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.24, 0.23, 0.2) if k == 0 else Color(0.35, 0.32, 0.29); mat.roughness = 0.9
		m.material_override = mat
		m.scale = Vector3(r * 1.2, r * 0.75, r) if k == 0 else Vector3(r * 0.6, r * 0.55, r * 0.7)
		if k == 1: m.position = Vector3(r * 0.6, r * 0.1, -r * 0.4)
		g.add_child(m)
	return g

static func swim(g: Node3D, t: float, ph: float, amp: float) -> void:
	if not g.has_meta("tail"): return
	var tail: Node3D = g.get_meta("tail")
	if g.get_meta("kind") == "s": tail.rotation.y = sin(t * 5.0 + ph) * 0.4 * amp
	else: tail.rotation.x = sin(t * 4.0 + ph) * 0.35 * amp

## put g on the wave surface at (X, Z), offset dy along the surface normal
static func on_surface(g: Node3D, X: float, Z: float, dy: float, yaw: float, roll := 0.0, pitch := 0.0) -> void:
	var n := Wave.normal(X, Z); var hp := Wave.slope(X, Z)
	var f := Vector3(sin(yaw), hp * sin(yaw), cos(yaw)).normalized()
	var s := n.cross(f).normalized(); f = s.cross(n).normalized()
	var b := Basis(s, n, f)
	if pitch != 0.0: b = b * Basis(Vector3.RIGHT, -pitch)
	if roll != 0.0: b = b * Basis(Vector3.FORWARD, roll)
	g.transform = Transform3D(b, Vector3(X, Wave.h(X, Z), Z) + n * dy)


## real sizes against the surfer: shark about 2.9 m, orca about 4.9 m
static func _wrap(g: Node3D, tail: Node3D, kind: String, k: float) -> Node3D:
	var outer := Node3D.new(); g.scale = Vector3.ONE * k; outer.add_child(g)
	outer.set_meta("tail", tail); outer.set_meta("kind", kind); return outer

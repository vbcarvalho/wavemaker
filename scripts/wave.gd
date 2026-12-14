class_name Wave
## Mirror of the wave shape in water.gdshader, used by gameplay and placement.
static var HW := 11.0
static var XW := 12.0
static var exp_p := 4.5
static var dir := 1.0
static var hk := 1.0
static var lipk := 1.0
static var brkk := 1.0
static var zf := -4.0

static func brk(z: float) -> float:
	var d := (z - zf) * dir
	return clampf(-d / 3.0, 0.0, 1.0) * brkk

static func amp(z: float) -> float:
	var d := (z - zf) * dir
	return (maxf(0.28, 1.0 - (d - 30.0) / 42.0) if d > 30.0 else 1.0) * (1.0 - 0.42 * brk(z)) * hk

static func h(x: float, z := 0.0) -> float:
	if x >= XW: return 0.0
	return HW * amp(z) * pow(1.0 - maxf(x, 0.0) / XW, exp_p)

static func slope(x: float, z := 0.0) -> float:
	if x >= XW: return 0.0
	return -HW * amp(z) * exp_p / XW * pow(1.0 - maxf(x, 0.0) / XW, exp_p - 1.0)

static func normal(x: float, z := 0.0) -> Vector3:
	return Vector3(-slope(x, z), 1.0, 0.0).normalized()

static func point(x: float, z := 0.0) -> Vector3:
	return Vector3(x, h(x, z), z)

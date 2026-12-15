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
	return clampf(-d / 4.2, 0.0, 1.0) * brkk

static func amp(z: float) -> float:
	var d := (z - zf) * dir
	var peak := 1.0 + 0.035 * exp(-pow((d - 2.5) / 12.0, 2.0))
	var sd := maxf(d - 12.0, 0.0) / 86.0
	var sh := 1.0 - 0.68 * (sd * sd) / (1.0 + 0.42 * sd * sd)
	var bk := 1.0 - (0.06 * brk(z) + 0.24 * clampf((-d - 4.0) / 88.0, 0.0, 1.0) * brkk)
	return peak * sh * bk * hk

static func eff_exp(z: float) -> float:
	return lerpf(exp_p, 1.48, brk(z) * 0.70)

static func back_h(x: float, z := 0.0) -> float:
	var span := maxf(42.0, XW * 3.5)
	var ax := clampf(-x, 0.0, span)
	var u := pow(ax / span, 1.0 / 1.45)
	var swell := 0.22 * (1.0 - smoothstep(0.30, 0.92, u)) + 0.78 * exp(-pow(ax / (XW * 1.15), 1.75))
	return lerpf(-0.058, HW * amp(z) * swell, 1.0 - smoothstep(0.72, 1.0, u))

static func h(x: float, z := 0.0) -> float:
	if x >= XW: return 0.0
	if x < 0.0: return back_h(x, z)
	return HW * amp(z) * pow(1.0 - x / XW, eff_exp(z))

static func slope(x: float, z := 0.0) -> float:
	if x >= XW: return 0.0
	if x < 0.0: return (back_h(x + 0.25, z) - back_h(x - 0.25, z)) / 0.5
	var ep := eff_exp(z)
	return -HW * amp(z) * ep / XW * pow(1.0 - maxf(x, 0.0) / XW, ep - 1.0)

static func normal(x: float, z := 0.0) -> Vector3:
	return Vector3(-slope(x, z), 1.0, 0.0).normalized()

static func point(x: float, z := 0.0) -> Vector3:
	return Vector3(x, h(x, z), z)

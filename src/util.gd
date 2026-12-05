extends RefCounted
## Shared math, noise and colour helpers. Ported from the reference build's
## 00-util.js so layout generation and combat numbers stay recognisable.

const PI_ := PI
const TAU_ := TAU

static func sat(x: float) -> float:
	return 0.0 if x < 0.0 else (1.0 if x > 1.0 else x)

static func clampf(x: float, a: float, b: float) -> float:
	return a if x < a else (b if x > b else x)

static func lerpf(a: float, b: float, t: float) -> float:
	return a + (b - a) * t

static func smooth(a: float, b: float, x: float) -> float:
	if absf(b - a) < 1e-9:
		return 0.0 if x < a else 1.0
	var t := sat((x - a) / (b - a))
	return t * t * (3.0 - 2.0 * t)

static func damp(a: float, b: float, l: float, dt: float) -> float:
	return b + (a - b) * exp(-l * dt)

static func ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - sat(t), 3.0)

static func ease_in(t: float) -> float:
	t = sat(t)
	return t * t * t

static func ease_in_out(t: float) -> float:
	t = sat(t)
	return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0

static func ease_out_back(t: float) -> float:
	t = sat(t)
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)

static func ang_diff(a: float, b: float) -> float:
	var d := fmod(b - a, TAU)
	if d > PI: d -= TAU
	if d < -PI: d += TAU
	return d

static func ang_damp(a: float, b: float, l: float, dt: float) -> float:
	return a + ang_diff(a, b) * (1.0 - exp(-l * dt))

static func dist2(ax: float, az: float, bx: float, bz: float) -> float:
	var dx := ax - bx
	var dz := az - bz
	return dx * dx + dz * dz

static func seg_dist(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> float:
	var dx := bx - ax
	var dz := bz - az
	var l2 := dx * dx + dz * dz
	var t := 0.0
	if l2 > 0.0:
		t = sat(((px - ax) * dx + (pz - az) * dz) / l2)
	var cx := ax + dx * t
	var cz := az + dz * t
	return sqrt((px - cx) * (px - cx) + (pz - cz) * (pz - cz))

static func seg_inter(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	var r0 := b.x - a.x
	var r1 := b.y - a.y
	var s0 := d.x - c.x
	var s1 := d.y - c.y
	var den := r0 * s1 - r1 * s0
	if absf(den) < 1e-9:
		return -1.0
	var t := ((c.x - a.x) * s1 - (c.y - a.y) * s0) / den
	var u := ((c.x - a.x) * r1 - (c.y - a.y) * r0) / den
	return t if (t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0) else -1.0

static func hex(v: int, mul := 1.0) -> Color:
	var c := Color8((v >> 16) & 255, (v >> 8) & 255, v & 255)
	return Color(c.r * mul, c.g * mul, c.b * mul, 1.0)

static func mix_c(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, t)

static func mul_c(a: Color, k: float) -> Color:
	return Color(a.r * k, a.g * k, a.b * k, a.a)

static func rgba(r: float, g: float, b: float, a := 1.0) -> Color:
	return Color(r, g, b, a)

# ---------------------------------------------------------------- noise ----

static func umul32(a: int, b: int) -> int:
	var a0 := a & 0xFFFF
	var a1 := (a >> 16) & 0xFFFF
	var b0 := b & 0xFFFF
	var b1 := (b >> 16) & 0xFFFF
	var p0 := a0 * b0
	var p1 := a0 * b1 + a1 * b0
	return (p0 + ((p1 & 0xFFFF) << 16)) & 0xFFFFFFFF

static func h2(x: int, y: int, s: int) -> float:
	var h := (umul32(x, 0x27d4eb2d) ^ umul32(y, 0x165667b1) ^ umul32(s, 0x9e3779b1)) & 0xFFFFFFFF
	h = umul32(h ^ (h >> 15), 0x85ebca6b) & 0xFFFFFFFF
	h = umul32(h ^ (h >> 13), 0xc2b2ae35) & 0xFFFFFFFF
	return float(h ^ (h >> 16)) / 4294967296.0

static func vnoise(x: float, y: float, s := 0) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var xf := x - xi
	var yf := y - yi
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var a := h2(xi, yi, s)
	var b := h2(xi + 1, yi, s)
	var c := h2(xi, yi + 1, s)
	var d := h2(xi + 1, yi + 1, s)
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v

static func fbm(x: float, y: float, s := 0, oct := 4) -> float:
	var a := 0.5
	var f := 1.0
	var sum := 0.0
	var n := 0.0
	for i in oct:
		sum += a * vnoise(x * f, y * f, s + i * 17)
		n += a
		a *= 0.5
		f *= 2.03
	return sum / n

static func pnoise(x: float, y: float, per: int, s := 0) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var xf := x - xi
	var yf := y - yi
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var a := h2(posmod(xi, per), posmod(yi, per), s)
	var b := h2(posmod(xi + 1, per), posmod(yi, per), s)
	var c := h2(posmod(xi, per), posmod(yi + 1, per), s)
	var d := h2(posmod(xi + 1, per), posmod(yi + 1, per), s)
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v

static func n1(t: float, s := 0) -> float:
	return vnoise(t, s * 7.31, 91) * 2.0 - 1.0

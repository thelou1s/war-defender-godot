extends RefCounted
## Static helpers that mirror the reference's three.js colour/noise conventions.
##
## The reference palette (`src/10-gfx.js:363`) is built with `C(hex)`, i.e.
## `new THREE.Color().setHex()`, which decodes sRGB into the LINEAR working
## space. Vertex colours are therefore linear, and the renderer encodes them on
## output. The Godot side must do the same: store linear, and use a material with
## `vertex_color_is_srgb = false`.
class_name CxUtil


static func srgb_to_linear(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


## `C(hex, mul)` from src/00-util.js:59 — returns a LINEAR colour.
static func c_hex(hex: int, mul: float = 1.0) -> Color:
	var r := float((hex >> 16) & 0xFF) / 255.0
	var g := float((hex >> 8) & 0xFF) / 255.0
	var b := float(hex & 0xFF) / 255.0
	return Color(srgb_to_linear(r) * mul, srgb_to_linear(g) * mul, srgb_to_linear(b) * mul, 1.0)


static func sat(x: float) -> float:
	return clampf(x, 0.0, 1.0)


static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func mul_c(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


static func mix_c(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))


static func _imul(a: int, b: int) -> int:
	var p := (a & 0xFFFFFFFF) * (b & 0xFFFFFFFF)
	p = p & 0xFFFFFFFF
	if p >= 0x80000000:
		p -= 0x100000000
	return p


static func _ushr(x: int, k: int) -> int:
	return (x & 0xFFFFFFFF) >> k


## `h2(x, y, s)` from src/00-util.js:28
static func h2(x: int, y: int, s: int) -> float:
	var h := _imul(x, 0x27D4EB2D) ^ _imul(y, 0x165667B1) ^ _imul(s, 0x9E3779B1)
	h = h & 0xFFFFFFFF
	if h >= 0x80000000:
		h -= 0x100000000
	h = _imul(h ^ _ushr(h, 15), 0x85EBCA6B)
	h = _imul(h ^ _ushr(h, 13), 0xC2B2AE35)
	return float((h ^ _ushr(h, 16)) & 0xFFFFFFFF) / 4294967296.0


## `vnoise(x, y, s)` from src/00-util.js:33
static func vnoise(x: float, y: float, s: int = 0) -> float:
	var xi := int(floorf(x))
	var yi := int(floorf(y))
	var xf := x - float(xi)
	var yf := y - float(yi)
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var a := h2(xi, yi, s)
	var b := h2(xi + 1, yi, s)
	var c := h2(xi, yi + 1, s)
	var d := h2(xi + 1, yi + 1, s)
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v


static func fbm(x: float, y: float, s: int = 0, oct: int = 4) -> float:
	var amp := 0.5
	var f := 1.0
	var sum := 0.0
	var norm := 0.0
	for i in oct:
		sum += amp * vnoise(x * f, y * f, s + i * 17)
		norm += amp
		amp *= 0.5
		f *= 2.03
	return sum / norm


## The reference palette (src/10-gfx.js:363-372), linear floats.
class COL:
	static var stone: Color = CxUtil.c_hex(0x767b88)
	static var stoneD: Color = CxUtil.c_hex(0x4c505c)
	static var stoneL: Color = CxUtil.c_hex(0x9499a4)
	static var basalt: Color = CxUtil.c_hex(0x30323c)
	static var basaltL: Color = CxUtil.c_hex(0x454856)
	static var earth: Color = CxUtil.c_hex(0x54473c)
	static var earthD: Color = CxUtil.c_hex(0x352d27)
	static var grass: Color = CxUtil.c_hex(0x55583f)
	static var grassD: Color = CxUtil.c_hex(0x3f4231)
	static var moss: Color = CxUtil.c_hex(0x48553a)
	static var road: Color = CxUtil.c_hex(0x8a8176)
	static var roadD: Color = CxUtil.c_hex(0x5e574e)
	static var mud: Color = CxUtil.c_hex(0x43362b)
	static var wood: Color = CxUtil.c_hex(0x7a5c40)
	static var woodD: Color = CxUtil.c_hex(0x4e3a26)
	static var woodL: Color = CxUtil.c_hex(0x9a7a54)
	static var bark: Color = CxUtil.c_hex(0x3a3029)
	static var rope: Color = CxUtil.c_hex(0x8a7754)
	static var iron: Color = CxUtil.c_hex(0x3c4049)
	static var ironL: Color = CxUtil.c_hex(0x646b78)
	static var steel: Color = CxUtil.c_hex(0x8a93a2)
	static var brass: Color = CxUtil.c_hex(0x9a7b3a)
	static var bronze: Color = CxUtil.c_hex(0x7a5a34)
	static var gold: Color = CxUtil.c_hex(0xe2aa3c)
	static var bone: Color = CxUtil.c_hex(0xe0d7c0)
	static var boneD: Color = CxUtil.c_hex(0xa39a84)
	static var clothR: Color = CxUtil.c_hex(0x7c2c24)
	static var clothB: Color = CxUtil.c_hex(0x2f4c6c)
	static var clothD: Color = CxUtil.c_hex(0x2a2622)
	static var clothT: Color = CxUtil.c_hex(0x8a8068)
	static var slate: Color = CxUtil.c_hex(0x424a5a)
	static var thatch: Color = CxUtil.c_hex(0x8a7646)
	static var black: Color = CxUtil.c_hex(0x08090c)
	static var ember: Color = CxUtil.c_hex(0xff7a2a)
	static var crystal: Color = CxUtil.c_hex(0x7fc4ff)
	static var tuftA: Color = CxUtil.c_hex(0x55583f)
	static var tuftB: Color = CxUtil.c_hex(0x8a7646)
	static var snow: Color = CxUtil.c_hex(0xdfe8f4)
	static var ice: Color = CxUtil.c_hex(0x9fcfee)
	static var leaf: Color = CxUtil.c_hex(0x33492c)
	static var leafL: Color = CxUtil.c_hex(0x58703a)
	static var sand: Color = CxUtil.c_hex(0xb9976a)
	static var ash: Color = CxUtil.c_hex(0x4a4648)


## src/29-biome.js:71 `applyBiomePalette(b)`: the reference mutates the single
## global COL object per board, so terrain, props and water all read the biome
## palette.  We do the same (reset to the global defaults, then override).
static func _p(d: Dictionary, k: String, def: int) -> Color:
	return c_hex(int(d[k])) if d.has(k) else c_hex(def)

static func apply_palette(d: Dictionary) -> void:
	COL.stone = _p(d, "stone", 0x767b88)
	COL.stoneD = _p(d, "stoneD", 0x4c505c)
	COL.stoneL = _p(d, "stoneL", 0x9499a4)
	COL.earth = _p(d, "earth", 0x54473c)
	COL.earthD = _p(d, "earthD", 0x352d27)
	COL.grass = _p(d, "grass", 0x55583f)
	COL.grassD = _p(d, "grassD", 0x3f4231)
	COL.moss = _p(d, "moss", 0x48553a)
	COL.road = _p(d, "road", 0x8a8176)
	COL.roadD = _p(d, "roadD", 0x5e574e)
	COL.mud = _p(d, "mud", 0x43362b)
	COL.bark = _p(d, "bark", 0x3a3029)
	COL.tuftA = _p(d, "tuftA", 0x55583f)
	COL.tuftB = _p(d, "tuftB", 0x8a7646)
	COL.leaf = _p(d, "leaf", 0x33492c)
	COL.leafL = _p(d, "leafL", 0x58703a)

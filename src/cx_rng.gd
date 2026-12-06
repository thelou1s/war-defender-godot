extends RefCounted
## Exact GDScript port of the reference RNG (src/00-util.js:15 `makeRng`, mulberry32).
##
##   s = s + 0x6D2B79F5 | 0            // 32-bit wrap, signed
##   t = imul(s ^ s >>> 15, 1 | s)
##   t = t + imul(t ^ t >>> 7, 61 | t) ^ t
##   return ((t ^ t >>> 14) >>> 0) / 4294967296
##
## Every step is reproduced with explicit 32-bit masking so the sequence matches
## JavaScript bit for bit (verified in tools/geom_check.gd against dumped vectors).
class_name CxRng

var s: int = 1
## How many values this stream has produced (diagnostics only; the reference
## RNG has no such counter and nothing in the port reads it).
var draws: int = 0


func _init(seed_value: int = 1) -> void:
	s = seed_value & 0xFFFFFFFF
	if s == 0:
		s = 1


static func _imul(a: int, b: int) -> int:
	# Math.imul: 32-bit signed multiply
	var p := (a & 0xFFFFFFFF) * (b & 0xFFFFFFFF)
	p = p & 0xFFFFFFFF
	if p >= 0x80000000:
		p -= 0x100000000
	return p


static func _ushr(x: int, k: int) -> int:
	return (x & 0xFFFFFFFF) >> k


func next() -> float:
	draws += 1
	s = (s + 0x6D2B79F5) & 0xFFFFFFFF
	if s >= 0x80000000:
		s -= 0x100000000
	var t := _imul(s ^ _ushr(s, 15), 1 | s)
	# JS: t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t   (the + binds before ^)
	var t2 := t + _imul(t ^ _ushr(t, 7), 61 | t)
	t = (t2 ^ t) & 0xFFFFFFFF
	if t >= 0x80000000:
		t -= 0x100000000
	return float((t ^ _ushr(t, 14)) & 0xFFFFFFFF) / 4294967296.0


func range(a: float, b: float) -> float:
	return a + (b - a) * next()


func rint(a: int, b: int) -> int:
	# reference: Math.floor(a + (b - a + 1) * f())
	return int(floor(float(a) + float(b - a + 1) * next()))


func pick(arr: Array):
	return arr[int(floor(next() * float(arr.size())))]


func chance(p: float) -> bool:
	return next() < p


func sgn() -> float:
	# JS: f.sign = () => f() < .5 ? -1 : 1
	return -1.0 if next() < 0.5 else 1.0

class_name WarRng
extends RefCounted
## Deterministic 32-bit RNG (mulberry32) with the helper surface the layout
## generator and wave builder expect.

const U := preload("res://src/util.gd")

var s: int = 1

func _init(seed_value: int = 1) -> void:
	s = seed_value if seed_value != 0 else 1

func next() -> float:
	s = (s + 0x6D2B79F5) & 0xFFFFFFFF
	var t := (s ^ (s >> 15)) & 0xFFFFFFFF
	t = U.umul32(t, 1 | s) & 0xFFFFFFFF
	t = (t + U.umul32(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF
	t = t ^ (t >> 14)
	return float(t & 0xFFFFFFFF) / 4294967296.0

func range(a: float, b: float) -> float:
	return a + (b - a) * next()

func rint(a: int, b: int) -> int:
	return a + int(floor((b - a + 1) * next()))

func pick(arr: Array):
	if arr.is_empty():
		return null
	return arr[int(floor(next() * arr.size()))]

func chance(p: float) -> bool:
	return next() < p

func sgn() -> float:
	return -1.0 if next() < 0.5 else 1.0

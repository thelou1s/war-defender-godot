class_name WarLayout
extends RefCounted
## Board layout: road spline, tower pads, stream, gate and the terrain height
## field. Ported from the reference build's 30-layout.js.

const U := preload("res://src/util.gd")
const RNG := preload("res://src/rng.gd")

const BH := 18.0
const PATH_STEP := 0.3
const ROAD_HALF := 1.25
const PAD_R := 0.95
const PAD_LIFT := 0.14
const GRID := 1.0
const GRID_ORIGIN := -20.0
const GRID_N := 41

var rng: WarRng
var biome: Dictionary

var road: PackedVector2Array = PackedVector2Array()
var cum: PackedFloat32Array = PackedFloat32Array()
var length := 0.0
var pads: Array = []          ## {pos: Vector3, used: bool, kind: String}
var stream: PackedVector2Array = PackedVector2Array()
var stream_cross := -1.0
var spawn := Vector3.ZERO
var gate := Vector3.ZERO
var beacon := Vector3.ZERO
var turn_total := 0.0
var seed := 0

var _dist: PackedFloat32Array = PackedFloat32Array()

func _init(p_seed: int, p_biome: Dictionary) -> void:
	seed = p_seed
	rng = RNG.new(p_seed)
	biome = p_biome
	_generate()

# --- generation -----------------------------------------------------------

func _generate() -> void:
	var best: Dictionary = {}
	var best_score := -1e9
	var gx := rng.range(-3.4, 3.4)
	var gz := -BH * 0.63
	for attempt in 700:
		var pts := _try_road(gx, gz)
		if pts.is_empty():
			continue
		var res := _sample(pts)
		var roadp: PackedVector2Array = res[0]
		var l: float = res[1]
		var turn: float = res[2]
		if l < 46.0 or l > 92.0:
			# Keep the most plausible fallback rather than nothing.
			var pen := absf(l - 68.0) * 3.0
			var sc := 40.0 - pen + turn * 2.0
			if sc > best_score:
				best_score = sc
				best = {"pts": roadp, "len": l, "turn": turn}
			continue
		var sc := l * 0.45 + turn * 3.2 + rng.range(0.0, 5.0)
		if sc > best_score:
			best_score = sc
			best = {"pts": roadp, "len": l, "turn": turn}
		if attempt > 260 and best_score > 24.0:
			break
	if best.is_empty():
		var pts := _try_road(0.0, gz)
		var res := _sample(pts)
		best = {"pts": res[0], "len": res[1], "turn": res[2]}
	road = best["pts"]
	length = best["len"]
	turn_total = best["turn"]
	_rebuild_cum()
	spawn = Vector3(road[0].x, 0.0, road[0].y)
	var endp := road[road.size() - 1]
	gate = Vector3(endp.x, 0.0, endp.y)
	var back := endp - road[road.size() - 5]
	back = back.normalized()
	beacon = Vector3(gate.x + back.x * 2.4, 0.0, gate.z + back.y * 2.4)
	_make_stream()
	_make_pads()
	_build_dist_grid()
	_apply_heights()

func _try_road(gx: float, gz: float) -> PackedVector2Array:
	var k := rng.rint(4, 7)
	var ctrl: Array[Vector2] = []
	var sx := -BH + 0.5
	var sz := rng.range(-4.0, 4.0)
	ctrl.append(Vector2(sx, sz))
	var amp := rng.range(7.0, 13.5)
	var waves := rng.rint(1, 2)
	var sgn := 1.0 if rng.chance(0.5) else -1.0
	for i in range(k):
		var t := float(i + 1) / float(k + 1)
		var x := lerpf(sx, gx, t) + rng.range(-1.0, 1.0)
		var z := lerpf(sz, gz, t) + sin(t * PI * float(waves)) * amp * sgn + rng.range(-1.6, 1.6)
		z = clampf(z, -BH + 2.6, BH - 2.6)
		ctrl.append(Vector2(x, z))
	ctrl.append(Vector2(gx, gz))
	ctrl.append(Vector2(gx + rng.range(-0.4, 0.4), gz - 1.9))
	# drop control points that came out out of order or too close
	var clean: Array[Vector2] = []
	for p in ctrl:
		if clean.is_empty() or clean[clean.size() - 1].distance_to(p) > 1.2:
			clean.append(p)
	if clean.size() < 4:
		return PackedVector2Array()
	var out := PackedVector2Array()
	for i in range(clean.size() - 1):
		var p0 := clean[maxi(i - 1, 0)]
		var p1 := clean[i]
		var p2 := clean[i + 1]
		var p3 := clean[mini(i + 2, clean.size() - 1)]
		var n := maxi(2, ceili(p1.distance_to(p2) / PATH_STEP))
		for j in range(n):
			var t := float(j) / float(n)
			out.append(_catmull(p0, p1, p2, p3, t))
	out.append(clean[clean.size() - 1])
	return out

func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	var v := 0.5 * (
		(2.0 * p1)
		+ ((-p0 + p2) * t)
		+ ((2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2)
		+ ((-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
	)
	return v

func _sample(pts: PackedVector2Array) -> Array:
	var l := 0.0
	var turn := 0.0
	for i in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
		if i >= 2:
			var a := pts[i - 1] - pts[i - 2]
			var b := pts[i] - pts[i - 1]
			if a.length_squared() > 1e-8 and b.length_squared() > 1e-8:
				turn += absf(a.angle_to(b))
	return [pts, l, turn]

func _rebuild_cum() -> void:
	cum.resize(road.size())
	cum[0] = 0.0
	for i in range(1, road.size()):
		cum[i] = cum[i - 1] + road[i].distance_to(road[i - 1])
	length = cum[cum.size() - 1]

func _make_stream() -> void:
	stream = PackedVector2Array()
	if rng.chance(0.35):
		return
	# Find a stretch of road that sits well inside the board, then run water
	# across it roughly at a right angle.
	var best_s := -1.0
	for i in range(8):
		var s := rng.range(0.2, 0.8) * length
		var p := pos_at(s)
		if absf(p.y) > 8.0:
			continue
		best_s = s
		break
	if best_s < 0.0:
		best_s = length * 0.5
	stream_cross = best_s
	var p := pos_at(best_s)
	var d := dir_at(best_s)
	var nrm := Vector2(-d.y, d.x)
	var wav := rng.range(0.6, 1.4)
	var ph := rng.range(0.0, TAU)
	var side := 1.0 if rng.chance(0.5) else -1.0
	var steps := 46
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var off := lerpf(-13.0, 13.0, t)
		var w := sin(t * PI * 2.0 * wav + ph) * 1.9
		var q := p + nrm * off + d * w * side
		if absf(q.x) > BH - 0.6 or absf(q.y) > BH - 0.6:
			if stream.is_empty():
				continue
		stream.append(q)
	stream.append_array(PackedVector2Array())

func _make_pads() -> void:
	pads.clear()
	var bands := rng.rint(2, 3)
	var want := rng.rint(8, 11)
	var tries := 0
	while pads.size() < want and tries < 900:
		tries += 1
		var band := rng.rint(0, bands - 1)
		var t := (float(band) + rng.range(0.12, 0.88)) / float(bands)
		t = clampf(t, 0.07, 0.93)
		var s := t * length
		var p := pos_at(s)
		var d := dir_at(s)
		var nrm := Vector2(-d.y, d.x)
		var side := 1.0 if rng.chance(0.5) else -1.0
		var off := ROAD_HALF + 2.05 + rng.range(-0.15, 0.5)
		var q := p + nrm * off * side
		if absf(q.x) > BH - 1.7 or absf(q.y) > BH - 1.7:
			continue
		if q.distance_to(Vector2(spawn.x, spawn.z)) < 3.2:
			continue
		if q.distance_to(Vector2(gate.x, gate.z)) < 3.4:
			continue
		var ok := true
		for other in pads:
			if q.distance_to(Vector2(other["pos"].x, other["pos"].z)) < 4.35:
				ok = false
				break
		if not ok:
			continue
		pads.append({
			"pos": Vector3(q.x, 0.0, q.y),
			"used": false,
			"kind": "",
		})

func _build_dist_grid() -> void:
	_dist.resize(GRID_N * GRID_N)
	var step := 2
	for gz in range(GRID_N):
		for gx in range(GRID_N):
			var wx := GRID_ORIGIN + float(gx) * GRID
			var wz := GRID_ORIGIN + float(gz) * GRID
			var best := 1e9
			var i := 0
			while i < road.size():
				var dx := road[i].x - wx
				var dz := road[i].y - wz
				var d := dx * dx + dz * dz
				if d < best:
					best = d
				i += step
			_dist[gz * GRID_N + gx] = sqrt(best)

func road_dist(x: float, z: float) -> float:
	var fx := (x - GRID_ORIGIN) / GRID
	var fz := (z - GRID_ORIGIN) / GRID
	if fx < 0.0 or fz < 0.0 or fx >= GRID_N - 1 or fz >= GRID_N - 1:
		return 40.0
	var x0 := int(fx)
	var z0 := int(fz)
	var tx := fx - float(x0)
	var tz := fz - float(z0)
	var a: float = _dist[z0 * GRID_N + x0]
	var b: float = _dist[z0 * GRID_N + x0 + 1]
	var c: float = _dist[(z0 + 1) * GRID_N + x0]
	var d: float = _dist[(z0 + 1) * GRID_N + x0 + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)

func _apply_heights() -> void:
	spawn.y = height(spawn.x, spawn.z)
	gate.y = height(gate.x, gate.z)
	beacon.y = height(beacon.x, beacon.z)
	for p in pads:
		var v: Vector3 = p["pos"]
		v.y = height(v.x, v.z) + PAD_LIFT
		v.y -= 0.0
		p["pos"] = v

# --- queries --------------------------------------------------------------

func pos_at(s: float) -> Vector2:
	if road.size() == 0:
		return Vector2.ZERO
	s = clampf(s, 0.0, length)
	var lo := 0
	var hi := cum.size() - 1
	while lo + 1 < hi:
		var mid := (lo + hi) / 2
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	var span: float = maxf(cum[hi] - cum[lo], 1e-5)
	var t := (s - cum[lo]) / span
	return road[lo].lerp(road[hi], t)

func dir_at(s: float) -> Vector2:
	var a := pos_at(maxf(s - 0.4, 0.0))
	var b := pos_at(minf(s + 0.4, length))
	var d := b - a
	if d.length_squared() < 1e-8:
		return Vector2(0.0, 1.0)
	return d.normalized()

func normal_at(s: float) -> Vector2:
	var d := dir_at(s)
	return Vector2(-d.y, d.x)

## Lateral offset from the road centreline, used to spread monsters out.
func offset_point(s: float, lat: float) -> Vector2:
	var p := pos_at(s)
	var n := normal_at(s)
	return p + n * lat

func height(x: float, z: float) -> float:
	var rel: Vector4 = biome.get("relief", Vector4(1.4, 0.4, 1.0, 0.0))
	var amp := rel.x * 0.85
	var det := rel.y * 0.45
	var dune := rel.w
	var h := 0.0
	h += U.fbm(x * 0.055, z * 0.055, 4) * amp
	h += U.fbm(x * 0.19 + 11.3, z * 0.19 - 4.7, 2) * det
	if dune > 0.0:
		h += sin(x * 0.22 + z * 0.07) * dune * 0.8
	h -= amp * 0.45
	var dr := road_dist(x, z)
	var fade := U.smooth(2.2, 6.2, dr)
	var pad_fade := 1.0
	for p in pads:
		var v: Vector3 = p["pos"]
		var dd := Vector2(v.x - x, v.z - z).length()
		pad_fade = minf(pad_fade, U.smooth(0.8, 3.0, dd))
	if not stream.is_empty():
		var sd := 1e9
		for i in range(stream.size()):
			sd = minf(sd, stream[i].distance_to(Vector2(x, z)))
		var sf := U.smooth(2.6, 5.0, sd)
		h -= (1.0 - sf) * 0.55
		pad_fade *= sf
	return h * fade * pad_fade

func pad_at(x: float, z: float) -> int:
	for i in range(pads.size()):
		var v: Vector3 = pads[i]["pos"]
		if Vector2(v.x - x, v.z - z).length() < PAD_R + 0.25:
			return i
	return -1

func used_pads() -> Array:
	var out := []
	for i in range(pads.size()):
		if pads[i]["used"]:
			out.append(i)
	return out

func clamp_board(p: Vector2, margin: float) -> Vector2:
	return Vector2(clampf(p.x, -BH + margin, BH - margin), clampf(p.y, -BH + margin, BH - margin))

func on_board(p: Vector2, margin: float) -> bool:
	return absf(p.x) < BH - margin and absf(p.y) < BH - margin

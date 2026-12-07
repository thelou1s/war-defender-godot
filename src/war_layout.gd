class_name CxLayout
extends RefCounted
## Exact port of ~/AIProjects/WarDefender/src/30-layout.js (genLayout + tryRoad +
## tryStream + choosePads + catmull/resample/relax).  Every branch, every rng draw
## and every array order is kept identical: a layout that differs by one draw
## produces a completely different board, so this file is verified numerically
## against the reference (tools/layout_probe.gd vs tools/dump_ref_prop.js
## --layout) before any mesh code is allowed to consume it.

const BH := 18.0
const ROAD_HALF := 1.25
const PATH_STEP := 0.3
const HPI := 1.5707963267948966
const PI := 3.141592653589793
const TAU := 6.283185307179586

# --- float64 polyline ---------------------------------------------------------
# Godot's Vector2 is float32, but the reference keeps every layout coordinate in
# double precision.  Storing the polyline in Vector2 loses ~3e-6 and flips
# borderline decisions (measured: seed 777 picked a different pad), so the
# geometry lives in two PackedFloat64Array columns.
class Poly:
	var xs := PackedFloat64Array()
	var zs := PackedFloat64Array()

	func _init(a = null, b = null) -> void:
		if a != null:
			xs = a
			zs = b

	func size() -> int:
		return xs.size()

	func x(i: int) -> float:
		return xs[i]

	func z(i: int) -> float:
		return zs[i]

	func set_pt(i: int, px: float, pz: float) -> void:
		xs[i] = px
		zs[i] = pz

	func push(px: float, pz: float) -> void:
		xs.append(px)
		zs.append(pz)

	func dup() -> Poly:
		return Poly.new(xs.duplicate(), zs.duplicate())

# --- small helpers mirroring 00-util.js ---------------------------------------
static func _sat(v: float) -> float:
	return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)

static func _clamp(v: float, a: float, b: float) -> float:
	return a if v < a else (b if v > b else v)

static func _dist2(x: float, z: float, ax: float, az: float) -> float:
	var dx := x - ax
	var dz := z - az
	return dx * dx + dz * dz

static func ang_diff(a: float, b: float) -> float:
	var d := fmod(b - a + PI, TAU)
	if d < 0.0:
		d += TAU
	return d - PI

# --- 30-layout.js: segDist / segInter ------------------------------------------
static func _seg_dist(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> float:
	var dx := bx - ax
	var dz := bz - az
	var l2 := dx * dx + dz * dz
	var t := 0.0
	if l2 > 0.0:
		t = ((px - ax) * dx + (pz - az) * dz) / l2
	t = _sat(t)
	var cx := ax + dx * t
	var cz := az + dz * t
	return sqrt((px - cx) * (px - cx) + (pz - cz) * (pz - cz))

static func _seg_inter(ax: float, az: float, bx: float, bz: float, cx: float, cz: float, dx: float, dz: float) -> float:
	var r0 := bx - ax
	var r1 := bz - az
	var s0 := dx - cx
	var s1 := dz - cz
	var den := r0 * s1 - r1 * s0
	if absf(den) < 1e-9:
		return -1.0
	var t := ((cx - ax) * s1 - (cz - az) * s0) / den
	var u := ((cx - ax) * r1 - (cz - az) * r0) / den
	if t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0:
		return t
	return -1.0

# --- catmull / resample / relax ----------------------------------------------
static func _catmull(pts: Poly, step: float) -> Poly:
	var raw := Poly.new()
	var last := pts.size() - 1
	for i in last:
		var i0 := maxi(0, i - 1)
		var i3 := mini(last, i + 2)
		for k in 24:
			var t := float(k) / 24.0
			var t2 := t * t
			var t3 := t2 * t
			raw.push(
				_f(pts.x(i0), pts.x(i), pts.x(i + 1), pts.x(i3), t, t2, t3),
				_f(pts.z(i0), pts.z(i), pts.z(i + 1), pts.z(i3), t, t2, t3))
	raw.push(pts.x(last), pts.z(last))
	return _resample(raw, step)

static func _f(a: float, b: float, c: float, d: float, t: float, t2: float, t3: float) -> float:
	return 0.5 * ((2.0 * b) + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (-a + 3.0 * b - 3.0 * c + d) * t3)

static func _resample(raw: Poly, step: float) -> Poly:
	var out := Poly.new()
	out.push(raw.x(0), raw.z(0))
	var acc := 0.0
	for i in range(1, raw.size()):
		var ax := raw.x(i - 1)
		var az := raw.z(i - 1)
		var bx := raw.x(i)
		var bz := raw.z(i)
		var seg := sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az))
		while acc + seg >= step:
			var t := (step - acc) / seg
			ax = ax + (bx - ax) * t
			az = az + (bz - az) * t
			out.push(ax, az)
			seg = sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az))
			acc = 0.0
		acc += seg
	var lx := raw.x(raw.size() - 1)
	var lz := raw.z(raw.size() - 1)
	var ox := out.x(out.size() - 1)
	var oz := out.z(out.size() - 1)
	if sqrt((lx - ox) * (lx - ox) + (lz - oz) * (lz - oz)) > step * 0.4:
		out.push(lx, lz)
	return out

static func _relax(poly: Poly, iters: int) -> Poly:
	for k in iters:
		for i in range(1, poly.size() - 1):
			var px := poly.x(i)
			var pz := poly.z(i)
			poly.set_pt(i, px * 0.5 + (poly.x(i - 1) + poly.x(i + 1)) * 0.25,
				pz * 0.5 + (poly.z(i - 1) + poly.z(i + 1)) * 0.25)
	return poly

static func _poly_min_dist(poly: Poly, x: float, z: float) -> Array:
	var best := 1e9
	var bi := 0
	for i in range(0, poly.size() - 1):
		var d := _seg_dist(x, z, poly.x(i), poly.z(i), poly.x(i + 1), poly.z(i + 1))
		if d < best:
			best = d
			bi = i
	return [best, bi]

# --- tryRoad -----------------------------------------------------------------
static func _try_road(rng: CxRng) -> Dictionary:
	var zc := rng.range(-6.5, 9.0)
	var kx := rng.range(0.5, 10.5)
	var way := Poly.new()
	way.push(-17.6, zc)
	way.push(-12.0, zc)
	var cur_x := -12.0
	var cur_z := zc
	var dir := 0.0
	var n_mid := rng.rint(4, 7)
	for k in n_mid:
		var ok := false
		var tries := 0
		while tries < 30 and not ok:
			tries += 1
			var a := dir + rng.range(-2.3, 2.3)
			var ln := rng.range(5.5, 11.5)
			var px := cur_x + cos(a) * ln
			var pz := cur_z + sin(a) * ln
			if not _road_step_ok(px, pz, kx, cur_x, cur_z, way):
				continue
			way.push(px, pz)
			dir = atan2(pz - cur_z, px - cur_x)
			cur_x = px
			cur_z = pz
			ok = true
		if not ok:
			return {}
	way.push(kx, -6.2)
	way.push(kx, -11.4)
	var poly: Poly = _catmull(way, PATH_STEP)
	poly = _relax(poly, 10)
	poly = _resample(poly, PATH_STEP)
	poly.set_pt(poly.size() - 1, kx, -11.4)
	var n := poly.size()
	var len := float(n - 1) * PATH_STEP
	if len < 58.0 or len > 92.0:
		return {}
	var gap := roundi(10.0 / PATH_STEP)
	for i in n:
		var px := poly.x(i)
		var pz := poly.z(i)
		var s := float(i) * PATH_STEP
		if px > 15.3 or pz > 15.3 or pz < -11.6 or px + pz > 26.0:
			return {}
		if s > 7.0 and px < -12.2:
			return {}
		if s < len - 5.5 and absf(px - kx) < 5.6 and pz < -8.6:
			return {}
		if s > 7.0 and s < len - 6.0 and pz < -9.2:
			return {}
		var j := i + gap
		while j < n:
			var dx := poly.x(j) - px
			var dz := poly.z(j) - pz
			if dx * dx + dz * dz < 36.0:
				return {}
			j += 2
		if i >= 4 and i < n - 4:
			var aa := atan2(pz - poly.z(i - 4), px - poly.x(i - 4))
			var bb := atan2(poly.z(i + 4) - pz, poly.x(i + 4) - px)
			if absf(ang_diff(aa, bb)) > 0.62:
				return {}
	return {"poly": poly, "L": len, "zc": zc, "kx": kx}

static func _road_step_ok(px: float, pz: float, kx: float, cur_x: float, cur_z: float, way: Poly) -> bool:
	if px < -10.5 or px > 14.2 or pz < -6.5 or pz > 14.2:
		return false
	if px + pz > 24.0:
		return false
	if absf(px - kx) < 6.5 and pz < -4.0:
		return false
	for i in range(0, way.size() - 2):
		if _seg_dist(px, pz, way.x(i), way.z(i), way.x(i + 1), way.z(i + 1)) < 6.2:
			return false
	for i in range(0, way.size() - 2):
		var ax := way.x(i)
		var az := way.z(i)
		var bx := way.x(i + 1)
		var bz := way.z(i + 1)
		if _seg_inter(cur_x, cur_z, px, pz, ax, az, bx, bz) >= 0.0:
			return false
		var u := 0.25
		while u <= 1.0:
			if _seg_dist(cur_x + (px - cur_x) * u, cur_z + (pz - cur_z) * u, ax, az, bx, bz) < 5.6:
				return false
			u += 0.25
	return true

# --- tryStream ---------------------------------------------------------------
static func _try_stream(rng: CxRng, road: Dictionary) -> Dictionary:
	var poly: Poly = road["poly"]
	var len: float = road["L"]
	var kx: float = road["kx"]
	for t in 60:
		var sx := rng.range(-10.0, 12.0)
		var sz := rng.range(-12.5, 2.0)
		if absf(sx - kx) < 7.0 and sz < -7.0:
			continue
		if float(_poly_min_dist(poly, sx, sz)[0]) < 3.6:
			continue
		var front := rng.chance(0.6)
		var ex := rng.range(-13.0, 13.0) if front else BH + 0.6
		var ez := BH + 0.6 if front else rng.range(-7.0, 13.0)
		var mx := (sx + ex) / 2.0 + rng.range(-5.0, 5.0)
		var mz := (sz + ez) / 2.0 + rng.range(-5.0, 5.0)
		var raw := Poly.new()
		for k in 41:
			var u := float(k) / 40.0
			var a := (1.0 - u) * (1.0 - u)
			var b := 2.0 * u * (1.0 - u)
			var c := u * u
			raw.push(a * sx + b * mx + c * ex, a * sz + b * mz + c * ez)
		var sp: Poly = _resample(raw, 0.5)
		if sp.size() < 20:
			continue
		var cross := {}
		var count := 0
		var bad := false
		for i in range(0, sp.size() - 1):
			if bad:
				break
			for j in range(0, poly.size() - 1):
				var tt := _seg_inter(sp.x(i), sp.z(i), sp.x(i + 1), sp.z(i + 1),
					poly.x(j), poly.z(j), poly.x(j + 1), poly.z(j + 1))
				if tt >= 0.0:
					count += 1
					if count > 1:
						bad = true
						break
					var sa := atan2(sp.z(i + 1) - sp.z(i), sp.x(i + 1) - sp.x(i))
					var ra := atan2(poly.z(j + 1) - poly.z(j), poly.x(j + 1) - poly.x(j))
					var rel := absf(ang_diff(sa, ra))
					if rel > HPI:
						rel = PI - rel
					cross = {"i": i, "j": j, "s": float(j) * PATH_STEP,
						"x": sp.x(i) + (sp.x(i + 1) - sp.x(i)) * tt,
						"z": sp.z(i) + (sp.z(i + 1) - sp.z(i)) * tt,
						"rel": rel, "ra": ra}
		if bad or count != 1:
			continue
		if float(cross["rel"]) < 1.0 or float(cross["s"]) < 9.0 or float(cross["s"]) > len - 9.0:
			continue
		for i in range(0, sp.size()):
			if bad:
				break
			var px := sp.x(i)
			var pz := sp.z(i)
			var dx := px - float(cross["x"])
			var dz := pz - float(cross["z"])
			if sqrt(dx * dx + dz * dz) > 3.4 and float(_poly_min_dist(poly, px, pz)[0]) < 3.3:
				bad = true
			if absf(px - kx) < 6.2 and pz < -9.0:
				bad = true
			if px < -12.8:
				bad = true
		if bad:
			continue
		return {"pts": sp, "cross": cross, "src": Vector2(sx, sz), "front": front}
	return {}

static func _pad_copy(c: Dictionary, k: int) -> Dictionary:
	var d := c.duplicate()
	d["k"] = k
	return d

# --- choosePads --------------------------------------------------------------
static func _choose_pads(rng: CxRng, road: Dictionary, stream: Dictionary) -> Array:
	var poly: Poly = road["poly"]
	var len: float = road["L"]
	var kx: float = road["kx"]
	var cand: Array = []
	var off := ROAD_HALF + 2.0
	var s := 7.5
	while s < len - 3.5:
		var i := roundi(s / PATH_STEP)
		var ia := maxi(0, i - 2)
		var ib := mini(poly.size() - 1, i + 2)
		var tx := poly.x(ib) - poly.x(ia)
		var tz := poly.z(ib) - poly.z(ia)
		var tl := sqrt(tx * tx + tz * tz)
		if tl == 0.0:
			tl = 1.0
		var nx := -tz / tl
		var nz := tx / tl
		var cx := poly.x(i)
		var cz := poly.z(i)
		for side_v in [-1.0, 1.0]:
			var side: float = side_v
			var x := cx + nx * off * side
			var z := cz + nz * off * side
			if absf(x) > BH - 2.4 or absf(z) > BH - 2.4 or x < -11.2:
				continue
			if absf(x - kx) < 6.4 and z < -9.6:
				continue
			if z < -12.6 or x + z < -21.0:
				continue
			if float(_poly_min_dist(poly, x, z)[0]) < off - 0.25:
				continue
			if not stream.is_empty():
				var sp: Poly = stream["pts"]
				if float(_poly_min_dist(sp, x, z)[0]) < 2.9:
					continue
			var cov := 0.0
			for j in poly.size():
				if _dist2(x, z, poly.x(j), poly.z(j)) < 36.0:
					cov += PATH_STEP
			cand.append({"x": x, "z": z, "s": s, "side": side, "cov": cov, "i": cand.size()})
		s += 0.9
	if cand.size() < 8:
		return []
	# JS Array.sort is stable: order by -cov, ties keep insertion order
	# `cov` is a sum of PATH_STEP multiples, so JS produces many exact ties and its
	# stable sort then keeps insertion order.  Our doubles differ in the last bits
	# (libm vs JS Math), so compare with an epsilon to reproduce the same ties.
	cand.sort_custom(func(p, q):
		var d: float = float(p["cov"]) - float(q["cov"])
		if absf(d) > 1e-9:
			return d > 0.0
		return p["i"] < q["i"])
	var pads: Array = []
	var far := func(c: Dictionary) -> bool:
		for p in pads:
			if _dist2(p["x"], p["z"], c["x"], c["z"]) <= 4.6 * 4.6:
				return false
		return true
	for pass_i in 2:
		for third in 3:
			for c in cand:
				var tt := mini(2, int(floor(c["s"] / len * 3.0)))
				if tt == third and far.call(c):
					pads.append(_pad_copy(c, pads.size()))
					break
	for c in cand:
		if pads.size() >= 11:
			break
		if far.call(c):
			pads.append(_pad_copy(c, pads.size()))
	if pads.size() < 8:
		return []
	# JS sorts by s only; equal s keeps the push order, so break ties by push index
	pads.sort_custom(func(p, q):
		var d: float = float(p["s"]) - float(q["s"])
		if absf(d) > 1e-9:
			return d < 0.0
		return int(p["k"]) < int(q["k"]))
	return pads

# --- genLayout ---------------------------------------------------------------
static func gen(seed: int) -> Dictionary:
	var rng := CxRng.new(seed * 7919 + 13)
	var best := {}
	for attempt in 2500:
		var road := _try_road(rng)
		if road.is_empty():
			continue
		var stream := _try_stream(rng, road)
		if stream.is_empty():
			continue
		var pads := _choose_pads(rng, road, stream)
		if pads.is_empty():
			continue
		var poly: Poly = road["poly"]
		var minx := 99.0
		var maxx := -99.0
		var minz := 99.0
		var maxz := -99.0
		for i in poly.size():
			minx = minf(minx, poly.x(i))
			maxx = maxf(maxx, poly.x(i))
			minz = minf(minz, poly.z(i))
			maxz = maxf(maxz, poly.z(i))
		var turn := 0.0
		var i2 := 6
		while i2 < poly.size() - 6:
			turn += absf(ang_diff(
				atan2(poly.z(i2) - poly.z(i2 - 3), poly.x(i2) - poly.x(i2 - 3)),
				atan2(poly.z(i2 + 3) - poly.z(i2), poly.x(i2 + 3) - poly.x(i2))))
			i2 += 3
		var score := minf(float(road["L"]), 84.0) * 0.55 + turn * 3.2 + float(pads.size()) * 2.0 \
			+ (maxx - maxf(minx, -12.0)) * 0.3 + (maxz - minz) * 0.3 + rng.next() * 5.0
		if best.is_empty() or score > float(best["score"]):
			best = {"road": road, "stream": stream, "pads": pads, "score": score, "turn": turn}
		if attempt > 700 and not best.is_empty():
			break
	if best.is_empty():
		return {}
	var road: Dictionary = best["road"]
	var stream: Dictionary = best["stream"]
	var pads: Array = best["pads"]
	return {
		"seed": seed,
		"pts": road["poly"],
		"L": road["L"],
		"kx": road["kx"],
		"zc": road["zc"],
		"stream": stream["pts"],
		"cross": stream["cross"],
		"stream_front": stream["front"],
		"pads": pads,
		"score": best["score"],
		"turn": best["turn"],
	}

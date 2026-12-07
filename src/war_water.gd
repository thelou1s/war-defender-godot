class_name CxWater
extends RefCounted
## Water surfaces: pond grids and the stream ribbon, ported from
## ~/AIProjects/WarDefender/src/31-terrain.js:269-300.  These write into a
## SEPARATE soup because the reference gives them their own material pass
## (water branch of litMaterial).  Neither loop touches the shared RNG.

const LAYER_WATER := 0

static func _wv(S: CxSoup, x: float, y: float, z: float, u: float, w: float, flow: float, rough: float) -> void:
	S.v(x, y, z, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, u, w, LAYER_WATER, rough, flow, 0.0)

static var water_warm := 0.0        # per-vertex fire warmth on still water; per-biome map below wins
static var water_warm_by_key := {"ashen": 0.7, "frost": 0.9}   # E118 / E155

static func warm_for(key: String) -> float:
	return float(water_warm_by_key.get(key, 0.0))
static var water_warm_radius := 7.0
## E118: restrict the warmth to the ponds themselves (spilling it radially over the
## whole board made 11 puddles too bright: -0.145 dB for a +0.37 tile gain).
static var water_warm_ponds_only := true

static func ponds(f: CxField, W: CxSoup) -> void:
	for q in f.ponds:
		var r2 := float(q["r"]) + 0.5
		var x0 := int(floor(float(q["x"]) - r2))
		var x1 := int(ceil(float(q["x"]) + r2))
		var z0 := int(floor(float(q["z"]) - r2))
		var z1 := int(ceil(float(q["z"]) + r2))
		for z in range(z0, z1):
			for x in range(x0, x1):
				if sqrt(pow(float(x) + 0.5 - float(q["x"]), 2.0) + pow(float(z) + 0.5 - float(q["z"]), 2.0)) > r2 + 0.8:
					continue
				for d in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
					_wv(W, float(x) + float(d[0]), float(q["y"]), float(z) + float(d[1]),
						(float(x) + float(d[0])) * 0.8, (float(z) + float(d[1])) * 0.8, 0.02, 0.14)

static func stream(f: CxField, W: CxSoup) -> void:
	if f.st_i_count() <= 0:
		return
	var sn := f.sp_n()
	if sn < 2:
		return
	var last := sn - 1
	for u in range(1, sn):
		var px := f.sp_pt(u).x
		var pz := f.sp_pt(u).y
		if absf(px) > 18.0 or absf(pz) > 18.0:
			last = u
			break
	var sv: Array = []
	for u in range(0, last + 1):
		var x := f.sp_pt(u).x
		var z := f.sp_pt(u).y
		if u == last:
			var a := f.sp_pt(u - 1)
			var t := 0.0
			if absf(x) > 18.0:
				t = (18.0 - absf(a.x)) / (absf(x) - absf(a.x))
			else:
				t = (18.0 - absf(a.y)) / (absf(z) - absf(a.y))
			x = a.x + (x - a.x) * t
			z = a.y + (z - a.y) * t
		var pa := f.sp_pt(maxi(0, u - 1))
		var pb := f.sp_pt(mini(sn - 1, u + 1))
		var dx := pb.x - pa.x
		var dz := pb.y - pa.y
		var l := sqrt(dx * dx + dz * dz)
		if l == 0.0:
			l = 1.0
		var w := 0.72 + 0.12 * sin(float(u) * 0.7) + 0.9 * CxUtil.smooth(3.0, 0.0, float(u) * 0.5)
		sv.append([x, f.swl[mini(u, f.swl.size() - 1)], z, -dz / l * w, dx / l * w, float(u) * 0.5, w])
	for u in sv.size() - 1:
		var a: Array = sv[u]
		var b: Array = sv[u + 1]
		var qd: Array = [
			[float(a[0]) - float(a[3]), float(a[1]), float(a[2]) - float(a[4]), -float(a[6]), float(a[5])],
			[float(a[0]) + float(a[3]), float(a[1]), float(a[2]) + float(a[4]), float(a[6]), float(a[5])],
			[float(b[0]) + float(b[3]), float(b[1]), float(b[2]) + float(b[4]), float(b[6]), float(b[5])],
			[float(b[0]) - float(b[3]), float(b[1]), float(b[2]) - float(b[4]), -float(b[6]), float(b[5])],
		]
		for k in [0, 1, 2, 0, 2, 3]:
			var vv: Array = qd[k]
			_wv(W, float(vv[0]), float(vv[1]), float(vv[2]), float(vv[3]), float(vv[4]), 1.25, 0.24)

static func warm_pass(f: CxField, W: CxSoup) -> void:
	if water_warm <= 0.0:
		return
	var col := Color(1.0, 0.52, 0.20)
	if water_warm_ponds_only:
		for qi in f.ponds.size():
			var q: Dictionary = f.ponds[qi]
			W.warm_radial(float(q["x"]), float(q["z"]), float(q["r"]) + 1.2, water_warm * 1.6, col)
		# E155: puddles are water too — they were never in this loop before.
		for pi in f.puddle_data.size():
			var pd: Dictionary = f.puddle_data[pi]
			W.warm_radial(float(pd["x"]), float(pd["z"]), float(pd["r"]) + 0.9, water_warm * 1.6, col)
		return
	for fi in f.fires.size():
		var p: Vector4 = f.fires[fi]
		W.warm_radial(p.x, p.z, water_warm_radius, water_warm * 1.6, col)
	for ei in f.env_lights.size():
		var e: Vector4 = f.env_lights[ei]
		W.warm_radial(e.x, e.z, water_warm_radius * 0.8, water_warm * 0.9, Color(1.0, 0.62, 0.30))

## E138: puddle discs + mud skirts, ported from src/31-terrain.js:250-266.
## 11-gon water ring at y+0.042 (rough .16) and 11 mud triangles scaled 1.28
## into the terrain soup.
static func puddles(f: CxField, W: CxSoup) -> void:
	var n := f.puddle_data.size()
	if n == 0:
		return
	var mudc: Color = CxUtil.mul_c(CxUtil.COL.mud, 0.55)
	for pd in f.puddle_data:
		var cx: float = float(pd["x"])
		var cz: float = float(pd["z"])
		var y: float = float(pd["y"])
		var pr: float = float(pd["r"])
		var ph: float = float(pd["ph"])
		var el: float = float(pd["el"])
		var ang: float = float(pd["ang"])
		var ca: float = cos(ang)
		var sa: float = sin(ang)
		var ring: Array[Vector2] = []
		for k in 11:
			var a: float = float(k) / 11.0 * TAU
			var rr2: float = pr * (0.72 + 0.5 * CxUtil.vnoise(cos(a) * 1.4 + ph, sin(a) * 1.4, f.sd))
			var lx: float = cos(a) * rr2
			var lz: float = sin(a) * rr2 * el
			ring.append(Vector2(cx + lx * ca - lz * sa, cz + lx * sa + lz * ca))
		for k in 11:
			var p: Vector2 = ring[k]
			var q2: Vector2 = ring[(k + 1) % 11]
			W.v(cx, y, cz, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, cx, cz, 0.0, 0.16, 0.0, 0.0)
			W.v(q2.x, y, q2.y, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, q2.x, q2.y, 0.0, 0.16, 0.0, 0.0)
			W.v(p.x, y, p.y, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, p.x, p.y, 0.0, 0.16, 0.0, 0.0)
			var e: float = 1.28
			var m1 := Vector2(cx + (p.x - cx) * e, cz + (p.y - cz) * e)
			var m2 := Vector2(cx + (q2.x - cx) * e, cz + (q2.y - cz) * e)
			f.world_soup.v(cx, y - 0.006, cz, 0.0, 1.0, 0.0, mudc.r, mudc.g, mudc.b, cx * 0.25, cz * 0.25, 4.0, 0.28, 0.0, 0.0)
			f.world_soup.v(m2.x, y - 0.006, m2.y, 0.0, 1.0, 0.0, mudc.r, mudc.g, mudc.b, m2.x * 0.25, m2.y * 0.25, 4.0, 0.28, 0.0, 0.0)
			f.world_soup.v(m1.x, y - 0.006, m1.y, 0.0, 1.0, 0.0, mudc.r, mudc.g, mudc.b, m1.x * 0.25, m1.y * 0.25, 4.0, 0.28, 0.0, 0.0)

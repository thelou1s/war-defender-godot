class_name CxScatter
extends RefCounted

## E103: emissive multiplier for the pad ring accents (was leaving them ~30% dim).
static var ring_lift := 1.0
## Placement builders, ported 1:1 from ~/AIProjects/WarDefender/src/32-props.js
## (buildBridge :200, buildPads :227, buildKeep :240, buildCave :301,
##  scatterProps :320) plus BIOME_DRESS from src/33-flora.js.
##
## The acceptance surface of this layer is not pixels: every Board.put() is one
## record {x, y, z, ry, s, verts}, and the reference dump captures exactly that
## list (tools/prop_harness.html wraps Soup.prototype.merge).  So a faithful port
## must reproduce the list, including the number of rng draws each builder makes
## before the next one runs.

const L_PLAIN := 0
const L_WOOD := 2
const L_ROCK := 3
const L_MASON := 4
const L_METAL := 7
const L_THATCH := 9
const L_SLATE := 5
const L_ICE := 11

const ROAD_HALF := 1.25
const PATH_STEP := 0.3
const BH := 18.0
const TAU := 6.283185307179586
const HPI := 1.5707963267948966
const PI := 3.141592653589793


## Board.put(): y defaults to heightAt + dy, and the record carries the merge's
## ry/s.  `verts` is what the reference records (Soup position count / 3).
static func put(f: CxField, T: CxSoup, x: float, z: float, o: Dictionary, recs: Array) -> void:
	var y: float
	if o.has("y"):
		y = float(o["y"])
	else:
		y = f.height_at(x, z) + float(o.get("dy", 0.0))
	if f.world_soup != null:
		var mo: Dictionary = {"p": Vector3(x, y, z), "ry": float(o.get("ry", 0.0))}
		if o.has("s"):
			mo["s"] = float(o["s"])
		if o.has("tint"):
			mo["tint"] = o["tint"]
		if o.has("ao"):
			var av: Variant = o["ao"]
			if av is Array:
				mo["ao"] = Vector3(float(av[0]), float(av[1]), float(av[2]))
			else:
				mo["ao"] = av
		f.world_soup.merge(T, mo)
	recs.append({
		"x": x, "y": y, "z": z,
		"ry": float(o.get("ry", 0.0)),
		"s": float(o.get("s", 1.0)) if o.has("s") else 1.0,
		"verts": int(T.pos.size() / 3),
		"kind": String(o.get("kind", "")),
	})


## Where the road is, u metres along the bridge from its centre, relative to y0.
## (Reference: `const yd = u => B.py[clamp(Math.round(i + u / PATH_STEP), 0, B.n - 1)] - y0;`)
static func _yd(f: CxField, i: int, y0: float, u: float) -> float:
	return f.py[clampi(roundi(float(i) + u / PATH_STEP), 0, f.n - 1)] - y0


static func build_bridge(f: CxField, recs: Array) -> void:
	var i := f.ci0
	var x := f.px[i]
	var z := f.pz[i]
	var ang := atan2(f.tz[i], f.tx[i])
	var rng := f.rng
	var T := CxSoup.new()
	var y0 := f.py[i]
	var bed := f.wlc - 0.5 - y0
	var spring := f.wlc + 0.08 - y0
	var w_half := ROAD_HALF + 0.34
	var A := 1.3
	var crown := _yd(f, i, y0, 0.0) - 0.34
	var mas := func() -> Color: return CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stoneL, rng.next())
	var k := -5
	while k < 5:
		var u := (float(k) + 0.5) * 0.62
		var top := _yd(f, i, y0, u)
		T.box(0.63, 0.26, w_half * 2.0 - 0.1, u, top - 0.16, 0.0, CxUtil.COL.stoneD, {"l": L_MASON})
		for side in [-1.0, 1.0]:
			var zz: float = side * w_half
			T.box(0.63, 0.52, 0.3, u, top + 0.22, zz, mas.call(), {"l": L_MASON})
			if k % 2 == 0:
				T.box(0.3, 0.14, 0.36, u, top + 0.55, zz, mas.call(), {"l": L_MASON})
			var bot := 0.0
			if absf(u) < A:
				bot = spring + (crown - spring) * sqrt(maxf(0.0, 1.0 - (u / A) * (u / A)))
			else:
				bot = bed - 0.3
			if top - 0.05 - bot > 0.04:
				T.box(0.63, top - 0.05 - bot, 0.3, u, (top - 0.05 + bot) / 2.0, zz, mas.call(), {"l": L_MASON})
		k += 1
	for side in [-1.0, 1.0]:
		var k2 := 0
		while k2 <= 8:
			var th := PI * float(k2) / 8.0
			var u2 := cos(th) * A
			T.box(0.42, 0.22, 0.38, u2, spring + (crown - spring) * sin(th) - 0.05, side * w_half,
				CxUtil.COL.stoneL, {"l": L_MASON, "r": Vector3(0.0, 0.0, th - HPI)})
			k2 += 1
		for u3 in [-3.25, 3.25]:
			var t := _yd(f, i, y0, u3)
			T.box(0.5, 1.25, 0.5, u3, t + 0.3, side * w_half, mas.call(), {"l": L_MASON})
			T.box(0.62, 0.13, 0.62, u3, t + 0.98, side * w_half, CxUtil.COL.stoneL, {"l": L_MASON})
			T.cone(0.2, 0.25, u3, t + 1.15, side * w_half, CxUtil.COL.stoneD, {"n": 4, "l": L_ROCK})
	if String(f.bio.get("key", "")) == "frost":
		for side in [-1.0, 1.0]:
			var u4 := -1.15
			while u4 <= 1.16:
				var h := rng.range(0.12, 0.55)
				var arch := spring + (crown - spring) * sqrt(maxf(0.0, 1.0 - (u4 / A) * (u4 / A)))
				T.cone(0.04 + 0.03 * rng.next(), h, u4, arch - h / 2.0 - 0.04, side * (w_half + 0.03),
					CxUtil.COL.ice, {"n": 5, "r": Vector3(PI, 0.0, 0.0), "rough": 0.14, "emis": 0.012})
				u4 += 0.21
	put(f, T, x, z, {"y": y0, "ry": -ang}, recs)


static func build_pads(f: CxField, recs: Array) -> void:
	var key := String(f.bio.get("key", ""))
	var bright := key == "frost" or key == "dunes"
	var top := CxUtil.c_hex(0x5a6070) if bright else CxUtil.c_hex(0x8e929e)
	var rim := CxUtil.c_hex(0x363a46) if bright else CxUtil.c_hex(0x565a66)
	var brass := CxUtil.mul_c(CxUtil.COL.brass, 1.7 if bright else 1.25)
	var rng := f.rng
	for p in f.pads:
		var T := CxSoup.new()
		T.cyl(1.36, 0.34, 0.0, 0.12, 0.0, CxUtil.mul_c(rim, 0.8), {"n": 8, "l": L_MASON, "r": Vector3(0.0, PI / 8.0, 0.0)})
		T.cyl(1.2, 0.05, 0.0, 0.3, 0.0, top, {"n": 8, "l": L_MASON, "r": Vector3(0.0, PI / 8.0, 0.0), "emis": 0.03})
		for k in 8:
			var a := float(k) / 8.0 * TAU
			T.box(0.46, 0.2, 0.28, cos(a) * 1.34, 0.1 + rng.next() * 0.06, sin(a) * 1.34,
				CxUtil.mix_c(rim, top, rng.next() * 0.5),
				{"l": L_ROCK, "r": Vector3(rng.range(-0.1, 0.1), -a + HPI, 0.0), "emis": 0.026})
		for k in 8:
			var a2 := (float(k) + 0.5) / 8.0 * TAU
			T.box(0.62, 0.03, 0.09, cos(a2) * 0.8, 0.333, sin(a2) * 0.8, brass,
				{"l": L_METAL, "rough": 0.4, "emis": 0.07 * ring_lift, "jit": 0.0, "r": Vector3(0.0, -a2 + HPI, 0.0)})
		for r in [0.0, HPI]:
			T.box(0.5, 0.03, 0.09, 0.0, 0.333, 0.0, brass,
				{"l": L_METAL, "rough": 0.4, "emis": 0.07 * ring_lift, "jit": 0.0, "r": Vector3(0.0, r, 0.0)})
		put(f, T, float(p["x"]), float(p["z"]), {"y": float(p["y0"]), "ry": rng.next() * TAU, "ao": [0.0, 0.3, 0.7]}, recs)


static func debug_bridge_seq(f: CxField, n: int) -> Array:
	var recs: Array = []
	build_bridge(f, recs)
	var out: Array = []
	for k in n:
		out.append(f.rng.next())
	return out


static func debug_bridge_draws(f: CxField) -> int:
	var recs: Array = []
	var before := f.rng.draws
	build_bridge(f, recs)
	return f.rng.draws - before


## Records for the whole board, in the reference's order:
## buildBridge, buildPads, buildKeep, buildCave, scatterProps.
static func records(f: CxField) -> Array:
	var recs: Array = []
	build_bridge(f, recs)
	build_pads(f, recs)
	return recs

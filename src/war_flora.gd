class_name CxFlora
extends RefCounted
## Flora / ground-cover generators, ported line-for-line from the reference's
## src/33-flora.js.  Kept in its own file for the same reason the reference does:
## these are the "dressing" generators, and `src/war_props.gd` keeps the
## structure props (barrel/crate/tree/well/...).
##
## Layer ids and palette come from `CxUtil`; the local constants mirror
## `CxProps` so this file never has to reference it (no circular class deps).

const L_PLAIN := 8
const L_WOOD := 2
const L_ROCK := 3
const L_THATCH := 7
const L_MASON := 4

const TAU_C := 6.283185307179586
const PI_C := 3.141592653589793


static func ribbon(S: CxSoup, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		col: Color, sw: Array) -> void:
	# src/33-flora.js:1-5 — two double-sided triangles, normal from the quad's
	# diagonal cross product, per-vertex sway weight
	var sn := (b - a).cross(d - a)
	var l := sn.length()
	if l <= 0.0:
		l = 1.0
	var nrm := sn / l
	var P := [a, b, c, d]
	for pair in [[[0, 1, 2, 0, 2, 3], 1.0], [[0, 2, 1, 0, 3, 2], -1.0]]:
		var order: Array = pair[0]
		var sgn: float = pair[1]
		for k in order:
			var p: Vector3 = P[int(k)]
			S.v(p.x, p.y, p.z, nrm.x * sgn, nrm.y * sgn, nrm.z * sgn,
				col.r, col.g, col.b, p.x * 0.5, p.y * 0.5, L_PLAIN, 0.8,
				float(sw[int(k)]), 0.0)


static func palm(S: CxSoup, rng: CxRng, h: float) -> void:
	# src/33-flora.js:42-58
	var bark := CxUtil.mul_c(CxUtil.c_hex(0x6a5238), 0.85 + 0.3 * rng.next())
	var a0 := rng.next() * TAU_C
	var bend := rng.range(0.1, 0.3)
	var n := 7
	var p := Vector3(0, -0.1, 0)
	for k in n:
		var u := float(k + 1) / float(n)
		var off := bend * h * u * u
		var q := Vector3(cos(a0) * off, h * u, sin(a0) * off)
		var r := h * (0.052 - 0.02 * u)
		var odd := (k & 1) == 1
		S.seg(p, q, r * (1.1 if odd else 1.0), r * 0.9,
			CxUtil.mul_c(bark, 0.82 if odd else 1.05),
			{"l": L_WOOD, "n": 6, "sway": 0.06 if u > 0.6 else 0.0})
		p = q
	var top := p
	var nf := rng.rint(8, 10)
	for f in nf:
		var a := float(f) / float(nf) * TAU_C + rng.range(-0.25, 0.25)
		var ln := h * rng.range(0.34, 0.46)
		var up := rng.range(0.2, 0.62)
		var c := CxUtil.mul_c(CxUtil.mix_c(CxUtil.COL.leaf, CxUtil.COL.leafL,
			rng.next()), 0.8 + 0.4 * rng.next())
		var m := 5
		var pc := Vector3.ZERO
		var pl := Vector3.ZERO
		var pr := Vector3.ZERO
		var ps := 0.0
		var has_prev := false
		for k in m + 1:
			var u := float(k) / float(m)
			var out := ln * u
			var y := top.y + ln * (up * u - 0.95 * u * u)
			var cx := top.x + cos(a) * out
			var cz := top.z + sin(a) * out
			var w := ln * 0.2 * sin(minf(1.0, u * 1.1 + 0.1) * PI_C) + 0.015
			var sx := -sin(a) * w
			var sz := cos(a) * w
			var sw := 0.2 + 0.8 * u
			var cc := Vector3(cx, y, cz)
			var cl := Vector3(cx + sx, y - w * 0.6, cz + sz)
			var cr := Vector3(cx - sx, y - w * 0.6, cz - sz)
			if has_prev:
				ribbon(S, pc, cc, cl, pl, c, [ps, sw, sw, ps])
				ribbon(S, pc, pr, cr, cc, CxUtil.mul_c(c, 0.8), [ps, ps, sw, sw])
			pc = cc
			pl = cl
			pr = cr
			ps = sw
			has_prev = true
	for _k in 3:
		S.ico(h * 0.03, top.x + rng.range(-0.12, 0.12), top.y - 0.1,
			top.z + rng.range(-0.12, 0.12), CxUtil.c_hex(0x3a2a1c), {"d": 0})


static func cactus(S: CxSoup, rng: CxRng) -> void:
	# src/33-flora.js:60-71
	var c := CxUtil.mul_c(CxUtil.c_hex(0x4f6a3c), 0.8 + 0.3 * rng.next())
	var hh := rng.range(1.0, 1.9)
	var r := 0.17
	S.cyl(r, hh, 0, hh / 2 - 0.05, 0, c, {"n": 7})
	S.sph(r, 0, hh - 0.05, 0, c, {"sc": Vector3(1, 0.8, 1), "w": 7, "h": 4})
	var arms := rng.rint(0, 3)
	for _k in arms:
		var a := rng.next() * TAU_C
		var y := hh * rng.range(0.35, 0.6)
		var l := rng.range(0.26, 0.4)
		var up := rng.range(0.3, 0.7)
		var x := cos(a) * l
		var z := sin(a) * l
		S.seg(Vector3(0, y, 0), Vector3(x, y + 0.04, z), r * 0.62, r * 0.62, c, {"n": 6})
		S.seg(Vector3(x, y, z), Vector3(x, y + up, z), r * 0.62, r * 0.58, c, {"n": 6})
		S.sph(r * 0.6, x, y + up, z, c, {"w": 6, "h": 4})
	if rng.next() < 0.4:
		S.ico(0.06, 0, hh + 0.1, 0, CxUtil.c_hex(0xe86a8a), {"d": 0, "emis": 0.03})


static func reeds(S: CxSoup, rng: CxRng) -> void:
	# src/33-flora.js:72-83
	var n := rng.rint(5, 9)
	for _k in n:
		var x := rng.range(-0.3, 0.3)
		var z := rng.range(-0.3, 0.3)
		var hh := rng.range(0.6, 1.35)
		var lx := rng.range(-0.18, 0.18)
		var lz := rng.range(-0.18, 0.18)
		var c := CxUtil.mul_c(CxUtil.mix_c(CxUtil.COL.tuftA, CxUtil.COL.tuftB,
			rng.next()), 0.8 + 0.4 * rng.next())
		S.seg(Vector3(x, -0.08, z), Vector3(x + lx * 0.4, hh * 0.5, z + lz * 0.4),
			0.022, 0.018, c, {"n": 3, "jit": 0.0})
		S.seg(Vector3(x + lx * 0.4, hh * 0.5, z + lz * 0.4),
			Vector3(x + lx, hh, z + lz), 0.018, 0.008, c,
			{"n": 3, "sway": 0.5, "jit": 0.0})
		if rng.next() < 0.45:
			S.seg(Vector3(x + lx * 0.8, hh * 0.8, z + lz * 0.8),
				Vector3(x + lx * 1.02, hh * 1.02, z + lz * 1.02), 0.042, 0.038,
				CxUtil.c_hex(0x4a3220), {"n": 5, "sway": 0.5})


static func lily(S: CxSoup, rng: CxRng) -> void:
	# src/33-flora.js:84-91
	var n := rng.rint(2, 4)
	for _k in n:
		var x := rng.range(-0.4, 0.4)
		var z := rng.range(-0.4, 0.4)
		var r := rng.range(0.13, 0.26)
		S.cyl(r, 0.012, x, 0.006, z,
			CxUtil.mul_c(CxUtil.mix_c(CxUtil.COL.leaf, CxUtil.COL.leafL,
				rng.next()), 1.1 + 0.4 * rng.next()),
			{"n": 7, "jit": 0.05, "r": Vector3(0, rng.next() * TAU_C, 0)})
		if rng.next() < 0.3:
			S.ico(0.05, x + r * 0.3, 0.05, z, CxUtil.c_hex(0xe8c8d8),
				{"d": 0, "emis": 0.03, "sc": Vector3(1, 0.7, 1)})


static func shroom(S: CxSoup, rng: CxRng) -> void:
	# src/33-flora.js:92-99
	var col := CxUtil.c_hex(0x4fe0c0) if rng.next() < 0.5 else CxUtil.c_hex(0x7fd0ff)
	var n := rng.rint(3, 6)
	for _k in n:
		var x := rng.range(-0.3, 0.3)
		var z := rng.range(-0.3, 0.3)
		var hh := rng.range(0.14, 0.44)
		var r := hh * rng.range(0.45, 0.7)
		S.cyl(r * 0.22, hh, x, hh / 2, z, CxUtil.c_hex(0xb8c8b8), {"n": 5, "emis": 0.02})
		S.add(CxGeoCache.dome(7, 3), {
			"s": Vector3(r, r * 0.7, r), "p": Vector3(x, hh - r * 0.1, z),
			"c": CxUtil.mul_c(col, 0.5), "emis": 0.075, "jit": 0.1,
		})


static func log_prop(S: CxSoup, rng: CxRng) -> void:
	# src/33-flora.js:100-105
	var ln := rng.range(1.5, 2.6)
	var r := rng.range(0.14, 0.2)
	var bark := CxUtil.mul_c(CxUtil.COL.bark, 0.9 + 0.4 * rng.next())
	S.seg(Vector3(-ln / 2, r * 0.8, 0), Vector3(ln / 2, r * 0.9, 0), r, r * 0.85, bark,
		{"l": L_WOOD, "n": 7})
	for ssi in [-1.0, 1.0]:
		S.cyl(r * (0.98 if ssi < 0.0 else 0.83), 0.02, ssi * ln / 2,
			r * (0.8 if ssi < 0.0 else 0.9), 0, CxUtil.mul_c(CxUtil.COL.woodL, 0.7),
			{"n": 7, "l": L_WOOD, "r": Vector3(0, 0, PI_C * 0.5)})
	for _k in 2:
		var x := rng.range(-ln * 0.3, ln * 0.3)
		var a := rng.range(-1.0, 1.0)
		S.seg(Vector3(x, r, 0), Vector3(x + rng.range(-0.15, 0.15),
			r + 0.35 * cos(a), 0.35 * sin(a)), r * 0.35, r * 0.2, bark,
			{"l": L_WOOD, "n": 5})


static func basalt(S: CxSoup, rng: CxRng) -> void:
	# src/33-flora.js:106-113 — hexagonal colonnade on a fixed lattice
	var n := rng.rint(5, 10)
	var R := 0.3
	var G := [[0.0, 0.0], [1.0, 0.0], [-1.0, 0.0], [0.5, 0.87], [-0.5, 0.87],
		[0.5, -0.87], [-0.5, -0.87], [1.5, 0.87], [-1.5, -0.87], [0.0, 1.73]]
	for k in n:
		var q: Array = G[k]
		var hh := rng.range(0.35, 2.2) * (1.25 if k < 3 else 0.8)
		var c := CxUtil.mul_c(CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stone,
			rng.next() * 0.7), 0.8 + 0.3 * rng.next())
		var px := float(q[0]) * R * 1.75
		var pz := float(q[1]) * R * 1.75
		S.cyl(R * 1.04, hh, px, hh / 2 - 0.1, pz, c, {
			"n": 6, "l": L_ROCK, "r": Vector3(0, PI_C / 6.0, 0),
			"grad": Vector3(-hh / 2, hh * 0.1, 0.65),
		})
		S.cyl(R * 0.9, 0.05, px, hh - 0.08, pz, CxUtil.mul_c(c, 1.3),
			{"n": 6, "l": L_ROCK, "r": Vector3(0, PI_C / 6.0, 0)})


static func spire(S: CxSoup, rng: CxRng, hh: float, cols: Array) -> void:
	# src/33-flora.js:114-117 — stacked rocks, shrinking
	var y := 0.0
	var r := hh * rng.range(0.2, 0.28)
	var x := 0.0
	var z := 0.0
	var k := rng.rint(0, 3)
	while y < hh and r > 0.12:
		var c: Color = cols[k % cols.size()]
		S.rock(r, x, y + r * 0.4, z, CxUtil.mul_c(c, 0.8 + 0.3 * rng.next()),
			{"sq": 0.62, "d": 1})
		y += r * 0.78
		r *= rng.range(0.8, 0.93)
		x += rng.range(-0.08, 0.08)
		z += rng.range(-0.08, 0.08)
		k += 1


static func vent(S: CxSoup, rng: CxRng) -> void:
	# src/33-flora.js:118-121 — stone ring + glowing mouth
	for k in 7:
		var a := float(k) / 7.0 * TAU_C + rng.next() * 0.3
		var r := rng.range(0.2, 0.34)
		S.rock(r, cos(a) * 0.52, r * 0.3, sin(a) * 0.52,
			CxUtil.mul_c(CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stone,
				rng.next()), 0.8), {"sq": 0.8})
	S.cyl(0.4, 0.06, 0, 0.09, 0, Color(0.8, 0.22, 0.03), {"n": 8, "emis": 0.3, "jit": 0.0})


static func jar(S: CxSoup, rng: CxRng) -> void:
	# src/33-flora.js:122-126
	var c := CxUtil.mul_c(CxUtil.c_hex(0x9a5a3c), 0.8 + 0.35 * rng.next())
	var s := rng.range(0.8, 1.25)
	S.cyl(0.2 * s, 0.22 * s, 0, 0.11 * s, 0, c, {"n": 8, "rt": 0.62})
	S.cyl(0.2 * s, 0.2 * s, 0, 0.32 * s, 0, c, {"n": 8, "rt": 1.0})
	S.cyl(0.2 * s, 0.14 * s, 0, 0.49 * s, 0, c, {"n": 8, "rt": 2.0})
	S.cyl(0.09 * s, 0.1 * s, 0, 0.6 * s, 0, CxUtil.mul_c(c, 0.9), {"n": 8, "rt": 1.25})
	S.cyl(0.105 * s, 0.02 * s, 0, 0.655 * s, 0, Color(0.002428, 0.002732, 0.003677),
		{"n": 8, "jit": 0.0})


static func icicles(S: CxSoup, rng: CxRng, ln: float, n: int, max_h: float) -> void:
	# src/33-flora.js:127-130
	for k in n:
		var x := (float(k) + 0.5) / float(n) * ln - ln / 2 + rng.range(-0.05, 0.05)
		var h := rng.range(0.15, max_h) * (1.5 if rng.next() < 0.2 else 1.0)
		S.cone(0.04 + 0.035 * rng.next(), h, x, -h / 2, rng.range(-0.04, 0.04),
			CxUtil.COL.ice, {"n": 5, "r": Vector3(PI_C, 0, 0), "rough": 0.14,
			"emis": 0.012, "jit": 0.1})


static func drift(S: CxSoup, rng: CxRng, r: float, col: Color) -> void:
	# src/33-flora.js:131
	S.ico(r, 0, r * 0.04, 0, col,
		{"sc": Vector3(1.25, 0.3, 0.85), "d": 2, "rough": 0.75, "jit": 0.03})


static func crystal(S: CxSoup, rng: CxRng, col: Color, emis: float) -> void:
	# src/33-flora.js:132-135
	var n := rng.rint(3, 6)
	for k in n:
		var hh := rng.range(0.3, 0.9) * (1.25 if k == 0 else 0.7)
		var a := rng.next() * TAU_C
		var d := 0.0 if k == 0 else rng.range(0.12, 0.32)
		S.add(CxGeoCache.oct(), {
			"s": Vector3(hh * 0.22, hh, hh * 0.22),
			"p": Vector3(cos(a) * d, hh * 0.5, sin(a) * d),
			"r": Vector3(rng.range(-0.4, 0.4), rng.next() * TAU_C, rng.range(-0.4, 0.4)),
			"c": CxUtil.mul_c(col, 0.8 + 0.4 * rng.next()),
			"rough": 0.12, "emis": emis,
		})

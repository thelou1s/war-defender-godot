extends RefCounted
## GDScript port of the reference `PROP` generators (src/32-props.js:24 and
## src/33-flora.js). Each function mirrors the JS line by line, INCLUDING the
## order of `rng` calls, because the RNG sequence is the contract: the same seed
## must produce the same branches, the same lean angles, the same rock jitter.
##
## Covered here (the L1 acceptance list): barrel, crate, tree, stump, cairn,
## tuft, fence, well, grave, palisade, signpost, gibbet, bones, skull, statue,
## wallRun, towerRuin, cart, banner, web, ribcage.
class_name CxProps

const L_DIRT := 0
const L_ROCK := 1
const L_MASON := 2
const L_WOOD := 3
const L_COBBLE := 4
const L_METAL := 5
const L_SLATE := 6
const L_CLOTH := 7
const L_PLAIN := 8
const L_BONE := 9
const L_THATCH := 10

const C_STONE := Color(0.181164, 0.198069, 0.246201, 1.0)
const C_STONED := Color(0.072272, 0.080220, 0.107023, 1.0)
const C_STONEL := Color(0.296138, 0.318547, 0.371238, 1.0)
const C_BASALT := Color(0.029557, 0.031896, 0.045186, 1.0)
const C_BASALTL := Color(0.059511, 0.064803, 0.093059, 1.0)
const C_EARTH := Color(0.088656, 0.063010, 0.045186, 1.0)
const C_EARTHD := Color(0.035601, 0.026241, 0.020289, 1.0)
const C_GRASS := Color(0.090842, 0.097587, 0.049707, 1.0)
const C_GRASSD := Color(0.049707, 0.054480, 0.030713, 1.0)
const C_MOSS := Color(0.064803, 0.090842, 0.042311, 1.0)
const C_ROAD := Color(0.254152, 0.219526, 0.181164, 1.0)
const C_ROADD := Color(0.111932, 0.095307, 0.076185, 1.0)
const C_MUD := Color(0.056128, 0.036889, 0.024158, 1.0)
const C_WOOD := Color(0.194618, 0.107023, 0.051269, 1.0)
const C_WOODD := Color(0.076185, 0.042311, 0.019382, 1.0)
const C_WOODL := Color(0.323143, 0.194618, 0.088656, 1.0)
const C_BARK := Color(0.042311, 0.029557, 0.022174, 1.0)
const C_ROPE := Color(0.254152, 0.184475, 0.088656, 1.0)
const C_IRON := Color(0.045186, 0.051269, 0.066626, 1.0)
const C_IRONL := Color(0.127438, 0.147027, 0.187821, 1.0)
const C_STEEL := Color(0.254152, 0.291771, 0.361307, 1.0)
const C_BRASS := Color(0.323143, 0.198069, 0.042311, 1.0)
const C_BRONZE := Color(0.194618, 0.102242, 0.034340, 1.0)
const C_GOLD := Color(0.760525, 0.401978, 0.045186, 1.0)
const C_BONE := Color(0.745404, 0.679542, 0.527115, 1.0)
const C_BONED := Color(0.366253, 0.323143, 0.230740, 1.0)
const C_CLOTHR := Color(0.201556, 0.025187, 0.017642, 1.0)
const C_CLOTHB := Color(0.028426, 0.072272, 0.149960, 1.0)
const C_CLOTHD := Color(0.023153, 0.019382, 0.015996, 1.0)
const C_CLOTHT := Color(0.254152, 0.215861, 0.138432, 1.0)
const C_SLATE := Color(0.054480, 0.068478, 0.102242, 1.0)
const C_THATCH := Color(0.254152, 0.181164, 0.061246, 1.0)
const C_BLACK := Color(0.002428, 0.002732, 0.003677, 1.0)
const C_EMBER := Color(1.000000, 0.194618, 0.023153, 1.0)
const C_CRYSTAL := Color(0.212231, 0.552011, 1.000000, 1.0)
const C_TUFTA := Color(0.090842, 0.097587, 0.049707, 1.0)
const C_TUFTB := Color(0.254152, 0.181164, 0.061246, 1.0)
const C_SNOW := Color(0.737910, 0.806952, 0.904661, 1.0)
const C_ICE := Color(0.346704, 0.623960, 0.854993, 1.0)
const C_LEAF := Color(0.033105, 0.066626, 0.025187, 1.0)
const C_LEAFL := Color(0.097587, 0.162029, 0.042311, 1.0)
const C_SAND := Color(0.485150, 0.309469, 0.144128, 1.0)
const C_ASH := Color(0.068478, 0.061246, 0.064803, 1.0)


# ---------------------------------------------------------------- prop builders

static func barrel(S: CxSoup, x: float, y: float, z: float, sc: float, rng: CxRng) -> void:
	var c := CxUtil.mul_c(C_WOOD, 0.8 + 0.3 * rng.next())
	S.cyl(0.2 * sc, 0.27 * sc, x, y + 0.135 * sc, z, c, {"n": 8, "l": L_WOOD, "rt": 1.16})
	S.cyl(0.232 * sc, 0.27 * sc, x, y + 0.405 * sc, z, c, {"n": 8, "l": L_WOOD, "rt": 0.86})
	for h in [0.06, 0.27, 0.48]:
		var r := (0.242 if h == 0.27 else 0.215) * sc
		S.cyl(r, 0.035 * sc, x, y + h * sc, z, C_IRON, {"n": 8, "l": L_METAL, "rough": 0.6})


static func crate(S: CxSoup, x: float, y: float, z: float, sc: float, rng: CxRng, ry: float = 0.0) -> void:
	var c := CxUtil.mul_c(C_WOODL, 0.75 + 0.3 * rng.next())
	var o := {"l": L_WOOD, "r": Vector3(0, ry, 0)}
	S.box(sc, sc, sc, x, y + sc / 2.0, z, c, o)
	for dxz in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var dxz2: Vector2 = dxz
		var dx: float = dxz2.x
		var dz: float = dxz2.y
		var px := x + (dx * cos(ry) + dz * sin(ry)) * sc * 0.47
		var pz := z + (-dx * sin(ry) + dz * cos(ry)) * sc * 0.47
		S.box(sc * 0.12, sc * 1.04, sc * 0.12, px, y + sc / 2.0, pz, C_WOODD, o)
	S.box(sc * 1.04, sc * 0.1, sc * 1.04, x, y + sc * 0.97, z, C_WOODD, o)


## Recursive bare-branch tree (src/32-props.js:37). `tip`/`tipEmis` turn it into a
## charred tree whose branch tips glow.
static func tree(S: CxSoup, rng: CxRng, h: float, o: Dictionary = {}) -> void:
	# NOTE: `o.get(k, expr)` evaluates expr eagerly in GDScript, which would draw
	# an extra rng value and desync every later branch (charred lost 288 verts)
	var bark: Color = o["bark"] if o.has("bark") else CxUtil.mul_c(C_BARK, 0.8 + 0.4 * rng.next())
	var tip: Color = o.get("tip", C_EMBER)
	var tip_emis: float = float(o.get("tipEmis", 0.0))
	S.cyl(h * 0.12, 0.3, 0, 0.1, 0, bark, {"n": 6, "l": L_WOOD, "rt": 0.7})
	var d0 := Vector3(rng.range(-0.15, 0.15), 1.0, rng.range(-0.15, 0.15))
	# the reference passes the seed direction UN-normalised (src/32-props.js:44), so the
	# first branch is |[dx,1,dz]| (1.00-1.03) times h*.42 long
	_branch(S, rng, Vector3(0, 0.05, 0), d0, h * 0.42, h * 0.075, 0, bark, tip, tip_emis)


# ---------------------------------------------------------------------------
# flora (src/33-flora.js).  Everything below is a line-for-line port; the
# comments name the reference line so a later reader can re-check it.
# ---------------------------------------------------------------------------


static func _ribbon(S: CxSoup, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		col: Color, sw: Array) -> void:
	# src/33-flora.js:1-5 — two double-sided triangles, explicit normal from the
	# quad's diagonal cross product, per-vertex sway weight
	var sn := (b - a).cross(d - a)
	var l := sn.length()
	if l <= 0.0:
		l = 1.0
	var nrm := sn / l
	var P := [a, b, c, d]
	var orders := [[[0, 1, 2, 0, 2, 3], 1.0], [[0, 2, 1, 0, 3, 2], -1.0]]
	for pair in orders:
		var order: Array = pair[0]
		var sgn: float = pair[1]
		for k in order:
			var p: Vector3 = P[int(k)]
			S.v(p.x, p.y, p.z, nrm.x * sgn, nrm.y * sgn, nrm.z * sgn,
				col.r, col.g, col.b, p.x * 0.5, p.y * 0.5, L_PLAIN, 0.8,
				float(sw[int(k)]), 0.0)


static func _hypot2(x: float, z: float) -> float:
	return sqrt(x * x + z * z)


static func pine(S: CxSoup, rng: CxRng, h: float) -> void:
	var bark := CxUtil.mul_c(C_BARK, 0.8 + 0.4 * rng.next())
	var lx := rng.range(-0.05, 0.05)
	var lz := rng.range(-0.05, 0.05)
	S.seg(Vector3(0, -0.1, 0), Vector3(lx * h, h * 0.94, lz * h), h * 0.05, h * 0.012,
		bark, {"l": L_WOOD, "n": 6})
	var tiers := roundi(4.0 + h * 0.55)
	for k in tiers:
		var u := float(k) / float(tiers - 1)
		var y := h * (0.2 + 0.66 * u)
		var rr := h * (0.33 - 0.23 * u) * rng.range(0.88, 1.1)
		var hh := h * (0.3 - 0.11 * u)
		var ph := rng.next() * TAU
		var cc := CxUtil.mul_c(CxUtil.mix_c(C_LEAF, C_LEAFL, rng.next() * 0.6 + u * 0.25),
			0.8 + 0.35 * rng.next())
		var ky := float(k)
		var deform := func(v: Vector3) -> Vector3:
			if v.y < 0.0:
				var j := 0.8 + 0.4 * CxUtil.vnoise(atan2(v.z, v.x) * 2.2 + ph, ky * 3.1, 5)
				return Vector3(v.x * j, v.y - hh * 0.25 * (j - 0.8), v.z * j)
			return v
		var cf := func(v: Vector3) -> float:
			return 0.62 + 0.38 * CxUtil.sat(_hypot2(v.x, v.z) / rr)
		var swayf := func(v: Vector3) -> float:
			return 0.14 * _hypot2(v.x, v.z) / rr * (0.4 + u)
		S.add(CxGeoCache.cyl(9, 0.0), {
			"s": Vector3(rr, hh, rr),
			"p": Vector3(lx * y + rng.range(-0.03, 0.03), y + hh * 0.5,
				lz * y + rng.range(-0.03, 0.03)),
			"r": Vector3(rng.range(-0.07, 0.07), ph, rng.range(-0.07, 0.07)),
			"c": cc, "l": L_THATCH, "uvs": 0.5,
			"deform": deform, "cf": cf, "swayf": swayf,
		})


static func willow(S: CxSoup, rng: CxRng, h: float) -> void:
	var bark := CxUtil.mul_c(C_BARK, 0.85 + 0.3 * rng.next())
	var p := Vector3(0, -0.1, 0)
	var d := Vector3(rng.range(-0.25, 0.25), 1.0, rng.range(-0.25, 0.25))
	var r := h * 0.085
	var tips: Array[Vector3] = []
	for k in 4:
		var l := h * rng.range(0.15, 0.2)
		var q := p + d * l
		S.seg(p, q, r, r * 0.8, bark, {"l": L_WOOD, "n": 6})
		p = q
		r *= 0.8
		d = Vector3(d.x + rng.range(-0.4, 0.4), 1.0, d.z + rng.range(-0.4, 0.4)).normalized()
	for k in 4:
		var a := rng.next() * TAU + float(k) * 1.6
		var ln := h * rng.range(0.28, 0.42)
		var q := Vector3(p.x + cos(a) * ln * 0.8, p.y + ln * rng.range(0.1, 0.45),
			p.z + sin(a) * ln * 0.8)
		S.seg(p, q, r, r * 0.45, bark, {"l": L_WOOD, "n": 5, "sway": 0.12})
		tips.append(q)
	tips.append(Vector3(p.x, p.y + h * 0.08, p.z))
	for t in tips:
		for _j in 2:
			var rb := h * rng.range(0.2, 0.29)
			var cc := CxUtil.mul_c(CxUtil.mix_c(C_LEAF, C_LEAFL, rng.next()),
				0.75 + 0.4 * rng.next())
			var cx := t.x + rng.range(-0.25, 0.25)
			var cy := t.y + rng.range(-0.05, 0.3)
			var cz := t.z + rng.range(-0.25, 0.25)
			var cf := func(v: Vector3) -> float:
				return 0.6 + 0.4 * CxUtil.sat(v.y / (rb * 0.5) + 0.5)
			S.ico(rb, cx, cy, cz, cc, {
				"sc": Vector3(1.15, 0.48, 1.15), "d": 1, "l": L_THATCH, "sway": 0.2,
				"r": Vector3(rng.range(-0.2, 0.2), rng.next() * TAU, rng.range(-0.2, 0.2)),
				"cf": cf,
			})
			for _s in 7:
				var a2 := rng.next() * TAU
				var rad := rb * rng.range(0.45, 1.05)
				var x := cx + cos(a2) * rad
				var z := cz + sin(a2) * rad
				var ln := rng.range(0.5, 1.5)
				var y0 := cy - rb * 0.1
				var wa := rng.next() * TAU
				var wx := cos(wa) * 0.045
				var wz := sin(wa) * 0.045
				var cc2 := CxUtil.mul_c(CxUtil.mix_c(C_LEAF, C_LEAFL, rng.next()),
					0.6 + 0.3 * rng.next())
				_ribbon(S, Vector3(x - wx, y0, z - wz), Vector3(x + wx, y0, z + wz),
					Vector3(x + wx * 0.4, y0 - ln, z + wz * 0.4),
					Vector3(x - wx * 0.4, y0 - ln, z - wz * 0.4), cc2, [0.2, 0.2, 0.95, 0.95])
	for k in 4:
		var a := float(k) * 1.57 + rng.next()
		S.seg(Vector3(cos(a) * h * 0.04, h * 0.17, sin(a) * h * 0.04),
			Vector3(cos(a) * h * 0.22, -0.1, sin(a) * h * 0.22), h * 0.03, h * 0.018,
			bark, {"l": L_WOOD, "n": 5})


## E190: the reference's ember tips stay orange; my HDR+bloom path pushes the
## same 0.09 emission to white.  A dedicated gain (probe `--egain`) isolates
## that one emitter from lava / fire plates / shrooms (`--emis` hits all of them).
static var ember_gain := 1.0


static func charred(S: CxSoup, rng: CxRng, h: float) -> void:
	tree(S, rng, h, {
		"bark": CxUtil.mul_c(C_BARK, 0.7 + 0.3 * rng.next()),
		"tip": Color(0.6, 0.16, 0.03), "tipEmis": 0.09 * ember_gain,
	})


static func _branch(S: CxSoup, rng: CxRng, a: Vector3, d: Vector3, ln: float,
		r: float, depth: int, bark: Color, tip: Color, tip_emis: float) -> void:
	var b := a + d * ln
	var hot := tip_emis > 0.0 and depth >= 3
	S.seg(a, b, r, r * 0.64, tip if hot else bark, {
		"l": L_WOOD,
		"n": 4 if depth > 1 else 6,
		"sway": (0.35 + float(depth) * 0.15) if depth >= 2 else 0.0,
		"emis": tip_emis if hot else 0.0,
	})
	if depth >= 4 or ln < 0.3:
		return
	var kids := rng.rint(2, 3) if depth == 0 else rng.rint(1, 2)
	for _k in kids:
		var nd := Vector3(d.x + rng.range(-1.0, 1.0), d.y * 0.5 + rng.range(0.05, 0.7),
			d.z + rng.range(-1.0, 1.0))
		_branch(S, rng, b, nd.normalized(), ln * rng.range(0.55, 0.8), r * 0.58,
			depth + 1, bark, tip, tip_emis)
	if depth < 2:
		var nd2 := Vector3(d.x + rng.range(-0.3, 0.3), 1.0, d.z + rng.range(-0.3, 0.3))
		_branch(S, rng, b, nd2.normalized(), ln * 0.72, r * 0.64, depth + 1, bark, tip, tip_emis)


static func stump(S: CxSoup, rng: CxRng) -> void:
	S.cyl(0.3, 0.45, 0, 0.2, 0, C_BARK, {"n": 7, "l": L_WOOD, "rt": 0.8})
	S.cyl(0.235, 0.04, 0, 0.44, 0, C_WOODL, {"n": 7, "l": L_WOOD})
	for _k in 3:
		var a := rng.next() * TAU
		S.seg(Vector3(cos(a) * 0.2, 0.12, sin(a) * 0.2),
			Vector3(cos(a) * 0.6, -0.05, sin(a) * 0.6), 0.09, 0.04, C_BARK,
			{"l": L_WOOD, "n": 5})


static func cairn(S: CxSoup, rng: CxRng) -> void:
	var y := 0.0
	var r := rng.range(0.3, 0.42)
	for _k in 4:
		S.rock(r, rng.range(-0.05, 0.05), y + r * 0.45, rng.range(-0.05, 0.05),
			CxUtil.mix_c(C_STONED, C_STONEL, rng.next()), {"sq": 0.6})
		y += r * 0.72
		r *= 0.74


static func tuft(S: CxSoup, rng: CxRng) -> void:
	var c := CxUtil.mul_c(CxUtil.mix_c(C_TUFTA, C_TUFTB, rng.next() * 0.6), 0.8 + 0.5 * rng.next())
	# NOTE: the reference evaluates rng.int(3,5) in the loop CONDITION, so every
	# iteration consumes one draw and can end the loop early
	var k := 0
	while k < rng.rint(3, 5):
		k += 1
		var a := rng.next() * TAU
		var l := rng.range(0.22, 0.42)
		var bx := cos(a) * 0.06
		var bz := sin(a) * 0.06
		var tx := cos(a) * l * 0.5
		var tz := sin(a) * l * 0.5
		var w := 0.035
		var pa := Vector3(bx - sin(a) * w, 0, bz + cos(a) * w)
		var pb := Vector3(bx + sin(a) * w, 0, bz - cos(a) * w)
		var pt := Vector3(tx, l, tz)
		# reference emits a double-sided blade with per-vertex sway
		for pair in [[pa, 0.0], [pb, 0.0], [pt, 0.7], [pa, 0.0], [pt, 0.7], [pb, 0.0]]:
			var p: Vector3 = pair[0]
			var sw: float = pair[1]
			S._v(p.x, p.y, p.z, 0.0, 1.0, 0.0, c.r, c.g, c.b, 0.0, 0.0, L_PLAIN, 1.0, sw, 0.0)


static func fence(S: CxSoup, rng: CxRng, ln: float) -> void:
	var n_p := maxi(2, int(roundf(ln)) + 1)
	for k in n_p:
		var x := -ln / 2.0 + float(k) * ln / float(n_p - 1)
		var lean := rng.range(-0.14, 0.14)
		var hh := rng.range(0.72, 0.95)
		S.box(0.1, hh, 0.1, x, hh / 2.0, 0, CxUtil.mul_c(C_WOOD, 0.7 + 0.3 * rng.next()),
			{"l": L_WOOD, "r": Vector3(lean, 0, rng.range(-0.12, 0.12))})
		if k < n_p - 1:
			for y in [0.36, 0.68]:
				if rng.next() < 0.22:
					continue
				var drop := -0.3 if rng.next() < 0.15 else 0.0
				S.seg(Vector3(x, y, 0),
					Vector3(x + ln / float(n_p - 1), y + drop + rng.range(-0.04, 0.04), 0),
					0.035, 0.035, CxUtil.mul_c(C_WOODL, 0.7 + 0.3 * rng.next()),
					{"l": L_WOOD, "n": 4})


static func well(S: CxSoup, rng: CxRng) -> void:
	for k in 10:
		var a := float(k) / 10.0 * TAU
		S.box(0.44, 0.56, 0.26, cos(a) * 0.68, 0.28, sin(a) * 0.68,
			CxUtil.mix_c(C_STONED, C_STONEL, rng.next()),
			{"l": L_MASON, "r": Vector3(0, -a + (PI * 0.5), 0)})
	S.cyl(0.6, 0.06, 0, 0.3, 0, C_BLACK, {"n": 10, "jit": 0.0})
	for s in [-1.0, 1.0]:
		S.box(0.1, 1.7, 0.1, s * 0.72, 0.85, 0, C_WOODD, {"l": L_WOOD})
	S.seg(Vector3(-0.8, 1.45, 0), Vector3(0.8, 1.45, 0), 0.05, 0.05, C_WOOD, {"l": L_WOOD})
	for s in [-1.0, 1.0]:
		S.box(1.75, 0.05, 0.62, 0, 1.86, s * 0.26, C_SLATE,
			{"l": L_SLATE, "r": Vector3(s * 0.62, 0, 0)})
	S.seg(Vector3(0.15, 1.45, 0), Vector3(0.15, 0.75, 0), 0.012, 0.012, C_ROPE, {"n": 3})
	S.cyl(0.12, 0.2, 0.15, 0.68, 0, C_WOOD, {"n": 7, "l": L_WOOD, "rt": 1.2})


static func grave(S: CxSoup, rng: CxRng) -> void:
	# src/32-props.js:57 — a temporary soup is merged in with a random tilt
	var T := CxSoup.new()
	var w := rng.range(0.44, 0.62)
	var h := rng.range(0.62, 1.0)
	var c := CxUtil.mix_c(C_STONED, C_STONEL, rng.next())
	var kind := rng.rint(0, 3)
	if kind == 0:
		T.box(w, h * 0.8, 0.15, 0, h * 0.4, 0, c, {"l": L_ROCK})
		T.cyl(w / 2.0, 0.15, 0, h * 0.8, 0, c, {"n": 8, "l": L_ROCK, "r": Vector3(PI * 0.5, 0, 0)})
	elif kind == 1:
		T.box(0.15, h * 1.15, 0.14, 0, h * 0.57, 0, c, {"l": L_ROCK})
		T.box(w * 1.1, 0.15, 0.14, 0, h * 0.8, 0, c, {"l": L_ROCK})
	elif kind == 2:
		T.box(w, h * 0.9, 0.16, 0, h * 0.45, 0, c, {"l": L_ROCK})
		T.box(w * 0.7, 0.14, 0.16, 0, h * 0.95, 0, c, {"l": L_ROCK})
		T.box(w * 1.2, 0.12, 0.3, 0, 0.06, 0, CxUtil.mul_c(c, 0.8), {"l": L_ROCK})
	else:
		T.box(w * 0.9, h * 0.55, 0.15, 0, h * 0.27, 0, c, {"l": L_ROCK})
		T.box(w * 0.5, h * 0.2, 0.15, -w * 0.18, h * 0.62, 0, c,
			{"l": L_ROCK, "r": Vector3(0, 0, 0.3)})
	S.merge(T, {
		"r": Vector3(rng.range(-0.2, 0.2), rng.range(-0.3, 0.3), rng.range(-0.16, 0.16)),
		"ao": Vector3(0, 0.4, 0.55),
	})
	# the grave mound in front of the marker (src/32-props.js:63)
	S.ico(0.5, 0, 0.0, 0.62, CxUtil.mul_c(C_EARTHD, 1.1),
		{"sc": Vector3(0.75, 0.22, 1.25), "l": L_DIRT, "d": 1})


static func palisade(S: CxSoup, rng: CxRng, ln: float) -> void:
	var x := -ln / 2.0
	while x < ln / 2.0:
		if rng.next() < 0.1:
			x += 0.27
			continue
		var hh := rng.range(1.25, 1.75)
		var lean := Vector3(rng.range(-0.1, 0.1), 0, rng.range(-0.12, 0.12))
		var c := CxUtil.mul_c(C_WOOD, 0.65 + 0.35 * rng.next())
		var T := CxSoup.new()
		T.cyl(0.12, hh, 0, hh / 2.0, 0, c, {"n": 6, "l": L_WOOD})
		T.cone(0.12, 0.3, 0, hh + 0.15, 0, CxUtil.mul_c(c, 1.15), {"n": 6, "l": L_WOOD})
		S.merge(T, {"p": Vector3(x, -0.1, rng.range(-0.04, 0.04)), "r": lean})
		x += 0.27
	S.box(ln, 0.09, 0.07, 0, 0.95, 0.13, C_WOODD, {"l": L_WOOD})


# ---------------------------------------------------------------- dispatcher

## Mirrors the harness CALL table: every reference generator has its own
## signature, so the kind -> argument list table lives here once.
static func cart(S: CxSoup, rng: CxRng, broken: bool) -> void:
	var w: Color = C_WOOD
	var wd: Color = C_WOODD
	S.box(1.6, 0.08, 0.9, 0.0, 0.56, 0.0, w, {"l": L_WOOD})
	for zz in [-0.45, 0.45]:
		S.box(1.6, 0.28, 0.06, 0.0, 0.74, zz, w, {"l": L_WOOD})
		for xx in [-0.7, 0.0, 0.7]:
			S.box(0.07, 0.4, 0.08, xx, 0.74, zz * 1.04, wd, {"l": L_WOOD})
	S.box(0.06, 0.28, 0.9, -0.8, 0.74, 0.0, w, {"l": L_WOOD})
	_wheel(S, -0.25, 0.56, false)
	if not broken:
		_wheel(S, -0.25, -0.56, false)
	else:
		_wheel(S, 0.5, -1.0, true)
	S.box(0.08, 0.08, 1.2, -0.25, 0.4, 0.0, wd, {"l": L_WOOD})
	for zz in [-0.3, 0.3]:
		S.seg(Vector3(0.8, 0.54, zz), Vector3(2.0, 0.1 if broken else 0.34, zz * 1.1), 0.04, 0.035, wd, {"l": L_WOOD})
	S.ico(0.26, 0.35, 0.74, 0.1, C_CLOTHT, {"sc": Vector3(1.2, 0.7, 1.0), "l": L_CLOTH, "d": 1})
	S.ico(0.24, -0.05, 0.72, -0.18, CxUtil.mul_c(C_CLOTHT, 0.8), {"sc": Vector3(1.0, 0.7, 1.2), "l": L_CLOTH, "d": 1})
	barrel(S, -0.5, 0.6, 0.12, 0.8, rng)


static func _wheel(S: CxSoup, x: float, z: float, lean: bool) -> void:
	var T := CxSoup.new()
	T.add(CxGeoCache.torus(10, 0.13, 4), {"s": 0.4, "c": C_WOODD, "l": L_WOOD})
	T.cyl(0.07, 0.14, 0.0, 0.0, 0.0, C_IRON, {"n": 6, "l": L_METAL, "r": Vector3(PI * 0.5, 0.0, 0.0)})
	for k in 4:
		T.box(0.74, 0.05, 0.05, 0.0, 0.0, 0.0, C_WOOD, {"l": L_WOOD, "r": Vector3(0.0, 0.0, float(k) * PI / 4.0)})
	S.merge(T, {"p": Vector3(x, 0.12 if lean else 0.4, z), "r": Vector3(1.35 if lean else 0.0, 0.0, 0.3 if lean else 0.0)})


static func bones(S: CxSoup, rng: CxRng, n: int = 5) -> void:
	for k in n:
		var a := rng.next() * TAU
		var l := rng.range(0.2, 0.45)
		var x := rng.range(-0.4, 0.4)
		var z := rng.range(-0.4, 0.4)
		S.seg(Vector3(x, 0.04, z), Vector3(x + cos(a) * l, 0.05 + rng.next() * 0.08, z + sin(a) * l), 0.03, 0.03, CxUtil.mul_c(C_BONE, 0.7 + 0.3 * rng.next()), {"l": L_BONE, "n": 5})
	if rng.next() < 0.7:
		skull(S, rng.range(-0.2, 0.2), 0.13, rng.range(-0.2, 0.2), 0.15, rng.next() * TAU)


static func skull(S: CxSoup, x: float, y: float, z: float, r: float, ry: float) -> void:
	var T := CxSoup.new()
	T.sph(r, 0.0, 0.0, 0.0, C_BONE, {"sc": Vector3(1.0, 0.95, 1.1), "l": L_BONE, "w": 7, "h": 5})
	T.box(r * 1.1, r * 0.55, r * 0.8, 0.0, -r * 0.65, r * 0.32, C_BONED, {"l": L_BONE})
	for sgn in [-1.0, 1.0]:
		T.box(r * 0.42, r * 0.38, r * 0.2, sgn * r * 0.42, -r * 0.05, r * 1.0, C_BLACK, {"jit": 0.0})
	S.merge(T, {"p": Vector3(x, y, z), "ry": ry, "ao": null})


static func ribcage(S: CxSoup, rng: CxRng) -> void:
	var b: Color = C_BONE
	S.seg(Vector3(-1.6, 0.5, 0.0), Vector3(1.6, 0.7, 0.0), 0.1, 0.08, b, {"l": L_BONE})
	for k in 6:
		var x := -1.3 + float(k) * 0.5
		var sc := 1.0 - absf(float(k) - 2.5) * 0.12
		for side in [-1.0, 1.0]:
			if rng.next() < 0.15:
				continue
			var p := Vector3(x, 0.55, 0.0)
			var pts := [
				Vector3(x, 0.95 * sc, side * 0.55 * sc),
				Vector3(x + 0.05, 1.25 * sc, side * 0.95 * sc),
				Vector3(x + 0.1, 0.85 * sc, side * 1.15 * sc),
				Vector3(x + 0.12, 0.1, side * 1.05 * sc),
			]
			for q in pts:
				S.seg(p, q, 0.06, 0.05, CxUtil.mul_c(b, 0.8 + 0.2 * rng.next()), {"l": L_BONE, "n": 5})
				p = q
	S.ico(0.5, 2.15, 0.55, 0.0, b, {"sc": Vector3(1.35, 0.8, 0.85), "l": L_BONE, "d": 1})
	S.ico(0.3, 2.85, 0.4, 0.0, C_BONED, {"sc": Vector3(1.3, 0.6, 0.7), "l": L_BONE, "d": 1})
	for side in [-1.0, 1.0]:
		S.seg(Vector3(2.0, 0.8, side * 0.3), Vector3(1.7, 1.4, side * 0.75), 0.1, 0.02, b, {"l": L_BONE, "n": 5})
		S.box(0.2, 0.16, 0.08, 2.3, 0.62, side * 0.4, C_BLACK, {"jit": 0.0})


static func web(S: CxSoup, a: Vector3, b: Vector3, c: Vector3) -> void:
	var col := CxUtil.mul_c(C_STONEL, 1.5)
	var th := 0.011
	for k in 5:
		S.seg(a, b.lerp(c, float(k) / 4.0), th, th, col, {"n": 3, "emis": 0.015, "jit": 0.0, "sway": 0.25})
	for r in 4:
		if r == 0:
			continue
		for k in 4:
			var t := float(r) / 3.3
			var p0 := a.lerp(b.lerp(c, float(k) / 4.0), t)
			var p1 := a.lerp(b.lerp(c, float(k + 1) / 4.0), t - 0.04)
			S.seg(p0, p1, th, th, col, {"n": 3, "emis": 0.015, "jit": 0.0, "sway": 0.25})


static func banner(S: CxSoup, rng: CxRng, color: Color, h: float = 2.8) -> void:
	S.seg(Vector3(0, 0, 0), Vector3(0, h, 0), 0.055, 0.04, C_WOODD, {"l": L_WOOD})
	S.seg(Vector3(-0.08, h - 0.2, 0), Vector3(0.82, h - 0.2, 0), 0.03, 0.03, C_WOODD, {"l": L_WOOD, "n": 5})
	S.cone(0.07, 0.2, 0.0, h + 0.1, 0.0, C_IRON, {"n": 4, "l": L_METAL})
	cloth_panel(S, {"x0": 0.04, "x1": 0.78, "yTop": h - 0.23, "len": 1.45, "z": 0.0, "col": color, "col2": CxUtil.mul_c(C_GOLD, 0.6), "rng": rng})


static func cloth_panel(S: CxSoup, o: Dictionary) -> void:
	var nx: int = int(o.get("nx", 4))
	var ny: int = int(o.get("ny", 6))
	var rng: CxRng = o["rng"]
	var sway := float(o.get("sway", 0.8))
	var x0 := float(o["x0"])
	var x1 := float(o["x1"])
	var y_top := float(o["yTop"])
	var length := float(o["len"])
	var zz := float(o["z"])
	var col: Color = o["col"]
	var col2: Color = o.get("col2", o["col"])
	var rag := float(o.get("rag", 0.4))
	for j in ny:
		for i in nx:
			if j >= ny - 2 and rng.next() < rag:
				continue
			if j == ny - 1 and (i & 1) == 1:
				continue
			var xa := lerpf(x0, x1, float(i) / float(nx))
			var xb := lerpf(x0, x1, float(i + 1) / float(nx))
			var emblem := i >= 1 and i < nx - 1 and j >= 1 and j <= 2
			var c := CxUtil.mul_c(col2 if emblem else col, 0.78 + 0.3 * rng.next())
			var y0 := y_top - length * float(j) / float(ny)
			var y1 := y_top - length * float(j + 1) / float(ny)
			var sw0 := pow(float(j) / float(ny), 1.3) * sway
			var sw1 := pow(float(j + 1) / float(ny), 1.3) * sway
			var q := [Vector3(xa, y0, sw0), Vector3(xb, y0, sw0), Vector3(xb, y1, sw1), Vector3(xa, y1, sw1)]
			for pass_i in 2:
				var order := [0, 3, 2, 0, 2, 1] if pass_i == 0 else [0, 1, 2, 0, 2, 3]
				var nz := 1.0 if pass_i == 0 else -1.0
				for k in order:
					var v: Vector3 = q[k]
					S.v(v.x, v.y, zz, 0.0, 0.0, nz, c.r, c.g, c.b, v.x * 0.5, v.y * 0.5, L_CLOTH, 0.95, v.z, 0.0)


static func wall_run(S: CxSoup, rng: CxRng, length: float, h_max: float) -> void:
	var x := -length * 0.5
	var h := h_max * rng.range(0.5, 1.0)
	while x < length * 0.5:
		var w := rng.range(0.9, 1.4)
		h = clampf(h + rng.range(-1.1, 0.7), 0.5, h_max)
		var edge := minf(1.0, (length * 0.5 - absf(x + w * 0.5)) / 1.4 + 0.25)
		var hh := h * edge
		var c := CxUtil.mix_c(C_STONED, C_STONE, rng.next())
		S.box(w, hh, 0.62, x + w * 0.5, hh * 0.5, 0.0, c, {"l": L_MASON})
		for j in 3:
			if rng.next() < 0.6:
				S.box(w * rng.range(0.25, 0.45), rng.range(0.2, 0.5), 0.62, x + w * (0.2 + float(j) * 0.3), hh + 0.15, 0.0, CxUtil.mix_c(C_STONED, C_STONEL, rng.next()), {"l": L_MASON})
		if hh > 2.2 and rng.next() < 0.5:
			S.box(0.3, 0.8, 0.7, x + w * 0.5, hh * 0.62, 0.0, C_BLACK, {"jit": 0.0})
		if rng.next() < 0.5:
			S.rock(rng.range(0.2, 0.4), x + rng.range(0.0, w), 0.1, rng.sgn() * rng.range(0.5, 0.9), CxUtil.mix_c(C_STONED, C_STONE, rng.next()))
		x += w
	S.box(length * 0.9, 0.22, 0.86, 0.0, 0.08, 0.0, C_STONED, {"l": L_MASON})


static func tower_ruin(S: CxSoup, rng: CxRng) -> void:
	var R := 1.35
	var n := 10
	var hs := []
	for k in n:
		hs.append(clampf(4.4 - float(k) * 0.42 + rng.range(-0.4, 0.4), 0.7, 4.6))
	S.cyl(R + 0.35, 0.4, 0.0, 0.2, 0.0, C_STONED, {"n": 10, "l": L_MASON})
	for k in n:
		if k == n - 1:
			continue
		var a := float(k) / float(n) * TAU
		var hk: float = hs[k]
		S.box(0.92, hk, 0.42, cos(a) * R, hk * 0.5 + 0.3, sin(a) * R, CxUtil.mix_c(C_STONED, C_STONE, rng.next()), {"l": L_MASON, "r": Vector3(0.0, -a + PI * 0.5, 0.0)})
		if rng.next() < 0.7:
			S.box(0.4, rng.range(0.2, 0.5), 0.42, cos(a + 0.1) * R, hk + 0.5, sin(a + 0.1) * R, CxUtil.mix_c(C_STONED, C_STONEL, rng.next()), {"l": L_MASON, "r": Vector3(0.0, -a + PI * 0.5, 0.0)})
		if hk > 2.6 and (k & 1) == 1:
			S.box(0.2, 0.6, 0.5, cos(a) * R, hk * 0.65, sin(a) * R, C_BLACK, {"jit": 0.0, "r": Vector3(0.0, -a + PI * 0.5, 0.0)})
	for k in 3:
		var a := rng.next() * TAU
		S.seg(Vector3(cos(a) * R, 2.1, sin(a) * R), Vector3(cos(a + 2.4) * R * 0.6, 2.0 - rng.next() * 0.8, sin(a + 2.4) * R * 0.6), 0.07, 0.06, C_WOODD, {"l": L_WOOD, "n": 4})
	for k in 7:
		var a := rng.next() * TAU
		var d := rng.range(1.9, 3.0)
		S.box(rng.range(0.3, 0.6), rng.range(0.2, 0.4), rng.range(0.3, 0.5), cos(a) * d, 0.12, sin(a) * d, CxUtil.mix_c(C_STONED, C_STONE, rng.next()), {"l": L_MASON, "r": Vector3(rng.next() * 0.5, rng.next() * 3.0, rng.next() * 0.5)})


static func signpost(S: CxSoup, rng: CxRng) -> void:
	S.box(0.1, 1.7, 0.1, 0.0, 0.85, 0.0, C_WOODD, {"l": L_WOOD, "r": Vector3(0.0, 0.0, 0.06)})
	S.box(0.8, 0.2, 0.05, 0.28, 1.45, 0.06, C_WOODL, {"l": L_WOOD, "r": Vector3(0.0, 0.2, -0.08)})
	S.box(0.7, 0.18, 0.05, -0.22, 1.15, 0.06, C_WOOD, {"l": L_WOOD, "r": Vector3(0.0, -0.25, 0.1)})


static func gibbet(S: CxSoup, rng: CxRng) -> void:
	S.box(0.16, 3.0, 0.16, 0.0, 1.5, 0.0, C_WOODD, {"l": L_WOOD})
	S.box(1.2, 0.13, 0.13, 0.5, 2.9, 0.0, C_WOODD, {"l": L_WOOD})
	S.seg(Vector3(0, 2.2, 0), Vector3(0.6, 2.85, 0), 0.05, 0.05, C_WOOD, {"l": L_WOOD, "n": 4})
	S.seg(Vector3(0.95, 2.85, 0), Vector3(0.95, 2.3, 0), 0.015, 0.015, C_IRON, {"n": 3})
	for k in 6:
		var a := float(k) / 6.0 * TAU
		S.seg(Vector3(0.95 + cos(a) * 0.2, 2.3, sin(a) * 0.2), Vector3(0.95 + cos(a) * 0.2, 1.5, sin(a) * 0.2), 0.014, 0.014, C_IRON, {"n": 3, "l": L_METAL, "sway": 0.12})
	for y in [2.3, 1.9, 1.5]:
		S.add(CxGeoCache.torus(8, 0.08, 3), {"s": 0.2, "p": Vector3(0.95, y, 0.0), "r": Vector3(PI * 0.5, 0.0, 0.0), "c": C_IRON, "l": L_METAL, "sway": 0.12})
	skull(S, 0.95, 1.72, 0.0, 0.11, 1.0)


static func statue(S: CxSoup, rng: CxRng) -> void:
	var c: Color = C_STONE
	S.box(1.1, 0.6, 1.1, 0.0, 0.3, 0.0, C_STONED, {"l": L_MASON})
	S.box(0.9, 0.15, 0.9, 0.0, 0.67, 0.0, C_STONEL, {"l": L_MASON})
	for sgn in [-1.0, 1.0]:
		S.box(0.2, 0.75, 0.22, sgn * 0.16, 1.1, 0.0, c, {"l": L_ROCK})
	S.box(0.62, 0.7, 0.34, 0.0, 1.8, 0.0, c, {"l": L_ROCK})
	S.box(0.2, 0.7, 0.2, -0.42, 1.75, 0.05, c, {"l": L_ROCK, "r": Vector3(0.2, 0.0, 0.15)})
	S.box(0.2, 0.35, 0.2, 0.42, 1.95, 0.0, c, {"l": L_ROCK})
	S.box(0.1, 1.3, 0.08, -0.5, 1.25, 0.2, C_STONEL, {"l": L_ROCK})
	S.rock(0.2, 0.7, 0.1, 0.5, c)
	S.rock(0.16, 0.5, 0.08, 0.75, c)


static func build(kind: String, seed_value: int) -> CxSoup:
	var S := CxSoup.new()
	var rng := CxRng.new(seed_value)
	match kind:
		"barrel":
			barrel(S, 0.0, 0.0, 0.0, 1.0, rng)
		"crate":
			crate(S, 0.0, 0.0, 0.0, 1.0, rng, 0.0)
		"tree":
			tree(S, rng, 3.2, {})
		"stump":
			stump(S, rng)
		"cairn":
			cairn(S, rng)
		"tuft":
			tuft(S, rng)
		"fence":
			fence(S, rng, 3.2)
		"well":
			well(S, rng)
		"grave":
			grave(S, rng)
		"palisade":
			palisade(S, rng, 3.2)
		"pine":
			pine(S, rng, 3.6)
		"willow":
			willow(S, rng, 3.0)
		"charred":
			charred(S, rng, 3.2)
		"palm":
			CxFlora.palm(S, rng, 4.0)
		"cactus":
			CxFlora.cactus(S, rng)
		"reeds":
			CxFlora.reeds(S, rng)
		"lily":
			CxFlora.lily(S, rng)
		"shroom":
			CxFlora.shroom(S, rng)
		"log":
			CxFlora.log_prop(S, rng)
		"basalt":
			CxFlora.basalt(S, rng)
		"spire":
			CxFlora.spire(S, rng, 3.0, [C_STONED, C_STONE, C_STONEL])
		"vent":
			CxFlora.vent(S, rng)
		"jar":
			CxFlora.jar(S, rng)
		"icicles":
			CxFlora.icicles(S, rng, 2.0, 7, 0.9)
		"drift":
			CxFlora.drift(S, rng, 0.5, CxUtil.c_hex(0xe8eef4))
		"crystal":
			CxFlora.crystal(S, rng, CxUtil.c_hex(0x7fc4ff), 0.1)
		"cart":
			cart(S, rng, false)
		"bones":
			bones(S, rng, 5)
		"skull":
			skull(S, 0.0, 0.0, 0.0, 0.16, 0.0)
		"ribcage":
			ribcage(S, rng)
		"web":
			web(S, Vector3(0.0, 0.0, 0.0), Vector3(1.6, 0.0, 1.1), Vector3(-1.6, 0.0, 1.1))
		"banner":
			banner(S, rng, C_CLOTHR, 2.8)
		"wallRun":
			wall_run(S, rng, 4.0, 2.6)
		"towerRuin":
			tower_ruin(S, rng)
		"signpost":
			signpost(S, rng)
		"gibbet":
			gibbet(S, rng)
		"statue":
			statue(S, rng)
		_:
			push_warning("CxProps.build: unknown kind %s" % kind)
			return null
	return S

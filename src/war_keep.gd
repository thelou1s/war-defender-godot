class_name CxKeep
extends RefCounted

## RNG-only pass of `buildKeep` (reference `src/32-props.js:240-300`).
##
## The keep and the beacon tower are pushed as `B.structs` soups, never as
## `Board.put` records, so they contribute no placement records.  They do
## however consume the shared board rng (`mc()` on every `mas()` that is not
## given an explicit colour, `rng()` in the broken-tower tests, the rubble
## rocks, the short-wall crenellation loop, the 8-slot tower skirt, plus
## `PROP.barrel/crate` and two `clothPanel`s).  Those draws have to happen at
## exactly this point or every later `scatterProps` placement shifts.
##
## Geometry is ported separately; this file only reproduces the draw order.

const R = PI


static func rng_pass(rng: CxRng) -> void:
	# 1. nine step blocks: `mas(..., mc())`
	for _k in 9:
		rng.next()

	# 2. tower(2.3, -.75, 1.95, 3.9, broken = true)
	for _c in 4:
		rng.next()                                  # four band boxes use mc()
	for _k in 8:                                     # eight merlons
		var skip: bool = rng.next() < 0.55
		if skip:
			continue
		rng.range(0.2, 0.5)                         # broken merlon height
		rng.next()                                  # its mc() colour
	for _k in 3:                                     # rubble at the tower foot
		rng.range(0.22, 0.4)
		rng.range(-1.2, 1.4)
		rng.range(0.9, 1.6)
		rng.next()                                  # rock colour

	# 3. four merlons on the keep roof: `mas(..., 4.05, -.3)` without a colour
	for _k in 4:
		rng.next()

	# 4/5. the two wall runs
	_wall_run(rng, [3.1, 3.1, 2.3, 1.3, 0.6])
	_wall_run(rng, [3.0, 2.0, 1.1])

	# 6. back wall, five blocks: `mas(...)` without a colour
	for _k in 5:
		rng.next()

	# 7. the two side masses
	rng.next()
	rng.next()

	# 8. four rafter beams: `[-1.6 + rng() * .8, 1.2 + rng(), ...]`
	for _k in 4:
		rng.next()
		rng.next()

	# 9. two barrels and one crate
	rng.next()
	rng.next()
	rng.next()

	# 10. the keep banner
	_cloth_panel(rng, 4, 6, 0.7)

	# 11. the eight-slot skirt around the round stump (skips on rng() < .3)
	for _k in 8:
		rng.range(0.2, 1.3)
		var skip: bool = rng.next() < 0.3
		if skip:
			continue
		rng.next()                                  # mc() colour of the box

	# 12. beacon tower shaft bands: six `mc()` colours
	for _c in 6:
		rng.next()

	# 13. eight merlons, index 1 skipped: `mas(..., null, ...)` -> mc()
	for _k in 8:
		if _k == 1:
			continue
		rng.next()

	# 14. banner on the tower (rag defaults to .4)
	_cloth_panel(rng, 4, 6, 0.4)


## RNG-only pass of `buildCave` (reference `src/32-props.js:301-319`).
## The cave is pushed as a struct (no `put` record); it still spends board-rng
## draws on rock colours, the stalactite cones, the frost icicle row and two
## `PROP.bones` piles.
static func cave_pass(rng: CxRng, bio_key: String) -> void:
	for _s in 2:                       # five boulders per side
		for _k in 5:
			rng.next()                 # rk(): mixC(stoneD, stone, rng() * .7)
	for _k in 3:                       # three cap rocks
		rng.next()
	for _k in 4:                       # four slabs marching into the hill
		rng.range(-0.6, 0.6)           # z jitter
		rng.next()                     # rock colour
	for _k in 6:                       # stalactites
		rng.next()                     # radius jitter
		rng.next()                     # length jitter
		rng.next()                     # x jitter
	if bio_key == "frost":             # icicle row, 15 columns
		for _k in 15:
			rng.range(0.2, 0.75)       # height
			rng.next()                 # radius jitter
	bones_pass(rng, 6)
	bones_pass(rng, 5)


## `PROP.bones` (reference `src/32-props.js:83-86`): six draws per bone plus the
## skull tail.
static func bones_pass(rng: CxRng, n: int) -> void:
	for _k in n:
		rng.next()                     # angle
		rng.range(0.2, 0.45)           # length
		rng.range(-0.4, 0.4)           # x
		rng.range(-0.4, 0.4)           # z
		rng.next()                     # y of the far end
		rng.next()                     # bone colour
	if rng.next() < 0.7:
		rng.range(-0.2, 0.2)
		rng.range(-0.2, 0.2)
		rng.next()


static func _wall_run(rng: CxRng, hs: Array) -> void:
	for _k in hs.size():
		var h: float = hs[_k]
		if (_k & 1) == 0:
			rng.next()                              # `k & 1 ? st : mc()`
		if h > 2.4:
			rng.next()                              # two merlon boxes use no colour? -> see note
			rng.next()
		else:
			for _j in 3:                            # shattered crenellation
				var skip: bool = rng.next() >= 0.7
				if skip:
					continue
				rng.range(0.3, 0.55)
				rng.range(0.2, 0.6)
				rng.range(-0.4, 0.4)
				rng.next()                          # block colour
		if h < 1.6:
			for _j in 3:                            # rubble at the wall foot
				rng.range(0.2, 0.42)
				rng.range(-0.7, 0.7)
				rng.range(-0.2, 0.9)
				rng.next()                          # rock colour


static func _cloth_panel(rng: CxRng, nx: int, ny: int, rag: float) -> void:
	for j in ny:
		for i in nx:
			if j >= ny - 2 and rng.next() < rag:
				continue
			if j == ny - 1 and (i & 1) == 1:
				continue
			rng.next()                              # `mulC(..., .78 + .3 * rng())`

# ---------------------------------------------------------------------------
# Geometry pass: the keep (wall + gate + turrets) and the beacon tower, ported
# from ~/AIProjects/WarDefender/src/32-props.js:240-300.  Consumes the shared
# RNG in exactly the same order as `rng_pass()` above, so the two can be
# swapped without shifting the stream that scatterProps depends on.
# ---------------------------------------------------------------------------
const L_ROCK := 1
const L_MASON := 2
const L_WOOD := 3
const L_METAL := 5
const L_SLATE := 6
const L_PLAIN := 8

static func _mas(S: CxSoup, rng: CxRng, w: float, h: float, d: float, x: float, y: float, z: float,
		c: Variant, o: Dictionary = {}) -> void:
	var col: Color
	if c == null:
		col = CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stoneL, rng.next() * 0.8 + 0.1)
	else:
		col = c
	var oo := o.duplicate()
	if not oo.has("l"):
		oo["l"] = L_MASON
	S.box(w, h, d, x, y, z, col, oo)

static var struct_dark := 0.0   # E168 probe: local albedo knock-down on the keep patch
static var struct_dark_r := 7.0

static func build(f: CxField) -> void:
	var rng := f.rng
	var kx := f.kx
	var ky := f.keep_y
	var oz := -12.35
	var TG := CxSoup.new()
	var TT := CxSoup.new()
	f.fires = []
	var st: Color = CxUtil.COL.stone
	var sdk: Color = CxUtil.COL.stoneD
	var sl: Color = CxUtil.COL.stoneL
	_mas(TG, rng, 10.6, 0.5, 6.0, 0.0, -0.2, -2.9, sdk)
	for k in 9:
		_mas(TG, rng, 1.1, 0.16, 0.55, -4.4 + float(k) * 1.1, 0.1, 0.25, null)
	# --- tower(x, z, w, h, broken) ---
	var tx := 2.3
	var tz := -0.75
	var tw := 1.95
	var th := 3.9
	_mas(TG, rng, tw + 0.34, 0.6, tw + 0.34, tx, 0.3, tz, sdk)
	_mas(TG, rng, tw, th, tw, tx, th / 2.0, tz, st, {"jit": 0.03})
	for c in 4:
		_mas(TG, rng, tw + 0.04, 0.22, tw + 0.04, tx, 0.9 + float(c) * (th - 1.2) / 3.2, tz, null)
	_mas(TG, rng, tw + 0.36, 0.3, tw + 0.36, tx, th + 0.12, tz, sl)
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dz == 0:
				continue
			if rng.next() < 0.55:
				continue
			_mas(TG, rng, 0.42, rng.range(0.2, 0.5), 0.42, tx + float(dx) * (tw / 2.0 - 0.05), th + 0.5, tz + float(dz) * (tw / 2.0 - 0.05), null)
	TG.box(0.14, 0.8, 0.1, tx, th * 0.62, tz + tw / 2.0 + 0.01, CxUtil.COL.black, {"jit": 0.0})
	TG.box(0.1, 0.8, 0.14, tx + tw / 2.0 + 0.01, th * 0.5, tz, CxUtil.COL.black, {"jit": 0.0})
	for k in 3:
		TG.rock(rng.range(0.22, 0.4), tx + rng.range(-1.2, 1.4), 0.15, tz + rng.range(0.9, 1.6),
			CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stoneL, rng.next() * 0.8 + 0.1))
	_mas(TG, rng, 2.7, 1.25, 1.3, 0.0, 3.2, -0.75, st)
	for k in 9:
		var a := PI * float(k) / 8.0
		_mas(TG, rng, 0.4, 0.3, 1.4, cos(a) * 1.12, 1.5 + sin(a) * 1.12, -0.75, sl, {"r": Vector3(0.0, 0.0, a - PI / 2.0)})
	for s_ in [-1.0, 1.0]:
		_mas(TG, rng, 0.5, 0.9, 1.3, s_ * 1.12, 2.3, -0.75, st)
		_mas(TG, rng, 0.3, 1.5, 1.34, s_ * 1.2, 0.75, -0.75, sl)
	TG.box(2.2, 2.7, 0.2, 0.0, 1.35, -1.3, CxUtil.COL.black, {"jit": 0.0})
	TG.box(2.2, 0.2, 1.2, 0.0, 2.75, -0.8, CxUtil.COL.black, {"jit": 0.0})
	for bx in [-0.8, -0.4, 0.0, 0.4, 0.8]:
		TG.box(0.07, 0.95, 0.07, bx, 2.15, -0.3, CxUtil.COL.iron, {"l": L_METAL})
		TG.cone(0.06, 0.16, bx, 1.6, -0.3, CxUtil.COL.iron, {"n": 4, "l": L_METAL, "r": Vector3(PI, 0.0, 0.0)})
	for by in [1.95, 2.4]:
		TG.box(2.0, 0.07, 0.07, 0.0, by, -0.3, CxUtil.COL.iron, {"l": L_METAL})
	for bx in [-1.02, -0.34, 0.34, 1.02]:
		_mas(TG, rng, 0.42, 0.44, 0.42, bx, 4.05, -0.3, null)
	_mas(TG, rng, 2.9, 0.2, 1.5, 0.0, 3.9, -0.75, sl)
	# --- run(x0, dir, heights) ---
	var runs: Array = [[-3.3, -1.0, [3.1, 3.1, 2.3, 1.3, 0.6]], [3.3, 1.0, [3.0, 2.0, 1.1]]]
	for rr in runs:
		var x0: float = rr[0]
		var dir: float = rr[1]
		var hs: Array = rr[2]
		for k in hs.size():
			var h: float = hs[k]
			var x := x0 + dir * (float(k) + 0.5) * 1.35
			if (k & 1) != 0:
				_mas(TG, rng, 1.35, h, 0.95, x, h / 2.0, -0.95, st)
			else:
				_mas(TG, rng, 1.35, h, 0.95, x, h / 2.0, -0.95, null)
			if h > 2.4:
				_mas(TG, rng, 1.45, 0.2, 1.1, x, h + 0.1, -0.95, sl)
				for dx in [-0.4, 0.4]:
					_mas(TG, rng, 0.4, 0.42, 0.3, x + dx, h + 0.4, -0.55, null)
			else:
				for j in 3:
					if rng.next() < 0.7:
						_mas(TG, rng, rng.range(0.3, 0.55), rng.range(0.2, 0.6), 0.9, x + rng.range(-0.4, 0.4), h + 0.15, -0.95, null)
			if h < 1.6:
				for j in 3:
					TG.rock(rng.range(0.2, 0.42), x + rng.range(-0.7, 0.7), 0.12, rng.range(-0.2, 0.9) - 0.5,
						CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stoneL, rng.next() * 0.8 + 0.1))
	var back: Array = [3.4, 2.4, 3.6, 1.6, 2.8]
	for k in 5:
		var h2: float = back[k]
		var x2 := -4.7 + float(k) * 1.3
		_mas(TG, rng, 1.3, h2, 0.7, x2, h2 / 2.0, -5.3, null)
		if h2 > 3.0:
			TG.box(0.36, 1.0, 0.74, x2, h2 * 0.62, -5.3, CxUtil.COL.black, {"jit": 0.0})
	_mas(TG, rng, 0.7, 2.6, 3.4, -5.0, 1.3, -3.4, null)
	_mas(TG, rng, 0.7, 1.2, 1.0, -5.0, 0.6, -1.5, null)
	for k in 4:
		TG.seg(Vector3(-4.6, 2.5 - float(k) * 0.12, -4.9 + float(k) * 0.7),
			Vector3(-1.6 + rng.next() * 0.8, 1.2 + rng.next(), -4.6 + float(k) * 0.7),
			0.08, 0.07, CxUtil.COL.woodD, {"l": L_WOOD, "n": 4})
	CxProps.barrel(TG, -3.6, 0.05, -2.2, 1.1, rng)
	CxProps.barrel(TG, -3.1, 0.05, -2.6, 1.0, rng)
	CxProps.crate(TG, -3.9, 0.05, -3.2, 0.55, rng, 0.4)
	CxProps.cloth_panel(TG, {"x0": 1.85, "x1": 2.75, "yTop": 3.2, "len": 1.6, "z": 0.25,
		"col": CxUtil.COL.clothR, "col2": CxUtil.mul_c(CxUtil.COL.gold, 0.6), "rng": rng, "sway": 0.5, "rag": 0.7})
	for s_ in [-1.0, 1.0]:
		TG.seg(Vector3(s_ * 1.32, 1.9, -0.08), Vector3(s_ * 1.32, 2.1, 0.32), 0.035, 0.03,
			CxUtil.COL.iron, {"l": L_METAL, "n": 4})
		TG.cyl(0.09, 0.14, s_ * 1.32, 2.14, 0.34, CxUtil.COL.iron, {"n": 6, "l": L_METAL, "rt": 1.4})
	TG.cyl(1.5, 2.4, 2.4, 1.2, -4.2, sdk, {"n": 8, "l": L_MASON, "rt": 0.92})
	for k in 8:
		var a2 := (float(k) + 0.5) / 8.0 * TAU
		var h3 := rng.range(0.2, 1.3)
		if rng.next() < 0.3:
			continue
		_mas(TG, rng, 0.9, h3, 0.4, 2.4 + cos(a2) * 1.2, 2.4 + h3 / 2.0, -4.2 + sin(a2) * 1.2, null,
			{"r": Vector3(0.0, -a2 + PI / 2.0, 0.0)})
	# --- beacon tower ---
	var bx := -2.6
	var bz := -0.95
	var bh := 7.3
	TT.cyl(1.9, 1.3, bx, 0.65, bz, sdk, {"n": 8, "l": L_MASON, "rt": 0.84})
	TT.cyl(1.52, bh, bx, bh / 2.0, bz, st, {"n": 8, "l": L_MASON, "rt": 0.9, "jit": 0.03})
	for c in 6:
		var c6 := CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stoneL, rng.next() * 0.8 + 0.1)
		TT.cyl(1.54 - float(c) * 0.027, 0.2, bx, 1.7 + float(c) * 1.0, bz, c6, {"n": 8, "l": L_MASON})
	TT.cyl(1.42, 0.55, bx, bh - 0.15, bz, sl, {"n": 8, "l": L_MASON, "rt": 1.26})
	TT.cyl(1.82, 0.22, bx, bh + 0.22, bz, st, {"n": 8, "l": L_MASON})
	for k in 8:
		var a3 := (float(k) + 0.5) / 8.0 * TAU
		if k == 1:
			continue
		_mas(TT, rng, 0.6, 0.5, 0.32, bx + cos(a3) * 1.6, bh + 0.58, bz + sin(a3) * 1.6, null,
			{"r": Vector3(0.0, -a3 + PI / 2.0, 0.0)})
	for k in 4:
		var a4 := float(k) / 4.0 * TAU + 0.4
		TT.box(0.12, 0.9, 0.12, bx + cos(a4) * 1.45, bh * (0.4 + float(k & 1) * 0.22), bz + sin(a4) * 1.45,
			CxUtil.COL.black, {"jit": 0.0, "r": Vector3(0.0, -a4, 0.0)})
	for k in 5:
		var a5 := float(k) / 5.0 * TAU + 0.2
		TT.seg(Vector3(bx + cos(a5) * 1.4, bh - 0.55, bz + sin(a5) * 1.4),
			Vector3(bx + cos(a5) * 2.2, bh - 0.4, bz + sin(a5) * 2.2), 0.07, 0.06, CxUtil.COL.woodD, {"l": L_WOOD, "n": 4})
	TT.cyl(0.6, 0.55, bx, bh + 0.6, bz, sdk, {"n": 8, "l": L_MASON})
	TT.cyl(0.72, 0.4, bx, bh + 1.06, bz, CxUtil.COL.iron, {"n": 8, "l": L_METAL, "rt": 1.4, "rough": 0.7})
	for k in 4:
		var a6 := float(k) / 4.0 * TAU + 0.5
		TT.seg(Vector3(bx + cos(a6) * 0.72, bh + 0.35, bz + sin(a6) * 0.72),
			Vector3(bx + cos(a6) * 0.96, bh + 1.22, bz + sin(a6) * 0.96), 0.04, 0.04, CxUtil.COL.iron, {"l": L_METAL, "n": 4})
	TT.cyl(0.9, 0.1, bx, bh + 1.24, bz, CxUtil.COL.ember, {"n": 8, "emis": 0.5, "jit": 0.0})
	for k in 4:
		var a7 := float(k) * 1.3
		TT.seg(Vector3(bx + cos(a7) * 0.7, bh + 1.28, bz + sin(a7) * 0.7),
			Vector3(bx - cos(a7) * 0.6, bh + 1.48, bz - sin(a7) * 0.6), 0.1, 0.09,
			CxUtil.mul_c(CxUtil.COL.bark, 0.7), {"l": L_WOOD, "n": 5, "emis": 0.05})
	CxProps.cloth_panel(TT, {"x0": bx - 0.45, "x1": bx + 0.45, "yTop": 5.2, "len": 2.3, "z": bz + 1.5,
		"col": CxUtil.COL.clothR, "col2": CxUtil.mul_c(CxUtil.COL.gold, 0.6), "rng": rng, "sway": 0.45})
	f.keep_dbg = {"verts": TG.verts(), "tt": TT.verts(), "kx": kx, "ky": ky, "oz": oz}
	# E164: reference mkPiece() marks keep/beaconTower castShadow=false, while props
	# (living inside chunk soups) do cast -> structures go to their own soup.
	f.struct_soup.merge(TG, {"p": Vector3(kx, ky, oz), "ao": Vector3(0.0, 0.9, 0.7)})
	f.struct_soup.merge(TT, {"p": Vector3(kx, ky, oz), "ao": Vector3(0.0, 1.4, 0.65)})
	if CxKeep.struct_dark > 0.0:
		f.struct_soup.dark_radial(kx + 1.0, oz - 1.0, CxKeep.struct_dark_r, CxKeep.struct_dark)
	f.beacon = Vector3(kx + bx, ky + bh + 1.45, oz + bz)
	# fire positions: the two gate sconces and the beacon bowl (ref B.fires)
	f.fires.append(Vector4(kx - 1.32, ky + 2.3, oz + 0.34, 0.42))
	f.fires.append(Vector4(kx + 1.32, ky + 2.3, oz + 0.34, 0.42))
	f.fires.append(Vector4(kx + bx, ky + bh + 1.2, oz + bz, 1.15))
	f.gate = Vector3(kx, ky, -11.4)

## src/32-props.js:301 -- the cave mouth: boulders in two wings, a stacked
## lintel, a dark interior box, knee-deep ice in frost, plus two bone piles.
static func build_cave(f: CxField) -> void:
	var rng := f.rng
	var zc := f.zc
	var T := CxSoup.new()
	var D := CxSoup.new()
	var i0 := 0
	for i in f.n:
		if f.px[i] >= -14.6:
			i0 = i
			break
	var y0 := f.py[i0]
	var ox := -14.5
	var rk := func(r: float, x: float, y: float, z: float, o: Dictionary = {}) -> void:
		T.rock(r, x, y, z, CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stone, rng.next() * 0.7), o)
	for sside in [-1, 1]:
		rk.call(1.3, 0.1, 0.65, float(sside) * 2.45)
		rk.call(1.1, 0.2, 1.9, float(sside) * 2.3)
		rk.call(0.95, 0.2, 2.95, float(sside) * 1.95)
		rk.call(0.62, 1.0, 0.3, float(sside) * 2.15)
		rk.call(0.45, 1.5, 0.2, float(sside) * 1.95)
	rk.call(1.35, 0.15, 3.65, 0.0, {"sq": 0.55})
	rk.call(1.05, 0.25, 3.55, -1.05, {"sq": 0.6})
	rk.call(1.05, 0.25, 3.55, 1.05, {"sq": 0.6})
	for k in 4:
		rk.call(2.3, -1.2 - float(k) * 0.85, 4.3 + float(k) * 0.3, rng.range(-0.6, 0.6), {"sq": 0.58})
	for zz in [-1.25, -0.75, -0.2, 0.35, 0.9, 1.3]:
		T.cone(0.15 + rng.next() * 0.06, 0.45 + rng.next() * 0.5, 0.3 + rng.next() * 0.2, 2.85, float(zz),
			CxUtil.mul_c(CxUtil.COL.stoneL, 0.9), {"n": 5, "l": L_ROCK, "r": Vector3(PI, 0, 0)})
	if String(f.bio.get("key", "")) == "frost":
		var zf := -1.4
		while zf <= 1.41:
			var hh := rng.range(0.2, 0.75)
			T.cone(0.045 + 0.03 * rng.next(), hh, 0.62 + rng.next() * 0.1, 2.9 - hh * 0.5, zf,
				CxUtil.COL.ice, {"n": 5, "r": Vector3(PI, 0, 0), "rough": 0.14, "emis": 0.012})
			zf += 0.2
	T.box(3.8, 0.2, 3.7, -1.9, 3.05, 0.0, CxUtil.COL.black, {"jit": 0.0})
	T.box(0.2, 3.4, 3.7, -3.45, 1.5, 0.0, CxUtil.COL.black, {"jit": 0.0})
	for sside in [-1, 1]:
		T.box(3.8, 3.2, 0.2, -1.9, 1.5, float(sside) * 1.82, CxUtil.mul_c(CxUtil.COL.stoneD, 0.25),
			{"l": L_ROCK, "jit": 0.0})
	for sside in [-1, 1]:
		T.seg(Vector3(1.7, 0.0, float(sside) * 2.5), Vector3(1.78, 1.6, float(sside) * 2.55), 0.055, 0.035,
			CxUtil.COL.woodD, {"l": L_WOOD})
		CxProps.skull(T, 1.78, 1.72, float(sside) * 2.55, 0.17, float(sside) * 0.5 + 1.2)
	var bn := CxSoup.new()
	CxProps.bones(bn, rng, 6)
	T.merge(bn, {"p": Vector3(2.2, 0.02, 2.2)})
	var bn2 := CxSoup.new()
	CxProps.bones(bn2, rng, 5)
	T.merge(bn2, {"p": Vector3(2.6, 0.02, -2.3)})
	for xx in [-0.35, -0.95, -1.55, -2.2, -2.85]:
		D.quad(Vector3(float(xx), 0.0, 1.8), Vector3(float(xx), 0.0, -1.8),
			Vector3(float(xx), 3.0, -1.8), Vector3(float(xx), 3.0, 1.8),
			Color(1.0, 1.0, 1.0), L_PLAIN, 1.0)
	T.merge(D, {"p": Vector3(ox, y0, zc)})
	f.world_soup.merge(T, {"p": Vector3(ox, y0, zc)})
	f.cave = Vector3(ox, y0, zc)

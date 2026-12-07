class_name CxTerrain
extends RefCounted
## Terrain surface of the reference board: the jittered cell grid plus the
## cliff walls around the cut edge.  Ported from ~/AIProjects/WarDefender/src/
## 31-terrain.js:143-205 ("tcol", "facing", "strataCol", "wallColumn" and the
## grid loop).  No RNG is consumed here: every term is hash noise (h2/vnoise/
## fbm/pnoise2), which is why this geometry can be added without disturbing the
## already-aligned RNG stream.

const L_DIRT := 0
const L_ROCK := 1
const L_COBBLE := 4
const L_PLAIN := 8
## global multiplier for the baked warm halo (E60); 0 disables it.
static var warm_gain := 6.0
static var pool_r := 2.4
static var pool_exp := 2.0
static var pool_bm := 0.0
static var pool_warm := 0.0     # E172: warm pool along the road in front of the gate
static var gate_warm := 0.0     # E159: second halo lobe at the gate (0 = off)
static var gate_r := 5.5
## E73: radius of the beacon glow pool baked into vertex data.
static var halo_r := 8.5
## how strongly the beacon's warmth is baked into structure ALBEDO (E62)
static var albedo_warm := 2.5
## per-fire / per-env-light halo weights; 0 by default because E65 measured them
## as neutral-to-negative (frost +0.001 dB, ember -0.032 dB).
static var fire_warm := 0.0
static var env_warm := 0.0
const BH_C := 18.0
const CELL_C := 0.5
const ROAD_HALF_C := 1.25

# Per-triangle scratch (the reference reuses _sa/_sb/_sn for the same reason).
static func _normal(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	return (b - a).cross(c - a).normalized()

## E151: the terrain normal must come from the height field, not from the
## triangulation.  Measured on frost f1: at (-3.36, -18.63) the field is flat
## (grad 0.03, ny 1.000) while the face normal read n.y = 0.306 -> the plateau
## was shaded like a 72-degree slope and the snow cover term collapsed to 0.38.
static func _normal_at(f: CxField, x: float, z: float) -> Vector3:
	var e := 0.5
	var hx: float = f.height_at(x + e, z) - f.height_at(x - e, z)
	var hz: float = f.height_at(x, z + e) - f.height_at(x, z - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()

## src/31-terrain.js:143 -- one triangle's [colour, layer, rough, emis].
static func tcol(f: CxField, x: float, z: float, ny: float, cl: float) -> Array:
	var sd := f.sd
	var n1 := CxUtil.fbm(x * 0.3 + float(sd), z * 0.3, 3, 2)
	var n2 := CxUtil.h2(int(floor(x * 2.0 + 99.0)), int(floor(z * 2.0 + 99.0)), sd + 2)
	var glow_on := int(f.bio.get("bankGlow", 0)) != 0
	var rock := cl > 0.5 or ny < 0.8
	if rock:
		var c := CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stone, n1 * 0.9 + 0.1)
		if ny > 0.93 and n1 > 0.5:
			c = CxUtil.mix_c(c, CxUtil.COL.grassD, 0.4)
		return [CxUtil.mul_c(c, 0.82 + 0.32 * n2), L_ROCK, 0.96, 0.0]
	var ds := f.df_at(f.d_str, x, z)
	for q in f.ponds:
		ds = minf(ds, maxf(0.0, f.pond_d(q, x, z) - float(q["r"])) + 0.55)
	var glow := CxUtil.smooth(3.0, 1.1, ds) if glow_on else 0.0
	if ds < 1.25:
		var base := CxUtil.mul_c(CxUtil.mix_c(CxUtil.COL.mud, CxUtil.COL.earthD, n1), 0.6 + 0.25 * n2)
		return [CxUtil.mix_c(base, Color(0.42, 0.09, 0.02), glow * 0.16), L_DIRT, 0.9 if glow > 0.0 else 0.5, glow * 0.012]
	var c2 := CxUtil.mix_c(CxUtil.COL.earth, CxUtil.COL.grass, CxUtil.smooth(0.4, 0.62, n1))
	c2 = CxUtil.mix_c(c2, CxUtil.COL.earthD, CxUtil.smooth(2.4, 0.5, f.df_at(f.d_road, x, z) - ROAD_HALF_C) * 0.55)
	return [CxUtil.mix_c(CxUtil.mul_c(c2, 0.84 + 0.3 * n2), Color(0.42, 0.09, 0.02), glow * 0.1), L_DIRT, 0.97, glow * 0.007]

## src/31-terrain.js:157 -- pick the winding whose normal faces the given offset.
static func facing(S: CxSoup, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ox: float, oz: float,
		col: Color, layer: int, rough: float, o: Dictionary) -> void:
	var n := (b - a).cross(c - a)
	var em := float(o.get("emis", 0.0))
	if n.x * ox + n.z * oz + n.y * 1e-3 >= 0.0:
		S.quad(a, b, c, d, col, layer, rough, 0.0, em)
	else:
		S.quad(a, d, c, b, col, layer, rough, 0.0, em)

static func strata_col(f: CxField, k: int) -> Color:
	if k == 0:
		return CxUtil.mul_c(CxUtil.COL.earthD, 1.1)
	var arr: Array = f.bio.get("strata", [0x4c505c])
	var idx := (k * 3 + int(CxUtil.h2(k, 7, f.sd + 40) * 3.0)) % arr.size()
	var c := CxUtil.c_hex(int(arr[idx]))
	return CxUtil.mul_c(c, 0.8 + 0.35 * CxUtil.h2(k, 3, f.sd + 41))

## src/31-terrain.js:186 -- one cliff column: the cut side of the board.
static func wall_column(S: CxSoup, f: CxField, ax: float, az: float, ay: float, bx: float, bz: float, by: float,
		ox: float, oz: float, outer: bool, t0: float, t1: float, lv: PackedFloat64Array) -> void:
	var sd := f.sd
	if not outer:
		facing(S, Vector3(ax, ay, az), Vector3(ax, -4.6, az), Vector3(bx, -4.6, bz), Vector3(bx, by, bz),
			ox, oz, CxUtil.mul_c(CxUtil.COL.stoneD, 0.7), L_ROCK, 1.0, {})
		return
	var vein_on := int(f.bio.get("vein", 0)) != 0
	var bot_a := -5.0 - 2.2 * CxUtil.fbm(t0 * 0.45, 1.7, sd + 43, 2) - (1.3 if CxUtil.h2(int(floor(t0 * 2.0)), 5, sd + 44) > 0.8 else 0.0)
	var bot_b := -5.0 - 2.2 * CxUtil.fbm(t1 * 0.45, 1.7, sd + 43, 2) - (1.3 if CxUtil.h2(int(floor(t1 * 2.0)), 5, sd + 44) > 0.8 else 0.0)
	var yA := ay
	var yB := by
	var inA := 0.0
	var inB := 0.0
	var lvl := minf(ay, by) - 0.32
	var j := 0
	while lv[j] > lvl - 0.3:
		j += 1
	for step in 34:
		var wob := 0.2 if step > 0 else 0.0
		var loA: float = maxf(lvl + wob * (CxUtil.vnoise(t0 * 1.3, float(j), sd + 46) - 0.5), bot_a)
		var loB: float = maxf(lvl + wob * (CxUtil.vnoise(t1 * 1.3, float(j), sd + 46) - 0.5), bot_b)
		var vk := 0.0
		if vein_on and step > 0 and (j % 6) == 2:
			vk = CxUtil.smooth(0.5, 0.68, CxUtil.vnoise(t0 * 0.35, float(j) * 1.7, sd + 48))
		var vein := vk > 0.01
		var col := CxUtil.mix_c(strata_col(f, j + 3), Color(0.5, 0.11, 0.02), vk) if vein else strata_col(f, 0 if step == 0 else j + 3)
		var a1 := Vector3(ax - ox * inA, yA, az - oz * inA)
		var a2 := Vector3(ax - ox * inA, loA, az - oz * inA)
		var b2 := Vector3(bx - ox * inB, loB, bz - oz * inB)
		var b1 := Vector3(bx - ox * inB, yB, bz - oz * inB)
		var emis := (0.008 + 0.075 * vk) if vein else (0.03 * CxUtil.smooth(-7.5, -1.0, (loA + yA) * 0.5) + 0.008)
		if yA - loA > 0.01 or yB - loB > 0.01:
			facing(S, a1, a2, b2, b1, ox, oz, col, L_DIRT if step == 0 else L_ROCK, 0.97, {"emis": emis})
		if lvl <= bot_a and lvl <= bot_b:
			break
		var nl: float = lv[j]
		j += 1
		var nA := _inset(f, nl + 0.4, j, t0)
		var nB := _inset(f, nl + 0.4, j, t1)
		var l1 := Vector3(ax - ox * nA, loA, az - oz * nA)
		var l2 := Vector3(bx - ox * nB, loB, bz - oz * nB)
		S.quad(a2, l1, l2, b2, CxUtil.mul_c(col, 1.3), L_ROCK, 0.97, 0.0, emis)
		S.quad(a2, b2, l2, l1, CxUtil.mul_c(col, 0.45), L_ROCK, 0.97, 0.0, 0.0)
		yA = loA
		yB = loB
		inA = nA
		inB = nB
		lvl = nl


## src/31-terrain.js:213 -- the cobbled road ribbon: nine lateral offsets per
## path row, rut and mud blending, and an earth shoulder outside +-1.3.
const ROAD_OFF := [-1.62, -1.25, -0.85, -0.45, 0.0, 0.45, 0.85, 1.25, 1.62]

static func _road_vert(f: CxField, i: int, k: int, ext: float) -> Array:
	var off: float = ROAD_OFF[k]
	var s_ := float(i) * 0.3
	var wj := 1.0
	if absf(off) > 1.3:
		wj = 1.0 + (CxUtil.fbm(s_ * 0.5, float(k), f.sd + 20, 2) - 0.5) * 0.28
	var ii := clampi(i, 0, f.n - 1)
	var x := f.px[ii] + f.tx[ii] * ext - f.tz[ii] * off * wj
	var z := f.pz[ii] + f.tz[ii] * ext + f.tx[ii] * off * wj
	var on_bridge := absf(float(i - f.ci0)) * 0.3 < 3.0
	var y := f.py[ii] + 0.035 * (1.0 - (off / 1.25) * (off / 1.25))
	var nz := CxUtil.fbm(x * 0.45, z * 0.45, f.sd + 21, 2)
	var c := CxUtil.mul_c(CxUtil.COL.road, 0.78 + 0.42 * nz)
	var rough := 0.6
	var rut := 0.0
	if absf(absf(off) - 0.62) < 0.3:
		rut = CxUtil.smooth(0.38, 0.62, CxUtil.fbm(s_ * 0.22, 3.0 if off > 0.0 else 9.0, f.sd + 23, 2))
	c = CxUtil.mix_c(c, CxUtil.COL.roadD, rut * 0.75)
	y -= rut * 0.025
	var mud := 0.0 if on_bridge else CxUtil.smooth(0.57, 0.7, CxUtil.fbm(x * 0.3 + 7.0, z * 0.3, f.sd + 25, 2))
	c = CxUtil.mix_c(c, CxUtil.COL.mud, mud * 0.85)
	rough = lerpf(rough, 0.3, mud) - rut * 0.12
	if absf(off) > 1.3:
		c = CxUtil.mix_c(c, CxUtil.COL.earth, 0.8)
		rough = 0.95
		y = (f.py[ii] - 0.04) if on_bridge else (f.height_at(x, z) + 0.012)
	return [x, y, z, c, rough]

static func road(S: CxSoup, f: CxField) -> void:
	var n := f.n
	var rows: Array = []
	var i := 0
	while i < n:
		rows.append(i)
		i += 2
	if int(rows[rows.size() - 1]) != n - 1:
		rows.append(n - 1)
	var rv: Array = []
	for r in rows:
		var row: Array = []
		for k in ROAD_OFF.size():
			row.append(_road_vert(f, int(r), k, 0.0))
		rv.append(row)
	var tail: Array = []
	for k in ROAD_OFF.size():
		tail.append(_road_vert(f, n - 1, k, 1.3))
	rv.append(tail)
	for r in rv.size() - 1:
		for k in ROAD_OFF.size() - 1:
			var a: Array = rv[r][k]
			var b: Array = rv[r][k + 1]
			var c: Array = rv[r + 1][k + 1]
			var d: Array = rv[r + 1][k]
			for v in [a, b, c, a, c, d]:
				var vv: Array = v
				var col: Color = vv[3]
				S.v(vv[0], vv[1], vv[2], 0.0, 1.0, 0.0, col.r, col.g, col.b,
					float(vv[0]) * 0.25, float(vv[2]) * 0.25, L_COBBLE, vv[4], 0.0, 0.0)

static func _inset_base(y: float, k: int) -> float:
	var odd := float(k & 1)
	if y > -0.5:
		return -odd * 0.1
	var v := -(minf(1.0, (-0.5 - y) * 0.2) + odd * 0.16)
	if y < -4.0:
		v += (-4.0 - y) * 0.6
	return v

static func _inset(f: CxField, y: float, k: int, t: float) -> float:
	return _inset_base(y, k) + (CxUtil.vnoise(t * 0.8, float(k) * 3.1, f.sd + 45) - 0.5) * 0.14

## Builds the whole board surface (grid + cliff walls) into one soup.
## `lv` is the reference's strata level table; call `levels()` to make it.
static func levels(f: CxField) -> PackedFloat64Array:
	var lv := PackedFloat64Array()
	var y := 13.0
	var i := 0
	while y > -11.0:
		lv.append(y)
		y -= 0.5 + 0.95 * CxUtil.h2(i, 9, f.sd + 47)
		i += 1
	lv.append(-99.0)
	return lv

static var grad_strength := 0.0
static var grad_radius := 26.0

static func build(f: CxField) -> CxSoup:
	var S := CxSoup.new()
	var nv := f.nv
	var lv := levels(f)
	# --- cells -------------------------------------------------------------
	for j in nv - 1:
		for i in nv - 1:
			var oa := j * nv + i
			var o1 := oa + 1
			var o2 := oa + nv
			var o3 := oa + nv + 1
			var a := Vector3(f.vx[oa], f.vyt[oa], f.vz[oa])
			var b := Vector3(f.vx[o1], f.vyt[o1], f.vz[o1])
			var c := Vector3(f.vx[o3], f.vyt[o3], f.vz[o3])
			var d := Vector3(f.vx[o2], f.vyt[o2], f.vz[o2])
			var cl: float = maxf(maxf(f.vc[oa], f.vc[o1]), maxf(f.vc[o2], f.vc[o3]))
			var tris: Array = [[a, d, c], [a, c, b]] if ((i + j) & 1) != 0 else [[a, d, b], [b, d, c]]
			for t in tris:
				var p0: Vector3 = t[0]
				var p1: Vector3 = t[1]
				var p2: Vector3 = t[2]
				var n := _normal(p0, p1, p2)
				var m := tcol(f, (p0.x + p1.x + p2.x) / 3.0, (p0.z + p1.z + p2.z) / 3.0, n.y, cl)
				S.tri(p0, p1, p2, m[0], int(m[1]), float(m[2]), 0.0, float(m[3]))
	# --- cliff walls around the cut edge -----------------------------------
	var e := 0
	for side in 4:
		var count := nv - 1
		for k in count:
			var i0 := 0
			var j0 := 0
			match side:
				0:
					i0 = k
					j0 = 0
				1:
					i0 = k
					j0 = nv - 1
				2:
					i0 = 0
					j0 = k
				3:
					i0 = nv - 1
					j0 = k
			var oa := j0 * nv + i0
			var ob := oa + (1 if (side == 0 or side == 1) else nv)
			var ax := f.vx[oa]
			var az := f.vz[oa]
			var ay := f.vyt[oa]
			var bx := f.vx[ob]
			var bz := f.vz[ob]
			var by := f.vyt[ob]
			var ox := 0.0
			var oz := 0.0
			match side:
				0:
					oz = -1.0
				1:
					oz = 1.0
				2:
					ox = -1.0
				3:
					ox = 1.0
			var t0: float = float(e) * CELL_C
			var t1: float = float(e + 1) * CELL_C
			e += 1
			wall_column(S, f, ax, az, ay, bx, bz, by, ox, oz, true, t0, t1, lv)
	road(S, f)
	if grad_strength > 0.0 and f.beacon is Vector3:
		S.tint_radial(f.beacon.x, f.beacon.z, grad_radius, grad_strength, Color(1.0, 0.74, 0.5))

	# E60: the reference lights its beacon/lava with point lights; those are inert
	# on this pipeline (E56-E58), so the halo is painted per vertex instead.
	var hg := CxTerrain.warm_gain
	if hg > 0.0:
		var key := String(f.bio.get("key", "ashen"))
		var bm := 1.0
		if key == "frost":
			bm = 1.35
		elif key == "ashen":
			bm = CxTerrain.pool_bm
		elif key == "fen":
			bm = 0.0
		elif key == "ember":
			bm = 0.15
		elif key == "dunes":
			bm = 0.7
		S.warm_radial(f.beacon.x, f.beacon.z, CxTerrain.halo_r, 0.85 * hg * bm, Color(1.0, 0.56, 0.30))
		if CxTerrain.pool_warm > 0.0:
			# E174: collect the gate-area vertices ONCE, then loop only over those —
			# the naive "every path point x every vertex" version was O(n^2) and made a
			# single render take >10 minutes.
			var centres: Array[Vector2] = []
			var step: int = maxi(1, int(f.px.size() / 260))
			var ci := 0
			while ci < f.px.size():
				var qx: float = f.px[ci]
				var qz: float = f.pz[ci]
				if qz > -13.5 and qz < -4.0 and absf(qx) < 9.0:
					centres.append(Vector2(qx, qz))
				ci += step
			var r2p: float = CxTerrain.pool_r * CxTerrain.pool_r
			var vi := 0
			while vi + 2 < S.pos.size():
				var px: float = S.pos[vi]
				var pz: float = S.pos[vi + 2]
				if pz > -13.5 and pz < -4.0 and absf(px) < 9.0:
					for c in centres:
						var dx: float = px - c.x
						var dz: float = pz - c.y
						var d2 := dx * dx + dz * dz
						if d2 < r2p:
							var kk: float = 1.0 - sqrt(d2) / CxTerrain.pool_r
							var w: float = pow(kk, CxTerrain.pool_exp) * CxTerrain.pool_warm * hg * bm * 0.22
							if w > 0.0:
								S.col[vi] = minf(1.0, S.col[vi] + w * 1.0)
								S.col[vi + 1] = minf(1.0, S.col[vi + 1] + w * 0.58)
								S.col[vi + 2] = minf(1.0, S.col[vi + 2] + w * 0.30)
				vi += 3
		if CxTerrain.gate_warm > 0.0:
			S.warm_radial(f.gate.x, f.gate.z, CxTerrain.gate_r, CxTerrain.gate_warm * hg * bm, Color(1.0, 0.52, 0.26))
		# the keep/beacon-tower/props live in world_soup: they need the same halo,
		# otherwise the brightest reference blocks (E56) stay cool (E61).
		# E62: the reference warms the keep with a point light; lights are inert here
		# (E56-E58), so warm ALBEDO is baked into the structures instead of adding
		# emission (E61 showed emission on structures costs PSNR).
		if f.world_soup != null and CxTerrain.albedo_warm > 0.0:
			f.world_soup.tint_radial(f.beacon.x, f.beacon.z, 9.0, 0.35 * CxTerrain.albedo_warm, Color(1.30, 1.00, 0.72))
		for q in f.ponds:
			var pd := Vector2(float(q["x"]), float(q["z"])) if q is Dictionary else Vector2(q.x, q.y)
			S.warm_radial(pd.x, pd.y, 3.2, 0.18 * hg * bm, Color(0.95, 0.45, 0.22))
		# E65: data-driven halos -- paint warmth wherever the scene actually has a
		# fire or an env light, instead of assuming the beacon is the only source
		# (E64 showed dunes' warm area is elsewhere, and frost/fen/ember each have
		# their own light records already collected by CxDress/CxKeep).
		for fi in f.fires:
			var q4: Vector4 = fi
			S.warm_radial(q4.x, q4.z, 2.0 + q4.w * 2.4, CxTerrain.fire_warm * q4.w * hg * bm, Color(1.0, 0.55, 0.28))
		for el in f.env_lights:
			var lx := float(el.get("x", 0.0))
			var lz := float(el.get("z", 0.0))
			var ld := float(el.get("d", 6.0))
			var lc: Color = el.get("c", Color(1.0, 0.6, 0.3))
			S.warm_radial(lx, lz, ld * 0.55, CxTerrain.env_warm * hg * bm, lc)
	return S

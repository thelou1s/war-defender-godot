class_name CxField
extends RefCounted
## Port of the *scalar field* half of ~/AIProjects/WarDefender/src/31-terrain.js:
## hBase, the road-profile blur (py), the stream water level (swl), the road and
## stream distance grids (145x145), pads.y0, ponds, hAt() with its cliffs, the
## jittered terrain vertex grid, and heightAt()/dRoadAt()/dStrAt().
##
## No mesh is built here: this layer is verified numerically against the
## reference (tools/field_probe.gd vs tools/dump_ref_prop.js --field), because
## every later stage (scatterProps, chunk soups, lighting) reads these numbers.

const BH := 18.0
const ROAD_HALF := 1.25
const PATH_STEP := 0.3
const CELL := 0.5
const DN := 145
const DS := 0.25
const TAU := 6.283185307179586
const PI := 3.141592653589793

var seed_value := 0
var index := 0
var lay: Dictionary = {}
var n := 0
## Board RNG, parked at the exact state the reference has when build() returns
## (i.e. after the pond loop, before buildBridge/buildPads/... consume it).
var rng: CxRng = null
## The biome record this board was built with (CxBiomes.for_index).
var bio: Dictionary = {}
var L := 0.0
var kx := 0.0
## B.beacon / B.gate (reference src/32-props.js:298-299)
var keep_dbg: Dictionary = {}
var beacon := Vector3.ZERO
var fires: Array = []
## Biome haze lights: `src/33-flora.js:136/151/159-161` (`B.env.push`).
## Rich for ember (lava/fire washes, intensity 36-44), one pond light for frost,
## two shroom lights for fen.
var env_lights: Array = []
var gate := Vector3.ZERO
var zc := 0.0
var sd := 0
var relief := Vector4(1.5, 0.4, 1.0, 0.0)

var px := PackedFloat32Array()   ## reference: Float32Array (src/31-terrain.js:50)
var pz := PackedFloat32Array()   ## reference: Float32Array (src/31-terrain.js:50)
var py := PackedFloat32Array()   ## reference: Float32Array (src/31-terrain.js:50)
var tx := PackedFloat32Array()   ## reference: Float32Array (src/31-terrain.js:50)
var tz := PackedFloat32Array()   ## reference: Float32Array (src/31-terrain.js:50)

var d_road := PackedFloat32Array()
var i_road := PackedInt32Array()
var d_str := PackedFloat32Array()
var i_str := PackedInt32Array()

var puddle_data: Array[Dictionary] = []
var pads: Array = []
var ponds: Array = []
var swl := PackedFloat32Array()   ## reference: Float32Array (src/31-terrain.js:65)
var ci0 := 0
var wlc := 0.0
var keep_y := 0.0
var sp := PackedFloat64Array()
## Stream source point (SP[0]) -- kept as two floats because `sp` is the packed
## swl grid support, not a point list.
var sp0x := 0.0
var cave_x := -14.6
## World-space cave mouth centre (reference `B.cave`).
var cave := Vector3.ZERO   ## lay.cave.x (reference src/30-layout.js:193)
var sp0z := 0.0

var nv := 0
var hg := PackedFloat32Array()
## Jittered render grid (reference src/31-terrain.js:133-141): VX/VZ are the
## nominal cell moved by +-0.13 unless the vertex sits on a chunk boundary, and
## VY is hAt() AT THE JITTERED POSITION -- not the same value as HG, which stays
## on the nominal grid because heightAt() interpolates that one.
var vx := PackedFloat32Array()
var vz := PackedFloat32Array()
var vyt := PackedFloat32Array()
## VC[o]: the cliff factor `_cl` of hAt(), before it is added to the height.
var vc := PackedFloat32Array()
## hAt()'s last cliff term (diagnostic hand-off to the render-grid loop).
var last_cl := 0.0   ## reference: Float32Array (src/31-terrain.js:133)
## Every merge() the reference's buildBoard performs, in order: {x,y,z,ry,verts}.
## build() fills it, so the probe never rebuilds the scatter and the RNG stays
## comparable with the reference's own per-record index.
var props: Array = []
## Every prop soup `put()` receives, already merged at its world transform --
## the reference keeps these inside its per-chunk soups (src/31-terrain.js:128).
var world_soup: CxSoup
var struct_soup: CxSoup = null
## rng.draws at the labelled checkpoints, for like-for-like comparison.
var marks: Dictionary = {}

# ---------------------------------------------------------------------------
static func build(p_seed: int, p_index: int) -> CxField:
	var f := CxField.new()
	f.world_soup = CxSoup.new()
	f.struct_soup = CxSoup.new()
	f.seed_value = p_seed
	f.index = p_index
	# src/29-biome.js:71 -- the reference swaps the whole palette per board, and
	# every builder below (terrain, props, flora, water) reads it.
	CxUtil.apply_palette(CxBiomes.for_index(p_index).get("col", {}))
	f._build()
	f.marks["pre_bridge"] = f.rng.draws
	CxScatter.build_bridge(f, f.props)
	f.marks["pre_pads"] = f.rng.draws
	CxScatter.build_pads(f, f.props)
	f.marks["post_pads"] = f.rng.draws
	f.marks["pre_keep"] = f.rng.draws
	CxKeep.build(f)
	f.marks["post_keep"] = f.rng.draws
	CxKeep.build_cave(f)
	f.marks["pre_scatter"] = f.rng.draws
	var dress := CxDress.new(f)
	dress.scatter()
	f.marks["post_scatter"] = f.rng.draws
	return f

func _build() -> void:
	lay = CxLayout.gen(seed_value)
	bio = CxBiomes.for_index(index)
	relief = bio.get("relief", Vector4(1.5, 0.4, 1.0, 0.0))
	rng = CxRng.new(seed_value * 9176 + 11)
	sd = (seed_value * 53) % 997
	var pts: CxLayout.Poly = lay["pts"]
	n = pts.size()
	L = lay["L"]
	kx = lay["kx"]
	zc = lay["zc"]
	for i in n:
		px.append(pts.x(i))
		pz.append(pts.z(i))
	for i in n:
		var a := maxi(0, i - 1)
		var b := mini(n - 1, i + 1)
		var dx := px[b] - px[a]
		var dz := pz[b] - pz[a]
		var l := sqrt(dx * dx + dz * dz)
		if l == 0.0:
			l = 1.0
		tx.append(dx / l)
		tz.append(dz / l)

	# road profile: blurred hBase along the path, then lifted to clear the stream
	var raw := PackedFloat32Array()   ## reference: Float32Array (src/31-terrain.js:60)
	raw.resize(n)
	for i in n:
		raw[i] = h_base(px[i], pz[i]) * 0.6
	var a1 := raw.duplicate()
	var b1 := PackedFloat32Array()
	b1.resize(n)
	for pass_i in 2:
		for i in n:
			var sum := 0.0
			var cnt := 0.0
			for k in range(-16, 17):
				var j := clampi(i + k, 0, n - 1)
				sum += a1[j]
				cnt += 1.0
			b1[i] = sum / cnt
		a1 = b1.duplicate()
	py = a1

	# stream water level
	var sp_pts: CxLayout.Poly = lay["stream"]
	var sn := sp_pts.size()
	sp = PackedFloat64Array()
	sp.resize(sn * 2)
	for u in sn:
		sp[u * 2] = sp_pts.x(u)
		sp[u * 2 + 1] = sp_pts.z(u)
	swl.resize(sn)
	sp0x = sp_pts.x(0)
	sp0z = sp_pts.z(0)
	var wl_s := h_base(sp0x, sp0z) - 0.5
	var wl_e := minf(h_base(sp_pts.x(sn - 1), sp_pts.z(sn - 1)) - 0.5, wl_s - 0.3)
	var kk := 0.0
	for u in sn:
		swl[u] = lerpf(wl_s, wl_e, float(u) / float(sn - 1))
		kk = minf(kk, h_base(sp_pts.x(u), sp_pts.z(u)) - 0.38 - swl[u])
	for u in sn:
		swl[u] += kk
	var cross: Dictionary = lay["cross"]
	ci0 = roundi(float(cross["s"]) / PATH_STEP)
	wlc = swl[int(cross["i"])]
	var need := maxf(0.4, wlc + 1.0 - py[ci0])
	for i in n:
		py[i] += need * CxUtil.smooth(3.6, 0.7, absf(float(i - ci0)) * PATH_STEP)
	keep_y = py[n - 1]

	# distance grids
	d_road.resize(DN * DN)
	i_road.resize(DN * DN)
	d_str.resize(DN * DN)
	i_str.resize(DN * DN)
	for j in DN:
		for i in DN:
			var x := -BH + float(i) * DS
			var z := -BH + float(j) * DS
			var best := 1e9
			var bi := 0
			for k in n:
				var dx := px[k] - x
				var dz := pz[k] - z
				var d := dx * dx + dz * dz
				if d < best:
					best = d
					bi = k
			var o := j * DN + i
			d_road[o] = sqrt(best)
			i_road[o] = bi
			best = 1e9
			bi = 0
			for k in sn:
				var dx2 := sp_pts.x(k) - x
				var dz2 := sp_pts.z(k) - z
				var d2 := dx2 * dx2 + dz2 * dz2
				if d2 < best:
					best = d2
					bi = k
			d_str[o] = sqrt(best)
			i_str[o] = bi

	# pads
	for p in lay["pads"]:
		var pi := clampi(roundi(float(p["s"]) / PATH_STEP), 0, n - 1)
		pads.append({"x": float(p["x"]), "z": float(p["z"]), "s": float(p["s"]),
			"cov": float(p["cov"]), "side": float(p["side"]), "y": 0.0,
			"y0": py[pi] + 0.05})
	# ponds
	var want := int(bio.get("ponds", 0))
	var t := 0
	while t < 700 and ponds.size() < want:
		t += 1
		var r := rng.range(1.2, 2.3)
		var x := rng.range(-BH + 3.4 + r, BH - 3.4 - r)
		var z := rng.range(-BH + 3.4 + r, BH - 3.4 - r)
		if df_at(d_road, x, z) < ROAD_HALF + 2.6 + r or df_at(d_str, x, z) < 3.9 + r:
			continue
		if x < -12.0 + r or z < -12.0 + r or (absf(x - kx) < 6.5 + r and z < -8.5 + r):
			continue
		var bad := false
		for p in pads:
			var dx := x - float(p["x"])
			var dz := z - float(p["z"])
			if sqrt(dx * dx + dz * dz) < 3.1 + r:
				bad = true
		for q in ponds:
			var dx2 := x - float(q["x"])
			var dz2 := z - float(q["z"])
			if sqrt(dx2 * dx2 + dz2 * dz2) < r + float(q["r"]) + 3.2:
				bad = true
		if bad:
			continue
		var y := 1e9
		for k in 24:
			var aa := float(k) / 12.0 * TAU
			var d := r + (1.3 if k < 12 else 2.1)
			y = minf(y, h_base(x + cos(aa) * d, z + sin(aa) * d))
		ponds.append({"x": x, "z": z, "r": r, "y": minf(y, h_base(x, z)) - 0.22})
	marks["pre_cracks"] = rng.draws
	_cracks_rng()
	marks["pre_puddles"] = rng.draws
	_puddles_rng()
	marks["post_puddles"] = rng.draws
	_fall_rng()

	# terrain vertex heights (jittered grid) -> hg, which heightAt() interpolates
	nv = roundi(2.0 * BH / CELL) + 1
	hg.resize(nv * nv)
	var cpc := roundi(6.0 / CELL)
	vx.resize(nv * nv)
	vz.resize(nv * nv)
	vyt.resize(nv * nv)
	vc.resize(nv * nv)
	for j in nv:
		for i in nv:
			var o := j * nv + i
			var nx := -BH + float(i) * CELL
			var nz := -BH + float(j) * CELL
			hg[o] = h_at(nx, nz)
			var jx := nx
			var jz := nz
			if i % cpc != 0:
				jx += (CxUtil.h2(float(i), float(j), float(sd)) - 0.5) * 0.26
			if j % cpc != 0:
				jz += (CxUtil.h2(float(i), float(j), float(sd) + 1.0) - 0.5) * 0.26
			vx[o] = jx
			vz[o] = jz
			vyt[o] = h_at(jx, jz)
			vc[o] = last_cl

# --- reference maths ---------------------------------------------------------
## Exposed for the field probe so a single hAt discrepancy can be split into
## "noise term" vs "one of the hAt branches".
static func h_base_probe(sd: int, x: float, z: float, relief: Vector4) -> float:
	var h := (CxUtil.fbm(x * 0.055 + float(sd), z * 0.055 + 3.1, float(sd), 3) - 0.5) * relief.x
	h += (CxUtil.fbm(x * 0.17 + 3.0, z * 0.17 + 7.0, float(sd) + 5.0, 2) - 0.5) * relief.y
	h += 0.9 * CxUtil.smooth(7.0, -13.0, z)
	if relief.w != 0.0:
		var w := x * 0.42 + z * 0.2 + (CxUtil.fbm(x * 0.09, z * 0.09, float(sd) + 70.0, 2) - 0.5) * 5.0
		var rr := 1.0 - absf(sin(w))
		h += relief.w * rr * rr * (0.4 + 0.9 * CxUtil.fbm(x * 0.07 + 9.0, z * 0.07, float(sd) + 71.0, 2))
	return h

## Reference `buildBoard` places puddles right after the pond loop
## (src/31-terrain.js:250-266).  They put no prop on the board, but the loop is a
## long rng consumer, and every later builder inherits its state -- so the port
## has to run the same draws even though the geometry is not built here yet.
## RNG-only pass of the road-crack loop (src/31-terrain.js:238-248). The quads
## themselves are a texture detail and land with the terrain mesh later; this
## exists to keep the shared stream in step with the reference.
func _cracks_rng() -> void:
	for q in 16:
		var i := rng.rint(20, n - 20)
		if absf(float(i - ci0)) * PATH_STEP < 4.0:
			continue
		var _x: float = float(px[i]) - float(tz[i]) * rng.range(-0.9, 0.9)
		var _z: float = float(pz[i]) + float(tx[i]) * rng.range(-0.9, 0.9)
		var a: float = rng.range(0.0, TAU)
		# JS: for (let sgm = 0; sgm < rng.int(3, 6); sgm++) -- the bound is
		# re-drawn every iteration, so the loop draws it again each time.
		var sgm := 0
		while sgm < rng.rint(3, 6):
			a += rng.range(-0.9, 0.9)
			var _l: float = rng.range(0.18, 0.4)
			sgm += 1


func _puddles_rng() -> void:
	var want := int(bio.get("puddles", 0))
	if want <= 0:
		return
	var made := 0
	var q := 0
	while q < 60 and made < want:
		var i := rng.rint(18, n - 14)
		if absf(float(i - ci0)) * PATH_STEP < 4.5:
			q += 1
			continue
		var off: float = rng.sgn() * rng.range(0.25, 0.78)
		var pr: float = rng.range(0.36, 0.78)
		var ph: float = rng.next() * 9.0
		var el: float = rng.range(0.6, 1.0)
		var cx: float = float(px[i]) - float(tz[i]) * off
		var cz: float = float(pz[i]) + float(tx[i]) * off
		puddle_data.append({
			"x": cx, "z": cz, "y": float(py[i]) + 0.042,
			"r": pr, "ph": ph, "el": el,
			"ang": atan2(float(tz[i]), float(tx[i])),
		})
		made += 1
		q += 1


## RNG-only pass of the stream-mouth / waterfall block (src/31-terrain.js:289-317):
## the five `rc()` colour draws (1 bed box, 1 bed rock, 2x2 side rocks) plus the
## splash fan. Geometry comes with the water mesh later; the draws must happen
## here or every later builder inherits a shifted stream.
func _fall_rng() -> void:
	if st_i_count() <= 0:
		return
	for _i in 6:
		rng.next()


## The waterfall only exists when the board has a stream.
func st_i_count() -> int:
	return i_str.size()


func sp_n() -> int:
	return int(sp.size() / 2)


func sp_pt(u: int) -> Vector2:
	return Vector2(sp[u * 2], sp[u * 2 + 1])


func h_base(x: float, z: float) -> float:
	var h := (CxUtil.fbm(x * 0.055 + float(sd), z * 0.055 + 3.1, sd, 3) - 0.5) * relief.x \
		+ (CxUtil.fbm(x * 0.17 + 3.0, z * 0.17 + 7.0, sd + 5, 2) - 0.5) * relief.y \
		+ 0.9 * CxUtil.smooth(7.0, -13.0, z)
	if relief.w != 0.0:
		var w := x * 0.42 + z * 0.2 + (CxUtil.fbm(x * 0.09, z * 0.09, sd + 70, 2) - 0.5) * 5.0
		var rr := 1.0 - absf(sin(w))
		h += relief.w * rr * rr * (0.4 + 0.9 * CxUtil.fbm(x * 0.07 + 9.0, z * 0.07, sd + 71, 2))
	return h

func df_at(arr: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf((x + BH) / DS, 0.0, DN - 1.001)
	var fz := clampf((z + BH) / DS, 0.0, DN - 1.001)
	var i := int(floor(fx))
	var j := int(floor(fz))
	var u := fx - float(i)
	var v := fz - float(j)
	var o := j * DN + i
	return (arr[o] * (1.0 - u) + arr[o + 1] * u) * (1.0 - v) + (arr[o + DN] * (1.0 - u) + arr[o + DN + 1] * u) * v

func idx_at(arr: PackedInt32Array, x: float, z: float) -> int:
	var j := clampi(roundi((z + BH) / DS), 0, DN - 1)
	var i := clampi(roundi((x + BH) / DS), 0, DN - 1)
	return arr[j * DN + i]

func d_road_at(x: float, z: float) -> float:
	return df_at(d_road, x, z)

func d_str_at(x: float, z: float) -> float:
	return df_at(d_str, x, z)

func pond_d(q: Dictionary, x: float, z: float) -> float:
	var dx := x - float(q["x"])
	var dz := z - float(q["z"])
	return sqrt(dx * dx + dz * dz) * (0.82 + 0.36 * CxUtil.vnoise(x * 0.55 + float(q["x"]), z * 0.55 + float(q["z"]), sd + 60))

func h_at(x: float, z: float) -> float:
	var h := h_base(x, z)
	var ds := df_at(d_str, x, z)
	if ds < 3.6:
		var wl := swl[idx_at(i_str, x, z)]
		h = maxf(h, lerpf(h, wl + 0.3, CxUtil.smooth(3.6, 2.3, ds) * CxUtil.smooth(0.8, 1.5, ds)))
	if ds < 2.3:
		h = lerpf(h, swl[idx_at(i_str, x, z)] - 0.34, CxUtil.smooth(2.2, 0.6, ds))
	var dsrc := sqrt(pow(x - sp0x, 2.0) + pow(z - sp0z, 2.0))
	if dsrc < 2.7:
		h = lerpf(h, swl[0] - 0.34, CxUtil.smooth(2.7, 1.2, dsrc))
	var dr := df_at(d_road, x, z)
	if dr < ROAD_HALF + 3.2:
		var w := CxUtil.smooth(ROAD_HALF + 3.2, ROAD_HALF + 0.4, dr) * CxUtil.smooth(0.9, 2.3, ds)
		h = lerpf(h, py[idx_at(i_road, x, z)], w)
		if dr < ROAD_HALF - 0.15 and ds > 2.3:
			h -= 0.07
	for p in pads:
		var d := sqrt(pow(x - float(p["x"]), 2.0) + pow(z - float(p["z"]), 2.0))
		if d < 2.7:
			h = lerpf(h, float(p["y0"]), CxUtil.smooth(2.7, 1.5, d))
	for q in ponds:
		var d := pond_d(q, x, z)
		if d < float(q["r"]) + 1.5:
			h = lerpf(h, float(q["y"]) - 0.45, CxUtil.smooth(float(q["r"]) + 1.5, float(q["r"]) * 0.4, d))
	var dkx := maxf(0.0, absf(x - kx) - 5.2)
	var dkz := maxf(0.0, z + 11.7)
	var dk := sqrt(dkx * dkx + dkz * dkz)
	if dk < 1.8:
		h = lerpf(h, keep_y, CxUtil.smooth(1.8, 0.2, dk))
	var dcl := x + BH + (CxUtil.fbm(z * 0.23 + 1.7, x * 0.11, sd + 9, 2) - 0.5) * 2.6
	var c := CxUtil.smooth(5.0, 1.3, dcl) * (3.4 + 2.6 * CxUtil.fbm(x * 0.21, z * 0.21, sd + 11, 2) + 1.4 * CxUtil.smooth(4.0, -15.0, z)) * relief.z
	var dbr := z + BH + (CxUtil.fbm(x * 0.23 + 5.1, z * 0.11, sd + 13, 2) - 0.5) * 2.4
	var c2 := CxUtil.smooth(4.4, 1.0, dbr) * (1.8 + 2.2 * CxUtil.fbm(x * 0.2 + 9.0, z * 0.2, sd + 15, 2)) * CxUtil.smooth(5.4, 7.6, absf(x - kx)) * relief.z
	c = maxf(c, c2) + 1.5 * CxUtil.smooth(11.0, 1.0, sqrt(pow(x + BH, 2.0) + pow(z + BH, 2.0))) * CxUtil.smooth(7.0, 2.5, minf(x + BH, z + BH))
	if c > 0.02:
		var v := c / 1.2
		var fl: float = floor(v)
		c = (fl + CxUtil.smooth(0.45, 0.9, v - fl)) * 1.2
	if x < -12.2:
		c *= 1.0 - CxUtil.smooth(2.6, 1.6, absf(z - zc)) * CxUtil.smooth(-12.2, -13.2, x)
	last_cl = c
	return h + c

func height_at(x: float, z: float) -> float:
	var fx := clampf((x + BH) / CELL, 0.0, float(nv) - 1.001)
	var fz := clampf((z + BH) / CELL, 0.0, float(nv) - 1.001)
	var i := int(floor(fx))
	var j := int(floor(fz))
	var u := fx - float(i)
	var v := fz - float(j)
	var o := j * nv + i
	return (hg[o] * (1.0 - u) + hg[o + 1] * u) * (1.0 - v) + (hg[o + nv] * (1.0 - u) + hg[o + nv + 1] * u) * v

## Step-by-step hAt trace (probe only): returns [h0..hN] after each branch so a
## single discrepancy can be attributed to one term.
func h_at_trace(x: float, z: float) -> Array:
	var out: Array = []
	var h := h_base(x, z)
	out.append(h)
	var ds := df_at(d_str, x, z)
	if ds < 3.6:
		var wl := swl[idx_at(i_str, x, z)]
		h = maxf(h, lerpf(h, wl + 0.3, CxUtil.smooth(3.6, 2.3, ds) * CxUtil.smooth(0.8, 1.5, ds)))
	out.append(h)
	if ds < 2.3:
		h = lerpf(h, swl[idx_at(i_str, x, z)] - 0.34, CxUtil.smooth(2.2, 0.6, ds))
	out.append(h)
	var dsrc := sqrt(pow(x - sp0x, 2.0) + pow(z - sp0z, 2.0))
	if dsrc < 2.7:
		h = lerpf(h, swl[0] - 0.34, CxUtil.smooth(2.7, 1.2, dsrc))
	out.append(h)
	var dr := df_at(d_road, x, z)
	if dr < ROAD_HALF + 3.2:
		var w := CxUtil.smooth(ROAD_HALF + 3.2, ROAD_HALF + 0.4, dr) * CxUtil.smooth(0.9, 2.3, ds)
		h = lerpf(h, py[idx_at(i_road, x, z)], w)
		if dr < ROAD_HALF - 0.15 and ds > 2.3:
			h -= 0.07
	out.append(h)
	for p in pads:
		var d := sqrt(pow(x - float(p["x"]), 2.0) + pow(z - float(p["z"]), 2.0))
		if d < 2.7:
			h = lerpf(h, float(p["y0"]), CxUtil.smooth(2.7, 1.5, d))
	out.append(h)
	for q in ponds:
		var d := pond_d(q, x, z)
		if d < float(q["r"]) + 1.5:
			h = lerpf(h, float(q["y"]) - 0.45, CxUtil.smooth(float(q["r"]) + 1.5, float(q["r"]) * 0.4, d))
	out.append(h)
	var dkx := maxf(0.0, absf(x - kx) - 5.2)
	var dkz := maxf(0.0, z + 11.7)
	var dk := sqrt(dkx * dkx + dkz * dkz)
	if dk < 1.8:
		h = lerpf(h, keep_y, CxUtil.smooth(1.8, 0.2, dk))
	out.append(h)
	out.append(h_at(x, z))
	return out

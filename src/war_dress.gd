class_name CxDress
extends RefCounted

## Port of `scatterProps` (reference `src/32-props.js:320-419`) and
## `BIOME_DRESS` (reference `src/33-flora.js:128-176`).
##
## Every builder receives the *board* rng, exactly like the reference, so the
## draw order is the contract: `find()` samples two coordinates per attempt,
## `drop()` then runs the builder and finally draws the yaw (unless `ry` was
## given), `at()` draws its yaw after the builder.  Any deviation shifts every
## later placement, which the record diff turns into a column of mismatches.

const BH := 18.0
const ROAD_HALF := 1.25
const PATH_STEP := 0.3
const TAU := 6.283185307179586
const HPI := 1.5707963267948966

var f: CxField
var rng: CxRng
var props: Array = []
var placed: Array = []


func _init(field: CxField) -> void:
	f = field
	rng = field.rng
	props = field.props


# ---------------------------------------------------------------- predicates

func free_spot(x: float, z: float, r: float, road_min: float = 0.6) -> bool:
	if absf(x) > BH - 0.7 - r or absf(z) > BH - 0.7 - r:
		return false
	if f.d_road_at(x, z) < ROAD_HALF + road_min + r:
		return false
	if f.d_str_at(x, z) < 1.5 + r:
		return false
	for p in f.pads:
		var dx: float = x - float(p["x"])
		var dz: float = z - float(p["z"])
		if dx * dx + dz * dz < (2.15 + r) * (2.15 + r):
			return false
	if absf(x - f.kx) < 5.7 + r and z < -11.2 + r:
		return false
	if x < -12.4 and absf(z - f.zc) < 3.4 + r:
		return false
	for q in f.ponds:
		var qr: float = float(q["r"]) * 1.25 + 0.9 + r
		var qx: float = x - float(q["x"])
		var qz: float = z - float(q["z"])
		if qx * qx + qz * qz < qr * qr:
			return false
	for q in placed:
		var dr: float = float(q[2]) + r
		var ddx: float = x - float(q[0])
		var ddz: float = z - float(q[1])
		if ddx * ddx + ddz * ddz < dr * dr:
			return false
	return true


func water_d(x: float, z: float) -> float:
	var d := f.d_str_at(x, z)
	for q in f.ponds:
		d = minf(d, sqrt(pow(x - float(q["x"]), 2) + pow(z - float(q["z"]), 2)) - float(q["r"]))
	return d


func slope(x: float, z: float) -> float:
	return absf(f.height_at(x + 0.5, z) - f.height_at(x - 0.5, z)) + absf(f.height_at(x, z + 0.5) - f.height_at(x, z - 0.5))


## Returns `Vector2(x, z)` or `null`.
func find(r: float, o: Dictionary = {}) -> Variant:
	for _t in 90:
		var x := rng.range(-BH + 1.0, BH - 1.0)
		var z := rng.range(-BH + 1.0, BH - 1.0)
		if not free_spot(x, z, r, float(o.get("road_min", 0.6))):
			continue
		if not bool(o.get("steep", false)) and slope(x, z) > float(o.get("max_slope", 0.32)):
			continue
		var dr := f.d_road_at(x, z)
		if o.has("near") and dr > float(o["near"]):
			continue
		if o.has("far") and dr < float(o["far"]):
			continue
		if o.has("water") and water_d(x, z) > float(o["water"]):
			continue
		return Vector2(x, z)
	return null


## Returns `Vector3(x, z, angle)` plus the side in `w` of a `Vector4`, or `null`.
func beside(smin: float, smax: float, d: float, r: float) -> Variant:
	for _t in 40:
		var i := int(clampf(roundf(rng.range(smin, smax) / PATH_STEP), 2.0, float(f.n - 3)))
		var side := rng.sgn()
		var x := f.px[i] - f.tz[i] * side * (ROAD_HALF + d)
		var z := f.pz[i] + f.tx[i] * side * (ROAD_HALF + d)
		if free_spot(x, z, r, d - r - 0.05) and slope(x, z) < 0.4:
			return Vector4(x, z, atan2(f.tz[i], f.tx[i]), side)
	return null


# ------------------------------------------------------------------- placing

func drop(kind: String, r: float, o: Dictionary = {}) -> Variant:
	var p: Variant = o.get("at", null)
	if p == null:
		p = find(r, o)
	if p == null:
		return null
	var T := CxSoup.new()
	_build(T, kind, o)
	var opts := {}
	if o.has("ry"):
		opts["ry"] = float(o["ry"])
	else:
		opts["ry"] = rng.next() * TAU
	if o.has("s"):
		opts["s"] = o["s"]
	if o.has("dy"):
		opts["dy"] = o["dy"]
	opts["kind"] = kind
	CxScatter.put(f, T, float(p.x), float(p.y), opts, props)
	placed.append([float(p.x), float(p.y), r])
	return p


func at(x: float, z: float, kind: String, r: float, o: Dictionary = {}) -> void:
	if absf(x) > BH - 0.8 or absf(z) > BH - 0.8:
		return
	var T := CxSoup.new()
	_build(T, kind, o)
	var opts := {"ry": rng.next() * TAU, "kind": kind}
	CxScatter.put(f, T, x, z, opts, props)
	if r > 0.0:
		placed.append([x, z, r])


func _build(T: CxSoup, kind: String, o: Dictionary) -> void:
	var b := f.bio
	match kind:
		"towerRuin": CxProps.tower_ruin(T, rng)
		"well": CxProps.well(T, rng)
		"statue": CxProps.statue(T, rng)
		"ribcage": CxProps.ribcage(T, rng)
		"wallRun": CxProps.wall_run(T, rng, float(o.get("len", 4.0)), rng.range(1.8, 3.2) if bool(o.get("rng_h", false)) else float(o.get("h", 2.6)))
		"grave": CxProps.grave(T, rng)
		"fence": CxProps.fence(T, rng, float(o.get("len", 3.0)))
		"tree": CxProps.tree(T, rng, float(o.get("h", 3.2)))
		"pine": CxProps.pine(T, rng, float(o.get("h", 3.6)))
		"willow": CxProps.willow(T, rng, float(o.get("h", 3.0)))
		"charred": CxProps.charred(T, rng, float(o.get("h", 3.0)))
		"cart": CxProps.cart(T, rng, bool(o.get("broken", false)))
		"palisade": CxProps.palisade(T, rng, float(o.get("len", 3.2)))
		"banner": CxProps.banner(T, rng, o.get("col", CxUtil.COL.clothR), float(o.get("h", 2.8)))
		"signpost": CxProps.signpost(T, rng)
		"gibbet": CxProps.gibbet(T, rng)
		"bones": CxProps.bones(T, rng, rng.rint(int(o["rng_n"].x), int(o["rng_n"].y)) if o.has("rng_n") else int(o.get("n", 5)))
		"cairn": CxProps.cairn(T, rng)
		"log": CxFlora.log_prop(T, rng)
		"drift": CxFlora.drift(T, rng, float(o.get("r", 0.5)), b.get("coverCol", Color(1, 1, 1)))
		"crystal": CxFlora.crystal(T, rng, o.get("col", CxUtil.COL.ice), float(o.get("emis", 0.03)))
		"reeds": CxFlora.reeds(T, rng)
		"lily": CxFlora.lily(T, rng)
		"shroom": CxFlora.shroom(T, rng)
		"basalt": CxFlora.basalt(T, rng)
		"spire": CxFlora.spire(T, rng, float(o.get("h", 3.0)), o.get("cols", [CxUtil.COL.stoneD, CxUtil.COL.stone, CxUtil.COL.stoneL]))
		"vent": CxFlora.vent(T, rng)
		"jar": CxFlora.jar(T, rng)
		"cactus": CxFlora.cactus(T, rng)
		"palm": CxFlora.palm(T, rng, float(o.get("h", 3.6)))
		"stump": CxProps.stump(T, rng)
		"tuft": CxProps.tuft(T, rng)
		_: push_warning("CxDress: unknown prop " + kind)


# ------------------------------------------------------------------- scatter

func scatter() -> void:
	var bio := f.bio
	var L := f.L

	drop("towerRuin", 2.9, {"far": 3.6})
	drop("well", 1.3, {"near": 5.5, "far": 2.6})
	drop("statue", 1.2, {"near": 6.0, "far": 2.4})
	drop("ribcage", 2.4, {"far": 2.8})

	for _k in 3:
		var ln := rng.range(4.0, 7.0)
		drop("wallRun", ln * 0.5, {"far": 1.6, "len": ln, "rng_h": true})

	_graveyard()

	for k in 2:
		var p: Variant = beside(10.0, L - 8.0, 1.25, 1.1)
		if p != null:
			var q: Vector4 = p
			var ry := -q.z + rng.range(-0.3, 0.3)
			drop("cart", 1.1, {"at": Vector2(q.x, q.y), "ry": ry, "broken": k == 1})

	for _k in 4:
		var p: Variant = beside(8.0, L - 6.0, 0.75, 0.3)
		if p != null:
			var q: Vector4 = p
			drop("palisade", 1.0, {"at": Vector2(q.x, q.y), "ry": -q.z, "len": rng.range(2.6, 4.2)})

	for _k in 4:
		var p: Variant = beside(8.0, L - 6.0, 1.0, 0.4)
		if p != null:
			var q: Vector4 = p
			var ln := rng.range(2.5, 4.5)
			var ry := -q.z + rng.range(-0.15, 0.15)
			drop("fence", 1.2, {"at": Vector2(q.x, q.y), "ry": ry, "len": ln})

	for k in 4:
		var p: Variant = beside(8.0, L - 5.0, 0.8, 0.25)
		if p != null:
			var q: Vector4 = p
			var col: Color = CxUtil.COL.clothR if (k & 1) == 0 else CxUtil.COL.clothB
			drop("banner", 0.3, {"at": Vector2(q.x, q.y), "ry": -q.z + HPI * q.w, "col": col})

	_place_signpost(L)
	_place_gibbet(L)

	# clutter around every pad
	for pad in f.pads:
		if rng.next() < 0.35:
			continue
		var a := rng.next() * TAU
		var x: float = float(pad["x"]) + cos(a) * 2.25
		var z: float = float(pad["z"]) + sin(a) * 2.25
		if f.d_road_at(x, z) < ROAD_HALF + 0.7 or f.d_str_at(x, z) < 1.8:
			continue
		var T := CxSoup.new()
		CxProps.barrel(T, 0.0, 0.0, 0.0, 1.0, rng)
		if rng.next() < 0.6:
			CxProps.barrel(T, 0.5, 0.0, 0.15, 0.9, rng)
		if rng.next() < 0.7:
			var ry1 := rng.next()
			CxProps.crate(T, -0.1, 0.0, 0.55, 0.5, rng, ry1)
		if rng.next() < 0.4:
			var ry2 := rng.next()
			CxProps.crate(T, -0.12, 0.5, 0.55, 0.38, rng, ry2)
		CxScatter.put(f, T, x, z, {"ry": rng.next() * TAU}, props)
		placed.append([x, z, 0.8])

	# bones spilling out of the cave mouth
	for _k in 6:
		var x: float = f.cave_x + rng.range(1.8, 7.0)
		var z: float = f.zc + rng.sgn() * rng.range(1.9, 5.0)
		if free_spot(x, z, 0.4, 0.2):
			drop("bones", 0.5, {"at": Vector2(x, z), "rng_n": Vector2i(4, 7)})
	for _k in 5:
		drop("bones", 0.45, {"rng_n": Vector2i(3, 5)})
	for _k in 3:
		drop("cairn", 0.5, {})

	_dress(String(bio.get("key", "")))

	# trees last-but-one: they are tall so they get their own pass
	var trees: Array = []
	for entry in bio.get("trees", []):
		var kind := String(entry[0])
		var cnt := int(entry[1])
		var h0 := float(entry[2])
		var h1 := float(entry[3])
		for k in cnt:
			var h := rng.range(h0, h1)
			var o := {"far": 1.0, "h": h}
			if kind == "tree" or kind == "charred":
				o["r"] = 0.55
			else:
				o["r"] = 0.8
			if kind == "palm" and k < 6:
				o["water"] = 5.5
			var p: Variant = drop(kind, 0.55 if (kind == "tree" or kind == "charred") else 0.8, o)
			if p != null and kind == "tree":
				trees.append([p, h])

	var webs := int(bio.get("webs", 0))
	for k in webs:
		if k >= trees.size():
			break
		var e: Array = trees[k]
		var p: Variant = e[0]
		var hh: float = float(e[1])
		var v: Vector2 = p
		var y := f.height_at(v.x, v.y)
		var a := rng.next() * TAU
		var T := CxSoup.new()
		CxProps.web(T, Vector3(0.0, hh * 0.42, 0.0),
			Vector3(cos(a) * 0.9, hh * 0.55, sin(a) * 0.9),
			Vector3(cos(a) * 0.7, hh * 0.18, sin(a) * 0.7))
		CxScatter.put(f, T, v.x, v.y, {"y": y}, props)

	for _k in int(bio.get("stumps", 0)):
		drop("stump", 0.4, {})

	for _k in int(bio.get("rocks", 0)):
		var r := rng.range(0.6, 1.25) if rng.next() < 0.2 else rng.range(0.16, 0.5)
		drop_rock(r, r * 0.8, {"steep": true, "road_min": 0.25})

	for _k in int(bio.get("tufts", 0)):
		var x := rng.range(-BH + 0.8, BH - 0.8)
		var z := rng.range(-BH + 0.8, BH - 0.8)
		if f.d_road_at(x, z) < ROAD_HALF + 0.35 or water_d(x, z) < 1.1 or slope(x, z) > 0.5:
			continue
		if absf(x - f.kx) < 5.4 and z < -11.6:
			continue
		var T := CxSoup.new()
		CxProps.tuft(T, rng)
		CxProps; # keep the builder list explicit for the reader
		CxScatter.put(f, T, x, z, {"s": rng.range(0.8, 1.5)}, props)

	for _k in 60:
		var i := rng.rint(16, f.n - 12)
		var side := rng.sgn()
		var d := ROAD_HALF + rng.range(0.1, 0.45)
		var x := f.px[i] - f.tz[i] * side * d
		var z := f.pz[i] + f.tx[i] * side * d
		if f.d_str_at(x, z) < 2.4:
			continue
		var r := rng.range(0.08, 0.17)
		var T := CxSoup.new()
		T.rock(r, 0.0, r * 0.3, 0.0, CxUtil.mix_c(CxUtil.COL.roadD, CxUtil.COL.stone, rng.next()))
		CxScatter.put(f, T, x, z, {}, props)


func _place_signpost(L: float) -> void:
	var p: Variant = beside(L * 0.3, L * 0.7, 0.8, 0.3)
	if p == null:
		return
	var q: Vector4 = p
	drop("signpost", 0.3, {"at": Vector2(q.x, q.y), "ry": -q.z})


func _place_gibbet(L: float) -> void:
	var p: Variant = beside(12.0, L * 0.6, 1.3, 0.6)
	if p == null:
		return
	var q: Vector4 = p
	drop("gibbet", 0.6, {"at": Vector2(q.x, q.y), "ry": -q.z + HPI})


func drop_rock(r: float, rad: float, o: Dictionary) -> void:
	var p: Variant = find(rad, o)
	if p == null:
		return
	var T := CxSoup.new()
	T.rock(r, 0.0, r * 0.28, 0.0, CxUtil.mix_c(CxUtil.COL.stoneD, CxUtil.COL.stone, rng.next()))
	CxScatter.put(f, T, float(p.x), float(p.y), {"ry": rng.next() * TAU, "kind": "rock"}, props)
	placed.append([float(p.x), float(p.y), rad])


func _graveyard() -> void:
	var g: Variant = find(3.2, {"far": 3.4})
	if g == null:
		return
	var gy: Vector2 = g
	var ry := rng.next() * TAU
	var cs := cos(ry)
	var sn := sin(ry)
	for r in 3:
		for c in 4:
			if rng.next() < 0.2:
				continue
			var lx := (float(c) - 1.5) * 1.15 + rng.range(-0.15, 0.15)
			var lz := (float(r) - 1.0) * 1.5 + rng.range(-0.15, 0.15)
			var T := CxSoup.new()
			CxProps.grave(T, rng)
			CxScatter.put(f, T, gy.x + lx * cs + lz * sn, gy.y - lx * sn + lz * cs,
				{"ry": ry + rng.range(-0.2, 0.2)}, props)
	for entry in [[0.0, -2.5, 0.0, 4.6], [-2.8, -0.2, HPI, 4.2], [2.8, 0.5, HPI, 3.0]]:
		var T2 := CxSoup.new()
		CxProps.fence(T2, rng, float(entry[3]))
		CxScatter.put(f, T2, gy.x + float(entry[0]) * cs + float(entry[1]) * sn,
			gy.y - float(entry[0]) * sn + float(entry[1]) * cs, {"ry": ry + float(entry[2])}, props)
	var T3 := CxSoup.new()
	CxProps.tree(T3, rng, 3.6)
	CxScatter.put(f, T3, gy.x + 2.3 * cs - 2.0 * sn, gy.y - 2.3 * sn - 2.0 * cs, {}, props)
	placed.append([gy.x, gy.y, 3.2])


# -------------------------------------------------------------------- dress

## Positions of the fen shroom clusters (they get the teal glow lights).
var _shrooms: Array = []

func _dress(key: String) -> void:
	_collect_env(key)
	match key:
		"ashen":
			for _k in 3:
				drop("log", 0.9, {"far": 1.2})
		"frost":
			for _k in 30:
				var r := rng.range(0.5, 1.25)
				drop("drift", r * 0.35, {"road_min": 0.5, "steep": true, "r": r})
			for q in f.ponds:
				for _k in 2:
					var a := rng.next() * TAU
					var d: float = float(q["r"]) + rng.range(0.9, 1.3)
					at(float(q["x"]) + cos(a) * d, float(q["z"]) + sin(a) * d, "crystal", 0.5)
			for _k in 5:
				drop("crystal", 0.5, {"water": 3.2})
			for _k in 2:
				drop("log", 0.9, {"far": 1.2})
		"fen":
			var sn := f.sp_n()
			for _k in 52:
				var u := rng.rint(2, sn - 2)
				var pa := f.sp_pt(u - 1)
				var pb := f.sp_pt(u + 1)
				var dx := pb.x - pa.x
				var dz := pb.y - pa.y
				var l := sqrt(dx * dx + dz * dz)
				if l <= 0.0:
					l = 1.0
				var off := rng.sgn() * rng.range(0.95, 1.9)
				var pu := f.sp_pt(u)
				var x := pu.x - dz / l * off
				var z := pu.y + dx / l * off
				if absf(x) > BH - 0.8 or absf(z) > BH - 0.8 or f.d_road_at(x, z) < ROAD_HALF + 0.9:
					continue
				at(x, z, "reeds", 0.0)
			for q in f.ponds:
				for _k in 9:
					var a := rng.next() * TAU
					var d: float = float(q["r"]) * rng.range(0.75, 1.2)
					at(float(q["x"]) + cos(a) * d, float(q["z"]) + sin(a) * d, "reeds", 0.0)
				for _k in 4:
					var a := rng.next() * TAU
					var d: float = float(q["r"]) * rng.range(0.0, 0.55)
					var T := CxSoup.new()
					CxFlora.lily(T, rng)
					CxScatter.put(f, T, float(q["x"]) + cos(a) * d, float(q["z"]) + sin(a) * d,
						{"y": float(q["y"]) + 0.012}, props)
			for _k in 16:
				var sp: Variant = drop("shroom", 0.35, {})
				if sp != null:
					_shrooms.append([float(sp[0]), float(sp[1])])
			for _k in 5:
				drop("log", 0.9, {"far": 1.2})
		"ember":
			var cols := [CxUtil.COL.stoneD, CxUtil.COL.stone, CxUtil.c_hex(0x5a2a22), CxUtil.COL.stoneD]
			for _k in 9:
				drop("basalt", 1.0, {"far": 1.4})
			for _k in 6:
				var hh := rng.range(2.0, 4.2)
				drop("spire", hh * 0.28, {"far": 1.6, "steep": true, "h": hh, "cols": cols})
			for _k in 4:
				drop("vent", 0.8, {"far": 2.2})
		"dunes":
			var cols := []
			for h in f.bio.get("strata", []):
				cols.append(CxUtil.c_hex(int(h)))
			for _k in 11:
				drop("cactus", 0.4, {"far": 0.9})
			for _k in 6:
				var hh := rng.range(2.2, 4.6)
				drop("spire", hh * 0.28, {"far": 1.6, "steep": true, "h": hh, "cols": cols})
			for q in f.ponds:
				for _k in 4:
					var a := rng.next() * TAU
					var d: float = float(q["r"]) + rng.range(1.1, 1.9)
					var h := rng.range(3.0, 4.4)
					at(float(q["x"]) + cos(a) * d, float(q["z"]) + sin(a) * d, "palm", 0.5, {"h": h})
				for _k in 7:
					var a := rng.next() * TAU
					var d: float = float(q["r"]) * rng.range(0.8, 1.2)
					at(float(q["x"]) + cos(a) * d, float(q["z"]) + sin(a) * d, "reeds", 0.0)
			for pad in f.pads:
				if rng.next() < 0.5:
					continue
				var a := rng.next() * TAU
				var x: float = float(pad["x"]) + cos(a) * 2.3
				var z: float = float(pad["z"]) + sin(a) * 2.3
				if not free_spot(x, z, 0.5, 0.3):
					continue
				var T := CxSoup.new()
				CxFlora.jar(T, rng)
				if rng.next() < 0.7:
					var J := CxSoup.new()
					CxFlora.jar(J, rng)
					T.merge(J, {"p": Vector3(0.42, 0.0, 0.1)})
				if rng.next() < 0.4:
					var J2 := CxSoup.new()
					CxFlora.jar(J2, rng)
					T.merge(J2, {"p": Vector3(0.15, 0.0, 0.45), "r": Vector3(1.3, rng.next() * 3.0, 0.0)})
				CxScatter.put(f, T, x, z, {"ry": rng.next() * TAU}, props)
				placed.append([x, z, 0.7])


## src/33-flora.js:136 (frost pond), :151 (fen shroom glows) and :159-161
## (ember: bridge, first pond, waterfall -- intensity 36-44, flicker).
func _collect_env(key: String) -> void:
	f.env_lights.clear()
	if key == "frost":
		if f.ponds.size() > 0:
			var q: Dictionary = f.ponds[0]
			f.env_lights.append({"x": q["x"], "y": float(q["y"]) + 0.9, "z": q["z"],
				"c": Color(0.498, 0.784, 1.0), "i": 6.0, "d": 7.0, "flick": 0.0})
	elif key == "fen":
		_shrooms = []
		var n := 0
		for sh in _shrooms:
			if n >= 2:
				break
			f.env_lights.append({"x": sh[0], "y": f.height_at(sh[0], sh[1]) + 0.7, "z": sh[1],
				"c": Color(0.271, 0.878, 0.722), "i": 5.0, "d": 6.0, "flick": 0.0})
			n += 1
	elif key == "ember":
		var mid: int = int(f.n / 2)
		var b := Vector3(f.px[mid], f.py[mid], f.pz[mid])
		f.env_lights.append({"x": b.x, "y": b.y + 0.55, "z": b.z,
			"c": Color(1.0, 0.353, 0.118), "i": 44.0, "d": 9.0, "flick": 1.0})
		if f.ponds.size() > 0:
			var q: Dictionary = f.ponds[0]
			f.env_lights.append({"x": q["x"], "y": float(q["y"]) + 0.7, "z": q["z"],
				"c": Color(1.0, 0.353, 0.118), "i": 40.0, "d": 9.0, "flick": 1.0})

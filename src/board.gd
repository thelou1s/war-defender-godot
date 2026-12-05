class_name WarBoard
extends Node3D
## Builds one biome's board: terrain, road, stream, props, pads, gate, beacon,
## lighting and weather. Everything static is welded into a few meshes.

const U := preload("res://src/util.gd")
const RNG := preload("res://src/rng.gd")
const Geo := preload("res://src/mesh_lib.gd")
const LayoutScript := preload("res://src/layout.gd")

const BH := 18.0

var L: WarLayout
var biome: Dictionary
var col: Dictionary
var rng: WarRng

var moon: DirectionalLight3D
var fill: DirectionalLight3D
var env: WorldEnvironment
var beacon_light: OmniLight3D
var beacon_node: Node3D
var props_root: Node3D

var _stage: Node3D

func build(p_layout: WarLayout, p_biome: Dictionary, level: int) -> void:
	L = p_layout
	biome = p_biome
	col = biome["col"]
	rng = RNG.new(1337 + level * 97)
	_stage = Node3D.new()
	_stage.name = "Stage"
	add_child(_stage)
	_setup_env()
	_setup_lights()
	_build_terrain()
	_build_road()
	_build_stream()
	_build_props()
	_build_pads()
	_build_gate()
	_build_beacon()
	_build_weather()

func clear() -> void:
	if _stage != null:
		remove_child(_stage)
		_stage.queue_free()
		_stage = null

func beacon_world() -> Vector3:
	return L.beacon + Vector3(0, 1.35, 0)

# ------------------------------------------------------------------ env ----

func _setup_env() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	var bgc: Color = col.get("bg", Color(0.03, 0.04, 0.07))
	var fogc: Color = col.get("fog", Color(0.08, 0.1, 0.15))
	sm.sky_top_color = bgc.lerp(Color(0.12, 0.16, 0.28), 0.35)
	sm.sky_horizon_color = fogc.lerp(bgc, 0.25)
	sm.sky_curve = 0.18
	sm.ground_bottom_color = bgc * 0.6
	sm.ground_horizon_color = fogc.lerp(bgc, 0.4)
	sm.sun_angle_max = 0.0
	sm.energy_multiplier = 1.0
	sky.sky_material = sm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = U.hex(0x2a3448).lerp(col.get("fog", Color.BLACK), 0.35)
	e.ambient_light_energy = 0.62
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 1.5
	e.fog_enabled = true
	e.fog_light_color = col.get("fog", Color(0.08, 0.1, 0.15))
	e.fog_light_energy = 0.9
	e.fog_density = float(biome.get("fog_amt", 0.55)) * 0.013
	e.fog_aerial_perspective = 0.35
	e.fog_sky_affect = 0.35
	e.glow_enabled = true
	e.glow_intensity = 0.8
	e.glow_bloom = 0.12
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.22
	e.adjustment_contrast = 1.06
	e.adjustment_brightness = 1.02
	env.environment = e
	add_child(env)

func _setup_lights() -> void:
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = col.get("moon_col", Color(0.66, 0.75, 0.96))
	moon.light_energy = float(biome.get("moon_i", 1.2)) * 1.15
	moon.light_specular = 0.15
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 120.0
	moon.shadow_bias = 0.04
	moon.shadow_blur = 1.4
	var mp: Vector3 = biome.get("moon_pos", Vector3(14, 44, -34))
	moon.look_at_from_position(mp, Vector3.ZERO, Vector3.UP)
	add_child(moon)

	fill = DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = col.get("fill_col", Color(0.29, 0.37, 0.59))
	fill.light_energy = float(biome.get("fill_i", 0.3)) * 1.7
	fill.light_specular = 0.0
	fill.shadow_enabled = false
	fill.look_at_from_position(Vector3(-mp.x, mp.y * 0.5, mp.z * 0.6), Vector3.ZERO, Vector3.UP)
	add_child(fill)

# -------------------------------------------------------------- terrain ----

func _terr_col(x: float, z: float, slope: float) -> Color:
	var dr: float = L.road_dist(x, z)
	var n := U.fbm(x * 0.12, z * 0.12, 71, 3)
	var n2 := U.fbm(x * 0.4, z * 0.4, 33, 2)
	var base: Color = col["earth"].lerp(col["grass"], U.smooth(0.35, 0.75, n))
	base = base.lerp(col["moss"], U.smooth(0.62, 0.9, n2) * 0.55)
	if slope > 0.55:
		base = base.lerp(col["stone"], U.smooth(0.4, 0.85, slope) * 0.85)
	var road_t := 1.0 - U.smooth(1.0, 2.6, dr)
	if road_t > 0.0:
		base = base.lerp(col["road"], road_t)
	var edge := 1.0 - U.smooth(1.6, 3.4, dr)
	if edge > 0.05:
		base = base.lerp(col["roadD"], edge * 0.35)
	if not L.stream.is_empty():
		var sd := 1e9
		for i in range(L.stream.size()):
			sd = minf(sd, L.stream[i].distance_to(Vector2(x, z)))
		if sd < 3.0:
			base = base.lerp(col["mud"], (1.0 - U.smooth(1.2, 3.0, sd)) * 0.8)
	var dith := (U.h2(int(floor(x * 3.0)), int(floor(z * 3.0)), 9) - 0.5) * 0.09
	return Color(base.r + dith, base.g + dith, base.b + dith, 1.0)

func _build_terrain() -> void:
	var g := Geo.new()
	var res := 1.15
	var n := int(round(BH * 2.0 / res))
	var verts := PackedVector3Array()
	verts.resize((n + 1) * (n + 1))
	for j in range(n + 1):
		for i in range(n + 1):
			var x := -BH + float(i) * res
			var z := -BH + float(j) * res
			var h: float = L.height(x, z)
			h += (U.fbm(x * 0.5, z * 0.5, 5, 2) - 0.5) * 0.05
			verts[j * (n + 1) + i] = Vector3(x, h, z)
	var vcols := PackedColorArray()
	vcols.resize((n + 1) * (n + 1))
	for j in range(n + 1):
		for i in range(n + 1):
			var x := -BH + float(i) * res
			var z := -BH + float(j) * res
			var hx := L.height(x + 0.6, z) - L.height(x - 0.6, z)
			var hz := L.height(x, z + 0.6) - L.height(x, z - 0.6)
			var slope := sqrt(hx * hx + hz * hz)
			vcols[j * (n + 1) + i] = _terr_col(x, z, slope * 2.2)
	for j in n:
		for i in n:
			var a := verts[j * (n + 1) + i]
			var b := verts[j * (n + 1) + i + 1]
			var c := verts[(j + 1) * (n + 1) + i + 1]
			var d := verts[(j + 1) * (n + 1) + i]
			var ca := vcols[j * (n + 1) + i]
			var cb := vcols[j * (n + 1) + i + 1]
			var cc := vcols[(j + 1) * (n + 1) + i + 1]
			var cd := vcols[(j + 1) * (n + 1) + i]
			if (i + j) % 2 == 0:
				g.quad_c(a, b, c, d, ca, cb, cc, cd)
			else:
				g.tri_c(a, b, d, ca, cb, cd)
				g.tri_c(b, c, d, cb, cc, cd)
	var mi := g.to_instance("Terrain")
	_stage.add_child(mi)
	_build_skirt(n, verts, res)

func _build_skirt(n: int, verts: PackedVector3Array, res: float) -> void:
	var g := Geo.new()
	var strata: Array = biome.get("strata", [])
	var depth := 5.2
	var layers := 4
	var side := 0
	while side < 4:
		for i in n:
			var p0: Vector3
			var p1: Vector3
			match side:
				0:
					p0 = verts[i]
					p1 = verts[i + 1]
				1:
					p0 = verts[n * (n + 1) + i]
					p1 = verts[n * (n + 1) + i + 1]
				2:
					p0 = verts[i * (n + 1)]
					p1 = verts[(i + 1) * (n + 1)]
				3:
					p0 = verts[i * (n + 1) + n]
					p1 = verts[(i + 1) * (n + 1) + n]
			for l in layers:
				var f0 := float(l) / float(layers)
				var f1 := float(l + 1) / float(layers)
				var y0 := -depth * f0
				var y1 := -depth * f1
				var band := l % maxi(strata.size(), 1)
				var c: Color = U.hex(int(strata[band])) if not strata.is_empty() else col["stoneD"]
				var vary := U.h2(i / 3, l, 11)
				var cc := U.mul_c(c, 0.72 + vary * 0.36)
				var out := (f0 * 0.28)
				var a0 := Vector3(p0.x * (1.0 + out), y0 + p0.y, p0.z * (1.0 + out))
				var a1 := Vector3(p1.x * (1.0 + out), y0 + p1.y, p1.z * (1.0 + out))
				var b0 := Vector3(p0.x * (1.0 + out), y1, p0.z * (1.0 + out))
				var b1 := Vector3(p1.x * (1.0 + out), y1, p1.z * (1.0 + out))
				g.quad(a0, a1, b1, b0, cc)
				g.quad(b0, b1, a1, a0, U.mul_c(cc, 0.8))
		side += 1
	var shelf := Geo.new()
	shelf.disc(Vector3(0, -depth - 0.3, 0), BH * 1.06, 40, U.mul_c(col["stoneD"], 0.42))
	var mi2 := shelf.to_instance("Shelf")
	_stage.add_child(mi2)
	var mi := g.to_instance("Cliffs")
	_stage.add_child(mi)

# ----------------------------------------------------------------- road ----

func _build_road() -> void:
	var g := Geo.new()
	var n := L.road.size()
	var step := 3
	var prev: PackedVector3Array = PackedVector3Array()
	for i in range(n):
		if i % step != 0 and i != n - 1:
			continue
		var p2: Vector2 = L.road[i]
		var s: float = L.cum[i]
		var nrm2: Vector2 = L.normal_at(s)
		var h: float = L.height(p2.x, p2.y) + 0.035
		var a := Vector3(p2.x + nrm2.x * 1.05, h, p2.y + nrm2.y * 1.05)
		var b := Vector3(p2.x - nrm2.x * 1.05, h, p2.y - nrm2.y * 1.05)
		var cur := PackedVector3Array([a, b])
		if prev.size() == 2:
			var t := U.h2(i, 3, 17)
			var base: Color = col["road"]
			if t > 0.72:
				base = base.lerp(col["roadD"], 0.5)
			elif t < 0.2:
				base = base.lerp(col["stoneL"], 0.35)
			# split the strip down the middle so it reads as two cart tracks
			var ma := prev[0].lerp(prev[1], 0.5)
			var mb := cur[0].lerp(cur[1], 0.5)
			g.quad(prev[0], cur[0], mb, ma, base)
			g.quad(ma, mb, cur[1], prev[1], U.mul_c(base, 0.93))
			# kerb stones along both sides
			for k in 2:
				var side := 1.0 if k == 0 else -1.0
				var e0 := prev[k] + Vector3(0, 0.01, 0)
				var e1 := cur[k] + Vector3(0, 0.01, 0)
				var off := (e1 - e0).normalized().cross(Vector3.UP) * 0.2 * side
				g.quad(e0, e1, e1 + off + Vector3(0, -0.02, 0), e0 + off + Vector3(0, -0.02, 0), U.mul_c(col["roadD"], 0.82))
		prev = cur
	var mi := g.to_instance("Road")
	_stage.add_child(mi)

func _build_stream() -> void:
	if L.stream.is_empty():
		return
	var g := Geo.new()
	var pts: PackedVector2Array = L.stream
	var lvl := 1e9
	for p in pts:
		lvl = minf(lvl, L.height(p.x, p.y))
	lvl += 0.06
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for i in range(pts.size()):
		var p := pts[i]
		var q := pts[mini(i + 1, pts.size() - 1)]
		var r := pts[maxi(i - 1, 0)]
		var d := (q - r)
		if d.length_squared() < 1e-6:
			d = Vector2(0, 1)
		d = d.normalized()
		var nrm := Vector2(-d.y, d.x) * 0.95
		left.append(Vector3(p.x + nrm.x, lvl, p.y + nrm.y))
		right.append(Vector3(p.x - nrm.x, lvl, p.y - nrm.y))
	for i in range(pts.size() - 1):
		var c: Color = col["mud"].lerp(Color(0.08, 0.22, 0.26), 0.85)
		var t := U.h2(i, 7, 5)
		c = c.lerp(Color(0.16, 0.34, 0.38), t * 0.35)
		g.quad(left[i], right[i], right[i + 1], left[i + 1], c)
	# banks
	for i in range(pts.size() - 1):
		for k in 2:
			var e0: Vector3 = left[i] if k == 0 else right[i]
			var e1: Vector3 = left[i + 1] if k == 0 else right[i + 1]
			var outward: Vector3 = (e0 - Vector3(pts[i].x, lvl, pts[i].y)).normalized() * 0.55
			if k == 1:
				outward = -outward
			g.quad(e0, e1, e1 + outward - Vector3(0, 0.22, 0), e0 + outward - Vector3(0, 0.22, 0), col["mud"])
	_build_bridge(g, lvl)
	var mi := g.to_instance("Water")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.18
	mat.metallic = 0.35
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mi.material_override = mat
	_stage.add_child(mi)

func _build_bridge(g, lvl: float) -> void:
	var s: float = L.stream_cross
	if s <= 0.0:
		return
	var p := L.pos_at(s)
	var d := L.dir_at(s)
	var nrm := L.normal_at(s)
	for k in 7:
		var t := (float(k) / 6.0 - 0.5) * 4.6
		var c := p + d * t
		var y := lvl + 0.55
		var a := Vector3(c.x + nrm.x * 1.45, y, c.y + nrm.y * 1.45)
		var b := Vector3(c.x - nrm.x * 1.45, y, c.y - nrm.y * 1.45)
		var th := Vector3(0, 0.16, 0)
		var cc: Color = col["bark"].lerp(col["road"], 0.45)
		g.box(Vector3(c.x, y - 0.1, c.y), Vector3(1.45, 0.16, 0.62), cc, Basis(Vector3.UP, atan2(d.x, d.y)))
	# rails
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		for j in 5:
			var t := (float(j) / 4.0 - 0.5) * 4.4
			var c := p + d * t + nrm * 1.35 * side
			g.cyl(Vector3(c.x, lvl + 0.45, c.y), Vector3(c.x, lvl + 1.15, c.y), 0.07, 0.06, 5, col["woodD" if col.has("woodD") else "bark"])
		var e0 := p + d * -2.2 + nrm * 1.35 * side
		var e1 := p + d * 2.2 + nrm * 1.35 * side
		g.cyl(Vector3(e0.x, lvl + 1.1, e0.y), Vector3(e1.x, lvl + 1.1, e1.y), 0.07, 0.07, 5, col["bark"])

# ---------------------------------------------------------------- props ----

func _free_spot(p: Vector2, margin: float, pad_margin: float) -> bool:
	if absf(p.x) > BH - margin or absf(p.y) > BH - margin:
		return false
	if L.road_dist(p.x, p.y) < 1.35 + pad_margin:
		return false
	for i in range(L.pads.size()):
		var v: Vector3 = L.pads[i]["pos"]
		if Vector2(v.x - p.x, v.z - p.y).length() < 1.3 + pad_margin:
			return false
	if not L.stream.is_empty():
		for q in L.stream:
			if q.distance_to(p) < 1.2 + pad_margin:
				return false
	return true

func _build_props() -> void:
	var g := Geo.new()
	var trees: Array = biome.get("trees", [])
	for entry in trees:
		var kind: String = entry[0]
		var count: int = int(entry[1])
		var hmin: float = entry[2]
		var hmax: float = entry[3]
		var placed := 0
		var guard := 0
		while placed < count and guard < count * 30:
			guard += 1
			var p := Vector2(rng.range(-BH + 1.4, BH - 1.4), rng.range(-BH + 1.4, BH - 1.4))
			if not _free_spot(p, 1.5, 1.1):
				continue
			if p.distance_to(Vector2(L.gate.x, L.gate.z)) < 3.2:
				continue
			var h := rng.range(hmin, hmax)
			_tree(g, kind, Vector3(p.x, L.height(p.x, p.y), p.y), h)
			placed += 1
	var stumps: int = int(biome.get("stumps", 4))
	for i in stumps:
		var p := Vector2(rng.range(-BH + 2, BH - 2), rng.range(-BH + 2, BH - 2))
		if not _free_spot(p, 1.7, 0.8):
			continue
		var y: float = L.height(p.x, p.y)
		g.cyl(Vector3(p.x, y - 0.1, p.y), Vector3(p.x, y + rng.range(0.22, 0.45), p.y), 0.22, 0.18, 7, col["bark"])
	var rocks: int = int(biome.get("rocks", 50))
	for i in rocks:
		var p := Vector2(rng.range(-BH + 0.8, BH - 0.8), rng.range(-BH + 0.8, BH - 0.8))
		var near_road: bool = L.road_dist(p.x, p.y) < 2.0
		if near_road and rng.chance(0.75):
			continue
		if absf(p.x) > BH - 0.9 or absf(p.y) > BH - 0.9:
			continue
		var y: float = L.height(p.x, p.y)
		var s := rng.range(0.12, 0.55)
		var cc: Color = col["stone"] if rng.chance(0.6) else col["stoneD"]
		var basis := Basis(Vector3.UP, rng.range(0, TAU)) * Basis(Vector3.RIGHT, rng.range(-0.4, 0.4))
		g.sphere(Vector3(p.x, y + s * 0.35, p.y), s, 6, 4, cc, Vector3(1.0, rng.range(0.5, 0.9), rng.range(0.7, 1.1)), basis)
	var tufts: int = int(biome.get("tufts", 260))
	for i in tufts:
		var p := Vector2(rng.range(-BH + 0.6, BH - 0.6), rng.range(-BH + 0.6, BH - 0.6))
		var dr: float = L.road_dist(p.x, p.y)
		if dr < 1.28:
			continue
		var y: float = L.height(p.x, p.y)
		var cc: Color = col["tuftA"] if rng.chance(0.7) else col["tuftB"]
		var blades := rng.rint(2, 4)
		for b in blades:
			var dir := Vector3(rng.range(-0.4, 0.4), 1.0, rng.range(-0.4, 0.4))
			g.blade(Vector3(p.x + rng.range(-0.14, 0.14), y, p.y + rng.range(-0.14, 0.14)), dir, rng.range(0.22, 0.5), 0.1, cc)
	var puddles: int = int(biome.get("puddles", 0))
	for i in puddles:
		var p := Vector2(rng.range(-BH + 2, BH - 2), rng.range(-BH + 2, BH - 2))
		if not _free_spot(p, 2.2, 0.6):
			continue
		var y: float = L.height(p.x, p.y) + 0.02
		var r := rng.range(0.5, 1.5)
		var wc := Color(0.13, 0.28, 0.34).lerp(col["mud"], 0.3)
		g.disc(Vector3(p.x, y, p.y), r, 12, wc)
		g.ring(Vector3(p.x, y + 0.005, p.y), r * 0.98, r * 1.16, 12, col["mud"])
	var mi := g.to_instance("Props")
	_stage.add_child(mi)

func _tree(g, kind: String, base: Vector3, h: float) -> void:
	var bark: Color = col["bark"]
	var leaf: Color = col["leaf"]
	var leaf_l: Color = col["leafL"]
	var rot := Basis(Vector3.UP, rng.range(0, TAU))
	match kind:
		"pine":
			var trunk_h := h * 0.32
			g.cyl(base + Vector3(0, -0.1, 0), base + Vector3(0, trunk_h, 0), h * 0.055, h * 0.035, 6, bark)
			var tiers := 4
			for i in tiers:
				var t := float(i) / float(tiers - 1)
				var y := trunk_h * 0.7 + t * h * 0.66
				var r := h * (0.22 - 0.12 * t)
				var cc: Color = leaf if i % 2 == 0 else leaf_l
				g.cone(base + Vector3(0, y, 0), Vector3.UP, r, h * 0.3, 7, cc)
		"tree":
			var trunk_h := h * 0.45
			g.cyl(base + Vector3(0, -0.1, 0), base + Vector3(0, trunk_h, 0), h * 0.07, h * 0.045, 6, bark)
			for i in 3:
				var off := Vector3(rng.range(-0.35, 0.35), trunk_h + h * (0.14 + 0.13 * i), rng.range(-0.35, 0.35)) * (1.0 - 0.2 * i)
				var r := h * (0.3 - 0.07 * i)
				var cc: Color = leaf if i != 1 else leaf_l
				g.sphere(base + off, r, 7, 5, cc, Vector3(1.0, 0.85, 1.0), rot)
		"willow":
			var trunk_h := h * 0.4
			g.cyl(base + Vector3(0, -0.1, 0), base + Vector3(0, trunk_h, 0), h * 0.075, h * 0.05, 6, bark)
			g.sphere(base + Vector3(0, trunk_h + h * 0.16, 0), h * 0.26, 7, 5, leaf, Vector3(1.15, 0.72, 1.15), rot)
			for i in 7:
				var a := TAU * float(i) / 7.0 + rng.range(0, 0.4)
				var off := Vector3(cos(a), 0, sin(a)) * h * 0.2
				g.cone(base + Vector3(off.x, trunk_h + h * 0.2, off.z), Vector3.DOWN, h * 0.055, h * 0.4, 5, leaf_l)
		"palm":
			var trunk_h := h * 0.78
			var bend := Vector3(rng.range(-0.5, 0.5), 0, rng.range(-0.5, 0.5))
			var segs := 4
			var prev := base
			for i in range(1, segs + 1):
				var t := float(i) / float(segs)
				var p := base + Vector3(bend.x * t * t, trunk_h * t, bend.z * t * t)
				g.cyl(prev + Vector3(0, -0.02, 0), p, h * 0.055 * (1.0 - 0.5 * t) + 0.02, h * 0.05 * (1.0 - 0.5 * t), 6, bark)
				prev = p
			for i in 6:
				var a := TAU * float(i) / 6.0 + rng.range(0, 0.3)
				var dir := Vector3(cos(a), -0.15, sin(a)).normalized()
				g.cone(prev, dir, h * 0.055, h * 0.34, 4, leaf if i % 2 == 0 else leaf_l)
		"charred":
			var trunk_h := h * 0.56
			var barkc: Color = Color(0.20, 0.16, 0.14).lerp(bark, 0.45)
			var ashc: Color = Color(0.30, 0.28, 0.27)
			g.cyl(base + Vector3(0, -0.15, 0), base + Vector3(0, trunk_h * 0.5, 0), h * 0.085, h * 0.062, 6, barkc)
			g.sphere(base + Vector3(0, trunk_h * 0.5, 0), h * 0.072, 6, 4, barkc * 0.9)
			g.cyl(base + Vector3(0, trunk_h * 0.48, 0), base + Vector3(0, trunk_h, 0), h * 0.055, h * 0.028, 6, ashc * 0.8)
			for i in 3:
				var a := TAU * float(i) / 3.0 + rng.range(0, 0.7)
				var dir := Vector3(cos(a) * 0.7, 0.72, sin(a) * 0.7).normalized()
				var from := base + Vector3(0, trunk_h * (0.62 + 0.1 * i), 0)
				var tip := from + dir * h * rng.range(0.3, 0.46)
				g.cyl(from, tip, h * 0.032, h * 0.012, 4, barkc)
				g.cyl(tip, tip + Vector3(0, h * 0.1, 0), h * 0.012, 0.008, 3, ashc)
		_:
			g.cyl(base + Vector3(0, -0.1, 0), base + Vector3(0, h * 0.4, 0), h * 0.06, 0.03, 6, bark)

# ----------------------------------------------------------------- pads ----

func _build_pads() -> void:
	var g := Geo.new()
	for p in L.pads:
		var v: Vector3 = p["pos"]
		var base_h := v.y - 0.14
		g.disc(Vector3(v.x, base_h + 0.14, v.z), 0.98, 14, U.mul_c(col["stone"], 0.44))
		g.cyl(Vector3(v.x, base_h, v.z), Vector3(v.x, base_h + 0.15, v.z), 0.97, 0.92, 14, U.mul_c(col["stone"], 0.8))
		g.ring(Vector3(v.x, base_h + 0.15, v.z), 0.8, 0.92, 14, U.mul_c(col["stoneL"], 0.6))
		g.ring(Vector3(v.x, base_h + 0.151, v.z), 0.62, 0.66, 12, U.mul_c(col["stoneD"], 0.9))
		for k in 4:
			var a := TAU * float(k) / 4.0 + PI * 0.25
			var off := Vector3(cos(a) * 0.9, 0.0, sin(a) * 0.9)
			g.box(Vector3(v.x + off.x, base_h + 0.2, v.z + off.z), Vector3(0.16, 0.22, 0.16), col["stoneD"], Basis(Vector3.UP, a))
	var mi := g.to_instance("Pads")
	_stage.add_child(mi)

# ----------------------------------------------------------- gate/beacon ----

func _build_backdrop() -> void:
	var g := Geo.new()
	var bgc: Color = col.get("bg", Color(0.05, 0.07, 0.13))
	var far: Color = bgc.lerp(col["stone"], 0.085)
	var far2: Color = bgc.lerp(col["stoneD"], 0.11)
	var r2 := RNG.new(9001)
	for i in 26:
		var a := TAU * float(i) / 26.0 + r2.range(-0.05, 0.05)
		var r := r2.range(88.0, 128.0)
		var hgt := r2.range(6.0, 13.0)
		var wid := r2.range(18.0, 36.0)
		var p := Vector3(cos(a) * r, -26.0, sin(a) * r)
		g.cone(p, Vector3.UP, wid, hgt, 5, far)
		g.cone(p + Vector3(wid * 0.6, 0, wid * 0.2), Vector3.UP, wid * 0.55, hgt * 0.62, 4, far2)
	for i in 14:
		var a := TAU * float(i) / 14.0 + 0.19
		var r := r2.range(58.0, 72.0)
		var hgt := r2.range(3.0, 7.0)
		var p := Vector3(cos(a) * r, -18.0, sin(a) * r)
		g.cone(p, Vector3.UP, r2.range(12.0, 22.0), hgt, 5, far2.lerp(bgc, 0.5))
	var mi := g.to_instance("Backdrop")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(mi)

func _build_gate() -> void:
	var g := Geo.new()
	var gp: Vector3 = L.gate
	var d2: Vector2 = L.dir_at(L.length)
	var nrm := Vector2(-d2.y, d2.x)
	var yaw := atan2(d2.x, d2.y)
	var basis := Basis(Vector3.UP, yaw)
	for side in [-1.0, 1.0]:
		var p := Vector3(gp.x + nrm.x * 1.75 * side, L.height(gp.x, gp.z), gp.z + nrm.y * 1.75 * side)
		g.box(p + Vector3(0, 1.5, 0), Vector3(0.66, 3.0, 0.66), col["stone"], basis)
		g.box(p + Vector3(0, 3.1, 0), Vector3(0.82, 0.24, 0.82), col["stoneL"], basis)
		g.box(p + Vector3(0, 0.2, 0), Vector3(0.9, 0.4, 0.9), col["stoneD"], basis)
		# banner
		g.box(p + Vector3(0, 2.35, 0), Vector3(0.05, 1.1, 0.5), U.hex(0x7c2c24), basis)
	# lintel
	g.box(Vector3(gp.x, 3.1, gp.z), Vector3(3.9, 0.34, 0.5), col["stoneL"], basis)
	g.box(Vector3(gp.x, 3.42, gp.z), Vector3(3.3, 0.22, 0.4), col["stone"], basis)
	# fortress wall running along the board edge either side of the gate
	var wall_y := L.height(gp.x, gp.z)
	for side in [-1.0, 1.0]:
		var segs := 5
		for k in segs:
			var off := 2.5 + float(k) * 1.62
			var wp := Vector3(gp.x + nrm.x * off * side, wall_y, gp.z + nrm.y * off * side)
			var hh := 2.55 if k % 2 == 0 else 2.85
			g.box(wp + Vector3(0, hh * 0.5, 0), Vector3(1.62, hh, 0.82), U.mul_c(col["stone"], 0.92), basis)
			g.box(wp + Vector3(0, hh + 0.1, 0), Vector3(1.7, 0.2, 0.9), col["stoneL"], basis)
			for b in 2:
				var bx := (float(b) - 0.5) * 0.78
				g.box(wp + basis * Vector3(bx, hh + 0.32, 0), Vector3(0.4, 0.44, 0.86), col["stone"], basis)
			if k % 2 == 1:
				g.box(wp + basis * Vector3(0, 1.5, 0.42), Vector3(0.24, 0.5, 0.06), U.hex(0x2b3550), basis)
		# corner turret
		var tp := Vector3(gp.x + nrm.x * 10.9 * side, wall_y, gp.z + nrm.y * 10.9 * side)
		g.cyl(tp + Vector3(0, -0.2, 0), tp + Vector3(0, 4.3, 0), 1.0, 0.86, 10, col["stone"])
		g.cyl(tp + Vector3(0, 4.3, 0), tp + Vector3(0, 4.62, 0), 1.06, 1.0, 10, col["stoneL"])
		g.cone(tp + Vector3(0, 4.62, 0), Vector3.UP, 1.16, 2.1, 10, U.hex(0x2f4c6c))
		g.box(tp + Vector3(0, 2.1, 0), Vector3(0.2, 0.62, 0.95), U.hex(0x1d2436))
		g.box(tp + Vector3(0, 2.1, 0), Vector3(0.95, 0.62, 0.2), U.hex(0x1d2436))
	var mi := g.to_instance("Gate")
	_stage.add_child(mi)

func _build_beacon() -> void:
	beacon_node = Node3D.new()
	beacon_node.name = "Beacon"
	beacon_node.position = L.beacon
	add_child(beacon_node)
	var g := Geo.new()
	g.cyl(Vector3(0, -0.1, 0), Vector3(0, 0.55, 0), 0.75, 0.55, 9, col["stoneD"])
	g.cyl(Vector3(0, 0.55, 0), Vector3(0, 0.75, 0), 0.55, 0.42, 9, col["stone"])
	g.ring(Vector3(0, 0.62, 0), 0.42, 0.58, 9, U.mul_c(col["stoneL"], 1.1))
	var mi := g.to_instance("Base")
	beacon_node.add_child(mi)

	var crystal := Geo.new()
	var tint: Color = biome.get("wisp", Color(0.69, 0.56, 1.0))
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		var dir := Vector3(cos(a) * 0.55, 1.0, sin(a) * 0.55).normalized()
		var base := Vector3(cos(a) * 0.18, 0.78, sin(a) * 0.18)
		crystal.cyl(base, base + dir * rng.range(0.55, 1.05), 0.13, 0.02, 5, tint)
	var cmi := crystal.to_instance("Crystal")
	var mm := StandardMaterial3D.new()
	mm.vertex_color_use_as_albedo = true
	mm.emission_enabled = true
	mm.emission = tint
	mm.emission_energy_multiplier = 3.4
	mm.albedo_color = tint
	mm.roughness = 0.25
	mm.disable_receive_shadows = true
	cmi.material_override = mm
	beacon_node.add_child(cmi)

	beacon_light = OmniLight3D.new()
	beacon_light.light_color = tint
	beacon_light.light_energy = 2.6
	beacon_light.omni_range = 8.0
	beacon_light.position = Vector3(0, 1.3, 0)
	beacon_node.add_child(beacon_light)

func pulse_beacon(t: float, health: float) -> void:
	if beacon_light == null:
		return
	var k := 0.75 + 0.25 * sin(t * 2.2)
	beacon_light.light_energy = 2.6 * k * (0.4 + 0.6 * health)
	if beacon_node != null:
		beacon_node.rotation.y = t * 0.25
		var s := 1.0 + 0.04 * sin(t * 3.1)
		beacon_node.scale = Vector3(s, 1.0, s)

# -------------------------------------------------------------- weather ----

func _build_weather() -> void:
	var wx: Dictionary = biome.get("wx", {})
	if wx.is_empty():
		return
	var kind: String = wx.get("kind", "ash")
	var count: int = int(wx.get("n", 100))
	var p := GPUParticles3D.new()
	p.name = "Weather"
	p.amount = count
	p.lifetime = 9.0
	p.preprocess = 6.0
	p.explosiveness = 0.0
	p.randomness = 1.0
	p.fixed_fps = 0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-BH * 2, -6, -BH * 2), Vector3(BH * 4, 22, BH * 4))
	p.position = Vector3(0, 9.0, 0)

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(BH + 3.0, 7.0, BH + 3.0)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 35.0
	var vel: Vector3 = wx.get("vel", Vector3(0.4, -0.2, 0.2))
	pm.gravity = Vector3(vel.x * 0.35, -absf(vel.y) * 0.5, vel.z * 0.35)
	pm.initial_velocity_min = absf(vel.y) * 0.55
	pm.initial_velocity_max = absf(vel.y) * 1.0
	pm.scale_min = 0.6
	pm.scale_max = 1.35
	if kind == "fireflies":
		pm.gravity = Vector3(0, 0.06, 0)
		pm.initial_velocity_min = 0.05
		pm.initial_velocity_max = 0.22
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 1.6
		pm.turbulence_noise_scale = 6.0
	elif kind == "ember":
		pm.gravity = Vector3(vel.x * 0.4, 0.55, vel.z * 0.4)
		pm.initial_velocity_min = 0.2
		pm.initial_velocity_max = 0.9
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 1.2
		pm.turbulence_noise_scale = 9.0
	p.process_material = pm

	var qm := QuadMesh.new()
	var size: float = float(wx.get("size", 0.06))
	qm.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	var c: Color = U.hex(0xff0000)
	c = wx.get("col", Color(1, 1, 1))
	mat.albedo_color = c
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = false
	if kind == "fireflies" or kind == "ember":
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = kind == "fireflies" and 2.2 or 4.0
		mat.albedo_color = Color(c.r, c.g, c.b, 0.95)
	qm.material = mat
	p.draw_pass_1 = qm
	_stage.add_child(p)

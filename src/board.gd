class_name WarBoard
extends Node3D
## Builds one biome's board: terrain, road, stream, props, pads, gate, beacon,
## lighting and weather. Everything static is welded into a few meshes.

const U := preload("res://src/util.gd")
const RNG := preload("res://src/rng.gd")
const Geo := preload("res://src/mesh_lib.gd")
const LayoutScript := preload("res://src/layout.gd")

const BH := 18.0

var L   ## WarLayout or CxWorld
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
var _ember_geo: Geo = null
var _teal_geo: Geo = null
var _wind_mat: ShaderMaterial = null
var CxCount := 0
var _puddles: Array = []

func build(p_layout, p_biome: Dictionary, level: int) -> void:
	L = p_layout
	biome = p_biome
	col = biome["col"]
	rng = RNG.new(1337 + level * 97)
	_stage = Node3D.new()
	_stage.name = "Stage"
	add_child(_stage)
	if L is CxWorld:
		# the measured rig brings its own WorldEnvironment + 2 directional + point lights
		var rig: Dictionary = CxScene.build(_stage, L.field)
		var env2: Environment = rig["env"]
		env2.tonemap_exposure = 1.0
		var warm := CxScene.warm_for(String(L.field.bio.get("key", "ashen")))
		if absf(warm - 1.0) > 0.001:
			var c: Color = env2.ambient_light_color
			env2.ambient_light_color = Color(clampf(c.r * warm * 1.15, 0.0, 1.0), c.g, clampf(c.b / warm / 1.15, 0.0, 1.0))
		CxScene.beacon_light(_stage, L.field, 0.6, true)
		CxScene.fires(_stage, L.field)
		CxScene.env_glows(_stage, L.field, 0.2)
	else:
		_setup_env()
		_setup_lights()
	if L is CxWorld:
		# B2: the measured world draws its own terrain / road / water / keep / props
		_build_measured()
	else:
		_build_terrain()
		_build_road()
		_build_stream()
		_build_props()
		_build_pads()
		_build_gate()
		_build_beacon()
		_build_weather()

## Build the reference-exact board: terrain grid, road ribbon, water, keep and the
## 370 scatter/dress records, all from the measured `CxField`. Mirrors the recipe
## in the codex project's src/war_view.gd:30-120 (which the metric loop validated).
func _build_measured() -> void:
	var t0 := Time.get_ticks_msec()
	var f: CxField = L.field
	var key := String(f.bio.get("key", "ashen"))
	CxGfx.emis_scale = 1.0
	CxScene.fire_mul = 1.0
	var S := CxTerrain.build(f)
	var P: CxSoup = f.world_soup
	var W := CxSoup.new()
	CxWater.ponds(f, W)
	CxWater.puddles(f, W)
	CxWater.stream(f, W)
	CxWater.warm_pass(f, W)

	CxGfx.detail_gain = CxGfx.gain_for(key)
	CxGfx.water_glow = CxScene.water_glow_for(key)
	var mat := CxGfx.material()
	var pm := CxGfx.material(false)
	var wind := float(CxBiomes.for_index(f.index).get("wind", 1.0))
	var ccfg := CxScene.cover_for(key)
	var cv: Vector4 = ccfg["c"]
	for m in [mat, pm]:
		var sm := m as ShaderMaterial
		sm.set_shader_parameter("wind", wind)
		sm.set_shader_parameter("detail_gain", CxGfx.detail_gain)
		sm.set_shader_parameter("spec_scale", CxGfx.spec_scale)
		sm.set_shader_parameter("tex_k", CxGfx.tex_k_mul)
		sm.set_shader_parameter("emis_scale", CxGfx.emis_scale)
		sm.set_shader_parameter("u_cover", Vector4(cv.x, cv.y * CxGfx.cover_y_mul, cv.z * CxGfx.cover_z_mul, cv.w))
		sm.set_shader_parameter("u_cover_col", (ccfg["cc"] as Color) * CxGfx.cover_col_mul)
		sm.set_shader_parameter("cover_keep", CxGfx.cover_keep_mul)
		sm.set_shader_parameter("cover_tex", CxGfx.cover_tex_mul)
		sm.set_shader_parameter("u_cover_p", ccfg["cp"])

	var mi := MeshInstance3D.new(); mi.name = "Terrain"
	mi.mesh = S.to_mesh(); mi.material_override = mat; _stage.add_child(mi)
	if P != null and P.pos.size() > 0:
		var pmi := MeshInstance3D.new(); pmi.name = "Props"
		pmi.mesh = P.to_mesh(); pmi.material_override = pm; _stage.add_child(pmi)
	if f.struct_soup != null and f.struct_soup.pos.size() > 0:
		var smi := MeshInstance3D.new(); smi.name = "Structures"
		smi.mesh = f.struct_soup.to_mesh(); smi.material_override = pm; _stage.add_child(smi)
	if W.pos.size() > 0:
		var wmi := MeshInstance3D.new(); wmi.name = "Water"
		wmi.mesh = W.to_mesh()
		var wcfg := CxScene.water_for(key)
		var wmat := CxGfx.material(true) as ShaderMaterial
		wmat.set_shader_parameter("is_water", true)
		wmat.set_shader_parameter("wat", wcfg["wat"])
		wmat.set_shader_parameter("watA", wcfg["a"])
		wmat.set_shader_parameter("watB", wcfg["b"])
		wmat.set_shader_parameter("water_glow", CxGfx.water_glow)
		wmi.material_override = wmat
		_stage.add_child(wmi)
	print("B2 build_ms=%d terrain=%d props=%d struct=%d water=%d" % [
		Time.get_ticks_msec() - t0, S.pos.size(), P.pos.size() if P else 0,
		f.struct_soup.pos.size() if f.struct_soup else 0, W.pos.size()])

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

	# Step 2: the measured light rig (codex war_scene.lights_for). The second
	# directional light needs the Forward+ renderer; on Mobile it is dropped.
	WarCxLight.enabled = OS.has_environment("WD_CXLIGHTS")
	if WarCxLight.enabled:
		WarCxLight.apply(env.environment, moon, fill, String(biome.get("key", "ashen")))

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
			var hx: float = L.height(x + 0.6, z) - L.height(x - 0.6, z)
			var hz: float = L.height(x, z + 0.6) - L.height(x, z - 0.6)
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
	var n: int = L.road.size()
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
	var lava: bool = bool(biome.get("lava", false))
	var hot := Color(1.0, 0.42, 0.08) if lava else Color(0.075, 0.145, 0.175)
	for i in range(pts.size() - 1):
		var c: Color = col["mud"].lerp(hot, 0.9 if lava else 0.72)
		var t := U.h2(i, 7, 5)
		c = c.lerp(hot.lerp(Color(1.0, 0.86, 0.36), 0.5) if lava else Color(0.095, 0.175, 0.205), t * 0.35)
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
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.42 if not lava else 0.6
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	var glow: float = 0.9 if lava else float(biome.get("water_glow", 0.0)) * 0.25
	if glow > 0.01:
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.38, 0.07) if lava else Color(0.25, 0.55, 0.62)
		mat.emission_energy_multiplier = glow * (2.4 if lava else 0.3)
	mi.material_override = mat
	_stage.add_child(mi)
	# the molten river lights the ground it runs through
	if lava:
		var li := 0
		while li < pts.size() - 2:
			var lp := pts[li]
			var pl := OmniLight3D.new()
			pl.position = Vector3(lp.x, lvl + 0.7, lp.y)
			pl.light_color = Color(1.0, 0.46, 0.14)
			pl.light_energy = 2.6
			pl.omni_range = 7.5
			pl.omni_attenuation = 1.4
			pl.shadow_enabled = false
			pl.distance_fade_enabled = true
			pl.distance_fade_begin = 42.0
			pl.distance_fade_length = 22.0
			_stage.add_child(pl)
			li += 3

func _build_bridge(g, lvl: float) -> void:
	var s: float = L.stream_cross
	if s <= 0.0:
		return
	var p: Vector2 = L.pos_at(s)
	var d: Vector2 = L.dir_at(s)
	var nrm: Vector2 = L.normal_at(s)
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
	_ember_geo = Geo.new()
	_teal_geo = Geo.new()
	_puddles.clear()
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
			var base := Vector3(p.x, L.height(p.x, p.y), p.y)
			if WarCxProp.enabled and WarCxProp.supported(kind):
				# Step 3: the exact PROP geometry from the measured port
				var mesh := WarCxProp.build(kind, int(base.x * 131.0 + base.z * 977.0), h)
				if mesh != null:
					var mi := MeshInstance3D.new()
					mi.mesh = mesh
					mi.material_override = _wind_material()
					mi.position = base
					mi.rotation.y = rng.range(0.0, TAU)
					_stage.add_child(mi)
					CxCount += 1
			else:
				_tree(g, kind, base, h)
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
		var wc := Color(0.07, 0.155, 0.19).lerp(col["mud"], 0.35)
		g.disc(Vector3(p.x, y, p.y), r, 12, wc)
		g.ring(Vector3(p.x, y + 0.005, p.y), r * 0.98, r * 1.16, 12, col["mud"])
		_puddles.append({"p": p, "r": r, "y": y})
	_dress(g)
	var mi := g.to_instance("Props")
	mi.material_override = _wind_material()
	_stage.add_child(mi)
	if _ember_geo != null and not _ember_geo.is_empty():
		var emi := _ember_geo.to_instance("Embers")
		emi.material_override = _glow_material(Color(1.0, 0.32, 0.07), 1.15)
		emi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(emi)
	if _teal_geo != null and not _teal_geo.is_empty():
		var tmi := _teal_geo.to_instance("Glow")
		tmi.material_override = _glow_material(Color(0.42, 0.98, 0.86), 1.35)
		tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(tmi)

## A cone with an arbitrary basis (squash / tilt / yaw) and a vertical colour
## gradient, so a pine tier can be lumpy, leaning and darker at its base.
func _cone_xf(g, centre: Vector3, r: float, hh: float, seg: int, bas: Basis,
		col_tip: Color, col_base: Color, lump: float) -> void:
	var apex: Vector3 = centre + bas * Vector3(0, hh, 0)
	var ring: Array[Vector3] = []
	for i in seg:
		var a := TAU * float(i) / float(seg)
		var j := 1.0 + lump * (U.vnoise(cos(a) * 2.3, sin(a) * 2.3, 4.0) - 0.5) * 2.0
		ring.append(centre + bas * Vector3(cos(a) * r * j, 0.0, sin(a) * r * j))
	for i in seg:
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % seg]
		var mid: Color = col_base.lerp(col_tip, 0.45)
		g.tri_c(p0, apex, p1, col_base, col_tip, mid)
	# underside cap so the tier is not hollow from below
	for i in seg:
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % seg]
		g.tri_c(centre, p0, p1, U.mul_c(col_base, 0.7), col_base, col_base)

## Recursive bare branches, ported from the reference PROP.tree.
func _branch(g, a: Vector3, d: Vector3, ln: float, r: float, depth: int,
		bark: Color, tip: Color, ember: float) -> void:
	var b: Vector3 = a + d * ln
	var hot: bool = ember > 0.0 and depth >= 3
	var segs := 4 if depth > 1 else 6
	g.cyl(a, b, r, r * 0.64, segs, tip if hot else bark, false)
	if hot and _ember_geo != null:
		_ember_geo.sphere(b, r * 0.7, 4, 3, tip)
	if depth >= 4 or ln < 0.3:
		return
	var kids := rng.rint(2, 3) if depth == 0 else rng.rint(1, 2)
	for k in kids:
		var nd := Vector3(d.x + rng.range(-1.0, 1.0), d.y * 0.5 + rng.range(0.05, 0.7), d.z + rng.range(-1.0, 1.0)).normalized()
		_branch(g, b, nd, ln * rng.range(0.55, 0.8), r * 0.58, depth + 1, bark, tip, ember)
	if depth < 2:
		var up := Vector3(d.x + rng.range(-0.3, 0.3), 1.0, d.z + rng.range(-0.3, 0.3)).normalized()
		_branch(g, b, up, ln * 0.72, r * 0.64, depth + 1, bark, tip, ember)

func _tree(g, kind: String, base: Vector3, h: float) -> void:
	var bark: Color = col["bark"]
	var leaf: Color = col["leaf"]
	var leaf_l: Color = col["leafL"]
	match kind:
		"pine":
			g.wind_from(base.y, h, float(biome.get("wind", 1.0)))
			var lean := Vector3(rng.range(-0.05, 0.05) * h, 0, rng.range(-0.05, 0.05) * h)
			g.cyl(base + Vector3(0, -0.1, 0), base + lean + Vector3(0, h * 0.94, 0),
				h * 0.05, h * 0.012, 6, U.mul_c(bark, rng.range(0.8, 1.2)))
			var tiers := roundi(4.0 + h * 0.55)
			for k in tiers:
				var u := float(k) / float(tiers - 1)
				var y := h * (0.2 + 0.66 * u)
				var rr := h * (0.33 - 0.23 * u) * rng.range(0.88, 1.1)
				var th := h * (0.3 - 0.11 * u)
				var ph := rng.range(0.0, TAU)
				var cc: Color = U.mul_c(leaf.lerp(leaf_l, rng.range(0.0, 0.6) + u * 0.25), rng.range(0.8, 1.15))
				var bas := Basis(Vector3.UP, ph)
				bas = bas.rotated(Vector3.RIGHT, rng.range(-0.07, 0.07))
				bas = bas.rotated(Vector3.FORWARD, rng.range(-0.07, 0.07))
				bas = bas.scaled(Vector3(1.0, 1.0, rng.range(0.88, 1.12)))
				var c := base + Vector3(lean.x * u + rng.range(-0.03, 0.03), y, lean.z * u + rng.range(-0.03, 0.03))
				_cone_xf(g, c, rr, th, 9, bas, cc, U.mul_c(cc, 0.62), 0.13)
		"tree":
			g.wind_from(base.y, h, 0.8 * float(biome.get("wind", 1.0)))
			var bk: Color = U.mul_c(bark, rng.range(0.8, 1.2))
			g.cyl(base + Vector3(0, -0.1, 0), base + Vector3(0, 0.1, 0), h * 0.12, h * 0.12, 6, bk)
			g.cyl(base + Vector3(0, 0.1, 0), base + Vector3(0, 0.4, 0), h * 0.12, h * 0.1, 6, bk)
			_branch(g, base + Vector3(0, 0.05, 0),
				Vector3(rng.range(-0.15, 0.15), 1.0, rng.range(-0.15, 0.15)).normalized(),
				h * 0.42, h * 0.075, 0, bk, bk, 0.0)
		"charred":
			g.wind_from(base.y, h, 0.8 * float(biome.get("wind", 1.0)))
			var bk2: Color = U.mul_c(bark, rng.range(0.7, 1.0))
			var hot := Color(1.0, 0.30, 0.06)
			g.cyl(base + Vector3(0, -0.1, 0), base + Vector3(0, 0.1, 0), h * 0.13, h * 0.13, 6, bk2)
			_branch(g, base + Vector3(0, 0.05, 0),
				Vector3(rng.range(-0.15, 0.15), 1.0, rng.range(-0.15, 0.15)).normalized(),
				h * 0.42, h * 0.08, 0, bk2, hot, 0.9)
		"willow":
			g.wind_from(base.y, h, 1.15 * float(biome.get("wind", 1.0)))
			var bk3: Color = U.mul_c(bark, rng.range(0.85, 1.15))
			var p := base + Vector3(0, -0.1, 0)
			var d := Vector3(rng.range(-0.25, 0.25), 1.0, rng.range(-0.25, 0.25)).normalized()
			var r := h * 0.085
			for k in 4:
				var l := h * rng.range(0.15, 0.2)
				var q := p + d * l
				g.cyl(p, q, r, r * 0.8, 6, bk3)
				p = q
				r *= 0.8
				d = (d + Vector3(rng.range(-0.4, 0.4), 0, rng.range(-0.4, 0.4))).normalized()
			var tips: Array[Vector3] = []
			for k in 4:
				var a := rng.range(0.0, TAU) + float(k) * 1.6
				var ln := h * rng.range(0.28, 0.42)
				var q2 := p + Vector3(cos(a) * ln * 0.8, ln * rng.range(0.1, 0.45), sin(a) * ln * 0.8)
				g.cyl(p, q2, r, r * 0.45, 5, bk3)
				tips.append(q2)
			tips.append(p + Vector3(0, h * 0.08, 0))
			for t in tips:
				for j in 2:
					var rb := h * rng.range(0.2, 0.29)
					var cc2: Color = U.mul_c(leaf.lerp(leaf_l, rng.range(0.0, 1.0)), rng.range(0.75, 1.15))
					var cx := t.x + rng.range(-0.25, 0.25)
					var cy := t.y + rng.range(-0.05, 0.3)
					var cz := t.z + rng.range(-0.25, 0.25)
					g.sphere(Vector3(cx, cy, cz), rb, 8, 5, cc2, Vector3(1.15, 0.48, 1.15),
						Basis(Vector3.UP, rng.range(0.0, TAU)))
					for s2 in 7:
						var a2 := rng.range(0.0, TAU)
						var rad := rb * rng.range(0.45, 1.05)
						var x := cx + cos(a2) * rad
						var z := cz + sin(a2) * rad
						var len2 := rng.range(0.5, 1.5)
						var y0 := cy - rb * 0.1
						var wa := rng.range(0.0, TAU)
						var wx := cos(wa) * 0.045
						var wz := sin(wa) * 0.045
						var lc: Color = U.mul_c(leaf.lerp(leaf_l, rng.range(0.0, 1.0)), rng.range(0.6, 0.9))
						g.ribbon(Vector3(x - wx, y0, z - wz), Vector3(x + wx, y0, z + wz),
							Vector3(x + wx * 0.4, y0 - len2, z + wz * 0.4),
							Vector3(x - wx * 0.4, y0 - len2, z - wz * 0.4), lc)
			for k in 4:
				var a3 := float(k) * 1.57 + rng.range(0.0, 1.0)
				g.cyl(base + Vector3(cos(a3) * h * 0.04, h * 0.17, sin(a3) * h * 0.04),
					base + Vector3(cos(a3) * h * 0.22, -0.1, sin(a3) * h * 0.22), h * 0.03, h * 0.018, 5, bk3)
		_:
			g.cyl(base + Vector3(0, -0.1, 0), base + Vector3(0, h * 0.4, 0), h * 0.06, 0.03, 6, bark)


# ---------------------------------------------------------------- dressing --
## Small scenery from 33-flora.js: logs, drifts, crystals, reeds, lilies,
## mushrooms, cacti, basalt, spires, vents and jars. Placement mirrors the
## per-biome counts in BIOME_DRESS.

func _dress(g: Geo) -> void:
	match String(biome.get("key", "")):
		"ashen":
			for k in 3:
				_drop(g, "log", 0.9, 1.2)
		"frost":
			for k in 28:
				_drop(g, "drift", 0.5, 0.5)
			for k in 2:
				_drop(g, "log", 0.9, 1.2)
			for k in 5:
				_drop(g, "crystal", 0.6, 1.4)
			for q in _puddles:
				for k in 2:
					_ring_prop(g, q, 1.0, 1.6, "crystal")
		"fen":
			for k in 46:
				_roadside(g, "reeds", 0.95, 1.9)
			for q in _puddles:
				for k in 9:
					_ring_prop(g, q, 0.75, 1.2, "reeds")
				for k in 4:
					_in_pond(g, q, "lily")
			for k in 16:
				_drop(g, "shroom", 0.35, 0.0)
			for k in 5:
				_drop(g, "log", 0.9, 1.2)
		"ember":
			for k in 9:
				_drop(g, "basalt", 1.0, 1.4)
			for k in 6:
				_drop(g, "spire", 1.2, 1.6)
			for k in 4:
				var p := _drop(g, "vent", 0.8, 2.2)
				if p != Vector3.ZERO:
					_vent_light(p)
		"dunes":
			for k in 11:
				_drop(g, "cactus", 0.4, 0.9)
			for k in 6:
				_drop(g, "spire", 1.2, 1.6)
			for q in _puddles:
				for k in 7:
					_ring_prop(g, q, 0.8, 1.2, "reeds")
			_jar_pads(g)

func _drop(g: Geo, kind: String, clear: float, far_road: float) -> Vector3:
	for t in 40:
		var p := Vector2(rng.range(-BH + 1.2, BH - 1.2), rng.range(-BH + 1.2, BH - 1.2))
		if not _free_spot(p, clear, far_road):
			continue
		if p.distance_to(Vector2(L.gate.x, L.gate.z)) < 2.6:
			continue
		var base := Vector3(p.x, L.height(p.x, p.y), p.y)
		_make_prop(g, kind, base)
		return base
	return Vector3.ZERO

func _roadside(g: Geo, kind: String, off_min: float, off_max: float) -> void:
	var s_at := rng.range(4.0, maxf(5.0, L.length - 4.0))
	var lat := rng.sgn() * rng.range(off_min, off_max)
	var p2: Vector2 = L.offset_point(s_at, lat)
	if absf(p2.x) > BH - 0.8 or absf(p2.y) > BH - 0.8:
		return
	if L.road_dist(p2.x, p2.y) < 1.25:
		return
	_make_prop(g, kind, Vector3(p2.x, L.height(p2.x, p2.y), p2.y))

func _ring_prop(g: Geo, q: Dictionary, lo: float, hi: float, kind: String) -> void:
	var r: float = q["r"]
	var a := rng.range(0, TAU)
	var d := r * rng.range(lo, hi)
	var c: Vector2 = q["p"] + Vector2(cos(a) * d, sin(a) * d)
	_make_prop(g, kind, Vector3(c.x, L.height(c.x, c.y), c.y))

func _in_pond(g: Geo, q: Dictionary, kind: String) -> void:
	var r: float = q["r"]
	var a := rng.range(0, TAU)
	var d := r * rng.range(0.0, 0.55)
	var c: Vector2 = q["p"] + Vector2(cos(a) * d, sin(a) * d)
	var y: float = q["y"] + 0.008
	_make_prop(g, kind, Vector3(c.x, y, c.y))

func _jar_pads(g: Geo) -> void:
	for pad in L.pads:
		if rng.chance(0.5):
			continue
		var v: Vector3 = pad["pos"]
		var a := rng.range(0, TAU)
		var p := Vector2(v.x + cos(a) * 2.3, v.z + sin(a) * 2.3)
		if not _free_spot(p, 0.5, 0.3):
			continue
		var base := Vector3(p.x, L.height(p.x, p.y), p.y)
		_make_prop(g, "jar", base)
		if rng.chance(0.6):
			_make_prop(g, "jar", base + Vector3(0.42, 0, 0.1))
		if rng.chance(0.35):
			_make_prop(g, "jar", base + Vector3(0.15, 0, 0.45))

func _make_prop(g: Geo, kind: String, base: Vector3) -> void:
	g.wind_from(base.y, 1.4, 0.0)
	match kind:
		"log": _p_log(g, base)
		"drift": _p_drift(g, base)
		"crystal": _p_crystal(g, base)
		"reeds": _p_reeds(g, base)
		"lily": _p_lily(g, base)
		"shroom": _p_shroom(g, base)
		"cactus": _p_cactus(g, base)
		"basalt": _p_basalt(g, base)
		"spire": _p_spire(g, base)
		"vent": _p_vent(g, base)
		"jar": _p_jar(g, base)
		"icicles": _p_icicles(g, base)

func _p_log(g: Geo, base: Vector3) -> void:
	var ln := rng.range(1.5, 2.6)
	var r := rng.range(0.14, 0.2)
	var bark: Color = U.mul_c(col["bark"], rng.range(0.9, 1.3))
	var a := rng.range(0, TAU)
	var dir := Vector3(cos(a), 0.06, sin(a)).normalized()
	var c := base + Vector3(0, r * 0.85, 0)
	var p0 := c - dir * ln * 0.5
	var p1 := c + dir * ln * 0.5
	g.cyl(p0, p1, r, r * 0.85, 7, bark)
	var face := Basis(Quaternion(Vector3.UP, dir))
	g.disc(p0 - dir * 0.005, r * 0.98, 7, U.mul_c(Color(0.60, 0.48, 0.33), 0.72), face)
	g.disc(p1 + dir * 0.005, r * 0.84, 7, U.mul_c(Color(0.60, 0.48, 0.33), 0.72), face)
	for k in 2:
		var t := rng.range(-0.3, 0.3)
		var from := c + dir * (ln * t) + Vector3(0, r * 0.6, 0)
		var to := from + Vector3(rng.range(-0.2, 0.2), rng.range(0.2, 0.45), rng.range(-0.2, 0.2))
		g.cyl(from, to, r * 0.34, r * 0.2, 5, bark)

func _p_drift(g: Geo, base: Vector3) -> void:
	var r := rng.range(0.5, 1.25)
	var snow := Color(0.88, 0.92, 0.97).lerp(col["stoneL"], 0.25)
	g.sphere(base + Vector3(0, r * 0.02, 0), r, 7, 4, snow,
		Vector3(1.25, 0.32, 0.85), Basis(Vector3.UP, rng.range(0, TAU)))

func _p_crystal(g: Geo, base: Vector3) -> void:
	var ice := Color(0.66, 0.86, 0.98)
	var n := rng.rint(3, 6)
	for k in n:
		var hh := rng.range(0.3, 0.9) * (1.25 if k == 0 else 0.7)
		var a := rng.range(0, TAU)
		var d := 0.0 if k == 0 else rng.range(0.12, 0.32)
		var c := base + Vector3(cos(a) * d, 0.02, sin(a) * d)
		var cc := U.mul_c(ice, rng.range(0.8, 1.15))
		var tilt := Vector3(rng.range(-0.25, 0.25), 1.0, rng.range(-0.25, 0.25)).normalized()
		g.cone(c, tilt, hh * 0.22, hh, 4, cc)
		g.cone(c + tilt * 0.02, -tilt, hh * 0.22, hh * 0.32, 4, U.mul_c(cc, 0.85))

func _p_reeds(g: Geo, base: Vector3) -> void:
	var n := rng.rint(5, 9)
	for k in n:
		var x := rng.range(-0.3, 0.3)
		var z := rng.range(-0.3, 0.3)
		var hh := rng.range(0.6, 1.35)
		var lx := rng.range(-0.18, 0.18)
		var lz := rng.range(-0.18, 0.18)
		var c: Color = U.mul_c(col["tuftA"].lerp(col["tuftB"], rng.next()), rng.range(0.8, 1.2))
		var root := Vector3(base.x + x, base.y - 0.08, base.z + z)
		var mid := Vector3(base.x + x + lx * 0.4, base.y + hh * 0.5, base.z + z + lz * 0.4)
		var tip := Vector3(base.x + x + lx, base.y + hh, base.z + z + lz)
		g.cyl(root, mid, 0.022, 0.018, 3, c)
		g.wind_from(base.y, hh, 0.9)
		g.cyl(mid, tip, 0.018, 0.008, 3, c)
		g.wind_from(base.y, 1.4, 0.0)
		if rng.chance(0.45):
			var s := Vector3(base.x + x + lx * 0.8, base.y + hh * 0.8, base.z + z + lz * 0.8)
			var e := Vector3(base.x + x + lx * 1.02, base.y + hh * 1.02, base.z + z + lz * 1.02)
			g.wind_from(base.y, hh, 0.9)
			g.cyl(s, e, 0.042, 0.038, 5, Color(0.29, 0.20, 0.13))
			g.wind_from(base.y, 1.4, 0.0)

func _p_lily(g: Geo, base: Vector3) -> void:
	var n := rng.rint(2, 4)
	for k in n:
		var x := rng.range(-0.4, 0.4)
		var z := rng.range(-0.4, 0.4)
		var r := rng.range(0.13, 0.26)
		var c: Color = U.mul_c(col["leaf"].lerp(col["leafL"], rng.next()), rng.range(1.1, 1.5))
		g.cyl(Vector3(base.x + x, base.y - 0.012, base.z + z),
			Vector3(base.x + x, base.y + 0.004, base.z + z), r, r * 0.96, 7, c)
		if rng.chance(0.3):
			g.sphere(Vector3(base.x + x + r * 0.3, base.y + 0.05, base.z + z), 0.05, 6, 3,
				Color(0.95, 0.82, 0.88), Vector3(1.0, 0.7, 1.0))

func _p_shroom(g: Geo, base: Vector3) -> void:
	var warm := rng.chance(0.5)
	var cap_col := Color(0.42, 0.92, 0.80) if warm else Color(0.55, 0.82, 1.0)
	var n := rng.rint(3, 6)
	for k in n:
		var x := rng.range(-0.3, 0.3)
		var z := rng.range(-0.3, 0.3)
		var hh := rng.range(0.14, 0.44)
		var r := hh * rng.range(0.45, 0.7)
		var at := Vector3(base.x + x, base.y, base.z + z)
		g.cyl(at, at + Vector3(0, hh, 0), r * 0.22, r * 0.26, 5, Color(0.72, 0.78, 0.72))
		if _teal_geo != null:
			_teal_geo.sphere(at + Vector3(0, hh - r * 0.1, 0), r, 7, 3,
				U.mul_c(cap_col, 0.55), Vector3(1.0, 0.7, 1.0))

func _p_cactus(g: Geo, base: Vector3) -> void:
	var c: Color = U.mul_c(Color(0.31, 0.42, 0.24), rng.range(0.8, 1.1))
	var hh := rng.range(1.0, 1.9)
	var r := 0.17
	g.cyl(base + Vector3(0, -0.05, 0), base + Vector3(0, hh - 0.05, 0), r, r * 0.9, 7, c)
	g.sphere(base + Vector3(0, hh - 0.05, 0), r * 0.95, 7, 4, c, Vector3(1.0, 0.8, 1.0))
	for k in rng.rint(0, 3):
		var a := rng.range(0, TAU)
		var y := hh * rng.range(0.35, 0.6)
		var l := rng.range(0.26, 0.4)
		var up := rng.range(0.3, 0.7)
		var x := cos(a) * l
		var z := sin(a) * l
		var from := base + Vector3(0, y, 0)
		var elbow := base + Vector3(x, y + 0.04, z)
		g.cyl(from, elbow, r * 0.62, r * 0.62, 6, c)
		g.cyl(elbow, elbow + Vector3(0, up, 0), r * 0.62, r * 0.58, 6, c)
		g.sphere(elbow + Vector3(0, up, 0), r * 0.6, 6, 4, c)
	if rng.chance(0.4):
		g.sphere(base + Vector3(0, hh + 0.1, 0), 0.06, 6, 3, Color(0.91, 0.42, 0.54), Vector3(1.0, 0.8, 1.0))

func _p_basalt(g: Geo, base: Vector3) -> void:
	var n := rng.rint(5, 10)
	var R := 0.3
	var grid := [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0.5, 0.87), Vector2(-0.5, 0.87),
		Vector2(0.5, -0.87), Vector2(-0.5, -0.87), Vector2(1.5, 0.87), Vector2(-1.5, -0.87), Vector2(0, 1.73)]
	for k in n:
		var q: Vector2 = grid[k]
		var hh := rng.range(0.35, 2.2) * (1.25 if k < 3 else 0.8)
		var c: Color = U.mul_c(col["stoneD"].lerp(col["stone"], rng.range(0.0, 0.7)), rng.range(0.8, 1.1))
		var at := base + Vector3(q.x * R * 1.75, 0, q.y * R * 1.75)
		g.cyl(at + Vector3(0, -0.1, 0), at + Vector3(0, hh - 0.1, 0), R * 1.04, R * 0.92, 6, c)
		g.cyl(at + Vector3(0, hh - 0.12, 0), at + Vector3(0, hh + 0.04, 0), R * 0.9, R * 0.9, 6, U.mul_c(c, 1.3))

func _p_spire(g: Geo, base: Vector3) -> void:
	var hh := rng.range(2.4, 4.8)
	var r := hh * rng.range(0.2, 0.28)
	var y := 0.0
	var x := 0.0
	var z := 0.0
	var strata: Array = biome.get("strata", [0x4c505c])
	var base_key: int = int(strata[rng.rint(0, strata.size() - 1)])
	var k := rng.rint(0, 3)
	var guard := 0
	while y < hh and r > 0.12 and guard < 40:
		guard += 1
		var c: Color = U.mul_c(U.hex(base_key), rng.range(0.86, 1.08))
		g.sphere(base + Vector3(x, y + r * 0.4, z), r, 6, 4, c,
			Vector3(1.12, 0.62, 0.95), Basis(Vector3.UP, rng.range(0, TAU)))
		y += r * 0.78
		r *= rng.range(0.8, 0.93)
		x += rng.range(-0.08, 0.08)
		z += rng.range(-0.08, 0.08)
		k += 1

func _p_vent(g: Geo, base: Vector3) -> void:
	for k in 7:
		var a := float(k) / 7.0 * TAU + rng.range(0.0, 0.3)
		var r := rng.range(0.2, 0.34)
		var c: Color = U.mul_c(col["stoneD"].lerp(col["stone"], rng.next()), 0.8)
		g.sphere(base + Vector3(cos(a) * 0.52, r * 0.3, sin(a) * 0.52), r, 6, 4, c,
			Vector3(1.0, 0.8, 1.0), Basis(Vector3.UP, rng.range(0, TAU)))
	if _ember_geo != null:
		_ember_geo.cyl(base + Vector3(0, 0.05, 0), base + Vector3(0, 0.12, 0), 0.22, 0.2, 8,
			Color(0.95, 0.28, 0.05))

func _vent_light(p: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.42, 0.14)
	l.light_energy = 2.6
	l.omni_range = 5.0
	l.position = p + Vector3(0, 0.5, 0)
	_stage.add_child(l)

func _p_jar(g: Geo, base: Vector3) -> void:
	var c: Color = U.mul_c(Color(0.60, 0.35, 0.24), rng.range(0.8, 1.15))
	var s := rng.range(0.8, 1.25)
	var at := base
	g.cyl(at + Vector3(0, -0.02, 0), at + Vector3(0, 0.22 * s, 0), 0.2 * s, 0.17 * s, 8, c)
	g.cyl(at + Vector3(0, 0.22 * s, 0), at + Vector3(0, 0.42 * s, 0), 0.2 * s, 0.2 * s, 8, c)
	g.cyl(at + Vector3(0, 0.42 * s, 0), at + Vector3(0, 0.56 * s, 0), 0.2 * s, 0.13 * s, 8, c)
	g.cyl(at + Vector3(0, 0.56 * s, 0), at + Vector3(0, 0.65 * s, 0), 0.09 * s, 0.1 * s, 8, U.mul_c(c, 0.9))
	g.disc(at + Vector3(0, 0.652 * s, 0), 0.1 * s, 8, Color(0.06, 0.05, 0.05))

func _p_icicles(g: Geo, base: Vector3) -> void:
	var ice := Color(0.72, 0.88, 0.98)
	for k in 7:
		var x := float(k) / 7.0 * 1.2 - 0.6 + rng.range(-0.05, 0.05)
		var h := rng.range(0.15, 0.6) * (1.5 if rng.chance(0.2) else 1.0)
		g.cone(base + Vector3(x, 0, rng.range(-0.06, 0.06)), Vector3.DOWN, 0.035 + 0.035 * rng.next(), h, 5, ice)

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
	# a thin ember ring marks every build slot, the way the reference outlines them
	var rg := Geo.new()
	for p in L.pads:
		var v: Vector3 = p["pos"]
		rg.ring(Vector3(v.x, v.y + 0.03, v.z), 0.86, 0.99, 20, Color(1.0, 0.78, 0.42))
	var rmi := rg.to_instance("PadRings")
	rmi.material_override = _glow_material(Color(1.0, 0.74, 0.36), 2.6)
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(rmi)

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

const WIND_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform float u_wind = 1.0;
uniform float u_time_scale = 1.6;

varying vec3 v_col;

void vertex() {
	v_col = COLOR.rgb;
	float w = UV2.x;
	float ph = TIME * u_time_scale + VERTEX.x * 0.9 + VERTEX.z * 0.7;
	VERTEX.x += sin(ph) * 0.07 * w * u_wind;
	VERTEX.z += cos(ph * 0.8) * 0.05 * w * u_wind;
	VERTEX.y += sin(ph * 1.9) * 0.02 * w * u_wind;
}

void fragment() {
	ALBEDO = pow(v_col, vec3(2.2));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
"""

func _wind_material() -> ShaderMaterial:
	if _wind_mat == null:
		var sh := Shader.new()
		sh.code = WIND_SHADER
		_wind_mat = ShaderMaterial.new()
		_wind_mat.shader = sh
		_wind_mat.set_shader_parameter("u_wind", clampf(float(biome.get("wind", 1.0)), 0.0, 2.5))
	return _wind_mat

func _glow_material(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

func _brazier(g: Geo, gi: Geo, p: Vector3, h: float, sc: float, light: bool) -> void:
	var iron := U.hex(0x2b2d34)
	# legs + cup
	for k in 3:
		var a := TAU * float(k) / 3.0
		g.cyl(p + Vector3(cos(a) * 0.13 * sc, 0, sin(a) * 0.13 * sc), p + Vector3(cos(a) * 0.2 * sc, h * 0.72, sin(a) * 0.2 * sc), 0.035 * sc, 0.03 * sc, 5, iron)
	g.cyl(p + Vector3(0, h * 0.7, 0), p + Vector3(0, h * 0.92, 0), 0.16 * sc, 0.24 * sc, 8, U.mul_c(iron, 1.25))
	g.cyl(p + Vector3(0, h * 0.92, 0), p + Vector3(0, h * 0.94, 0), 0.24 * sc, 0.2 * sc, 8, U.hex(0x40331f))
	# flame: two stacked emissive cones
	gi.cone(p + Vector3(0, h * 0.92, 0), Vector3.UP, 0.22 * sc, 0.62 * sc, 6, Color(1.0, 0.5, 0.12))
	gi.cone(p + Vector3(0, h * 0.96, 0), Vector3.UP, 0.12 * sc, 0.4 * sc, 5, Color(1.0, 0.9, 0.6))
	if light:
		var pl := OmniLight3D.new()
		pl.position = p + Vector3(0, h * 1.05, 0)
		pl.light_color = Color(1.0, 0.62, 0.24)
		pl.light_energy = 3.4
		pl.omni_range = 10.5
		pl.omni_attenuation = 1.5
		pl.shadow_enabled = false
		_stage.add_child(pl)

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
	var wall_y: float = L.height(gp.x, gp.z)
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
	# braziers: gate posts, wall segments and the corner turrets
	var gi := Geo.new()
	for side in [-1.0, 1.0]:
		var bp := Vector3(gp.x + nrm.x * 1.75 * side, wall_y + 3.24, gp.z + nrm.y * 1.75 * side)
		_brazier(g, gi, bp, 1.35, 1.5, true)
		for k in [1, 3]:
			var off := 2.5 + float(k) * 1.62
			var wp := Vector3(gp.x + nrm.x * off * side, wall_y + 2.95, gp.z + nrm.y * off * side)
			_brazier(g, gi, wp, 1.1, 1.15, k == 1)
		var tp := Vector3(gp.x + nrm.x * 10.9 * side, wall_y + 4.5, gp.z + nrm.y * 10.9 * side)
		_brazier(g, gi, tp, 1.25, 1.35, true)
	var mi := g.to_instance("Gate")
	_stage.add_child(mi)
	var gmi := gi.to_instance("GateFire")
	gmi.material_override = _glow_material(Color(1.0, 0.62, 0.24), 3.2)
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(gmi)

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

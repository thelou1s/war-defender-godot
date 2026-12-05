class_name WarFx
extends RefCounted

const UiTheme := preload("res://src/ui_theme.gd")
## Visual effects: sparks, rings, arrows, shells, lightning, damage numbers.

const Geo := preload("res://src/mesh_lib.gd")

var root: Node3D
var parts: Array = []      ## {mi, vel, life, max_life, spin, col}
var shots: Array = []      ## {mi, pos, target, dest, speed, arc, cb, kind, t, dur}
var rings: Array = []      ## {mi, life, max_life, grow}
var texts: Array = []      ## {lbl, life, vel}
var bolts: Array = []      ## {mi, life}

var _sphere_mesh: Mesh
var _quad_mesh: QuadMesh
var _up := Vector3(0, 1, 0)

func setup(p_root: Node3D) -> void:
	root = p_root
	var g := Geo.new()
	g.sphere(Vector3.ZERO, 1.0, 6, 4, Color(1, 1, 1))
	_sphere_mesh = g.commit()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_quad_mesh = q

func _mat(col: Color, add := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.2
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if add else BaseMaterial3D.TRANSPARENCY_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.disable_receive_shadows = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func spark(pos: Vector3, col: Color, n := 5, power := 1.0) -> void:
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = _sphere_mesh
		mi.material_override = _mat(col)
		var sc := randf_range(0.035, 0.075) * power
		mi.scale = Vector3(sc, sc, sc)
		mi.position = pos
		root.add_child(mi)
		var v := Vector3(randf_range(-1, 1), randf_range(0.2, 1.6), randf_range(-1, 1)).normalized() * randf_range(1.5, 4.2) * power
		parts.append({"mi": mi, "vel": v, "life": 0.0, "max": randf_range(0.3, 0.7), "grav": -9.0, "sc0": sc})

func puff(pos: Vector3, col: Color, n := 6, power := 1.0, rise := 1.0) -> void:
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = _sphere_mesh
		var m := _mat(col)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(col.r, col.g, col.b, 0.55)
		mi.material_override = m
		var sc := randf_range(0.12, 0.3) * power
		mi.scale = Vector3(sc, sc, sc)
		mi.position = pos + Vector3(randf_range(-0.2, 0.2), randf_range(0, 0.3), randf_range(-0.2, 0.2))
		root.add_child(mi)
		var v := Vector3(randf_range(-0.8, 0.8), randf_range(0.3, 1.4) * rise, randf_range(-0.8, 0.8)) * power
		parts.append({"mi": mi, "vel": v, "life": 0.0, "max": randf_range(0.35, 0.8), "grav": 1.5, "sc0": sc})

func ring(pos: Vector3, col: Color, radius: float, dur := 0.45) -> void:
	var g := Geo.new()
	g.ring(Vector3.ZERO, 0.82, 1.0, 18, Color(1, 1, 1))
	var mi := g.to_instance("Ring")
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col.r, col.g, col.b, 0.9)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = pos
	mi.scale = Vector3(radius, 1, radius)
	root.add_child(mi)
	rings.append({"mi": mi, "life": 0.0, "max": dur, "scale": radius})

func floater(pos: Vector3, txt: String, col: Color, big := false) -> void:
	if texts.size() > 46:
		return
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font = UiTheme.font()
	lbl.pixel_size = 0.0055 if big else 0.0038
	lbl.font_size = 64 if big else 48
	lbl.outline_size = 12
	lbl.modulate = col
	lbl.outline_modulate = Color(0, 0, 0, 0.85)
	lbl.position = pos
	root.add_child(lbl)
	texts.append({"lbl": lbl, "life": 0.0, "max": 1.0 if big else 0.8, "vel": Vector3(randf_range(-0.4, 0.4), 2.2, 0)})

func arrow(from: Vector3, target: WarMonster, cb: Callable, col := Color(1.0, 0.72, 0.35)) -> void:
	var g := Geo.new()
	g.cyl(Vector3(0, 0, -0.22), Vector3(0, 0, 0.16), 0.022, 0.018, 4, col)
	g.cone(Vector3(0, 0, 0.16), Vector3(0, 0, 1), 0.05, 0.1, 4, col)
	var mi := g.to_instance("Arrow")
	mi.material_override = _mat(Color(1, 0.95, 0.85), false)
	mi.position = from
	root.add_child(mi)
	shots.append({"mi": mi, "pos": from, "target": target, "dest": from, "speed": 30.0, "arc": 0.0, "cb": cb, "kind": "arrow", "life": 0.0})

func shell(from: Vector3, dest: Vector3, cb: Callable, flight := 0.7) -> void:
	var g := Geo.new()
	g.sphere(Vector3.ZERO, 0.13, 6, 4, Color(0.25, 0.24, 0.24))
	g.sphere(Vector3(0, 0.14, 0), 0.08, 5, 3, Color(1.0, 0.6, 0.2))
	var mi := g.to_instance("Shell")
	mi.position = from
	root.add_child(mi)
	var dist := from.distance_to(dest)
	shots.append({"mi": mi, "pos": from, "start": from, "target": null, "dest": dest, "speed": maxf(dist / flight, 1.0),
		"arc": dist * 0.28 + 1.4, "cb": cb, "kind": "shell", "life": 0.0, "dur": flight})

func bolt(a: Vector3, b: Vector3, col: Color, width := 0.06) -> void:
	var g := Geo.new()
	var segs := 5
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		if i < segs:
			p += Vector3(randf_range(-0.28, 0.28), randf_range(-0.18, 0.28), randf_range(-0.28, 0.28)) * (1.0 - t * 0.6)
		g.cyl(prev - Vector3(0, width * 0.5, 0), p - Vector3(0, width * 0.5, 0), width, width, 3, col)
		prev = p
	var mi := g.to_instance("Bolt")
	mi.material_override = _mat(col)
	root.add_child(mi)
	bolts.append({"mi": mi, "life": 0.0, "max": 0.16})

func tick(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var p: Dictionary = parts[i]
		var mi: MeshInstance3D = p["mi"]
		p["life"] = float(p["life"]) + dt
		var life: float = p["life"]
		var mx: float = p["max"]
		if life >= mx or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			parts.remove_at(i)
			i -= 1
			continue
		var v: Vector3 = p["vel"]
		v.y += float(p["grav"]) * dt
		p["vel"] = v
		mi.position += v * dt
		var k := 1.0 - life / mx
		var s0: float = p["sc0"]
		mi.scale = Vector3(s0, s0, s0) * maxf(k, 0.001)
		i -= 1
	i = shots.size() - 1
	while i >= 0:
		var sh: Dictionary = shots[i]
		var mi2: MeshInstance3D = sh["mi"]
		if not is_instance_valid(mi2):
			shots.remove_at(i)
			i -= 1
			continue
		sh["life"] = float(sh["life"]) + dt
		var target: WarMonster = sh["target"]
		var dest: Vector3 = sh["dest"]
		if target != null and is_instance_valid(target.node) and not target.dead:
			dest = target.node.global_position + Vector3(0, target.def.get("hitH", 0.6) * 0.6, 0)
		var pos: Vector3 = sh["pos"]
		var spd: float = sh["speed"]
		var delta := dest - pos
		var step := spd * dt
		if sh["kind"] == "arrow":
			if delta.length() <= step + 0.2:
				pos = dest
				if sh["cb"].is_valid():
					sh["cb"].call(pos, target)
				mi2.queue_free()
				shots.remove_at(i)
				i -= 1
				continue
			var dir := delta.normalized()
			if delta.length() > 0.02:
				mi2.look_at(dest, Vector3.UP)
			pos += dir * step
			mi2.position = pos
			sh["pos"] = pos
		else:
			var dur: float = maxf(float(sh["dur"]), 0.05)
			var t: float = clampf(float(sh["life"]) / dur, 0.0, 1.0)
			var start: Vector3 = sh["start"]
			var flat := start.lerp(dest, t)
			var arc: float = sh["arc"]
			flat.y += sin(t * PI) * arc - sin(t * PI) * 0.0
			mi2.position = flat
			pos = flat
			sh["pos"] = pos
			mi2.rotate_y(dt * 6.0)
			if t >= 1.0:
				if sh["cb"].is_valid():
					sh["cb"].call(dest, null)
				mi2.queue_free()
				shots.remove_at(i)
				i -= 1
				continue
		i -= 1
	i = rings.size() - 1
	while i >= 0:
		var r: Dictionary = rings[i]
		var mi3: MeshInstance3D = r["mi"]
		r["life"] = float(r["life"]) + dt
		var life3: float = r["life"]
		if life3 >= float(r["max"]) or not is_instance_valid(mi3):
			if is_instance_valid(mi3):
				mi3.queue_free()
			rings.remove_at(i)
			i -= 1
			continue
		var k3 := life3 / float(r["max"])
		var base: float = r["scale"]
		mi3.scale = Vector3(base * (1.0 + k3 * 1.6), 1.0, base * (1.0 + k3 * 1.6))
		var m := mi3.material_override as StandardMaterial3D
		if m != null:
			m.albedo_color.a = (1.0 - k3) * 0.9
		i -= 1
	i = texts.size() - 1
	while i >= 0:
		var tx: Dictionary = texts[i]
		var lbl: Label3D = tx["lbl"]
		tx["life"] = float(tx["life"]) + dt
		if float(tx["life"]) >= float(tx["max"]) or not is_instance_valid(lbl):
			if is_instance_valid(lbl):
				lbl.queue_free()
			texts.remove_at(i)
			i -= 1
			continue
		var k4 := float(tx["life"]) / float(tx["max"])
		lbl.position += tx["vel"] * dt * (1.0 - k4)
		lbl.modulate.a = 1.0 - k4 * k4
		i -= 1
	i = bolts.size() - 1
	while i >= 0:
		var b: Dictionary = bolts[i]
		b["life"] = float(b["life"]) + dt
		var mi4: MeshInstance3D = b["mi"]
		if float(b["life"]) >= float(b["max"]) or not is_instance_valid(mi4):
			if is_instance_valid(mi4):
				mi4.queue_free()
			bolts.remove_at(i)
			i -= 1
			continue
		i -= 1

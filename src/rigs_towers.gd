extends RefCounted
## Builds the four tower rigs at three levels each.

const Geo := preload("res://src/mesh_lib.gd")
const TV := preload("res://src/tower_view.gd")
const U := preload("res://src/util.gd")

const CLOTH_B := Color(0.19, 0.30, 0.44)
const CLOTH_R := Color(0.47, 0.16, 0.13)
const CRYSTAL := Color(0.45, 0.76, 1.0)

static func _wood(col: Dictionary) -> Color:
	return col.get("wood", col["bark"]).lerp(Color(0.48, 0.35, 0.22), 0.55)

static func _wood_d(col: Dictionary) -> Color:
	return _wood(col).lerp(Color(0.1, 0.07, 0.05), 0.45)

static func make(kind: String, level: int, col: Dictionary) -> Node3D:
	var tv: Node3D = TV.new()
	tv.kind = kind
	tv.level = level
	var stone: Color = col["stone"]
	var stone_d: Color = col["stoneD"]
	var stone_l: Color = col["stoneL"]
	var wd := _wood(col)
	var wdd := _wood_d(col)

	match kind:
		"archer":
			var g := Geo.new()
			g.cyl(Vector3(0, 0.02, 0), Vector3(0, 0.3, 0), 0.88, 0.8, 12, stone)
			g.ring(Vector3(0, 0.3, 0), 0.72, 0.82, 12, stone_l)
			var p0 := goto_geo(g, "Plinth")
			tv.add_part(p0, 0.0)
			var gb := Geo.new()
			var top := 2.05
			for i in 4:
				var a := TAU * float(i) / 4.0 + PI * 0.25
				gb.cyl(Vector3(cos(a) * 0.58, 0.3, sin(a) * 0.58), Vector3(cos(a) * 0.5, top, sin(a) * 0.5), 0.075, 0.065, 6, wd)
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				gb.box(Vector3(s * 0.0, 1.15, s * 0.54), Vector3(1.28, 0.09, 0.09), wdd, Basis(Vector3.RIGHT, 0.0))
			gb.disc(Vector3(0, top, 0), 0.82, 10, wd)
			gb.ring(Vector3(0, top + 0.01, 0), 0.7, 0.82, 10, wdd)
			# railing
			for i in 8:
				var a2 := TAU * float(i) / 8.0
				gb.cyl(Vector3(cos(a2) * 0.76, top, sin(a2) * 0.76), Vector3(cos(a2) * 0.76, top + 0.42, sin(a2) * 0.76), 0.035, 0.03, 4, wd)
			gb.ring(Vector3(0, top + 0.42, 0), 0.74, 0.79, 8, wdd)
			# ladder
			gb.cyl(Vector3(-0.72, 0.3, 0.34), Vector3(-0.6, top, 0.28), 0.04, 0.04, 4, wd)
			gb.cyl(Vector3(-0.42, 0.3, 0.42), Vector3(-0.34, top, 0.36), 0.04, 0.04, 4, wd)
			for i in 5:
				var y := 0.5 + float(i) * 0.32
				gb.box(Vector3(-0.53, y, 0.36), Vector3(0.3, 0.035, 0.05), wdd)
			var pb := goto_geo(gb, "Body")
			tv.add_part(pb, 0.12)
			# roof for lvl>=2
			if level >= 2:
				var gr := Geo.new()
				var ry := top + 1.55
				for i in 4:
					var a3 := TAU * float(i) / 4.0 + PI * 0.25
					gr.cyl(Vector3(cos(a3) * 0.66, top, sin(a3) * 0.66), Vector3(cos(a3) * 0.6, ry, sin(a3) * 0.6), 0.05, 0.045, 4, wd)
				gr.cone(Vector3(0, ry, 0), Vector3.UP, 0.86, 0.62, 8, CLOTH_R)
				gr.cyl(Vector3(0, ry + 0.5, 0), Vector3(0, ry + 0.72, 0), 0.03, 0.02, 4, wdd)
				tv.add_part(goto_geo(gr, "Roof"), 0.45)
			if level >= 3:
				var gl := Geo.new()
				gl.box(Vector3(0.62, top + 0.8, 0.62), Vector3(0.05, 0.9, 0.05), wdd)
				gl.box(Vector3(0.62, top + 1.2, 0.72), Vector3(0.03, 0.62, 0.4), CLOTH_B)
				var lantern := Geo.new()
				lantern.sphere(Vector3(-0.6, top + 0.55, -0.5), 0.1, 5, 3, Color(1.0, 0.72, 0.35))
				var lmi := lantern.to_instance("Lantern")
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_color = Color(1.0, 0.72, 0.35)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.65, 0.3)
				m.emission_energy_multiplier = 3.0
				lmi.material_override = m
				var gi := goto_geo(gl, "Trim")
				gi.add_child(lmi)
				tv.add_part(gi, 0.6)
			# archers on the deck
			var head := Node3D.new()
			head.name = "Head"
			head.position = Vector3(0, top + 0.42, 0)
			tv.add_child(head)
			tv.head = head
			var n := 1 + (1 if level >= 2 else 0) + (1 if level >= 3 else 0)
			for i in n:
				var a4 := TAU * float(i) / float(n) + 0.4
				var fig := Geo.new()
				var fx := cos(a4) * 0.34
				var fz := sin(a4) * 0.34
				archer(fig, Vector3(fx, 0, fz), 0.62, a4)
				var node3 := goto_geo(fig, "Archer%d" % i)
				head.add_child(node3)
				tv.add_part(node3, 0.5 + 0.12 * float(i))

		"bombard":
			var g := Geo.new()
			g.cyl(Vector3(0, 0.02, 0), Vector3(0, 0.34, 0), 0.92, 0.84, 12, stone)
			g.ring(Vector3(0, 0.34, 0), 0.76, 0.86, 12, stone_l)
			g.box(Vector3(0, 0.42, 0), Vector3(1.0, 0.16, 1.0), stone_d)
			tv.add_part(goto_geo(g, "Plinth"), 0.0)
			var gb := Geo.new()
			gb.box(Vector3(0, 0.62, 0), Vector3(1.12, 0.22, 0.92), wd)
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				gb.cyl(Vector3(s * 0.62, 0.52, 0), Vector3(s * 0.72, 0.52, 0), 0.26, 0.26, 9, wdd)
				gb.cyl(Vector3(s * 0.62, 0.52, 0), Vector3(s * 0.74, 0.52, 0), 0.1, 0.1, 6, stone_d)
			gb.box(Vector3(0, 0.86, -0.34), Vector3(0.7, 0.34, 0.34), wdd)
			tv.add_part(goto_geo(gb, "Carriage"), 0.15)
			var head := Node3D.new()
			head.name = "Head"
			head.position = Vector3(0, 0.86, -0.1)
			head.rotation.x = -0.38
			tv.add_child(head)
			tv.head = head
			var gh := Geo.new()
			var thick := 0.3 + 0.03 * float(level - 1)
			gh.cyl(Vector3(0, 0.12, -0.36), Vector3(0, 0.16, 0.98), thick, thick * 1.12, 10, stone_d.lerp(Color(0.16, 0.16, 0.18), 0.6))
			for i in 3:
				var z := -0.2 + float(i) * 0.42
				gh.cyl(Vector3(0, 0.12, z), Vector3(0, 0.13, z + 0.08), thick * 1.16, thick * 1.16, 10, Color(0.22, 0.22, 0.25))
			gh.cyl(Vector3(0, 0.16, 1.02), Vector3(0, 0.17, 1.12), thick * 1.2, thick * 1.35, 10, Color(0.2, 0.2, 0.22))
			var node4 := goto_geo(gh, "Barrel")
			head.add_child(node4)
			tv.add_part(node4, 0.35)
			if level >= 2:
				var gk := Geo.new()
				gk.cyl(Vector3(0.55, 0.62, -0.34), Vector3(0.55, 0.86, -0.34), 0.16, 0.16, 8, CLOTH_R)
				gk.box(Vector3(-0.55, 0.78, -0.3), Vector3(0.3, 0.3, 0.3), wdd)
				tv.add_part(goto_geo(gk, "Store"), 0.5)
			if level >= 3:
				var gg := Geo.new()
				gg.sphere(Vector3(0, 0.16, 1.12), 0.13, 5, 3, Color(1.0, 0.55, 0.2))
				var mi := gg.to_instance("Fuse")
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_color = Color(1.0, 0.6, 0.25)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.5, 0.15)
				m.emission_energy_multiplier = 4.0
				mi.material_override = m
				tv.add_part(goto_geo(gg, "Fuse"), 0.65)

		"spire":
			var g := Geo.new()
			g.cyl(Vector3(0, 0.02, 0), Vector3(0, 0.26, 0), 0.9, 0.82, 12, stone_d)
			g.ring(Vector3(0, 0.26, 0), 0.7, 0.84, 12, stone_l)
			for i in 3:
				var a := TAU * float(i) / 3.0 + 0.5
				g.box(Vector3(cos(a) * 0.66, 0.36, sin(a) * 0.66), Vector3(0.16, 0.22, 0.16), stone, Basis(Vector3.UP, a))
			tv.add_part(goto_geo(g, "Base"), 0.0)
			var gb := Geo.new()
			var h := 2.1 + 0.28 * float(level)
			var r := 0.58
			var steps := 5
			for i in steps:
				var t0 := float(i) / float(steps)
				var t1 := float(i + 1) / float(steps)
				var y0 := 0.26 + (h - 0.26) * t0
				var y1 := 0.26 + (h - 0.26) * t1
				var r0 := r * (1.0 - 0.55 * t0)
				var r1 := r * (1.0 - 0.55 * t1)
				var c := stone if i % 2 == 0 else stone.lerp(stone_d, 0.4)
				gb.cyl(Vector3(0, y0, 0), Vector3(0, y1, 0), r0, r1, 8, c, i == 0)
			# glowing cracks
			for i in 3:
				var a2 := TAU * float(i) / 3.0 + 0.2
				var yb := 0.6 + float(i) * 0.5
				gb.box(Vector3(cos(a2) * 0.38, yb, sin(a2) * 0.38), Vector3(0.06, 0.34, 0.06), CRYSTAL, Basis(Vector3.UP, a2))
			tv.add_part(goto_geo(gb, "Column"), 0.14)
			var head := Node3D.new()
			head.name = "Head"
			head.position = Vector3(0, h + 0.62, 0)
			tv.add_child(head)
			tv.head = head
			var gc := Geo.new()
			var sz := 0.42 + 0.05 * float(level)
			gc.cyl(Vector3(0, -sz, 0), Vector3(0, sz * 0.4, 0), sz * 0.55, sz, 4, CRYSTAL)
			gc.cyl(Vector3(0, sz * 0.4, 0), Vector3(0, sz * 1.5, 0), sz, 0.0, 4, CRYSTAL)
			var cmi := gc.to_instance("Crystal")
			var m2 := StandardMaterial3D.new()
			m2.vertex_color_use_as_albedo = true
			m2.emission_enabled = true
			m2.emission = CRYSTAL
			m2.emission_energy_multiplier = 2.6
			m2.roughness = 0.2
			cmi.material_override = m2
			head.add_child(cmi)
			tv.add_part(cmi, 0.4)
			var spin := Node3D.new()
			spin.name = "Shards"
			spin.position = Vector3(0, h + 0.62, 0)
			tv.add_child(spin)
			tv.spin_part = spin
			var gs := Geo.new()
			var shards := 2 + level
			for i in shards:
				var a3 := TAU * float(i) / float(shards)
				var rr := 0.5 + 0.1 * float(level)
				gs.cyl(Vector3(cos(a3) * rr, 0.05, sin(a3) * rr), Vector3(cos(a3) * rr, 0.28, sin(a3) * rr), 0.06, 0.0, 3, CRYSTAL)
			var smi := gs.to_instance("ShardGeo")
			var m3 := StandardMaterial3D.new()
			m3.vertex_color_use_as_albedo = true
			m3.emission_enabled = true
			m3.emission = CRYSTAL
			m3.emission_energy_multiplier = 2.0
			smi.material_override = m3
			spin.add_child(smi)

		"guard":
			var g := Geo.new()
			g.cyl(Vector3(0, 0.02, 0), Vector3(0, 0.3, 0), 0.9, 0.82, 12, stone)
			g.ring(Vector3(0, 0.3, 0), 0.72, 0.84, 12, stone_l)
			tv.add_part(goto_geo(g, "Plinth"), 0.0)
			var gb := Geo.new()
			var bh := 1.9 + 0.16 * float(level)
			gb.box(Vector3(0, 0.3 + bh * 0.5, 0), Vector3(1.15, bh, 1.15), stone.lerp(stone_d, 0.25))
			gb.box(Vector3(0, 0.3 + bh * 0.5, 0.6), Vector3(0.55, bh * 0.62, 0.1), stone_d)
			gb.box(Vector3(0, 0.3 + bh * 0.3, 0.66), Vector3(0.3, bh * 0.5, 0.06), Color(0.08, 0.06, 0.05))
			for i in 4:
				var a := TAU * float(i) / 4.0 + PI * 0.25
				gb.box(Vector3(cos(a) * 0.62, 0.3 + bh + 0.12, sin(a) * 0.62), Vector3(0.3, 0.26, 0.3), stone_l, Basis(Vector3.UP, a))
			gb.box(Vector3(0, 0.3 + bh, 0), Vector3(1.3, 0.16, 1.3), stone_d)
			tv.add_part(goto_geo(gb, "Post"), 0.12)
			var head := Node3D.new()
			head.name = "Head"
			head.position = Vector3(0, 0.3 + bh + 0.2, 0)
			tv.add_child(head)
			tv.head = head
			var gh := Geo.new()
			gh.cyl(Vector3(0, 0, -0.5), Vector3(0, 0.3, -0.5), 0.12, 0.1, 6, stone_d)
			gh.cyl(Vector3(0.2, 0.3, -0.5), Vector3(0.2, 1.5, -0.5), 0.035, 0.03, 4, wdd)
			gh.box(Vector3(0.2, 1.24, -0.28), Vector3(0.03, 0.5, 0.46), CLOTH_B)
			var lant := Geo.new()
			lant.sphere(Vector3(-0.35, 0.34, -0.42), 0.11, 5, 3, Color(1.0, 0.85, 0.5))
			var lm := lant.to_instance("Glow")
			var mm := StandardMaterial3D.new()
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mm.albedo_color = Color(1.0, 0.85, 0.5)
			mm.emission_enabled = true
			mm.emission = Color(1.0, 0.78, 0.4)
			mm.emission_energy_multiplier = 3.0
			lm.material_override = mm
			if level >= 3:
				for i in 6:
					var a4 := TAU * float(i) / 6.0
					gh.cone(Vector3(cos(a4) * 0.72, 0.0, sin(a4) * 0.72), Vector3(cos(a4) * 0.4, 1, sin(a4) * 0.4), 0.06, 0.45, 4, stone_d)
			var top_inst := goto_geo(gh, "Top")
			top_inst.add_child(lm)
			tv.add_part(top_inst, 0.45)
	if kind == "bombard":
		tv.scale = Vector3.ONE * 1.24
	return tv

static func goto_geo(g: Geo, name: String) -> MeshInstance3D:
	return g.to_instance(name)

static func archer(g: Geo, pos: Vector3, s: float, yaw: float) -> void:
	var cloth := CLOTH_B
	var skin := Color(0.62, 0.52, 0.42)
	var basis := Basis(Vector3.UP, yaw)
	g.cyl(pos, pos + Vector3(0, s * 0.42, 0), s * 0.13, s * 0.11, 6, cloth)
	g.box(pos + Vector3(0, s * 0.42, 0), Vector3(s * 0.26, s * 0.05, s * 0.16), Color(0.3, 0.22, 0.15), basis)
	g.sphere(pos + Vector3(0, s * 0.58, 0), s * 0.11, 5, 4, skin)
	g.cyl(pos + Vector3(0, s * 0.54, 0), pos + Vector3(0, s * 0.66, 0), s * 0.13, s * 0.11, 6, Color(0.28, 0.3, 0.35))
	g.cyl(pos + Vector3(-s * 0.1, s * 0.36, s * 0.06), pos + Vector3(s * 0.1, s * 0.36, s * 0.06), s * 0.08, s * 0.08, 6, Color(0.32, 0.24, 0.16))

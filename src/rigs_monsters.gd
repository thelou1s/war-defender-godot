extends RefCounted
## Builds monster and footman rigs out of vertex-coloured primitives.

const Geo := preload("res://src/mesh_lib.gd")
const MV := preload("res://src/monster_view.gd")
const U := preload("res://src/util.gd")

const BONE := Color(0.87, 0.83, 0.72)
const BONE_D := Color(0.68, 0.63, 0.53)
const CLOTH_R := Color(0.47, 0.16, 0.13)
const CLOTH_B := Color(0.17, 0.28, 0.40)
const IRON := Color(0.25, 0.27, 0.32)
const STEEL := Color(0.42, 0.45, 0.50)
const LEATHER := Color(0.33, 0.24, 0.16)
const RUST := Color(0.40, 0.27, 0.20)
const FLESH := Color(0.58, 0.55, 0.47)
const MOSSY := Color(0.40, 0.45, 0.30)
const ICE := Color(0.62, 0.76, 0.88)
const GOLD := Color(0.72, 0.58, 0.24)

static func tc(c: Color, tint: Color) -> Color:
	return Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a)

static func _part(parent: Node3D, pos: Vector3, nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	parent.parts[nm] = n
	return n

static func _emit(parent: Node3D, g: Geo, col: Color, energy: float) -> MeshInstance3D:
	var mi: MeshInstance3D = g.to_instance("Glow")
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.disable_receive_shadows = true
	mi.material_override = m
	parent.add_child(mi)
	return mi

static func make(type: String, def: Dictionary, tint: Color, col: Dictionary) -> Node3D:
	var mv: Node3D = MV.new()
	mv.setup(type, def)
	var rig: String = def.get("rig", "human")
	match rig:
		"quad": _quad(mv, type, def, tint)
		"slime": _slime(mv, def, tint)
		"bat": _bat(mv, type, def, tint)
		"spider": _spider(mv, type, def, tint)
		"toad": _toad(mv, def, tint)
		"wisp": _wisp(mv, def, tint)
		"wraith": _wraith(mv, def, tint)
		_: _human(mv, type, def, tint)
	return mv

static func make_footman(lvl: int, cloak: Color) -> Node3D:
	var def := {"top": 1.2 + 0.06 * lvl, "scale": 1.0, "eye": [1.8, 1.5, 0.6]}
	var mv: Node3D = MV.new()
	mv.setup("footman", def)
	_human(mv, "footman", def, Color(1, 1, 1), cloak)
	return mv

# ----------------------------------------------------------------- human ----

static func _human(mv: Node3D, type: String, def: Dictionary, tint: Color, cloak_override := Color(0, 0, 0)) -> void:
	var top: float = def.get("top", 1.45)
	var hip := top * 0.42
	var torso := top * 0.30
	var head_r := top * 0.095
	var bones := type in ["skel", "giant", "mummy", "king"]
	var armoured := type in ["knight", "golem"]
	var robe := type in ["necro", "wraith"]
	var body_col := CLOTH_R
	var skin := FLESH
	match type:
		"skel": body_col = BONE_D
		"knight": body_col = IRON
		"ghoul": body_col = FLESH
		"bomber": body_col = Color(0.35, 0.29, 0.22)
		"necro": body_col = Color(0.16, 0.14, 0.22)
		"drummer": body_col = CLOTH_B
		"brute": body_col = MOSSY
		"golem": body_col = Color(0.34, 0.35, 0.39)
		"giant": body_col = BONE_D
		"ogre": body_col = Color(0.50, 0.47, 0.36)
		"jotun": body_col = ICE
		"mummy": body_col = Color(0.70, 0.64, 0.49)
		"king": body_col = BONE
		"footman": body_col = cloak_override if cloak_override.a > 0.0 else CLOTH_B
	body_col = tc(body_col, tint)
	skin = tc(skin, tint)

	# legs
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var leg := _part(mv, Vector3(side * top * 0.075, hip, 0), "legL" if i == 0 else "legR")
		var g := Geo.new()
		var thigh := BONE_D if bones else body_col
		if robe:
			thigh = body_col
		g.cyl(Vector3.ZERO, Vector3(0, -hip * 0.52, 0), top * 0.05, top * 0.042, 5, thigh)
		g.sphere(Vector3(0, -hip * 0.52, 0), top * 0.05, 5, 3, thigh)
		g.cyl(Vector3(0, -hip * 0.52, 0), Vector3(0, -hip * 0.95, 0), top * 0.043, top * 0.035, 5, thigh)
		g.box(Vector3(0, -hip * 0.97, top * 0.035), Vector3(top * 0.09, top * 0.06, top * 0.17), tc(LEATHER, tint))
		leg.add_child(g.to_instance("Leg"))

	# body
	var body := _part(mv, Vector3.ZERO, "body")
	var bg := Geo.new()
	if robe:
		bg.cyl(Vector3(0, hip * 0.15, 0), Vector3(0, hip + torso, 0), top * 0.22, top * 0.14, 8, body_col)
		bg.cyl(Vector3(0, hip * 0.15, 0), Vector3(0, hip * 0.02, 0), top * 0.22, top * 0.24, 8, tc(Color(0.1, 0.09, 0.13), tint))
	else:
		var wide := 1.0 + clampf((top - 1.7) * 0.22, 0.0, 0.42)
		bg.box(Vector3(0, hip + torso * 0.5, 0), Vector3(top * 0.235 * wide, torso, top * 0.155 * wide), body_col)
		# shoulders: big humanoids read as hulking brutes instead of a tripod
		if wide > 1.05:
			for sd in [-1.0, 1.0]:
				bg.sphere(Vector3(sd * top * 0.15 * wide, hip + torso * 0.98, 0), top * 0.055 * wide, 6, 4, body_col)
				bg.box(Vector3(sd * top * 0.185 * wide, hip + torso * 0.86, 0), Vector3(top * 0.075, top * 0.13, top * 0.15), U.mul_c(body_col, 0.9))
		if bones:
			for r in 3:
				bg.box(Vector3(0, hip + torso * (0.25 + 0.24 * r), top * 0.01), Vector3(top * 0.2, top * 0.028, top * 0.11), BONE)
			bg.sphere(Vector3(0, hip + torso * 0.95, 0), top * 0.1, 6, 4, BONE, Vector3(1.3, 0.55, 0.9))
		else:
			bg.box(Vector3(0, hip + torso * 0.42, 0), Vector3(top * 0.25, top * 0.035, top * 0.17), tc(LEATHER, tint))
			bg.sphere(Vector3(0, hip + torso * 0.95, 0), top * 0.1, 6, 4, body_col, Vector3(1.35, 0.6, 0.95))
		if armoured:
			bg.box(Vector3(0, hip + torso * 0.72, top * 0.055), Vector3(top * 0.21, torso * 0.5, top * 0.06), tc(STEEL, tint))
	if type == "bomber":
		bg.box(Vector3(0, hip + torso * 0.7, -top * 0.13), Vector3(top * 0.2, top * 0.24, top * 0.14), tc(RUST, tint))
		bg.cyl(Vector3(-top * 0.11, hip + torso * 0.9, -top * 0.13), Vector3(top * 0.11, hip + torso * 0.9, -top * 0.13), top * 0.05, top * 0.05, 6, tc(Color(0.2, 0.18, 0.15), tint))
	if type == "drummer":
		bg.cyl(Vector3(-top * 0.16, hip + torso * 0.55, top * 0.12), Vector3(top * 0.16, hip + torso * 0.55, top * 0.12), top * 0.13, top * 0.13, 9, tc(Color(0.55, 0.4, 0.24), tint))
	if type == "king":
		bg.cyl(Vector3(0, hip + torso * 0.75, 0), Vector3(0, hip + torso * 1.2, 0), top * 0.09, top * 0.05, 6, tc(GOLD, tint))
	body.add_child(bg.to_instance("Body"))

	# head
	var head := _part(mv, Vector3(0, hip + torso + head_r * 0.6, 0), "head")
	var hg := Geo.new()
	var hc := BONE if bones else (skin if type != "golem" else body_col)
	hg.sphere(Vector3.ZERO, head_r, 7, 5, tc(hc, tint), Vector3(1.0, 1.05, 0.95))
	hg.box(Vector3(0, -head_r * 0.55, head_r * 0.55), Vector3(head_r * 1.2, head_r * 0.6, head_r * 0.7), tc(hc, tint))
	match type:
		"skel", "knight", "footman":
			hg.cyl(Vector3(0, head_r * 0.35, 0), Vector3(0, head_r * 1.1, 0), head_r * 1.12, head_r * 0.95, 8, tc(IRON if type != "footman" else STEEL, tint))
			hg.box(Vector3(0, head_r * 0.35, head_r * 0.95), Vector3(head_r * 0.55, head_r * 0.22, head_r * 0.3), tc(IRON, tint))
		"necro":
			hg.cyl(Vector3(0, 0, 0), Vector3(0, head_r * 1.4, -head_r * 0.3), head_r * 1.5, head_r * 0.2, 8, tc(Color(0.14, 0.12, 0.19), tint))
		"brute", "ogre":
			hg.cone(Vector3(-head_r * 0.62, head_r * 0.2, 0), Vector3(-1, 1, 0), head_r * 0.3, head_r * 1.2, 5, tc(BONE, tint))
			hg.cone(Vector3(head_r * 0.62, head_r * 0.2, 0), Vector3(1, 1, 0), head_r * 0.3, head_r * 1.2, 5, tc(BONE, tint))
		"king":
			for i in 5:
				var a := TAU * float(i) / 5.0
				hg.cone(Vector3(cos(a) * head_r * 0.8, head_r * 0.6, sin(a) * head_r * 0.8), Vector3(0, 1, 0), head_r * 0.22, head_r * 0.9, 4, tc(GOLD, tint))
		"mummy":
			hg.box(Vector3(0, head_r * 0.1, 0), Vector3(head_r * 2.0, head_r * 0.28, head_r * 1.9), tc(Color(0.75, 0.7, 0.55), tint))
		"giant":
			hg.cyl(Vector3(0, head_r * 0.3, 0), Vector3(0, head_r * 1.2, 0), head_r * 1.2, head_r, 6, tc(RUST, tint))
	head.add_child(hg.to_instance("Head"))
	var eg := Geo.new()
	var eye_col: Array = def.get("eye", [3.0, 1.0, 0.3])
	var eye := tc(Color(eye_col[0], eye_col[1], eye_col[2]), tint)
	eg.sphere(Vector3(-head_r * 0.4, 0, head_r * 0.82), head_r * 0.22, 4, 3, eye)
	eg.sphere(Vector3(head_r * 0.4, 0, head_r * 0.82), head_r * 0.22, 4, 3, eye)
	_emit(head, eg, eye, 2.6)

	# arms
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var arm := _part(mv, Vector3(side * top * 0.145, hip + torso * 0.88, 0), "armL" if i == 0 else "armR")
		var g := Geo.new()
		var ac := body_col if robe else (BONE_D if bones else body_col)
		g.cyl(Vector3.ZERO, Vector3(0, -top * 0.16, 0), top * 0.045, top * 0.04, 5, ac)
		g.cyl(Vector3(0, -top * 0.16, 0), Vector3(0, -top * 0.32, 0), top * 0.04, top * 0.034, 5, ac if not bones else BONE_D)
		g.sphere(Vector3(0, -top * 0.33, 0), top * 0.045, 5, 3, tc(skin if not bones else BONE_D, tint))
		if i == 1:
			match type:
				"skel", "knight", "footman", "giant", "king":
					g.box(Vector3(0, -top * 0.36, top * 0.03), Vector3(0.035 + top * 0.012, 0.5 + top * 0.075, 0.035 + top * 0.012), tc(STEEL, tint))
					g.box(Vector3(0, -top * 0.24, top * 0.02), Vector3(0.1 + top * 0.035, 0.03 + top * 0.008, 0.04), tc(RUST, tint))
				"brute", "ogre":
					g.cyl(Vector3(0, -top * 0.36, 0), Vector3(0, -top * 0.36, top * 0.05), top * 0.05, top * 0.06, 6, tc(Color(0.34, 0.27, 0.2), tint))
					g.box(Vector3(0, -top * 0.44, top * 0.28), Vector3(top * 0.16, top * 0.16, top * 0.5), tc(Color(0.36, 0.28, 0.2), tint))
				"necro":
					g.cyl(Vector3(0, -top * 0.5, top * 0.06), Vector3(0, top * 0.3, top * 0.06), 0.02, 0.02, 4, tc(LEATHER, tint))
					var sg := Geo.new()
					sg.sphere(Vector3(0, top * 0.32, top * 0.06), top * 0.05, 5, 3, tc(Color(0.6, 0.9, 1.0), tint))
					_emit(arm, sg, tc(Color(0.5, 0.9, 1.0), tint), 3.0)
				"drummer":
					g.cyl(Vector3(0, -top * 0.4, 0), Vector3(0, -top * 0.42, top * 0.3), 0.02, 0.015, 4, tc(LEATHER, tint))
				_:
					if bones:
						g.box(Vector3(0, -top * 0.44, top * 0.02), Vector3(top * 0.04, top * 0.22, top * 0.04), BONE)
		arm.add_child(g.to_instance("Arm"))

# ------------------------------------------------------------------ quad ----

static func _quad(mv: Node3D, type: String, def: Dictionary, tint: Color) -> void:
	var top: float = def.get("top", 0.85)
	var big := type == "wolf"
	var fur := Color(0.34, 0.29, 0.26) if big else Color(0.36, 0.31, 0.27)
	if type == "rat":
		fur = Color(0.34, 0.28, 0.24)
	fur = tc(fur, tint)
	var body := _part(mv, Vector3(0, top * 0.55, 0), "body")
	var g := Geo.new()
	var len := top * 1.15
	g.box(Vector3(0, 0, 0), Vector3(top * 0.34, top * 0.36, len), fur)
	g.sphere(Vector3(0, top * 0.02, len * 0.42), top * 0.2, 6, 4, fur, Vector3(1.0, 0.95, 1.0))
	# head
	var head := Geo.new()
	head.sphere(Vector3(0, top * 0.12, len * 0.62), top * 0.19, 6, 4, fur, Vector3(0.95, 0.9, 1.1))
	head.box(Vector3(0, top * 0.05, len * 0.62 + top * 0.19), Vector3(top * 0.13, top * 0.12, top * 0.18), tc(Color(0.22, 0.19, 0.18), tint))
	if big:
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			head.cone(Vector3(side * top * 0.1, top * 0.26, len * 0.58), Vector3(side * 0.3, 1, 0), top * 0.06, top * 0.16, 4, fur)
		head.box(Vector3(0, top * 0.16, len * 0.36), Vector3(top * 0.4, top * 0.2, top * 0.4), tc(Color(0.28, 0.24, 0.22), tint))
	body.add_child(head.to_instance("Head"))
	var eg := Geo.new()
	var eye_col: Array = def.get("eye", [3.2, 2.6, 0.3])
	var eye := tc(Color(eye_col[0], eye_col[1], eye_col[2]), tint)
	eg.sphere(Vector3(-top * 0.075, top * 0.17, len * 0.62 + top * 0.1), top * 0.035, 4, 3, eye)
	eg.sphere(Vector3(top * 0.075, top * 0.17, len * 0.62 + top * 0.1), top * 0.035, 4, 3, eye)
	_emit(body, eg, eye, 2.4)
	body.add_child(g.to_instance("Body"))

	var tail := _part(mv, Vector3(0, top * 0.18, -len * 0.5), "tail")
	var tg := Geo.new()
	tg.cyl(Vector3.ZERO, Vector3(0, top * 0.1, -top * 0.45), top * 0.05, top * 0.015, 4, fur)
	tail.add_child(tg.to_instance("Tail"))

	var legs := [[-1, 1], [1, 1], [-1, -1], [1, -1]]
	for i in 4:
		var lp := _part(mv, Vector3(legs[i][0] * top * 0.14, top * 0.55, legs[i][1] * len * 0.32), "legq%d" % i)
		var lg := Geo.new()
		lg.cyl(Vector3.ZERO, Vector3(0, -top * 0.32, 0), top * 0.045, top * 0.035, 4, fur)
		lg.cyl(Vector3(0, -top * 0.32, 0), Vector3(0, -top * 0.53, 0), top * 0.035, top * 0.03, 4, fur)
		lg.box(Vector3(0, -top * 0.54, top * 0.03), Vector3(top * 0.07, top * 0.04, top * 0.12), tc(Color(0.2, 0.17, 0.16), tint))
		lp.add_child(lg.to_instance("Leg"))
	mv.parts["legL"] = mv.parts["legq0"]
	mv.parts["legR"] = mv.parts["legq1"]

# ----------------------------------------------------------------- slime ----

static func _slime(mv: Node3D, def: Dictionary, tint: Color) -> void:
	var top: float = def.get("top", 0.75)
	var c := tc(Color(0.28, 0.55, 0.24), tint)
	var body := _part(mv, Vector3(0, 0, 0), "body")
	var g := Geo.new()
	g.sphere(Vector3(0, top * 0.45, 0), top * 0.6, 8, 5, c, Vector3(1.15, 0.8, 1.15))
	g.sphere(Vector3(0, top * 0.75, 0), top * 0.32, 7, 4, tc(Color(0.36, 0.68, 0.3), tint), Vector3(1.1, 0.7, 1.1))
	g.disc(Vector3(0, 0.015, 0), top * 0.72, 12, tc(Color(0.18, 0.34, 0.16), tint))
	body.add_child(g.to_instance("Body"))
	var eg := Geo.new()
	var eye_col: Array = def.get("eye", [1.8, 2.8, 0.4])
	var eye := tc(Color(eye_col[0], eye_col[1], eye_col[2]), tint)
	eg.sphere(Vector3(-top * 0.18, top * 0.72, top * 0.42), top * 0.09, 4, 3, eye)
	eg.sphere(Vector3(top * 0.18, top * 0.72, top * 0.42), top * 0.09, 4, 3, eye)
	_emit(body, eg, eye, 2.2)

# ------------------------------------------------------------------- bat ----

static func _bat(mv: Node3D, type: String, def: Dictionary, tint: Color) -> void:
	var top: float = def.get("top", 0.35)
	var stone := type == "gargoyle"
	var c := tc(Color(0.36, 0.26, 0.34) if not stone else Color(0.36, 0.38, 0.44), tint)
	var wing_c := tc(Color(0.26, 0.18, 0.26) if not stone else Color(0.3, 0.32, 0.38), tint)
	var body := _part(mv, Vector3.ZERO, "body")
	var g := Geo.new()
	g.sphere(Vector3(0, 0, 0), top * 0.42, 6, 4, c, Vector3(1.0, 1.1, 1.35))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		g.cone(Vector3(side * top * 0.14, top * 0.3, top * 0.1), Vector3(side * 0.35, 1, 0), top * 0.09, top * 0.4, 4, c)
	var eg := Geo.new()
	var eye_col: Array = def.get("eye", [3.2, 0.5, 0.3])
	var eye := tc(Color(eye_col[0], eye_col[1], eye_col[2]), tint)
	eg.sphere(Vector3(-top * 0.13, top * 0.1, top * 0.34), top * 0.06, 4, 3, eye)
	eg.sphere(Vector3(top * 0.13, top * 0.1, top * 0.34), top * 0.06, 4, 3, eye)
	_emit(body, eg, eye, 2.4)
	body.add_child(g.to_instance("Body"))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var wing := _part(mv, Vector3(side * top * 0.35, top * 0.05, 0), "wingL" if i == 0 else "wingR")
		var wg := Geo.new()
		var span := top * (1.5 if stone else 1.9)
		if stone:
			wg.quad(Vector3.ZERO, Vector3(side * span, top * 0.15, top * 0.2), Vector3(side * span * 0.92, -top * 0.2, -top * 0.25), Vector3(side * top * 0.1, -top * 0.15, -top * 0.1), wing_c)
		else:
			wg.tri(Vector3.ZERO, Vector3(side * span, top * 0.3, top * 0.15), Vector3(side * span * 0.8, top * 0.1, -top * 0.35), wing_c)
			wg.tri(Vector3.ZERO, Vector3(side * span * 0.8, top * 0.1, -top * 0.35), Vector3(side * top * 0.2, -top * 0.1, -top * 0.2), wing_c)
		wing.add_child(wg.to_instance("Wing"))

# ---------------------------------------------------------------- spider ----

static func _spider(mv: Node3D, type: String, def: Dictionary, tint: Color) -> void:
	var top: float = def.get("top", 0.45)
	var is_brood := type == "brood"
	var c := tc(Color(0.20, 0.17, 0.22), tint)
	if type == "scarab":
		c = tc(Color(0.30, 0.27, 0.14), tint)
	var body := _part(mv, Vector3(0, top * 0.55, 0), "body")
	var g := Geo.new()
	g.sphere(Vector3(0, 0, -top * 0.28), top * 0.4, 7, 5, c, Vector3(1.0, 0.85, 1.25))
	g.sphere(Vector3(0, top * 0.02, top * 0.24), top * 0.24, 6, 4, tc(Color(0.26, 0.22, 0.26), tint))
	if is_brood:
		for i in 5:
			var a := TAU * float(i) / 5.0
			g.sphere(Vector3(cos(a) * top * 0.28, top * 0.12, -top * 0.3 + sin(a) * top * 0.2), top * 0.09, 5, 3, tc(Color(0.66, 0.6, 0.38), tint))
	var eg := Geo.new()
	var eye_col: Array = def.get("eye", [3.4, 0.3, 0.2])
	var eye := tc(Color(eye_col[0], eye_col[1], eye_col[2]), tint)
	for i in 3:
		var off := (float(i) - 1.0) * top * 0.1
		eg.sphere(Vector3(off, top * 0.08, top * 0.42), top * 0.045, 4, 3, eye)
	_emit(body, eg, eye, 2.4)
	body.add_child(g.to_instance("Body"))
	for i in 8:
		var side := -1.0 if i < 4 else 1.0
		var k := float(i % 4)
		var ang := (k - 1.5) * 0.5
		var lp := _part(mv, Vector3(side * top * 0.2, top * 0.5, top * (0.2 - k * 0.16)), "leg%d" % i)
		var lg := Geo.new()
		var reach := top * (0.62 if not is_brood else 0.75)
		var tipp := Vector3(side * reach * cos(ang), -top * 0.42, reach * sin(ang))
		lg.cyl(Vector3.ZERO, Vector3(side * reach * 0.6 * cos(ang), top * 0.12, reach * 0.5 * sin(ang)), top * 0.035, top * 0.028, 4, c)
		lg.cyl(Vector3(side * reach * 0.6 * cos(ang), top * 0.12, reach * 0.5 * sin(ang)), tipp, top * 0.028, top * 0.014, 4, c)
		lp.add_child(lg.to_instance("Leg"))

# ------------------------------------------------------------------ toad ----

static func _toad(mv: Node3D, def: Dictionary, tint: Color) -> void:
	var top: float = def.get("top", 0.75)
	var c := tc(Color(0.33, 0.42, 0.22), tint)
	var body := _part(mv, Vector3.ZERO, "body")
	var g := Geo.new()
	g.sphere(Vector3(0, top * 0.38, 0), top * 0.62, 8, 5, c, Vector3(1.1, 0.72, 1.25))
	g.sphere(Vector3(0, top * 0.42, top * 0.42), top * 0.34, 7, 4, tc(Color(0.38, 0.47, 0.24), tint), Vector3(1.25, 0.7, 0.9))
	g.disc(Vector3(0, 0.02, 0), top * 0.6, 10, tc(Color(0.22, 0.28, 0.16), tint))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		g.sphere(Vector3(side * top * 0.26, top * 0.62, top * 0.6), top * 0.14, 6, 4, tc(Color(0.45, 0.52, 0.3), tint))
	var eg := Geo.new()
	var eye_col: Array = def.get("eye", [3.0, 2.4, 0.3])
	var eye := tc(Color(eye_col[0], eye_col[1], eye_col[2]), tint)
	eg.sphere(Vector3(-top * 0.26, top * 0.68, top * 0.7), top * 0.07, 4, 3, eye)
	eg.sphere(Vector3(top * 0.26, top * 0.68, top * 0.7), top * 0.07, 4, 3, eye)
	_emit(body, eg, eye, 2.2)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var lg := Geo.new()
		lg.cyl(Vector3(side * top * 0.42, top * 0.3, -top * 0.1), Vector3(side * top * 0.55, top * 0.06, top * 0.1), top * 0.13, top * 0.1, 5, tc(Color(0.3, 0.38, 0.2), tint))
		body.add_child(lg.to_instance("Rear"))
	body.add_child(g.to_instance("Body"))

# ------------------------------------------------------------------ wisp ----

static func _wisp(mv: Node3D, def: Dictionary, tint: Color) -> void:
	var top: float = def.get("top", 0.3)
	var body := _part(mv, Vector3.ZERO, "body")
	var g := Geo.new()
	var core := tc(Color(0.9, 0.95, 0.7), tint)
	g.sphere(Vector3.ZERO, top * 0.42, 6, 4, core, Vector3(1, 1, 1))
	_emit(body, g, core, 5.0)
	var halo := Geo.new()
	halo.disc(Vector3(0, 0, 0), top * 1.1, 10, tc(Color(0.55, 0.8, 1.0), tint))
	var mi := halo.to_instance("Halo")
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.6, 0.9, 1.0, 0.28)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.rotation.x = 0.0
	body.add_child(mi)

# ---------------------------------------------------------------- wraith ----

static func _wraith(mv: Node3D, def: Dictionary, tint: Color) -> void:
	var top: float = def.get("top", 1.5)
	var c := tc(Color(0.16, 0.18, 0.26), tint)
	var body := _part(mv, Vector3(0, 0, 0), "body")
	var g := Geo.new()
	g.cyl(Vector3(0, top * 0.05, 0), Vector3(0, top * 0.95, 0), top * 0.28, top * 0.16, 9, c)
	g.cyl(Vector3(0, top * 0.9, 0), Vector3(0, top * 1.12, 0), top * 0.18, 0.02, 8, c)
	g.sphere(Vector3(0, top * 0.98, 0), top * 0.15, 6, 4, Color(c.r, c.g, c.b, 1.0), Vector3(1, 1, 1))
	_emit(body, g, Color(c.r * 0.6, c.g * 0.7, c.b * 1.2), 0.35)
	var eg := Geo.new()
	var eye_col: Array = def.get("eye", [0.8, 2.4, 3.6])
	var eye := tc(Color(eye_col[0], eye_col[1], eye_col[2]), tint)
	eg.sphere(Vector3(-top * 0.06, top * 1.0, top * 0.13), top * 0.035, 4, 3, eye)
	eg.sphere(Vector3(top * 0.06, top * 1.0, top * 0.13), top * 0.035, 4, 3, eye)
	_emit(body, eg, eye, 3.2)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var arm := _part(mv, Vector3(side * top * 0.2, top * 0.8, 0), "armL" if i == 0 else "armR")
		var ag := Geo.new()
		ag.cone(Vector3.ZERO, Vector3(side * 0.3, -1, 0.2), top * 0.06, top * 0.42, 4, c)
		arm.add_child(ag.to_instance("Arm"))

extends Node3D
## Entry point: assembles the world, camera, HUD and drives the camera.

const CameraRig := preload("res://src/camera_rig.gd")
const RenderStack := preload("res://src/render_stack.gd")
const PostFx := preload("res://src/post_fx.gd")
const HudScript := preload("res://src/hud.gd")
const Geo := preload("res://src/mesh_lib.gd")
const TD := preload("res://src/towers_data.gd")

var G: Node
var cam: Camera3D
var board_root: Node3D
var towers_root: Node3D
var mobs_root: Node3D
var fx_root: Node3D
var hud: CanvasLayer
var stack: Node

var sel_ring: MeshInstance3D
var hover_ring: MeshInstance3D
var ring_out_mat: StandardMaterial3D
var ring_in_mat: StandardMaterial3D
var hover_pad := -1
var start_seed := 20260405

func _ready() -> void:
	# Low-resolution world pass + display-space grade; the HUD stays full-res.
	stack = RenderStack.new()
	stack.name = "Stack"
	add_child(stack)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.09, 0.10, 0.13)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.46, 0.55)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = e
	stack.view.add_child(we)

	board_root = Node3D.new()
	board_root.name = "Board"
	stack.view.add_child(board_root)
	towers_root = Node3D.new()
	towers_root.name = "Towers"
	stack.view.add_child(towers_root)
	mobs_root = Node3D.new()
	mobs_root.name = "Monsters"
	stack.view.add_child(mobs_root)
	fx_root = Node3D.new()
	fx_root.name = "Fx"
	stack.view.add_child(fx_root)

	cam = CameraRig.new()
	cam.measured = OS.get_environment("WD_CXWORLD") != ""
	cam.name = "Cam"
	stack.view.add_child(cam)

	if OS.get_environment("WD_CXWORLD") == "":
		var post := PostFx.new()
		add_child(post)

	hud = HudScript.new()
	add_child(hud)

	ring_out_mat = _ring_material(Color(0.5, 0.78, 1.0, 0.34))
	ring_in_mat = _ring_material(Color(1.0, 0.86, 0.45, 0.5))
	sel_ring = _make_ring(ring_out_mat)
	hover_ring = _make_ring(ring_in_mat)

	G = get_node("/root/G")
	G.attach(stack.view, board_root, towers_root, mobs_root, fx_root, cam)
	G.view_px = stack.size_px
	G.view_scale = stack.scale
	G.new_game(start_seed)

func _ring_material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	m.no_depth_test = false
	m.vertex_color_use_as_albedo = false
	return m

func _make_ring(mat: StandardMaterial3D) -> MeshInstance3D:
	var g := Geo.new()
	g.ring(Vector3.ZERO, 0.965, 1.0, 72, Color(1, 1, 1))
	var mi := g.to_instance("Ring")
	mi.material_override = mat
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stack.view.add_child(mi)
	return mi

func _process(dt: float) -> void:
	if G == null or G.layout == null:
		return
	G.view_px = stack.size_px
	G.view_scale = stack.scale
	var focus: Vector3 = G.board_focus()
	focus.x = clampf(focus.x, -5.5, 5.5)
	focus.z = clampf(focus.z, -5.5, 5.5)
	var out := 0.0
	if G.phase == G.PH_CLEAR or G.phase == G.PH_CRUMBLE or G.phase == G.PH_RISE:
		out = 1.0
	cam.tick(dt, focus, out)

	# selection range ring
	var tw = G.selected_tower
	if tw != null and is_instance_valid(tw.node):
		sel_ring.visible = true
		sel_ring.global_position = tw.pos + Vector3(0, 0.06, 0)
		var r: float = tw.range_of()
		sel_ring.scale = Vector3(r, 1.0, r)
		ring_out_mat.albedo_color = Color(0.5, 0.78, 1.0, 0.3 + 0.06 * sin(G.clock * 3.0))
	else:
		sel_ring.visible = false

	# hover pad ring
	var mp := get_viewport().get_mouse_position()
	var pi: int = G.pick_pad(mp)
	if pi != hover_pad:
		hover_pad = pi
	if pi >= 0:
		var p: Vector3 = G.layout.pads[pi]["pos"]
		hover_ring.visible = true
		hover_ring.global_position = p + Vector3(0, 0.05, 0)
		hover_ring.scale = Vector3(1.0, 1.0, 1.0)
		var used: bool = G.layout.pads[pi]["used"]
		ring_in_mat.albedo_color = Color(1.0, 0.86, 0.45, 0.55) if not used else Color(0.7, 0.85, 1.0, 0.4)
	else:
		hover_ring.visible = false

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if hud != null and hud.handle_click(ev.position):
				return
			var pi: int = G.pick_pad(ev.position)
			if pi >= 0:
				var tw = G.tower_at_pad(pi)
				if tw != null:
					G.select_pad(pi)
					AU.play("ui", -8.0)
				elif G.selected_pad == pi:
					if G.try_build(pi, G.shop_kind):
						G.select_pad(pi)
						AU.play("build", -4.0)
					else:
						AU.play("ui", -12.0)
				else:
					G.select_pad(pi)
					AU.play("ui", -10.0)
			else:
				G.select_pad(-1)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			G.select_pad(-1)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam.zoom_step(1)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam.zoom_step(-1)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_1: G.shop_kind = "archer"
			KEY_2: G.shop_kind = "bombard"
			KEY_3: G.shop_kind = "spire"
			KEY_4: G.shop_kind = "guard"
			KEY_U:
				if G.selected_tower != null:
					G.try_upgrade(G.selected_tower)
			KEY_X:
				if G.selected_tower != null:
					G.try_sell(G.selected_tower)
			KEY_SPACE: G.set_paused(not G.paused)
			KEY_TAB: G.set_auto(not G.auto)
			KEY_Q: G.set_speed(1)
			KEY_W: G.set_speed(2)
			KEY_E: G.set_speed(3)
			KEY_M: AU.toggle_mute()
			KEY_F11:
				var w := get_window()
				w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			KEY_ESCAPE:
				G.select_pad(-1)
			KEY_R:
				G.new_game(randi())


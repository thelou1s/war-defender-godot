extends SceneTree
func _initialize() -> void:
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	_go(scn)

func _go(scn) -> void:
	var G = root.get_node("G")
	for i in 30:
		await process_frame
	G.auto = false
	G.set_paused(true)
	G.gold = 900
	for i in [1, 4, 7]:
		var p: Vector3 = G.layout.pads[i]["pos"]
		var sp: Vector2 = G.cam.unproject_position(p)
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = sp
		print("click pad ", i, " at ", sp)
		scn._unhandled_input(ev)
		for k in 4:
			await process_frame
		print("  selected_pad=", G.selected_pad, " tower=", G.tower_at_pad(i) != null)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/click.png")
	print("SHOT /tmp/click.png")
	quit()

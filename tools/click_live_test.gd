extends SceneTree
func _initialize() -> void:
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	_go(scn)
func _press(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	root.push_input(ev)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	root.push_input(up)
func _go(scn) -> void:
	var G = root.get_node("G")
	for i in 40:
		await process_frame
	G.auto = false
	G.paused = true
	var st = scn.stack
	var hud = scn.hud
	var ok := 0
	for i in G.layout.pads.size():
		var p: Vector3 = G.layout.pads[i]["pos"]
		var sp: Vector2 = G.cam.unproject_position(p) * st.scale
		G.selected_pad = -1
		for w in 2:
			await process_frame
		_press(sp)
		for k in 3:
			await process_frame
		if G.selected_pad == i:
			ok += 1
		else:
			print("MISS pad ", i, " at ", sp, " got ", G.selected_pad)
	print("CLICK_OK ", ok, "/", G.layout.pads.size())
	# now select pad 0 then click the first build card
	var p0: Vector3 = G.layout.pads[0]["pos"]
	_press(G.cam.unproject_position(p0) * st.scale)
	for k in 4:
		await process_frame
	print("selected=", G.selected_pad, " btns=", hud.btns.size())
	var built := false
	for b in hud.btns:
		if str(b.get("id", "")).begins_with("k"):
			_press(b["rect"].get_center())
			built = true
			break
	for k in 30:
		await process_frame
	print("built_card=", built, " towers=", G.towers.size(), " gold=", G.gold, " at_pad0=", G.tower_at_pad(0) != null)
	quit()

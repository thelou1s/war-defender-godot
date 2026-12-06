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
	G.paused = true
	var st = scn.stack
	print("scale=", st.scale, " size_px=", st.size_px)
	var ok := 0
	var tot := 0
	for i in G.layout.pads.size():
		var p: Vector3 = G.layout.pads[i]["pos"]
		var vp: Vector2 = G.cam.unproject_position(p)
		var sp: Vector2 = vp * st.scale
		var got: int = G.pick_pad(sp)
		tot += 1
		if got == i:
			ok += 1
		print("pad ", i, " view=", vp, " hud=", sp, " -> ", got)
	print("PICK_OK ", ok, "/", tot)
	quit()

extends SceneTree
func _initialize() -> void:
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	_go(scn)
func _go(scn) -> void:
	for i in 20:
		await process_frame
	var st = scn.stack
	print("root_rect=", root.get_visible_rect().size)
	print("size_px=", st.size_px, " scale=", st.scale)
	print("view.size=", st.view.size, " grade.size=", st.grade.size)
	print("screen.rect=", st.screen.size, " filter=", st.screen.texture_filter, " tex=", st.screen.texture)
	print("grade_rect.size=", st.grade_rect.size)
	print("cam.viewport_size=", scn.cam.get_viewport().get_visible_rect().size)
	quit()

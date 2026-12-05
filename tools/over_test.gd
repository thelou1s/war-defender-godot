extends SceneTree
func _initialize() -> void:
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	_go(scn)
func _go(scn) -> void:
	var G = root.get_node("G")
	for i in 40:
		await process_frame
	G.auto = false
	G.set_paused(false)
	G.lives = 1
	var m = G.spawn_monster("skel", 1.0, 0.0)
	m.s = G.layout.length - 0.05
	for i in 30:
		await process_frame
	print("phase=", G.phase, " lives=", G.lives)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/h_over.png")
	print("SHOT /tmp/h_over.png")
	quit()

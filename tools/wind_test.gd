extends SceneTree
## Verifies the wind shader actually moves geometry: renders two frames a few
## ticks apart with the game paused and counts changed pixels in a tree patch.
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
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var a := root.get_texture().get_image()
	a.save_png("/tmp/wind_a.png")
	for i in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	var b := root.get_texture().get_image()
	b.save_png("/tmp/wind_b.png")
	# widest canopy area on the board + a control patch of empty sky
	var patches := {"trees": Rect2i(300, 430, 260, 200), "sky": Rect2i(60, 300, 200, 120)}
	for name in patches:
		var r: Rect2i = patches[name]
		var diff := 0
		var total := 0
		for y in range(r.position.y, r.position.y + r.size.y, 2):
			for x in range(r.position.x, r.position.x + r.size.x, 2):
				total += 1
				var ca := a.get_pixel(x, y)
				var cb := b.get_pixel(x, y)
				if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.02:
					diff += 1
		print("WIND ", name, " changed=", diff, "/", total, " (", snappedf(100.0 * float(diff) / float(total), 0.1), "%)")
	quit()

extends SceneTree
## Grabs the pad menu (empty pad, then a built tower).
func _initialize() -> void:
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	_go(scn)

func _go(scn) -> void:
	var G = root.get_node("G")
	for i in 40:
		await process_frame
	G.auto = false
	G.set_paused(true)
	G.gold = 900
	G.select_pad(2)
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/hud_menu_build.png")
	print("SHOT /tmp/hud_menu_build.png")
	G.try_build(2, "bombard")
	for i in 60:
		await process_frame
	G.select_pad(2)
	for i in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/hud_menu_tower.png")
	print("SHOT /tmp/hud_menu_tower.png")
	quit()

extends SceneTree
## Builds all four tower kinds at level 3, spawns one of every monster, and screenshots.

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
	G.gold = 99999
	var kinds := ["archer", "bombard", "spire", "guard"]
	for i in 4:
		G.try_build(i, kinds[i])
		for t in G.towers:
			if t.pad == i:
				G.try_upgrade(t)
				G.try_upgrade(t)
	var types := ["skel", "knight", "wolf", "slime", "bat", "spider", "ghoul", "wraith", "toad", "bomber", "golem", "giant"]
	for k in types.size():
		G.spawn_monster(types[k], 1.0, 6.0 + float(k) * 3.4)
	G.paused = false
	for i in 120:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("/tmp/towers.png")
	print("SHOT /tmp/towers.png")
	quit()

extends SceneTree
## Captures the clear → crumble → rise → next-biome transition.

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
	G.gold = 4000
	for i in 3:
		G.try_build(i, ["archer", "spire", "bombard"][i])
	G.wave = 5
	G.set_paused(false)
	G._end_wave()
	var marks := [30, 90, 160, 260, 380]
	var f := 0
	for mk in marks:
		while f < mk:
			await process_frame
			f += 1
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("/tmp/trans_%d.png" % mk)
		print("SHOT /tmp/trans_%d.png phase=%d level=%d wave=%d" % [mk, G.phase, G.level, G.wave])
	quit()

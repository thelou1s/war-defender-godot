extends SceneTree
## Renders one biome by forcing the game level, e.g.
##   godot --path . --fixed-fps 60 --script tools/biome_shot.gd -- --level 1 --out /tmp/frost.png
func _initialize() -> void:
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	_go(scn)
func _go(scn) -> void:
	var G = root.get_node("G")
	var lvl := 0
	var out := "/tmp/biome.png"
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--level":
			lvl = int(args[i + 1])
		elif args[i] == "--out":
			out = args[i + 1]
	for i in 20:
		await process_frame
	G.auto = false
	G.paused = true
	if lvl > 0:
		G.level = lvl
		G._build_level()
	for i in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("SHOT ", out, " level=", lvl)
	quit()

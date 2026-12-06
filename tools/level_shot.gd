extends SceneTree
var args := []
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var lvl := 3
	var out := "/tmp/level.png"
	var frames := 240
	for i in a.size():
		match a[i]:
			"--level": lvl = int(a[i + 1])
			"--out": out = a[i + 1]
			"--frames": frames = int(a[i + 1])
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	_go(scn, lvl, out, frames)
func _go(scn, lvl: int, out: String, frames: int) -> void:
	var G = root.get_node("G")
	for i in 20:
		await process_frame
	G.auto = true
	G.level = lvl
	G.lives = 20
	G.gold = 900
	G.wave = 2
	G._build_level()
	G.start_wave()
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("SHOT ", out, " level=", G.level, " biome=", G.biome.get("key", "?"))
	quit()

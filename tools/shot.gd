extends SceneTree
## Offscreen-ish screenshot harness for visual iteration.
## godot --path . --script tools/shot.gd -- --frames 150 --out /tmp/shot.png

var frames := 150
var out_path := "/tmp/wd_shot.png"

func _initialize() -> void:
	var argv := OS.get_cmdline_user_args()
	var i := 0
	while i < argv.size():
		if argv[i] == "--frames":
			frames = int(argv[i + 1])
		elif argv[i] == "--out":
			out_path = argv[i + 1]
		i += 1
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	_go()

func _go() -> void:
	for f in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_path)
	print("SHOT ", out_path, " ", img.get_width(), "x", img.get_height())
	quit()

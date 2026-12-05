extends SceneTree
## Timeline probe: prints game state every N frames.

var noai := false
var every := 600
var total := 12000

func _initialize() -> void:
	var argv := OS.get_cmdline_user_args()
	var i := 0
	while i < argv.size():
		if argv[i] == "--every": every = int(argv[i + 1])
		if argv[i] == "--total": total = int(argv[i + 1])
		if argv[i] == "--noai": noai = true
		i += 1
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	_go()

func _go() -> void:
	var G = root.get_node("G")
	if noai:
		G.auto = false
	var f := 0
	while f < total:
		for k in every:
			await process_frame
		f += every
		var alive := 0
		for m in G.monsters:
			if not m.dead: alive += 1
		var boss := ""
		for m in G.monsters:
			if m.def.get("boss", false): boss = m.type
		print("f=%d t=%.1f phase=%d lvl=%d wave=%d lives=%d gold=%d towers=%d mobs=%d boss=%s kills=%d leaks=%d press=%.2f" % [
			f, G.clock, G.phase, G.level, G.wave, G.lives, G.gold, G.towers.size(), alive, boss, G.kills, G.leaked, G.press])
	quit()

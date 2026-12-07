extends SceneTree
## Measures the measured-world build cost and the steady-state frame rate.
func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var scn = load("res://scenes/main.tscn").instantiate()
	root.add_child(scn)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run(t0)

func _run(t0: int) -> void:
	while Time.get_ticks_msec() - t0 < 9000:
		await process_frame
	var build_ms := Time.get_ticks_msec() - t0
	var t1 := Time.get_ticks_msec()
	var frames := 0
	var worst := 0
	while Time.get_ticks_msec() - t1 < 6000:
		await process_frame
		frames += 1
		var ft := int(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		worst = maxi(worst, ft)
	var dt := (Time.get_ticks_msec() - t1) / 1000.0
	print("PERF build_ms=%d fps=%.1f process_ms=%.2f worst_ms=%d draws=%d prims=%d" % [
		build_ms,
		frames / maxf(dt, 0.001),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		worst,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
	])
	quit()

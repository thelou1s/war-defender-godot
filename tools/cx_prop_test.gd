extends SceneTree
func _initialize() -> void:
	for k in ["tree", "charred", "pine", "willow", "palm", "cactus", "log", "barrel", "crate", "cairn", "fence", "tuft", "grave", "drift", "crystal"]:
		var m := WarCxProp.build(k, 4242, 2.6)
		if m == null:
			print("FAIL ", k); continue
		var aabb := m.get_aabb()
		print("OK %-8s verts=%-6d aabb=%s" % [k, m.get_surface_count() > 0 and (m.surface_get_array_len(0)) or 0, str(aabb.size.snapped(Vector3(0.01,0.01,0.01)))])
	quit()

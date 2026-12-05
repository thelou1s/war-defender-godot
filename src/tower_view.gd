class_name WarTowerView
extends Node3D
## Tower rig: parts drop in during construction, the head aims at the target,
## the spire's crystal spins.

var kind := ""
var level := 1
var parts: Array = []          ## [{node, t0}]
var head: Node3D
var spin_part: Node3D
var build_p := 1.0
var t := 0.0
var aim := 0.0

func add_part(n: Node3D, t0: float) -> void:
	if n.get_parent() == null:
		add_child(n)
	parts.append({"node": n, "t0": t0, "home": n.position, "scl": n.scale})
	n.visible = build_p > t0

func tick(dt: float, p: float, aim_target: float, active: bool) -> void:
	t += dt
	build_p = p
	for i in range(parts.size()):
		var e: Dictionary = parts[i]
		var node: Node3D = e["node"]
		var t0: float = e["t0"]
		var k: float = clampf((build_p - t0) / maxf(1.0 - t0, 0.001), 0.0, 1.0)
		var ease_k := U_ease_out_back(k)
		var base_s: Vector3 = e["scl"]
		node.visible = k > 0.001
		node.scale = base_s * maxf(ease_k, 0.001)
		node.position = e["home"] + Vector3(0, (1.0 - U_ease_out(k)) * 1.5, 0)
	if head != null:
		if active:
			aim = lerp_angle(aim, aim_target, 1.0 - exp(-9.0 * dt))
			head.rotation.y = aim
		else:
			head.rotation.y = lerp_angle(head.rotation.y, 0.0, 1.0 - exp(-4.0 * dt))
	if spin_part != null:
		spin_part.rotation.y += dt * 1.6
		spin_part.position.y = spin_part.position.y + 0.0

func U_ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

func U_ease_out_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)

func U_ease_in(t: float) -> float:
	return t * t * t

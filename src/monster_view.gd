class_name WarMonsterView
extends Node3D
## Animation driver for a monster / footman rig. The geometry is welded by
## rigs_monsters.gd; this only poses parts.

var kind := ""
var parts: Dictionary = {}
var def: Dictionary = {}
var rise := 1.0

var gait := 0.0
var speed := 0.0
var tick_t := 0.0
var hop_phase := 0.0
var attack := 0.0
var hurt := 0.0
var dead := false
var fade := 1.0
var extra_scale := 1.0

func setup(p_kind: String, p_def: Dictionary) -> void:
	kind = p_kind
	def = p_def
	hop_phase = randf() * TAU

func tick(dt: float, move_speed: float) -> void:
	tick_t += dt
	speed = move_speed
	var stride_speed := clampf(move_speed * 1.9, 0.0, 14.0)
	if dead:
		stride_speed *= 0.35
	gait += dt * (stride_speed + 0.3) * (2.2 if kind != "slime" and kind != "wisp" and kind != "wraith" else 1.0)
	if attack > 0.0:
		attack = maxf(attack - dt * 3.4, 0.0)
	if hurt > 0.0:
		hurt = maxf(hurt - dt * 3.0, 0.0)
	var swing := sin(gait)
	var bob := absf(sin(gait)) * 0.045 * minf(speed, 3.0)

	var legL: Node3D = parts.get("legL")
	var legR: Node3D = parts.get("legR")
	var armL: Node3D = parts.get("armL")
	var armR: Node3D = parts.get("armR")
	var body: Node3D = parts.get("body")
	var head: Node3D = parts.get("head")
	var wingL: Node3D = parts.get("wingL")
	var wingR: Node3D = parts.get("wingR")
	var tail: Node3D = parts.get("tail")
	var wobble: Node3D = parts.get("wobble")

	match kind:
		"slime":
			var ph := tick_t * (2.4 + speed * 0.4)
			var sq := sin(ph) * 0.14
			scale = Vector3((1.0 - sq) * extra_scale, (1.0 + sq) * extra_scale, (1.0 - sq) * extra_scale)
		"bat":
			if wingL != null:
				wingL.rotation.z = -0.35 + sin(tick_t * 21.0) * 0.85
			if wingR != null:
				wingR.rotation.z = 0.35 - sin(tick_t * 21.0) * 0.85
			if body != null:
				body.position.y = sin(tick_t * 2.1) * 0.12
		"wisp":
			if body != null:
				body.position.y = sin(tick_t * 2.6) * 0.16
				body.rotation.y = tick_t * 1.4
		"wraith":
			if body != null:
				body.position.y = sin(tick_t * 1.7) * 0.12
				body.rotation.z = sin(tick_t * 0.9) * 0.05
			if armL != null:
				armL.rotation.x = -0.5 + sin(tick_t * 1.3) * 0.25
			if armR != null:
				armR.rotation.x = -0.5 - sin(tick_t * 1.3) * 0.25
		"spider":
			for i in 8:
				var lp: Node3D = parts.get("leg%d" % i)
				if lp != null:
					var ph: float = deg_to_rad(float(i) * 45.0)
					lp.rotation.z = sin(gait + ph) * 0.4
					lp.rotation.y = sin(gait * 0.5 + ph) * 0.18
			if body != null:
				body.position.y = 0.34 + sin(gait * 2.0) * 0.02
		"quad":
			if legL != null:
				legL.rotation.x = swing * 0.55
			if legR != null:
				legR.rotation.x = -swing * 0.55
			for i in 4:
				var lp: Node3D = parts.get("legq%d" % i)
				if lp != null:
					var sgn := 1.0 if i % 2 == 0 else -1.0
					lp.rotation.x = swing * 0.6 * sgn * (1.0 if i < 2 else -1.0)
			if body != null:
				body.position.y = bob * 0.6
			if tail != null:
				tail.rotation.y = sin(gait * 0.8) * 0.3
		"toad":
			var ph := tick_t * (2.0 + speed * 0.9)
			var sq := maxf(0.0, sin(ph)) * 0.1
			scale = Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq) * extra_scale
		_:
			if legL != null:
				legL.rotation.x = swing * 0.62
			if legR != null:
				legR.rotation.x = -swing * 0.62
			if armL != null:
				armL.rotation.x = -swing * 0.5
			if armR != null:
				armR.rotation.x = swing * 0.5
			if body != null:
				body.position.y = bob
			if head != null:
				head.position.y = bob * 1.4
				head.rotation.y = sin(tick_t * 0.7) * 0.12

	if attack > 0.0 and armR != null and kind != "wraith":
		armR.rotation.x = -1.5 * U_ease(attack)
	if wobble != null:
		wobble.rotation.y = sin(tick_t * 1.1) * 0.08
	if hurt > 0.0:
		scale *= 1.0 + hurt * 0.06

func U_ease(t: float) -> float:
	return sin(t * PI)

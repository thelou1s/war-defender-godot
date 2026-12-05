extends Camera3D
## Isometric-ish camera: follows the fight, zooms out for transitions, shakes.

var focus := Vector3.ZERO
var yaw := PI * 0.25
var pitch := deg_to_rad(37.0)
var dist := 79.0
var dist_target := 79.0
var shake := 0.0
var t := 0.0
var zoom_out := 0.0

func _ready() -> void:
	fov = 34.0
	near = 0.5
	far = 420.0
	current = true

func add_shake(a: float) -> void:
	shake = minf(shake + a, 0.8)

func zoom_step(dir: int) -> void:
	dist_target = clampf(dist_target * (0.9 if dir > 0 else 1.11), 28.0, 92.0)

func tick(dt: float, want_focus: Vector3, want_out: float) -> void:
	t += dt
	zoom_out = lerpf(zoom_out, want_out, 1.0 - exp(-2.4 * dt))
	focus = focus.lerp(want_focus, 1.0 - exp(-2.2 * dt))
	dist = lerpf(dist, dist_target * (1.0 + zoom_out * 0.16), 1.0 - exp(-3.0 * dt))
	shake = maxf(shake - dt * 1.6, 0.0)
	var wob := Vector3(
		sin(t * 61.0) * shake * 0.5,
		sin(t * 47.0 + 1.3) * shake * 0.4,
		cos(t * 53.0) * shake * 0.5
	)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	global_position = focus + dir * dist + wob
	look_at(focus + wob * 0.4, Vector3.UP)

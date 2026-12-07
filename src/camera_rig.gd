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
## measured world: the reference camera is ORTHOGRAPHIC (src/20-post.js:44) with
## base height 27, yaw 45 deg, elev 38 deg, distance 90, focus y = CAM.y (0.4)
var measured := false
const REF_SIZE := 27.0
const REF_DIST := 90.0
const REF_ELEV := 0.66323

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
	if measured:
		# same framing as the metric loop: ortho height 27 * zoom, distance 90
		projection = PROJECTION_ORTHOGONAL
		# the game's low-res view is ~3:2, the reference's is 16:9 with 48 world
		# units across; pin the *width* so the framing matches regardless of aspect
		keep_aspect = KEEP_WIDTH
		size = 48.0 * (dist / 79.0) * (1.0 + zoom_out * 0.16)
		near = 1.0
		far = 220.0
		var centre := Vector3(0.0, 0.4, 0.0)
		var d2 := Vector3(sin(PI * 0.25) * cos(REF_ELEV), sin(REF_ELEV), cos(PI * 0.25) * cos(REF_ELEV))
		global_position = centre + d2 * REF_DIST + wob
		look_at(centre + wob * 0.4, Vector3.UP)
		return
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	global_position = focus + dir * dist + wob
	look_at(focus + wob * 0.4, Vector3.UP)

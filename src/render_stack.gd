extends Node
class_name WarRenderStack
## Low-resolution 3D pass + display-space grade, mirroring the reference stack.
##
## The reference renders the world into a small off-screen target (maxIH 620 /
## maxPix 690k -> about half the window) and blows it up with nearest sampling,
## while grading in *display* space: vignette, filmic-ish curve, 0.92 saturation,
## a blue lift in the shadows and then an 8x8 ordered dither down to 28 levels.
## The HUD is a separate full-resolution layer, so text stays crisp while the
## world gets its chunky pixel look.

const GRADE_SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D src : filter_nearest, repeat_disable;
uniform float u_gain = 1.10;
uniform float u_vig = 0.34;
uniform float u_sat = 0.92;
uniform float u_levels = 28.0;
uniform vec3 u_lift = vec3(0.010, 0.016, 0.030);
uniform vec2 u_dither = vec2(0.0);

float bayer2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
float bayer8(vec2 a) { return bayer4(0.5 * a) * 0.25 + bayer2(a); }

void fragment() {
	// the view texture arrives display-encoded, so the 28 steps are perceptual
	vec3 c = texture(src, UV).rgb * u_gain;
	vec2 q = (UV - vec2(0.5)) * vec2(1.0, 0.92);
	float vig = smoothstep(0.9, 0.3, length(q) * 1.25);
	c *= mix(1.0 - u_vig, 1.0, vig);
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(l), c, u_sat);
	c += u_lift * (1.0 - smoothstep(0.0, 0.3, l)) * mix(0.55, 1.0, vig);
	float b = bayer8(FRAGCOORD.xy + u_dither);
	c = floor(c * u_levels + b) / u_levels;
	COLOR = vec4(clamp(c, vec3(0.0), vec3(1.0)), 1.0);
}
"""

const MAX_PIX := 690000.0
const MAX_IH := 620.0
const MIN_IH := 240.0
const MAX_IW := 1500.0

var view: SubViewport
var grade: SubViewport
var grade_rect: ColorRect
var grade_mat: ShaderMaterial
var screen_layer: CanvasLayer
var screen: TextureRect

var size_px := Vector2(720, 450)
var scale := Vector2(2, 2)

## measured world: the reference renders 3D at exactly 640x360 and grades with the
## HDR + bloom + 28-level dither chain of src/20-post.js (ported as CxPost)
var measured := CxMode.measured()
var grade_gain := 3.0
var bloom_chain: Dictionary = {}
var measured_ready := false


func _ready() -> void:
	view = SubViewport.new()
	view.name = "View"
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.msaa_2d = Viewport.MSAA_DISABLED
	view.positional_shadow_atlas_size = 4096
	view.handle_input_locally = false
	view.transparent_bg = false
	add_child(view)

	grade = SubViewport.new()
	grade.name = "Grade"
	grade.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	grade.msaa_2d = Viewport.MSAA_DISABLED
	grade.transparent_bg = false
	grade.handle_input_locally = false
	# the reference's bloom runs on the HDR 3D pass; an 8-bit grade target would
	# clip every emissive (lava/flame) straight to white before the up-pass
	grade.use_hdr_2d = true
	add_child(grade)

	grade_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GRADE_SHADER
	grade_mat.shader = sh
	grade_mat.set_shader_parameter("src", view.get_texture())

	grade_rect = ColorRect.new()
	grade_rect.name = "GradeRect"
	grade_rect.material = grade_mat
	grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grade.add_child(grade_rect)

	screen_layer = CanvasLayer.new()
	screen_layer.name = "ScreenLayer"
	screen_layer.layer = -8
	add_child(screen_layer)

	screen = TextureRect.new()
	screen.name = "Screen"
	screen.texture = grade.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_layer.add_child(screen)

	get_viewport().size_changed.connect(_sync)
	if measured:
		_setup_measured()
	_sync()


## Swap in the reference's grading chain: 640x360 HDR 3D -> bloom -> grade -> up.
func _setup_measured() -> void:
	var key := CxWorld.last_key
	grade_gain = float({"ashen": 3.0, "frost": 3.0, "fen": 2.8, "ember": 2.8, "dunes": 2.8}.get(key, 2.8)) \
		* float(CxBiomes.for_index(CxWorld.last_index).get("expo", 1.0))
	CxPost.bright_thr = Vector2(1.1, 1.6)
	CxPost.bloom_spread = CxPost.spread_for(key)
	CxPost.bloom_gain = Vector2(0.35, 0.5)
	bloom_chain = CxPost.build_bloom_chain(self, view.get_texture(), Vector2(640, 360))

	var gsh := Shader.new()
	gsh.code = CxPost.SHADER
	var gm := ShaderMaterial.new()
	gm.shader = gsh
	gm.set_shader_parameter("src", view.get_texture())
	gm.set_shader_parameter("gain", grade_gain)
	gm.set_shader_parameter("sat", 0.92)
	gm.set_shader_parameter("vig_amt", 0.55)
	gm.set_shader_parameter("gamma_mode", 0.0)
	if bloom_chain.has("a"):
		gm.set_shader_parameter("bloom", bloom_chain["a"])
		gm.set_shader_parameter("bloom_b", bloom_chain["b"])
		gm.set_shader_parameter("bloom_on", 1.0)
		gm.set_shader_parameter("bloom_b_on", 1.0)
		gm.set_shader_parameter("bloom_gain", CxPost.bloom_gain)
	grade_mat = gm
	grade_rect.material = gm
	view.use_hdr_2d = true
	var rs := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	screen.material = CxPost.up_material(grade.get_texture(), Vector2(640, 360), rs.size, 0.0, 1.0)
	measured_ready = true
	print("B3 measured post gain=%.2f spread=%.2f" % [grade_gain, CxPost.bloom_spread])

## Root-viewport (HUD) pixels -> low-res 3D pixels.
func to_view(p: Vector2) -> Vector2:
	return Vector2(p.x / maxf(scale.x, 0.001), p.y / maxf(scale.y, 0.001))


## Low-res 3D pixels -> root-viewport (HUD) pixels.
func to_screen(p: Vector2) -> Vector2:
	return p * scale


func _sync() -> void:
	if measured:
		var r2 := Vector2(get_viewport().get_visible_rect().size)
		size_px = Vector2(640, 360)
		scale = Vector2(maxf(r2.x, 8.0) / 640.0, maxf(r2.y, 8.0) / 360.0)
		view.size = Vector2i(640, 360)
		grade.size = Vector2i(640, 360)
		if measured_ready:
			screen.material = CxPost.up_material(grade.get_texture(), Vector2(640, 360), r2, 0.0, 1.0)
		return
	var rs := Vector2(get_viewport().get_visible_rect().size)
	var w := maxf(8.0, rs.x)
	var h := maxf(8.0, rs.y)
	var texel := maxf(2.0, maxf(sqrt(w * h / MAX_PIX), minf(w, h) / MAX_IH))
	var ih := roundf(h / texel)
	ih = maxf(ih, minf(h, MIN_IH))
	var iw := maxf(8.0, roundf(w * ih / h))
	if iw > MAX_IW:
		ih = maxf(8.0, roundf(ih * MAX_IW / iw))
		iw = MAX_IW
	size_px = Vector2(iw, ih)
	scale = Vector2(w / iw, h / ih)
	view.size = Vector2i(int(iw), int(ih))
	grade.size = Vector2i(int(iw), int(ih))

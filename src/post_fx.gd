extends CanvasLayer
## Final screen pass: film grain over the upscaled world.
##
## The reference adds grain in its upscale pass (after the low-res grade), so it
## is applied here at full resolution, under the HUD. Quantisation, vignette and
## the filmic curve live in the low-res grade shader (src/render_stack.gd).

const SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D screen_soft : hint_screen_texture, filter_linear;
uniform float grain_amount : hint_range(0.0, 0.3) = 0.035;
uniform float aa_amount : hint_range(0.0, 1.0) = 0.55;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	// keep flat interiors crisp and ramp only the silhouette steps, the way the
	// reference's upscale pass blends towards a filtered sample on edges
	vec3 crisp = texture(screen_tex, SCREEN_UV).rgb;
	vec3 soft = texture(screen_soft, SCREEN_UV).rgb;
	float edge = max(max(abs(crisp.r - soft.r), abs(crisp.g - soft.g)), abs(crisp.b - soft.b));
	vec3 col = mix(crisp, soft, smoothstep(0.05, 0.15, edge) * aa_amount);
	float g = hash12(FRAGCOORD.xy) - 0.5;
	col += vec3(g * grain_amount * (0.35 + 0.65 * (1.0 - dot(col, vec3(0.333)))));
	COLOR = vec4(col, 1.0);
}
"""

func _ready() -> void:
	layer = 8
	var rect := ColorRect.new()
	rect.name = "Grain"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	rect.material = mat
	add_child(rect)

extends CanvasLayer
## Screen-space grade: dithering, vignette, grain, tilt-shift blur.

const SHADER := """
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette_amount : hint_range(0.0, 1.5) = 0.42;
uniform float grain_amount : hint_range(0.0, 0.3) = 0.045;
uniform float dither_steps : hint_range(1.0, 64.0) = 48.0;
uniform float blur_amount : hint_range(0.0, 2.0) = 0.75;
uniform float saturation : hint_range(0.0, 2.0) = 1.08;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int idx = y * 4 + x;
	float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0);
	return m[idx] / 16.0 - 0.5;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 col = texture(screen_tex, uv).rgb;

	float band = smoothstep(0.26, 0.62, abs(uv.y - 0.5));
	if (blur_amount > 0.01 && band > 0.01) {
		float r = 1.6 * blur_amount * band;
		vec3 acc = col * 2.0;
		acc += texture(screen_tex, uv + vec2(r, 0.0) * px).rgb;
		acc += texture(screen_tex, uv - vec2(r, 0.0) * px).rgb;
		acc += texture(screen_tex, uv + vec2(0.0, r) * px).rgb;
		acc += texture(screen_tex, uv - vec2(0.0, r) * px).rgb;
		col = acc / 6.0;
	}

	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(lum), col, saturation);

	float n = fract(sin(dot(uv * 1024.0 + fract(TIME) * 91.7, vec2(12.9898, 78.233))) * 43758.5453);
	col += (n - 0.5) * grain_amount;

	float d = distance(uv, vec2(0.5, 0.5));
	col *= 1.0 - vignette_amount * smoothstep(0.34, 0.95, d);

	float b = bayer4(FRAGCOORD.xy);
	col = floor(col * dither_steps + b + 0.5) / dither_steps;

	COLOR = vec4(col, 1.0);
}
"""

func _ready() -> void:
	layer = 8
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	rect.material = mat
	add_child(rect)

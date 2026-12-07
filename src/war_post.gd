class_name CxPost
extends RefCounted
## The reference's grade pass, ported from ~/AIProjects/WarDefender/src/20-post.js:150-180.
## It runs on the *low-res* scene target, before the 2x nearest upscale:
##   c *= exposure; vignette; filmic(); saturation; lift; pow(1/2.2); Bayer8 28-level dither
## gamma_mode 1 pre-decodes the sampled colour (Godot hands us display-encoded
## bytes, the reference reads a linear float target) and then applies the same
## pow(1/2.2), so the net transform is one decode + one encode.

const SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D src : filter_linear, repeat_disable;
uniform sampler2D bloom : filter_linear, repeat_disable;
uniform sampler2D bloom_b : filter_linear, repeat_disable;
uniform float bloom_on = 0.0;
uniform float bloom_b_on = 0.0;
uniform vec2 bloom_gain = vec2(0.35, 0.5);
uniform float gain = 1.0;
uniform float sat = 0.92;
uniform float vig_amt = 0.55;
uniform vec3 lift = vec3(0.010, 0.016, 0.030);
uniform float levels = 28.0;
uniform float gamma_mode = 1.0;
uniform vec2 dither = vec2(0.0);

float bayer2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
float bayer8(vec2 a) { return bayer4(0.5 * a) * 0.25 + bayer2(a); }

vec3 filmic(vec3 x) {
	x = max(x, vec3(0.0));
	return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), vec3(0.0), vec3(1.0));
}


void fragment() {
	vec3 c = texture(src, UV).rgb;
	if (bloom_on > 0.5) c += texture(bloom, UV).rgb * bloom_gain.x;
	if (bloom_b_on > 0.5) c += texture(bloom_b, UV).rgb * bloom_gain.y;
	if (gamma_mode > 0.5) c = pow(c, vec3(2.2));
	c *= gain;
	vec2 q = (UV - 0.5) * vec2(1.0, 0.92);
	float vig = smoothstep(0.9, 0.3, length(q) * 1.25);
	c *= mix(1.0 - vig_amt, 1.0, vig);
	c = filmic(c);
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(l), c, sat);
	c += lift * (1.0 - smoothstep(0.0, 0.3, l)) * mix(0.55, 1.0, vig);
	c = pow(c, vec3(1.0 / 2.2));
	float b = bayer8(FRAGCOORD.xy + dither);
	c = floor(c * levels + b) / levels;
	COLOR = vec4(clamp(c, vec3(0.0), vec3(1.0)), 1.0);
}
"""

## Builds the grade layer: a full-rect TextureRect reading `src` (the low-res
## viewport) and writing into the window.  `cfg` keys: gain, sat, vig, lift.
static func build(parent: Node, src: Texture2D, cfg: Dictionary, view_size: Vector2) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 2
	parent.add_child(layer)
	var rect := TextureRect.new()
	rect.texture = src
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	m.shader = sh
	m.set_shader_parameter("gain", float(cfg.get("gain", 1.0)))
	m.set_shader_parameter("sat", float(cfg.get("sat", 0.92)))
	m.set_shader_parameter("vig_amt", float(cfg.get("vig", 0.55)))
	m.set_shader_parameter("lift", cfg.get("lift", Vector3(0.010, 0.016, 0.030)))
	rect.material = m
	layer.add_child(rect)
	return rect


## The reference's up-scale pass (src/20-post.js:190-210): take the texel the
## output pixel lands on (crisp, keeps the pixel look) and blend towards a
## filtered sample only where the two disagree -- i.e. on silhouettes.  That is
## what turns a 2x nearest blow-up into a one-pixel ramp while flat interiors
## stay flat.  `grain` is the 0.035 film grain of the same pass.
const UP_SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D src : filter_nearest, repeat_disable;
uniform vec2 u_tex = vec2(640.0, 360.0);
uniform vec2 u_out = vec2(1280.0, 720.0);
uniform float u_grain = 0.0;
uniform float u_aa = 1.0;
uniform float u_aa_lo = 0.05;
uniform float u_aa_hi = 0.15;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 texel = UV * u_tex;
	vec2 scale = max(u_out / u_tex, vec2(1.0));
	vec2 tf = floor(texel);
	vec2 f = texel - tf;
	vec2 region = vec2(0.5) - 0.5 / scale;
	vec2 cen = f - vec2(0.5);
	vec2 off = (cen - clamp(cen, -region, region)) * scale + vec2(0.5);
	vec3 crisp = texture(src, (tf + off) / u_tex).rgb;
	vec3 soft = texture(src, (tf + clamp(f, vec2(0.002), vec2(0.998))) / u_tex).rgb;
	float edge = max(max(abs(crisp.r - soft.r), abs(crisp.g - soft.g)), abs(crisp.b - soft.b));
	float k = smoothstep(u_aa_lo, u_aa_hi, edge);
	vec3 c = mix(crisp, soft, k * u_aa);
	float g = hash12(FRAGCOORD.xy) - 0.5;
	c += vec3(g * u_grain * (0.35 + 0.65 * (1.0 - dot(c, vec3(0.333)))));
	COLOR = vec4(clamp(c, vec3(0.0), vec3(1.0)), 1.0);
}
"""

static func up_material(src: Texture2D, view_size: Vector2, out_size: Vector2, grain := 0.0, aa := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = UP_SHADER
	m.shader = sh
	m.set_shader_parameter("src", src)
	m.set_shader_parameter("u_tex", view_size)
	m.set_shader_parameter("u_out", out_size)
	m.set_shader_parameter("u_grain", grain)
	m.set_shader_parameter("u_aa", aa)
	return m


## Two-radius bloom over the HDR scene (src/20-post.js:206-270):
##   bright: 4-tap box average, smoothstep(uThr = 1.1, 2.7, max(r,g,b)), clamp 24
##   blur  : 5-tap gaussian (0.2270 / 0.3162 / 0.0703 at +-1.3846 / +-3.2308)
##   comp  : c += bA * 0.35 + bB * 0.5
## This single pass fuses the chain's two blur levels (tight + wide), because
## the reference runs it on two different-sized targets and the visual result is
## a two-scale halo.  Approximation is recorded in docs/report.md (E43).
const BLOOM_SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D src : filter_linear, repeat_disable;
uniform vec2 u_tex = vec2(640.0, 360.0);
uniform vec2 u_thr = vec2(1.1, 1.6);
uniform float u_gain_a = 0.35;
uniform float u_gain_b = 0.5;
uniform float u_amt = 1.0;
uniform float u_rad_c = 7.0;
uniform float u_gain_c = 0.0;

float lum4(vec3 c) { return max(c.r, max(c.g, c.b)); }

vec3 bright(vec2 uv) {
	vec2 p = 1.0 / u_tex;
	vec3 c = (texture(src, uv + p * vec2(-0.5, -0.5)).rgb + texture(src, uv + p * vec2(0.5, -0.5)).rgb
		+ texture(src, uv + p * vec2(-0.5, 0.5)).rgb + texture(src, uv + p * vec2(0.5, 0.5)).rgb) * 0.25;
	c *= smoothstep(u_thr.x, u_thr.x + u_thr.y, lum4(c));
	return min(c, vec3(24.0));
}

vec3 gauss(vec2 uv, vec2 d) {
	vec3 c = bright(uv) * 0.227027;
	c += (bright(uv + d * 1.3846) + bright(uv - d * 1.3846)) * 0.316216;
	c += (bright(uv + d * 3.2308) + bright(uv - d * 3.2308)) * 0.070270;
	return c;
}

void fragment() {
	vec2 p = 1.0 / u_tex;
	vec3 a = gauss(UV, p * 1.0);
	vec3 b = gauss(UV, p * 3.0);
	vec3 c = gauss(UV, p * u_rad_c);
	COLOR = vec4((a * u_gain_a + b * u_gain_b + c * u_gain_c) * u_amt, 1.0);
}
"""

static var bloom_gain_c := 0.0

static func bloom_material(src: Texture2D, view_size: Vector2, amount := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BLOOM_SHADER
	m.shader = sh
	m.set_shader_parameter("src", src)
	m.set_shader_parameter("u_tex", view_size)
	m.set_shader_parameter("u_amt", amount)
	m.set_shader_parameter("u_gain_c", bloom_gain_c)
	m.set_shader_parameter("bloom_gain", bloom_gain)
	return m

## E120: the reference's two-target bloom chain (src/20-post.js:134-150, 263-272):
##   bright(4tap, smoothstep(1.1, 2.7), clamp 24) -> bA -> (H,V 9tap) -> bB -> (H,V @1.6px)
##   comp:  c += bA*0.35 + bB*0.5
## Implemented as real SubViewport passes so the halo radius comes from the chain
## instead of from an oversized billboard (see E111 / E119).
const BRIGHT_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D src : filter_linear, repeat_disable;
uniform vec2 u_tex = vec2(640.0, 360.0);
uniform vec2 u_thr = vec2(1.1, 1.6);
void fragment() {
	vec2 p = 1.0 / u_tex;
	vec3 c = (texture(src, UV + p * vec2(-0.5, -0.5)).rgb + texture(src, UV + p * vec2(0.5, -0.5)).rgb
		+ texture(src, UV + p * vec2(-0.5, 0.5)).rgb + texture(src, UV + p * vec2(0.5, 0.5)).rgb) * 0.25;
	float l = max(c.r, max(c.g, c.b));
	c *= smoothstep(u_thr.x, u_thr.x + u_thr.y, l);
	COLOR = vec4(min(c, vec3(24.0)), 1.0);
}
"""

const BLUR_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D src : filter_linear, repeat_disable;
uniform vec2 u_dir = vec2(0.0, 0.0);
void fragment() {
	vec3 c = texture(src, UV).rgb * 0.227027;
	c += (texture(src, UV + u_dir * 1.3846).rgb + texture(src, UV - u_dir * 1.3846).rgb) * 0.316216;
	c += (texture(src, UV + u_dir * 3.2308).rgb + texture(src, UV - u_dir * 3.2308).rgb) * 0.070270;
	COLOR = vec4(c, 1.0);
}
"""

static func _mkvp(parent: Node, sz: Vector2) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(maxi(1, int(sz.x)), maxi(1, int(sz.y)))
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.disable_3d = true
	vp.use_hdr_2d = true
	vp.gui_disable_input = true
	parent.add_child(vp)
	return vp

static func _mkrect(vp: SubViewport, mat: ShaderMaterial) -> void:
	var r := ColorRect.new()
	r.position = Vector2.ZERO
	r.size = Vector2(vp.size)      # do NOT set anchors: a bare ColorRect in a
	                               # SubViewport has no Control parent, and anchors
	                               # against a zero rect collapse the size to 0 (E121)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = mat
	vp.add_child(r)

static func _shader_mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

## Builds bright -> A(H,V) -> B(H,V,V) and returns {a, b} textures.
static var bright_thr := Vector2(1.1, 1.6)


static func spread_for(key: String) -> float:
	return float(bloom_spread_by_key.get(key, bloom_spread))
static var bloom_spread_by_key := {"ember": 1.6}   # E144: ember has many small flames -> narrower halo measures best (18.674 vs 18.572)
static var bloom_spread := 3.2   # E143: quarter-res blur offset in texels; src/20-post.js uses 3.2308 -> 3.2 (PSNR 19.188 -> 19.237)
static var bloom_gain := Vector2(0.35, 0.5)

static func build_bloom_chain(parent: Node, src: Texture2D, view_size: Vector2) -> Dictionary:
	# NOTE: every pass gets its OWN viewport. Reusing one as both source and
	# destination creates a feedback cycle that Godot resolves to black (E121).
	var half := view_size * 0.5
	var quarter := view_size * 0.25
	var a0 := _mkvp(parent, half)      # bright
	var a1 := _mkvp(parent, half)      # H
	var a2 := _mkvp(parent, half)      # V
	var b0 := _mkvp(parent, quarter)   # down + H
	var b1 := _mkvp(parent, quarter)   # V
	var b2 := _mkvp(parent, quarter)   # H @1.6px
	var bright := _shader_mat(BRIGHT_SHADER)
	bright.set_shader_parameter("src", src)
	bright.set_shader_parameter("u_tex", view_size)
	bright.set_shader_parameter("u_thr", bright_thr)
	_mkrect(a0, bright)
	var bh := _shader_mat(BLUR_SHADER)
	bh.set_shader_parameter("src", a0.get_texture())
	bh.set_shader_parameter("u_dir", Vector2(1.0 / half.x, 0.0))
	_mkrect(a1, bh)
	var bv := _shader_mat(BLUR_SHADER)
	bv.set_shader_parameter("src", a1.get_texture())
	bv.set_shader_parameter("u_dir", Vector2(0.0, 1.0 / half.y))
	_mkrect(a2, bv)
	var d0 := _shader_mat(BLUR_SHADER)
	d0.set_shader_parameter("src", a2.get_texture())
	d0.set_shader_parameter("u_dir", Vector2(1.0 / quarter.x, 0.0))
	_mkrect(b0, d0)
	var d1 := _shader_mat(BLUR_SHADER)
	d1.set_shader_parameter("src", b0.get_texture())
	d1.set_shader_parameter("u_dir", Vector2(0.0, 1.0 / quarter.y))
	_mkrect(b1, d1)
	var d2 := _shader_mat(BLUR_SHADER)
	d2.set_shader_parameter("src", b1.get_texture())
	d2.set_shader_parameter("u_dir", Vector2(bloom_spread / quarter.x, 0.0))
	_mkrect(b2, d2)
	return {"a": a2.get_texture(), "b": b2.get_texture()}
	return {"a": a0.get_texture(), "b": b0.get_texture()}

class_name WarDetail
extends RefCounted

## Step 1 of importing the measured pipeline: a procedural ground-detail tile
## (cobble/dirt grain, 64x64, RGBA = multiplier, roughness) used as a
## multiplicative detail on top of the existing vertex colour. Compared with
## codex's 11-layer Texture2DArray this is deliberately ONE layer; per-vertex
## surface ids (ARRAY_CUSTOM0) are step 1b.

const N := 64

static func _hash(x: int, y: int, s: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + s * 1442695040) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 100000) / 100000.0

static func _vnoise(x: float, y: float, s: int) -> float:
	var xi := int(floor(x))
	var yi := int(floor(y))
	var fx: float = x - float(xi)
	var fy: float = y - float(yi)
	var u: float = fx * fx * (3.0 - 2.0 * fx)
	var v: float = fy * fy * (3.0 - 2.0 * fy)
	var a: float = _hash(xi, yi, s)
	var b: float = _hash(xi + 1, yi, s)
	var c: float = _hash(xi, yi + 1, s)
	var d: float = _hash(xi + 1, yi + 1, s)
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)

## Cobble cell pattern: mortar lines between rounded stones, like the
## reference's cobble surface (src/10-gfx.js surface recipes).
static func cobble_tile() -> ImageTexture:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var jx: float = (x + 0.5 + (_hash(x, y, 11) - 0.5) * 6.0) / 16.0
			var jy: float = (y + 0.5 + (_hash(x, y, 12) - 0.5) * 6.0) / 16.0
			var cx: float = absf(jx - roundf(jx)) * 2.0
			var cy: float = absf(jy - roundf(jy)) * 2.0
			var edge: float = maxf(cx, cy)
			var stone: float = smoothstep(0.98, 0.72, edge)
			var grain: float = _vnoise(float(x) / 3.0, float(y) / 3.0, 21) - 0.5
			var m: float = 0.86 + grain * 0.20
			if stone < 0.5:
				m -= 0.26
			var r: float = m * 1.02
			var g: float = m
			var bl: float = m * 0.94
			img.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(bl, 0.0, 1.0), 0.62 + stone * 0.18))
	return ImageTexture.create_from_image(img)

const SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float detail_tiling = 0.55;   // tiles per world unit
uniform float detail_strength = 0.70; // how much the ground layer wins on upward faces
uniform float detail_vert = 0.10;     // residual on vertical faces (props keep their look)

varying vec3 v_col;
varying vec3 v_wpos;
varying vec3 v_wnrm;

void vertex() {
	v_col = COLOR.rgb;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = v_wpos.xz * detail_tiling;
	vec3 d = texture(detail, uv).rgb;
	float up = clamp(v_wnrm.y, 0.0, 1.0);
	float k = mix(detail_vert, detail_strength, up);
	vec3 base = pow(v_col, vec3(2.2)) * mix(vec3(1.0), d * 1.10, k);
	ALBEDO = base;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}
"""

static var _mat: ShaderMaterial = null

static func material() -> ShaderMaterial:
	if _mat != null:
		return _mat
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("detail", cobble_tile())
	return _mat

class_name CxFx
extends RefCounted

## E74: scales the beacon halo billboard (size and intensity together).
## Per-biome because the reference's fire pool is not the same size everywhere
## (frost needs 1.5 to reach the reference's broad mid-tone; ember is already
## bloom-limited at 0.1 beacon light).
static var beacon_glow_mul := 1.0
static var flame_scale := 1.0
static var beacon_flame_dy := 0.0   # E176 probe: vertical offset of the beacon fire
static var flame_hdr_by_key := {"ember": 3.3}   # E144: ember carries 4 vents + 2 sconces + the bowl; measured optimum is the source value 3.3 (18.676) vs 8 (18.556) vs 20 (18.477)
static var flame_hdr := 20.0   # E141/E142: src/40-fx.js:341 uses x3.3, which feeds the reference's two-radius bloom chain; our single chain needs a hotter source for the same blown-out core. Sweep 3.3/5/8/12/20 -> PSNR 19.084/19.106/19.138/19.168/19.188
static var glow_alpha_mul := 1.0
## freeze phase for deterministic captures: the reference evaluates the flame
## sprite with a live uTime; a static 0 makes phase-1 sprites vanish (E129)
static var flame_time := 0.35
static var beacon_glow_by_key := {"ashen": 1.5, "frost": 1.5, "fen": 1.5, "dunes": 1.5}
## E76: scale of the two gate sconces (they are 1.9 units in the reference).
static var sconce_mul := 1.0


static func beacon_glow_for(key: String) -> float:
	return float(beacon_glow_by_key.get(key, 1.0))
## Additive flame/glow billboards, ported from the reference's SpriteBatch
## (tools-visible in ~/AIProjects/WarDefender/src/40-fx.js:132-162):
##   type 1 = flame  :  the procedural tongue of fire (noise-warped body,
##                      colour ramp 1,.24,.03 -> 1,.56,.1 -> 1,.86,.42 -> 1.15,1.05,.8)
##   type 0 = glow   :  smoothstep(1,0,r)^2 soft disc
## The reference instantiates them in a batch; here each is one quad, which is
## enough for the static-frame benchmark.  The quad is oriented against the
## benchmark camera (the reference camera is fixed too).

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;

uniform float u_time = 0.0;
uniform float u_type = 1.0;
uniform float u_seed = 0.5;
uniform float u_age = 0.0;
uniform vec3 u_col = vec3(1.0);
uniform float u_intensity = 1.0;
uniform vec2 u_size = vec2(1.0);
uniform vec3 u_right = vec3(1.0, 0.0, 0.0);
uniform vec3 u_up = vec3(0.0, 1.0, 0.0);

varying vec2 v_uv;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i), b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0)), d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	// billboard in world space against a fixed basis, then push to view space
	vec2 quad = VERTEX.xy;
	v_uv = quad + vec2(0.5);
	vec3 wp = MODEL_MATRIX[3].xyz + u_right * quad.x * u_size.x + u_up * quad.y * u_size.y;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_uv * 2.0 - 1.0;
	float r = length(p);
	vec3 col = u_col;
	float a = 0.0;
	if (u_type < 0.5) {
		a = smoothstep(1.0, 0.0, r);
		a *= a;
	} else if (u_type > 1.5 && u_type < 2.5) {
		a = pow(max(0.0, 1.0 - r), 2.4);
	} else if (u_type > 2.5 && u_type < 3.5) {
		float n = vnoise(p * 2.4 + u_seed * 13.0 + vec2(0.0, -u_age * 1.6)) * 0.6
			+ vnoise(p * 5.2 - u_seed * 7.0) * 0.4;
		float d = (1.0 - r) + (n - 0.5) * 0.95 - u_age * 0.95;
		a = smoothstep(0.02, 0.1, d);
		vec3 hot = mix(vec3(0.9, 0.2, 0.03), vec3(1.0, 0.62, 0.16), smoothstep(0.16, 0.24, d));
		hot = mix(hot, vec3(1.1, 0.95, 0.7), smoothstep(0.42, 0.52, d));
		col *= hot * (1.0 - u_age * 0.55);
	} else if (u_type > 3.5 && u_type < 4.5) {
		float R0 = 0.25 + 0.75 * sqrt(u_age);
		a = smoothstep(0.14, 0.0, abs(r - R0)) * (1.0 - u_age) * (1.0 - u_age);
	} else if (u_type > 4.5 && u_type < 5.5) {
		float th = atan(p.y, p.x);
		a = pow(max(0.0, 1.0 - r), 1.6)
			* (0.25 + 0.75 * pow(abs(cos(th * 2.5 + u_seed)), 6.0)) * (1.0 - u_age);
		a += pow(max(0.0, 1.0 - r * 2.2), 2.0);
	} else if (u_type > 5.5 && u_type < 6.5) {
		a = smoothstep(1.0, 0.0, abs(p.y)) * smoothstep(1.0, 0.3, abs(p.x));
	} else if (u_type > 6.5) {
		float th = atan(p.y, p.x);
		float front = mix(-1.5, 1.5, smoothstep(0.0, 0.55, u_age));
		float band = smoothstep(0.5, 0.74, r) * smoothstep(1.0, 0.9, r);
		float trail = smoothstep(front - 1.5, front, th) * step(th, front) * step(-1.6, th);
		a = band * trail * (1.0 - smoothstep(0.45, 1.0, u_age));
	} else {
		float y = p.y * 0.5 + 0.5;
		float t = u_time * 1.5 + u_seed * 17.0;
		float n1 = vnoise(vec2(p.x * 2.6 + u_seed * 7.0, y * 3.2 - t * 2.3));
		float n2 = vnoise(vec2(p.x * 5.5 - u_seed * 3.0, y * 6.0 - t * 3.9));
		float x = p.x + (n1 - 0.5) * 0.55 * y;
		float w = mix(0.66, 0.02, pow(y, 0.85));
		float body = 1.0 - smoothstep(w * 0.35, w, abs(x));
		float d = body * (1.08 - y) + (n1 * 0.62 + n2 * 0.38 - 0.5) * (0.28 + 0.6 * y) - smoothstep(0.0, 0.07, 0.07 - y) * 0.6;
		a = smoothstep(0.1, 0.16, d);
		col *= mix(vec3(1.0, 0.24, 0.03), vec3(1.0, 0.56, 0.1), smoothstep(0.26, 0.3, d));
		col = mix(col, u_col * vec3(1.0, 0.86, 0.42), smoothstep(0.46, 0.52, d));
		col = mix(col, u_col * vec3(1.15, 1.05, 0.8), smoothstep(0.7, 0.78, d));
	}
	// E128: u_intensity must scale ALPHA only. Multiplying ALBEDO as well made an
	// additive quad contribute col*alpha^2, i.e. 4.5x too dim for alpha=.22.
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0) * u_intensity;
}
"""

static func flame_hdr_for(key: String) -> float:
	return float(flame_hdr_by_key.get(key, flame_hdr))


static func _material(col: Color, type: float, seed: float, size: Vector2, right: Vector3, up: Vector3, intensity := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	m.shader = sh
	m.set_shader_parameter("u_type", type)
	m.set_shader_parameter("u_seed", seed)
	m.set_shader_parameter("u_col", Vector3(col.r, col.g, col.b))
	m.set_shader_parameter("u_intensity", intensity)
	# E195: quad spans +-0.5, so the half-extent must BE `size` (was size*0.5,
	# which made every billboard half as large as the reference's SpriteBatch).
	m.set_shader_parameter("u_size", size)
	m.set_shader_parameter("u_time", flame_time)
	m.set_shader_parameter("u_right", right)
	m.set_shader_parameter("u_up", up)
	return m

## One billboard quad.  `size` is full width/height in world units.
static func billboard(parent: Node3D, pos: Vector3, size: Vector2, col: Color, type: float, seed: float, right: Vector3, up: Vector3, intensity := 1.0) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _material(col, type, seed, size, right, up, intensity)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Camera basis as the reference's fixed camera sees it (right/up in world).
static func cam_basis(cam: Camera3D) -> Array:
	var b := cam.global_transform.basis
	return [b.x.normalized(), b.y.normalized()]

## E126: faithful port of updateFX's flame layer stack (src/40-fx.js:341-352).
## s = size*(.9+.1*on); layer k: w = s*(1-kk*.28)*(.92+.08*fl),
## h = s*(1.55-kk*.2)*(.75+.25*on), colour rgb*3.3, alpha = on;
## glow quad = s*4.2 at y+s*.5, alpha .2*glow*on*fl.
static func flame_stack(parent: Node, pos: Vector3, size: float, layers: int, glow: float, col: Color, on: float, right: Vector3, up: Vector3, seed: float, hdr := -1.0) -> void:
	var peak := flame_hdr if hdr < 0.0 else hdr
	var s: float = size * (0.9 + 0.1 * on) * flame_scale
	var fl: float = 0.88 + 0.12 * CxUtil.h2(int(seed * 3.0), 7, 13)
	var lo: int = maxi(1, layers)
	for k in lo:
		var kk: float = float(k) / float(lo)
		var w: float = s * (1.0 - kk * 0.28) * (0.92 + 0.08 * fl)
		var h: float = s * (1.55 - kk * 0.2) * (0.75 + 0.25 * on)
		var ox: float = sin(seed * 9.0 + float(k) * 2.1) * s * 0.16 if k > 0 else 0.0
		var oz: float = cos(seed * 5.0 + float(k) * 1.7) * s * 0.16 if k > 0 else 0.0
		billboard(parent, pos + Vector3(ox, -s * 0.08, oz), Vector2(w, h) * 0.5, Color(col.r * peak, col.g * peak, col.b * peak), 1.0, seed + float(k) * 3.7, right, up, on)
	if glow > 0.0:
		billboard(parent, pos + Vector3(0, s * 0.5, 0), Vector2(s * 4.2, s * 4.2), Color(col.r, col.g * 0.5, col.b * 0.16), 2.0, 0.0, right, up, 0.2 * glow * on * fl * glow_alpha_mul)

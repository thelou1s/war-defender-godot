class_name CxScene
extends RefCounted
## Environment and lights for one board, ported from the values in
## ~/AIProjects/WarDefender/src/29-biome.js:7-8 (ashen) and :75-94 (apply).
## The reference has no tone mapping (custom grade instead), so the environment
## stays linear and the grade lands in L4.


## Snow/ash/dust cover over upward-facing surfaces (src/29-biome.js:9-61
## `cover`/`coverCol`/`coverP`).  x = amount, y = slope threshold, z = noise
## amplitude, w = extra gate on cobble (L_COBBLE) only.
const COVER := {
	"ashen": {
		"c": Vector4(0.0, 0.55, 0.3, 0.5), "cc": Color(1, 1, 1), "cp": Vector4(0.7, 0.6, 0, 0)},
	"frost": {
		"c": Vector4(1.0, 0.5, 0.34, 0.8), "cc": Color(0.5, 0.56, 0.66), "cp": Vector4(0.74, 0.85, 0.32, 0)},
	"fen": {"c": Vector4(0.85, 0.8, 1.1, 0.55), "cc": Color(0.075, 0.125, 0.05), "cp": Vector4(0.92, 0.3, 0.4, 0)},
	"ember": {"c": Vector4(0.8, 0.74, 1.0, 0.6), "cc": Color(0.1, 0.092, 0.1), "cp": Vector4(0.97, 0.4, 0.4, 0)},
	"dunes": {"c": Vector4(0.9, 0.76, 0.9, 0.6), "cc": Color(0.42, 0.33, 0.22), "cp": Vector4(0.95, 0.5, 0.25, 0.05)},
}

static var cover_mul := 1.0   # E145: probe for the snow/ash cover strength


static func cover_for(key: String) -> Dictionary:
	var d: Dictionary = COVER.get(key, COVER["ashen"])
	var c: Vector4 = d["c"]
	return {"c": Vector4(c.x * cover_mul, c.y, c.z, c.w), "cc": d["cc"], "cp": d["cp"]}

## hemi sky/ground + intensity, moon colour/intensity/pos, fill colour/intensity
const LIGHTS := {
	"ashen": {"am": 0.45, "hs": Color(0.427, 0.514, 0.741), "hg": Color(0.110, 0.122, 0.165), "hi": 1.15,
		"mc": Color(0.663, 0.753, 0.965), "mi": 1.55, "mp": Vector3(14, 44, -34),
		"fc": Color(0.290, 0.373, 0.588), "fi": 0.30, "sky": Color(0.012, 0.022, 0.045)},
	"frost": {"am": 0.45, "hs": Color(0.525, 0.659, 0.878), "hg": Color(0.196, 0.235, 0.314), "hi": 1.10,
		"mc": Color(0.776, 0.863, 1.0), "mi": 1.38, "mp": Vector3(16, 42, -34),
		"fc": Color(0.373, 0.498, 0.706), "fi": 0.28, "sky": Color(0.030, 0.050, 0.085)},
	"fen": {"am": 0.70, "hs": Color(0.310, 0.580, 0.510), "hg": Color(0.102, 0.133, 0.094), "hi": 1.05,
		"mc": Color(0.651, 0.902, 0.769), "mi": 1.30, "mp": Vector3(10, 46, -32),
		"fc": Color(0.184, 0.435, 0.400), "fi": 0.30, "sky": Color(0.018, 0.050, 0.036), "wm": 1.5},
	"ember": {"am": 0.45, "hs": Color(0.361, 0.329, 0.439), "hg": Color(0.173, 0.078, 0.055), "hi": 1.18,
		"mc": Color(0.753, 0.690, 0.816), "mi": 1.32, "mp": Vector3(18, 40, -32),
		"fc": Color(0.816, 0.290, 0.125), "fi": 0.20, "sky": Color(0.020, 0.006, 0.002), "wm": 2.2},
	"dunes": {"am": 0.62, "hs": Color(0.416, 0.435, 0.753), "hg": Color(0.235, 0.188, 0.251), "hi": 1.10,
		"mc": Color(0.839, 0.784, 1.0), "mi": 1.50, "mp": Vector3(26, 24, -36),
		"fc": Color(0.184, 0.561, 0.604), "fi": 0.34, "sky": Color(0.030, 0.030, 0.060)},
}

## Measured sky gradient of the target frames (`docs/metrics/sky_grad.json`):
## the reference's void is `uSky` + fog + mist, so the rendered sky brightens
## toward the horizon.  We reproduce it with a procedural sky + fog.
const SKY_GRAD := {
	"ashen": {"top": Color(0.093, 0.122, 0.164), "hor": Color(0.163, 0.174, 0.254)},
	"frost": {"top": Color(0.108, 0.132, 0.183), "hor": Color(0.179, 0.210, 0.300)},
	"fen": {"top": Color(0.089, 0.133, 0.124), "hor": Color(0.135, 0.202, 0.154)},
	"ember": {"top": Color(0.134, 0.101, 0.108), "hor": Color(0.164, 0.122, 0.127)},
	"dunes": {"top": Color(0.110, 0.107, 0.164), "hor": Color(0.295, 0.205, 0.253)},
}

static func sky_for(key: String) -> Dictionary:
	return SKY_GRAD.get(key, SKY_GRAD["ashen"])

## Water uniforms per biome (src/29-biome.js:10-50: wat, watA, watB).
## The reference has no volumetric sky mesh: its void is the shader's `uSky`
## constant lifted by fog + mist + the up-pass grade, so the *rendered* corner is
## much brighter than `LIGHTS[*].sky`.  Measured from the target frames'
## background corner (docs/metrics/sky_bg.json); a fitted constant, not ported.
## NOT USED (E34): filling the void with the measured corner colour buys SSIM
## (+0.015) but costs PSNR/MAE/dE00, because the reference sky is a *gradient*
## (fog + mist + up-pass), not a flat colour.  Kept for the L4 sky-gradient work.
const BG_MEASURED := [
	Color(0.1043, 0.1288, 0.1767),
	Color(0.1177, 0.1474, 0.1973),
	Color(0.0954, 0.1464, 0.1302),
	Color(0.1449, 0.1091, 0.1153),
	Color(0.1222, 0.1137, 0.1784),
]

const WATER := {
	"ashen": {"wat": Vector4(0.0, 1.0, 1.0, 0.0), "a": Vector3(0.012, 0.02, 0.03), "b": Vector3(0.3, 0.4, 0.5)},
	"frost": {"wat": Vector4(1.0, 0.0, 0.3, 0.35), "a": Vector3(0.03, 0.075, 0.12), "b": Vector3(0.4, 0.48, 0.58)},
	"fen": {"wat": Vector4(3.0, 0.3, 0.55, 0.0), "a": Vector3(0.012, 0.026, 0.012), "b": Vector3(0.1, 0.2, 0.045)},
	"ember": {"wat": Vector4(2.0, 1.0, 1.5, 0.5), "a": Vector3(0.22, 0.02, 0.0), "b": Vector3(0.03, 0.026, 0.03)},
	"dunes": {"wat": Vector4(0.0, 1.0, 1.0, 0.0), "a": Vector3(0.02, 0.03, 0.045), "b": Vector3(0.3, 0.4, 0.5)},
}

static func water_for(key: String) -> Dictionary:
	return WATER.get(key, WATER["ashen"])

## per-biome ambient warmth (E53): the global 1.2 was a fudge; lava biomes need
## a warm ambient, snow/wet ones get measurably worse when pushed warm.
static func warm_for(key: String) -> float:
	return float(lights_for(key).get("wm", 1.2))

static func lights_for(key: String) -> Dictionary:
	return LIGHTS.get(key, LIGHTS["ashen"])

static func build(root: Node3D, f: CxField) -> Dictionary:
	var key := String(f.bio.get("key", "ashen"))
	var L := lights_for(key)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = L["sky"]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = L["hs"]
	env.ambient_light_energy = float(L["hi"]) * float(L.get("am", 0.62))
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.0
	env.ssao_enabled = ssao_on
	env.ssao_radius = ssao_radius
	env.ssao_intensity = ssao_intensity
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	last_env = env
	root.add_child(we)

	var moon := DirectionalLight3D.new()
	moon.light_color = L["mc"]
	moon.light_energy = float(L["mi"]) * hi_mul
	last_moon_energy = moon.light_energy
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.directional_shadow_max_distance = shadow_max_dist
	moon.shadow_bias = 0.03 * shadow_bias_mul
	moon.shadow_blur = shadow_blur
	moon.shadow_normal_bias = 1.2 * shadow_nb_mul
	var mp: Vector3 = L["mp"]
	root.add_child(moon)
	moon.look_at_from_position(mp, Vector3.ZERO, Vector3.UP)

	var fill := DirectionalLight3D.new()
	fill.light_color = L["fc"]
	fill.light_energy = float(L["fi"]) * fill_mul
	fill.shadow_enabled = false
	if OS.has_environment("WD_FILLDBG"):
		print("FILLDBG energy=", fill.light_energy, " dir=", -fill.global_transform.basis.z, " parent=", root.name)
	root.add_child(fill)
	# Node3D.look_at_* works on the GLOBAL transform, so it must run after the
	# node is in the tree; doing it before silently leaves the default -Z aim
	# (this was the reason fill/direct light looked inert, E50).
	fill.look_at_from_position(Vector3(-mp.z, mp.y * 0.6, mp.x), Vector3.ZERO, Vector3.UP)
	return {"env": env, "moon": moon, "fill": fill, "hemi": L["hs"], "sky": L["sky"]}

## Warm point lights standing in for the reference's `B.fires` entries; the
## ember bowl and the two gate sconces are the only warm sources at night.
## Multiplier on the fire point lights; 1.0 is the ported value.  Used by the
## benchmark tool to isolate how much of the ember over-exposure is light.
## E78: global scale on ALL direct lights (moon, fill, env point lights, fire
## lights).  The reference is an ambient-dominated night scene; at 1.0 the
## direct term is ~2x too strong (proved by sweeping 0.0..1.4 on five biomes).
static var hi_mul := 0.3
static var fire_mul := 1.0
## E82: shadow penumbra test knob.
static var shadow_blur := 1.0
## E81: per-biome multiplier on the fire/sconce point lights.  Measured: frost
## wants ~7x (its gate braziers are the brightest thing in the reference's keep
## area), while ashen/fen/dunes are best at 1.0 (more light over-brightens the
## lit faces and costs PSNR).
static var fire_by_key := {"frost": 8.4, "dunes": 3.2}   # E123/E124: frost 7.0 saturated the keep (2.36% vs ref 1.72%); dunes needed 3.2 (0.89% vs ref 1.62%)


static func fire_for(key: String) -> float:
	return float(fire_by_key.get(key, 1.0))

## The reference's beacon is a 1500-intensity point light with an 80-unit range
## (src/40-fx.js:8 LT.beaconBase = 1500, :13 PointLight(0xff8a3a, 0, 80, 2)).
## Godot energy is intensity/4pi for an OmniLight3D, so 1500 -> ~119.
static var beacon_energy := 525.0   # E133: beaconBase 1500 x (.35+.65*lvl) with lvl=0 -> 525 (src/40-fx.js:45)
## E102: reach/falloff of the beacon light (see E94 for why 80/2.0 was dead).
## E105: water self-glow is a per-biome property.  ashen's ponds are lit by the
## nearby beacon in the reference (its water reads ~2x brighter than ours), while
## ember's "water" is lava and already carries its own heat term.
static var ssao_on := false
static var ssao_radius := 1.35
static var ssao_intensity := 0.5
static var water_glow_by_key := {"ashen": 1.0, "frost": 0.0, "fen": 0.0, "ember": 0.0, "dunes": 1.0}

static func water_glow_for(key: String) -> float:
	return float(water_glow_by_key.get(key, 1.0))

static var beacon_range := 80.0
static var beacon_atten := 3.5   # E136: Godot omni_attenuation is not three's decay (measured k=1.45 at 2.0); 3.5 approximates decay 2
static var fill_mul := 1.0

static func beacon_light(root: Node3D, f: CxField, mul := 1.0, bshadow := false) -> OmniLight3D:
	if f.beacon == Vector3.ZERO:
		return null
	var l := OmniLight3D.new()
	l.position = f.beacon
	l.light_color = Color(1.0, 0.541, 0.227)
	# E178: the reference scales the beacon by the biome's own `beacon` field
	# (src/62-game.js:197 `LT.beaconMul = damp(..., B.bio.beacon || 1, 2, dt)`).
	var bk: float = float(f.bio.get("beacon", 1.0))
	l.light_energy = beacon_energy * mul * bk
	# E102: the 80-range / 2.0-attenuation pair killed the light entirely (E94);
	# a physically sane falloff at the same energy actually reaches the yard.
	l.omni_range = beacon_range
	l.omni_attenuation = beacon_atten
	l.shadow_enabled = bshadow
	root.add_child(l)
	return l

static func fires(root: Node3D, f: CxField) -> void:
	var bio_key: String = String(f.bio.get("key", ""))
	for pv in f.fires:
		var v: Vector4 = pv
		var l := OmniLight3D.new()
		l.position = Vector3(v.x, v.y, v.z)
		l.light_color = Color(1.0, 0.46, 0.16)
		l.light_energy = (1.5 + v.w * 1.4) * fire_mul * fire_for(String(bio_key))
		l.omni_range = 4.5 + v.w * 3.2
		l.omni_attenuation = 1.6
		l.shadow_enabled = false
		root.add_child(l)


## Biome haze lights (`B.env`): frost pond, fen shroom clusters, ember lava wash.
## `mul` maps three's PointLight intensity onto Godot's energy; swept in E39.
static func env_glows(root: Node3D, f: CxField, mul := 0.06) -> void:
	for e in f.env_lights:
		var l := OmniLight3D.new()
		l.position = Vector3(float(e["x"]), float(e["y"]), float(e["z"]))
		l.light_color = e["c"]
		l.light_energy = float(e["i"]) * mul
		l.omni_range = float(e["d"])
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		root.add_child(l)


static var shadow_max_dist := 90.0   # E147 probes
static var shadow_bias_mul := 1.0
static var shadow_nb_mul := 1.0
static var last_moon_energy := -1.0
static var last_env: Environment = null
static func moon_energy() -> float:
	return last_moon_energy

## E116: the benchmark camera lives in exactly one place; both tools call this,
## because a duplicated copy in a probe silently disagreed by ~4 world units.
static func cam_place(cam: Camera3D, cam_y: float) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 27.0
	cam.near = 1.0
	cam.far = 210.0
	var yaw := deg_to_rad(45.0)
	var elev := deg_to_rad(38.0)
	var dir := Vector3(cos(elev) * sin(yaw), sin(elev), cos(elev) * cos(yaw))
	cam.position = Vector3(0.0, cam_y + 1.275, 0.0) + dir * 90.0
	cam.rotation_degrees = Vector3(-38.0, 45.0, 0.0)

## Reference mist/atmosphere (`src/20-post.js:70-103`): `uMist`/`uMistAmb` per biome
## live in `src/29-biome.js:8/21/34/47/60`.  The mist layer is evaluated inside
## `CxPost`'s grade pass (it has the depth texture and the internal resolution),
## so this function only builds the uniform payload.
static var mist_gain := 0.0
static var mist_depth_flip := 0.0
static var mist_by_key := {
	"ashen": [Vector4(-0.3, 0.42, 0.75, 0.1), Vector3(0.05, 0.08, 0.14)],
	"frost": [Vector4(-0.3, 0.5, 0.7, 0.12), Vector3(0.1, 0.14, 0.21)],
	"fen": [Vector4(-0.1, 0.62, 1.1, 0.12), Vector3(0.035, 0.1, 0.075)],
	"ember": [Vector4(-0.3, 0.5, 0.9, 0.1), Vector3(0.09, 0.05, 0.05)],
	"dunes": [Vector4(-0.3, 0.4, 0.5, 0.1), Vector3(0.07, 0.07, 0.13)],
}

static func mist_for(key: String) -> Array:
	return mist_by_key.get(key, mist_by_key["ashen"])

## Payload for `CxPost`: biome mist params + the light sources the reference
## folds into `Σ lightCol/(d²+2)` (`src/40-fx.js:102`).
static func mist_payload(f: CxField, cam: Camera3D, right: Vector3, up: Vector3, fwd: Vector3) -> Dictionary:
	var key := String(f.bio.get("key", "ashen"))
	var mp: Array = mist_for(key)
	var lights: Array = []
	if f.beacon != null:
		lights.append(Vector4(f.beacon.x, f.beacon.y, f.beacon.z, beacon_energy * float(f.bio.get("beacon", 1.0))))
	for v in f.fires:
		lights.append(Vector4(v.x, v.y, v.z, 1.5 + v.w * 1.4))
	return {
		"mist": mp[0], "mamb": mp[1],
		"wind": float(f.bio.get("wind", 1.0)),
		"cam_pos": cam.position, "right": right, "up": up, "fwd": fwd,
		"ortho": Vector3(cam.size, float(cam.get_viewport().size.x) / float(cam.get_viewport().size.y), 0.0),
		"near_far": Vector2(cam.near, cam.far),
		"lights": lights,
	}

## ---- L4 mist, spatial implementation -------------------------------------
## `hint_depth_texture` is rejected in canvas_item shaders (measured), so the
## mist layer runs as a camera-attached quad with the scene depth buffer:
##   DEPTH_TEXTURE + INV_PROJECTION_MATRIX -> view pos -> INV_VIEW_MATRIX -> world
## The formula is the reference's `atmo` pass (`src/20-post.js:70-103`).
const MIST_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, skip_vertex_transform;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float u_gain = 1.0;
uniform vec4 u_mist = vec4(-0.3, 0.42, 0.75, 0.1);
uniform vec3 u_mamb = vec3(0.05, 0.08, 0.14);
uniform float u_wind = 1.0;
uniform int u_nlights = 0;
uniform vec4 u_light[8];
uniform float u_dbg = 0.0;
uniform vec3 u_ortho = vec3(27.0, 1.7777778, 0.0);
uniform vec2 u_near_far = vec2(1.0, 210.0);
uniform float u_flip = 0.0;
uniform float u_ground_y = 0.4;
uniform vec3 u_cam_pos = vec3(0.0);
uniform vec3 u_cam_right = vec3(1.0, 0.0, 0.0);
uniform vec3 u_cam_up = vec3(0.0, 1.0, 0.0);
uniform vec3 u_cam_fwd = vec3(0.0, 0.0, -1.0);

// Exact port of the reference's `h2`/`vnoise` (`src/00-util.js:28-36`):
// 32-bit wrapping integer hash, so the mist noise field is the same field the
// reference samples (previously a home-made sin hash with a different spectrum).
uint h2i(ivec2 p, int s) {
	uint h = uint(p.x) * 0x27d4eb2dU ^ uint(p.y) * 0x165667b1U ^ uint(s) * 0x9e3779b1U;
	h = (h ^ (h >> 15U)) * 0x85ebca6bU;
	h = (h ^ (h >> 13U)) * 0xc2b2ae35U;
	return h ^ (h >> 16U);
}

float h2f(ivec2 p, int s) {
	return float(h2i(p, s)) / 4294967296.0;
}

float vnoise2(vec2 xy, int s) {
	vec2 fl = floor(xy);
	vec2 fr = xy - fl;
	ivec2 i = ivec2(fl);
	vec2 w = fr * fr * (3.0 - 2.0 * fr);
	float a = h2f(i, s);
	float b = h2f(i + ivec2(1, 0), s);
	float c = h2f(i + ivec2(0, 1), s);
	float d = h2f(i + ivec2(1, 1), s);
	return a + (b - a) * w.x + (c - a) * w.y + (a - b - c + d) * w.x * w.y;
}

void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	UV = UV;
}

void fragment() {
	if (u_gain <= 0.0) { discard; }
	// DEPTH_TEXTURE reads a constant 1.0 for this quad (measured, E203), so the
	// view ray is intersected with the board plane instead: exact for the flat
	// terrain the mist hugs, and independent of the depth-buffer binding.
	vec3 cpos = u_cam_pos;
	vec3 rgt = u_cam_right;
	vec3 upv = u_cam_up;
	vec3 fwd = u_cam_fwd;
	vec3 o = cpos + rgt * ((SCREEN_UV.x * 2.0 - 1.0) * u_ortho.x * u_ortho.y * 0.5)
	               + upv * ((SCREEN_UV.y * 2.0 - 1.0) * u_ortho.x * 0.5);
	float t = (u_ground_y - o.y) / max(fwd.y, 1e-4);
	vec3 P = o + fwd * clamp(t, 0.0, 600.0);
	float n1 = vnoise2(P.xz * 0.16 + vec2(u_wind), 0);
	float n2 = vnoise2(P.xz * 0.47 - vec2(u_wind * 1.7), 0);
	float n = n1 * 0.65 + n2 * 0.35;
	float tau = min(u_mist.z * exp(-(max(P.y, -1.0) - u_mist.x) / u_mist.y), 1.25);
	tau *= smoothstep(0.34, 0.86, n) * smoothstep(-2.4, -1.1, P.y) * smoothstep(1.6, 0.4, P.y) * u_gain;
	float f = 1.0 - exp(-tau);
	vec3 L = u_mamb;
	for (int i = 0; i < 8; i++) {
		if (i >= u_nlights) { break; }
		vec3 dv = P - u_light[i].xyz;
		L += u_light[i].w / (dot(dv, dv) + 2.0);
	}
	if (u_dbg > 3.5) {
		float n1d = vnoise2(P.xz * 0.16 + vec2(u_wind), 0);
		float n2d = vnoise2(P.xz * 0.47 - vec2(u_wind * 1.7), 0);
		float nd = n1d * 0.65 + n2d * 0.35;
		ALBEDO = vec3(nd, clamp(tau * 4.0, 0.0, 1.0), clamp(f * 8.0, 0.0, 1.0));
		ALPHA = 1.0;
	} else if (u_dbg > 1.5) {
		ALBEDO = vec3(0.0, clamp(P.y * 0.25 + 0.5, 0.0, 1.0), clamp(f * 4.0, 0.0, 1.0));
		ALPHA = 1.0;
	} else if (u_dbg > 0.5) {
		ALBEDO = vec3(1.0, 0.0, 1.0);
		ALPHA = 1.0;
	} else {
		ALBEDO = L * u_mist.w;
		ALPHA = clamp(f, 0.0, 1.0);
	}
}
"""

## Camera-attached full-screen quad carrying the mist layer.
static func mist(host: Node3D, f: CxField, cam: Camera3D, gain: float) -> MeshInstance3D:
	if gain <= 0.0 or cam == null:
		return null
	var vp_size: Vector2 = Vector2(cam.get_viewport().size) if cam.get_viewport() != null else Vector2(640, 360)
	var aspect: float = vp_size.x / maxf(vp_size.y, 1.0)
	var q := QuadMesh.new()
	q.size = Vector2(cam.size * aspect * 2.0, cam.size * 2.0)
	var mi := MeshInstance3D.new()
	mi.name = "Mist"
	mi.mesh = q
	mi.position = Vector3(0.0, 0.0, -2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4096.0
	var sh := Shader.new()
	sh.code = MIST_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	var mp: Array = mist_for(String(f.bio.get("key", "ashen")))
	m.set_shader_parameter("u_gain", gain)
	m.set_shader_parameter("u_mist", mp[0])
	m.set_shader_parameter("u_mamb", mp[1])
	m.set_shader_parameter("u_wind", float(f.bio.get("wind", 1.0)))
	m.set_shader_parameter("u_ortho", Vector3(cam.size, aspect, 0.0))
	m.set_shader_parameter("u_near_far", Vector2(cam.near, cam.far))
	m.set_shader_parameter("u_flip", mist_depth_flip)
	# camera basis from GDScript (the same values the FX billboards use) instead of
	# deriving it from INV_VIEW_MATRIX inside a skip_vertex_transform shader.
	var gb: Basis = cam.global_transform.basis
	m.set_shader_parameter("u_cam_pos", cam.global_position)
	m.set_shader_parameter("u_cam_right", gb.x)
	m.set_shader_parameter("u_cam_up", gb.y)
	m.set_shader_parameter("u_cam_fwd", -gb.z)
	var lights: Array = []
	if f.beacon != null:
		lights.append(Vector4(f.beacon.x, f.beacon.y, f.beacon.z, beacon_energy * float(f.bio.get("beacon", 1.0))))
	for v in f.fires:
		lights.append(Vector4(v.x, v.y, v.z, 1.5 + v.w * 1.4))
	m.set_shader_parameter("u_nlights", mini(lights.size(), 8))
	var arr: Array = []
	for i in 8:
		arr.append(lights[i] if i < lights.size() else Vector4(0, 0, 0, 0))
	m.set_shader_parameter("u_light", arr)
	mi.material_override = m
	cam.add_child(mi)
	return mi

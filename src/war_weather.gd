class_name CxWeather
extends RefCounted
## Port of the reference snow/ash/dust layer (E66): `~/AIProjects/WarDefender/src/41-weather.js`.
##
## The reference draws ONE instanced mesh of N = 2600 quads. Each instance draws a
## random seed in [0,1); `wx.n = [nA, nB]` are FRACTIONS of the 2600: instances with
## seed <= nA+nB are visible, and those with seed <= nB belong to "kind B". Position
## is `(seed.x*48, seed.y*span, seed.z*48) + vel*time`, wrapped into a 48x48xspan box,
## the quad is stretched along the projected velocity, and alpha fades at |x|>21,
## below yA.x and above yA.y-1.2.
## global on/off switch for probes (E66)
static var enabled := false  # E66/E68: keep out of the PSNR baseline; validate with tools/weather_stats.py
static var debug_big := false  # set by --wxbig; see E67
static var debug_mode := false
const N := 2600
const BOX := 48.0

static func _wx(key: String) -> Dictionary:
	var out := {}
	match key:
		"frost":
			out = {"n": Vector2(0.68, 0.16), "velA": Vector3(0.55, -1.5, 0.3), "swayA": Vector2(0.28, 1.1),
				"sizeA": Vector2(0.055, 0.1), "colA": Color(1.0, 1.05, 1.15, 1.0), "alA": Vector3(0.95, 0.0, 0.12),
				"yA": Vector2(-3.0, 15.0), "velB": Vector3(2.6, -1.1, 1.3), "swayB": Vector2(0.5, 1.6),
				"sizeB": Vector2(0.035, 0.06), "colB": Color(0.95, 1.0, 1.1, 1.0), "alB": Vector3(0.6, 0.0, 0.5),
				"yB": Vector2(-2.0, 9.0)}
		"ashen":
			out = {"n": Vector2(0.05, 0.0), "velA": Vector3(0.35, -0.12, 0.18), "swayA": Vector2(0.5, 0.5),
				"sizeA": Vector2(0.03, 0.055), "colA": Color(0.75, 0.8, 0.95, 1.0), "alA": Vector3(0.5, 0.0, 0.0),
				"yA": Vector2(-1.0, 9.0), "velB": Vector3.ZERO, "swayB": Vector2.ZERO,
				"sizeB": Vector2(0.05, 0.05), "colB": Color.WHITE, "alB": Vector3(0.0, 0.0, 0.0),
				"yB": Vector2(0.0, 1.0)}
		"fen":
			out = {"n": Vector2(0.045, 0.09), "velA": Vector3(0.12, 0.02, 0.08), "swayA": Vector2(1.3, 0.45),
				"sizeA": Vector2(0.05, 0.085), "colA": Color(1.3, 1.9, 0.4, 0.0), "alA": Vector3(1.0, 1.3, 0.0),
				"yA": Vector2(0.3, 3.4), "velB": Vector3(0.2, -0.07, 0.12), "swayB": Vector2(0.6, 0.4),
				"sizeB": Vector2(0.03, 0.05), "colB": Color(0.7, 0.95, 0.7, 1.0), "alB": Vector3(0.5, 0.0, 0.0),
				"yB": Vector2(-1.0, 7.0)}
		"ember":
			out = {"n": Vector2(0.26, 0.12), "velA": Vector3(0.3, -0.42, 0.16), "swayA": Vector2(0.5, 0.7),
				"sizeA": Vector2(0.035, 0.07), "colA": Color(0.3, 0.28, 0.3, 1.0), "alA": Vector3(0.85, 0.0, 0.0),
				"yA": Vector2(-3.0, 14.0), "velB": Vector3(0.2, 0.85, 0.12), "swayB": Vector2(0.7, 0.9),
				"sizeB": Vector2(0.03, 0.05), "colB": Color(2.6, 0.9, 0.14, 0.0), "alB": Vector3(1.0, 2.2, 0.3),
				"yB": Vector2(-2.0, 10.0)}
		"dunes":
			out = {"n": Vector2(0.1, 0.22), "velA": Vector3(0.5, -0.05, 0.25), "swayA": Vector2(0.6, 0.5),
				"sizeA": Vector2(0.03, 0.05), "colA": Color(0.95, 0.78, 0.6, 1.0), "alA": Vector3(0.5, 0.0, 0.0),
				"yA": Vector2(-1.0, 8.0), "velB": Vector3(4.2, -0.1, 1.9), "swayB": Vector2(0.25, 1.2),
				"sizeB": Vector2(0.025, 0.045), "colB": Color(0.9, 0.72, 0.55, 1.0), "alB": Vector3(0.42, 0.0, 0.9),
				"yB": Vector2(-0.5, 4.5)}
	if out.is_empty():
		out = {"n": Vector2(0.0, 0.0), "velA": Vector3.ZERO, "swayA": Vector2(0.5, 0.5), "sizeA": Vector2(0.04, 0.04),
			"colA": Color.WHITE, "alA": Vector3.ZERO, "yA": Vector2(0.0, 1.0), "velB": Vector3.ZERO,
			"swayB": Vector2(0.5, 0.5), "sizeB": Vector2(0.04, 0.04), "colB": Color.WHITE, "alB": Vector3.ZERO, "yB": Vector2(0.0, 1.0)}
	return out

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;

uniform float u_time = 0.0;
uniform sampler2D u_seed : filter_nearest, repeat_disable;
uniform float u_debug = 0.0;
uniform vec2 u_n = vec2(0.0, 0.0);
uniform vec3 u_vel_a = vec3(0.0);
uniform vec3 u_vel_b = vec3(0.0);
uniform vec2 u_sway_a = vec2(0.5);
uniform vec2 u_sway_b = vec2(0.5);
uniform vec2 u_size_a = vec2(0.05);
uniform vec2 u_size_b = vec2(0.05);
uniform vec4 u_col_a = vec4(1.0);
uniform vec4 u_col_b = vec4(1.0);
uniform vec3 u_al_a = vec3(1.0, 0.0, 0.0);
uniform vec3 u_al_b = vec3(0.0);
uniform vec2 u_ya = vec2(-2.0, 10.0);
uniform vec2 u_yb = vec2(-2.0, 10.0);

varying vec4 v_col;
varying vec2 v_uv;
varying float v_add;

void vertex() {
	v_uv = UV;
	v_col = COLOR;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	// GLSL leaves reversed smoothstep edges undefined, so write 1 - step(lo, hi, x).
	float a = (1.0 - smoothstep(0.25, 1.0, length(v_uv))) * v_col.a;
	// `unshaded` ignores EMISSION, so the light has to come through ALBEDO.
	ALBEDO = v_col.rgb * a * 1.6;
}
"""

static func build(parent: Node3D, key: String, time := 0.0) -> MeshInstance3D:
	## Frozen-frame build: each particle's t=0 position, size and colour are baked
	## into the mesh here (no instance data, no vertex math). `MultiMesh` instance
	## custom data and `CUSTOM0` both read back as zero in this project (E67), so the
	## only reliable path is to compute on the CPU -- which is also exactly what a
	## frozen comparison needs.
	var w := _wx(key)
	var rng := CxRng.new(4242)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var cam_right := Vector3(0.7071, 0.0, -0.7071)
	var cam_up := Vector3(-0.3722, 0.9282, -0.3722)
	for i in N:
		var sx := rng.next()
		var sy := rng.next()
		var sz := rng.next()
		var sw := (float(i) + 0.5) / float(N)
		var is_b := 1.0 if sw <= float(w["n"].y) else 0.0
		var show := 1.0 if sw <= float(w["n"].x) + float(w["n"].y) else 0.0
		if show < 0.5:
			continue
		var vel: Vector3 = w["velA"] if is_b > 0.5 else w["velB"]
		var al: Vector3 = w["alA"] if is_b > 0.5 else w["alB"]
		var sway: Vector2 = w["swayA"] if is_b > 0.5 else w["swayB"]
		var sz2: Vector2 = w["sizeA"] if is_b > 0.5 else w["sizeB"]
		var yr: Vector2 = w["yA"] if is_b > 0.5 else w["yB"]
		var cp: Color = w["colA"] if is_b > 0.5 else w["colB"]
		var r1 := fposmod(sw * 91.7 + sx * 3.1, 1.0)
		var r2 := fposmod(sw * 357.3 + sz * 5.7, 1.0)
		var span := maxf(yr.y - yr.x, 0.01)
		var p := Vector3(sx * 48.0, sy * span, sz * 48.0) + vel * time * (0.65 + 0.7 * r1)
		p.x += sin(time * sway.y * (0.6 + r2) + sy * 40.0) * sway.x
		p.z += cos(time * sway.y * (0.5 + r1) + sx * 40.0) * sway.x
		p.y += sin(time * sway.y * 0.7 + r1 * 30.0) * sway.x * 0.3
		p.x = fposmod(p.x + 24.0, 48.0) - 24.0
		p.z = fposmod(p.z + 24.0, 48.0) - 24.0
		p.y = fposmod(p.y - yr.x, span) + yr.x
		var size: float = lerpf(sz2.x, sz2.y, r2)
		var vv := vel
		var vl := Vector2(vv.x, vv.y).length()
		var dir := Vector2(0.0, 1.0) if vl < 0.0001 else Vector2(vv.x, vv.y) / vl
		var perp := Vector2(-dir.y, dir.x)
		var tw := 1.0
		if al.y > 0.0:
			tw = pow(maxf(0.0, sin(time * al.y * (0.5 + r1) + r2 * 60.0)), 4.0)
		# NB: GDScript smoothstep() returns 0 when from > to, so reversed edges must be
		# written as 1 - smoothstep(lo, hi, x) (GLSL leaves that case undefined).
		var ef: float = (1.0 - smoothstep(21.0, 24.0, maxf(absf(p.x), absf(p.z)))) * smoothstep(yr.x, yr.x + 0.5, p.y) * (1.0 - smoothstep(yr.y - 1.2, yr.y, p.y))
		var a := al.x * tw * ef
		if a <= 0.001:
			continue
		var col := Color(cp.r * lerpf(1.0, 0.35, cp.a), cp.g * lerpf(1.0, 0.40, cp.a), cp.b * lerpf(1.0, 0.50, cp.a), clampf(a, 0.0, 1.0))
		var right := (cam_right * perp.x + cam_up * dir.x * 0.0)
		var rvec := cam_right * perp.x + cam_up * dir.x
		var uvec := cam_right * perp.y + cam_up * dir.y
		rvec = rvec.normalized() if rvec.length() > 1e-4 else cam_right
		uvec = uvec.normalized() if uvec.length() > 1e-4 else cam_up
		var o := verts.size()
		var szr := size * (1.0 + al.z * vl)
		var szu := size
		verts.append(p - rvec * szr - uvec * szu)
		verts.append(p + rvec * szr - uvec * szu)
		verts.append(p + rvec * szr + uvec * szu)
		verts.append(p - rvec * szr + uvec * szu)
		uvs.append(Vector2(0, 0))
		uvs.append(Vector2(1, 0))
		uvs.append(Vector2(1, 1))
		uvs.append(Vector2(0, 1))
		for k in 4:
			cols.append(col)
		idx.append(o)
		idx.append(o + 1)
		idx.append(o + 2)
		idx.append(o)
		idx.append(o + 2)
		idx.append(o + 3)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Weather"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1000.0
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("u_emis", 1.6)
	mi.material_override = m
	parent.add_child(mi)
	return mi

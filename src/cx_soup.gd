extends RefCounted
## ArrayMesh counterpart of the reference `class Soup` (src/10-gfx.js:252).
##
## The reference keeps five flat arrays and appends three vertices per triangle:
##   P  position   (x,y,z per vertex)
##   N  normal
##   K  vertex colour (linear-ish 0..1, sRGB-encoded by the material)
##   U  uv
##   S  per-vertex params: [surfaceLayer, roughness, sway, emissive]
##
## `aSurf` in the reference is that per-vertex param quad; the Godot side stores it
## in two custom arrays (ARRAY_CUSTOM0 = sway+emis, ARRAY_CUSTOM1 = layer+rough) so
## the lit material can read it without a huge vertex format.
class_name CxSoup

var pos := PackedFloat32Array()
var nrm := PackedFloat32Array()
var col := PackedFloat32Array()
var uv := PackedFloat32Array()
var par := PackedFloat32Array()      # 4 floats per vertex: layer, rough, sway, emis
var warm := PackedFloat32Array()     # 4 floats per vertex: warm self-illum rgb*intensity (E60)

# reference: `let soupRng = makeRng(777)` — module level, shared by every Soup.add()
# call, so the jitter/uv sequence depends on how many soups were filled before.
static var soup_rng: CxRng = null


static func reset_jitter(seed_value: int = 777) -> void:
	soup_rng = CxRng.new(seed_value)


static func jitter_rng() -> CxRng:
	if soup_rng == null:
		soup_rng = CxRng.new(777)
	return soup_rng


func verts() -> int:
	return pos.size() / 3


func clear() -> void:
	pos.clear(); nrm.clear(); col.clear(); uv.clear(); par.clear()
	return


func _v(x: float, y: float, z: float, nx: float, ny: float, nz: float,
		cr: float, cg: float, cb: float, u: float, w: float,
		layer: int, rough: float, sway: float, emis: float) -> void:
	pos.append(x); pos.append(y); pos.append(z)
	nrm.append(nx); nrm.append(ny); nrm.append(nz)
	col.append(cr); col.append(cg); col.append(cb)
	uv.append(u); uv.append(w)
	par.append(float(layer)); par.append(rough); par.append(sway); par.append(emis)
	warm.append(0.0); warm.append(0.0); warm.append(0.0); warm.append(0.0)


## Raw triangle with an explicit colour (reference `Soup.tri`).
func v(x: float, y: float, z: float, nx: float, ny: float, nz: float,
		cr: float, cg: float, cb: float, u: float, vv: float,
		layer: int, rough: float, sway: float, emis: float) -> void:
	# public form of _v: the reference's ribbon() writes raw vertices through it
	_v(x, y, z, nx, ny, nz, cr, cg, cb, u, vv, layer, rough, sway, emis)


func tri_n(a: Vector3, b: Vector3, c: Vector3, nrm: Vector3, color: Color, layer: int, rough: float,
		sway: float = 0.0, emis: float = 0.0, uvs: float = 0.25) -> void:
	# E151: terrain feeds an analytic normal (from the height field) instead of the
	# triangle normal, so a flat plateau can never be shaded as a 72-degree slope.
	var n := nrm.normalized()
	if n.length_squared() < 0.5:
		return
	var ax := absf(n.x); var ay := absf(n.y); var az := absf(n.z)
	var mode := 0 if (ay >= ax and ay >= az) else (1 if ax >= az else 2)
	for p in [a, b, c]:
		var pv: Vector3 = p
		var u: float = pv.x if mode != 1 else pv.z
		var w: float = pv.z if mode == 0 else pv.y
		_v(pv.x, pv.y, pv.z, n.x, n.y, n.z, color.r, color.g, color.b, u * uvs, w * uvs, layer, rough, sway, emis)


func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3, color: Color, layer: int,
		rough: float, sway: float = 0.0, emis: float = 0.0, uvs: float = 0.25) -> void:
	tri_n(a, b, c, nrm, color, layer, rough, sway, emis, uvs)
	tri_n(a, c, d, nrm, color, layer, rough, sway, emis, uvs)


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, layer: int, rough: float,
		sway: float = 0.0, emis: float = 0.0, uvs: float = 0.25) -> void:
	var n := (b - a).cross(c - a)
	var len := n.length()
	if len < 1e-10:
		return
	n = n / len
	var ax := absf(n.x); var ay := absf(n.y); var az := absf(n.z)
	var mode := 0 if (ay >= ax and ay >= az) else (1 if ax >= az else 2)
	for p in [a, b, c]:
		var pv: Vector3 = p
		var u: float = pv.x if mode != 1 else pv.z
		var w: float = pv.z if mode == 0 else pv.y
		_v(pv.x, pv.y, pv.z, n.x, n.y, n.z, color.r, color.g, color.b,
			u * uvs, w * uvs, layer, rough, sway, emis)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, layer: int,
		rough: float, sway: float = 0.0, emis: float = 0.0, uvs: float = 0.25) -> void:
	tri(a, b, c, color, layer, rough, sway, emis, uvs)
	tri(a, c, d, color, layer, rough, sway, emis, uvs)


## Appends a base geometry (flat array of 9-float triangles) with the reference's
## transform / colour / grade pipeline. `o` keys mirror the JS option object:
##   s (float or Vector3) scale, q (Quaternion) | r (Vector3 euler) rotation,
##   p (Vector3) position, c (Color) colour, jit, l (layer), rough, sway, emis,
##   uvs, grad (Vector3 of a,b,top), cf (Callable(Vector3)->float),
##   deform (Callable(Vector3)->Vector3), swayf (Callable(Vector3)->float),
##   dbl (bool) double sided, smooth_n (bool)
func add(src: PackedFloat32Array, o: Dictionary) -> void:
	var sx := 1.0; var sy := 1.0; var sz := 1.0
	if o.has("s"):
		var s = o["s"]
		if s is float or s is int:
			sx = float(s); sy = float(s); sz = float(s)
		else:
			var sv: Vector3 = s
			sx = sv.x; sy = sv.y; sz = sv.z
	var q := Quaternion.IDENTITY
	if o.has("q"):
		q = o["q"]
	elif o.has("r"):
		var r: Vector3 = o["r"]
		# three: Euler(r0, r1, r2, 'XYZ'); Godot's Quaternion.from_euler is YXZ
		q = Basis.from_euler(r, EULER_ORDER_XYZ).get_rotation_quaternion()
	var p: Vector3 = o.get("p", Vector3.ZERO)
	var c: Color = o.get("c", Color.WHITE)
	var jit: float = float(o.get("jit", 0.07))
	var rng := jitter_rng()
	var k := 1.0 + (rng.next() * 2.0 - 1.0) * jit
	var cr := c.r * k
	var cg := c.g * k
	var cb := c.b * k
	var layer: int = int(o.get("l", 8))          # L_PLAIN
	var rough: float = float(o.get("rough", 0.92))
	var sway: float = float(o.get("sway", 0.0))
	var emis: float = float(o.get("emis", 0.0))
	var uvs: float = float(o.get("uvs", 0.25))
	var uo := floorf(rng.next() * 64.0) / 16.0
	var vo := floorf(rng.next() * 64.0) / 16.0
	var deform: Callable = o.get("deform", Callable())
	var grad = o.get("grad", null)
	var cf: Callable = o.get("cf", Callable())
	var swayf: Callable = o.get("swayf", Callable())
	var start := pos.size()
	var i := 0
	var n := src.size()
	while i < n:
		var v0 := Vector3(src[i], src[i + 1], src[i + 2])
		var v1 := Vector3(src[i + 3], src[i + 4], src[i + 5])
		var v2 := Vector3(src[i + 6], src[i + 7], src[i + 8])
		i += 9
		v0 = Vector3(v0.x * sx, v0.y * sy, v0.z * sz)
		v1 = Vector3(v1.x * sx, v1.y * sy, v1.z * sz)
		v2 = Vector3(v2.x * sx, v2.y * sy, v2.z * sz)
		if deform.is_valid():
			v0 = deform.call(v0); v1 = deform.call(v1); v2 = deform.call(v2)
		var fn := (v1 - v0).cross(v2 - v0)
		var flen := fn.length()
		if flen < 1e-12:
			continue
		fn = fn / flen
		var ax := absf(fn.x); var ay := absf(fn.y); var az := absf(fn.z)
		var mode := 0 if (ay >= ax and ay >= az) else (1 if ax >= az else 2)
		for v in [v0, v1, v2]:
			var vv0: Vector3 = v
			var u: float = vv0.x if mode != 1 else vv0.z
			var w: float = vv0.z if mode == 0 else vv0.y
			var g := 1.0
			if grad != null:
				var gv: Vector3 = grad
				g = lerpf(gv.z, 1.0, CxUtil.smooth(gv.x, gv.y, vv0.y))
			if cf.is_valid():
				g *= float(cf.call(vv0))
			var sway_here := sway
			if swayf.is_valid():
				sway_here = float(swayf.call(vv0))
			var nv: Vector3 = q * fn
			var vvv: Vector3 = q * vv0
			_v(vvv.x + p.x, vvv.y + p.y, vvv.z + p.z, nv.x, nv.y, nv.z,
				cr * g, cg * g, cb * g,
				u * uvs + uo, w * uvs + vo, layer, rough, sway_here, emis)
	if bool(o.get("dbl", false)):
		_double(start)


func _double(start_float_index: int) -> void:
	# reference `_double`: re-emit every triangle with reversed winding and flipped
	# normal, appending at the end of the arrays
	var start_vert := start_float_index / 3
	var end_vert := pos.size() / 3
	var i := start_vert
	while i < end_vert:
		for j in [0, 2, 1]:
			var vi: int = i + int(j)
			pos.append(pos[vi * 3]); pos.append(pos[vi * 3 + 1]); pos.append(pos[vi * 3 + 2])
			nrm.append(-nrm[vi * 3]); nrm.append(-nrm[vi * 3 + 1]); nrm.append(-nrm[vi * 3 + 2])
			col.append(col[vi * 3]); col.append(col[vi * 3 + 1]); col.append(col[vi * 3 + 2])
			uv.append(uv[vi * 2]); uv.append(uv[vi * 2 + 1])
			par.append(par[vi * 4]); par.append(par[vi * 4 + 1]); par.append(par[vi * 4 + 2]); par.append(par[vi * 4 + 3])
			warm.append(warm[vi * 4]); warm.append(warm[vi * 4 + 1]); warm.append(warm[vi * 4 + 2]); warm.append(warm[vi * 4 + 3])
		i += 3


## Reference `Soup.seg`: a tapered cylinder between two points.
func seg(a: Vector3, b: Vector3, r0: float, r1: float, color: Color, o: Dictionary = {}) -> void:
	var d := b - a
	var len := d.length()
	if len < 1e-5:
		return
	d = d / len
	var q := Quaternion(Vector3.UP, d)
	var n: int = int(o.get("n", 6))
	var rt := clampf(r1 / r0, 0.0, 2.5)
	rt = roundf(rt * 10.0) / 10.0
	var opt := o.duplicate()
	opt["q"] = q
	opt["s"] = Vector3(r0, len, r0)
	opt["p"] = (a + b) * 0.5
	opt["c"] = color
	add(CxGeoCache.cyl(n, rt), opt)


func box(w: float, h: float, d: float, x: float, y: float, z: float, color: Color, o: Dictionary = {}) -> void:
	var opt := o.duplicate()
	opt["s"] = Vector3(w, h, d)
	opt["p"] = Vector3(x, y, z)
	opt["c"] = color
	add(CxGeoCache.box(), opt)


func cyl(r: float, h: float, x: float, y: float, z: float, color: Color, o: Dictionary = {}) -> void:
	var opt := o.duplicate()
	var rz: float = float(o.get("rz", r))
	opt["s"] = Vector3(r, h, rz)
	opt["p"] = Vector3(x, y, z)
	opt["c"] = color
	add(CxGeoCache.cyl(int(o.get("n", 8)), float(o.get("rt", 1.0))), opt)


func cone(r: float, h: float, x: float, y: float, z: float, color: Color, o: Dictionary = {}) -> void:
	cyl(r, h, x, y, z, color, _with(o, {"rt": 0.0, "n": int(o.get("n", 6))}))


func ico(r: float, x: float, y: float, z: float, color: Color, o: Dictionary = {}) -> void:
	var opt := o.duplicate()
	if o.has("sc"):
		var sc: Vector3 = o["sc"]
		opt["s"] = Vector3(r * sc.x, r * sc.y, r * sc.z)
	else:
		opt["s"] = r
	opt["p"] = Vector3(x, y, z)
	opt["c"] = color
	add(CxGeoCache.ico(int(o.get("d", 1))), opt)


func sph(r: float, x: float, y: float, z: float, color: Color, o: Dictionary = {}) -> void:
	var opt := o.duplicate()
	if o.has("sc"):
		var sc: Vector3 = o["sc"]
		opt["s"] = Vector3(r * sc.x, r * sc.y, r * sc.z)
	else:
		opt["s"] = r
	opt["p"] = Vector3(x, y, z)
	opt["c"] = color
	add(CxGeoCache.sph(int(o.get("w", 8)), int(o.get("h", 6))), opt)


func rock(r: float, x: float, y: float, z: float, color: Color, o: Dictionary = {}) -> void:
	var rng := jitter_rng()
	var sd := rng.next() * 100.0
	var f := 1.5 / r
	var sq: float = float(o.get("sq", 0.75))
	var opt := o.duplicate()
	opt["deform"] = func(v: Vector3) -> Vector3:
		var k := 0.72 + 0.56 * CxUtil.vnoise(v.x * f + v.y * f * 0.7 + sd, v.z * f - v.y * f * 0.6 + sd, 7)
		v = v * k
		v.y *= sq
		return v
	if not o.has("l"):
		opt["l"] = 1                      # L_ROCK
	if not o.has("r"):
		# draw order matters: JS evaluates the array literal left to right
		var rx := rng.next() * 0.5
		var ry := rng.next() * TAU
		var rz := rng.next() * 0.5
		opt["r"] = Vector3(rx, ry, rz)
	opt["s"] = r
	opt["p"] = Vector3(x, y, z)
	opt["c"] = color
	add(CxGeoCache.ico(int(o.get("d", 1))), opt)


static func _with(o: Dictionary, extra: Dictionary) -> Dictionary:
	var out := o.duplicate()
	for k in extra:
		out[k] = extra[k]
	return out


## Reference `Soup.merge(o2, opt)` (src/10-gfx.js:328): append another soup's
## arrays, transformed by p/s/q, optionally tinted and darkened by an AO ramp
## `ao = [y0, y1, kFloor]` applied to the LOCAL y before transform.
func merge(o2: CxSoup, opt: Dictionary = {}) -> void:
	var p: Vector3 = opt.get("p", Vector3.ZERO)
	var sc: float = float(opt.get("s", 1.0))
	var q := Quaternion.IDENTITY
	if opt.has("q"):
		q = opt["q"]
	elif opt.has("r"):
		var r: Vector3 = opt["r"]
		q = Basis.from_euler(r, EULER_ORDER_XYZ).get_rotation_quaternion()
	elif opt.has("ry"):
		q = Quaternion(Vector3.UP, float(opt["ry"]))
	var tint = opt.get("tint", null)
	var ao = opt.get("ao", null)
	var i := 0
	while i < o2.pos.size():
		var ly := o2.pos[i + 1]
		var v: Vector3 = q * Vector3(o2.pos[i] * sc, ly * sc, o2.pos[i + 2] * sc)
		pos.append(v.x + p.x); pos.append(v.y + p.y); pos.append(v.z + p.z)
		var nv: Vector3 = q * Vector3(o2.nrm[i], o2.nrm[i + 1], o2.nrm[i + 2])
		nrm.append(nv.x); nrm.append(nv.y); nrm.append(nv.z)
		var g := 1.0
		if ao != null:
			var aov: Vector3 = ao
			g = lerpf(aov.z, 1.0, CxUtil.smooth(aov.x, aov.y, ly))
		if tint != null:
			var tv: Vector3 = tint
			col.append(o2.col[i] * tv.x * g)
			col.append(o2.col[i + 1] * tv.y * g)
			col.append(o2.col[i + 2] * tv.z * g)
		else:
			col.append(o2.col[i] * g)
			col.append(o2.col[i + 1] * g)
			col.append(o2.col[i + 2] * g)
		i += 3
	uv.append_array(o2.uv)
	par.append_array(o2.par)
	warm.append_array(o2.warm)


## Builds an ArrayMesh: vertex colours, UV2 = per-vertex params (layer/sway/emis
## packed for the lit shader).
## Bakes a warm->cool radial tint into the vertex colours (E55): the reference
## gets this from its beacon light, which is inert on this pipeline (E51), so
## the gradient is baked into albedo instead.
func tint_radial(cx: float, cz: float, radius: float, strength: float, warm: Color) -> void:
	if strength <= 0.0 or radius <= 0.0:
		return
	var n := pos.size() / 3
	for i in n:
		var dx := pos[i * 3] - cx
		var dz := pos[i * 3 + 2] - cz
		var f := 1.0 - clampf(sqrt(dx * dx + dz * dz) / radius, 0.0, 1.0)
		f = f * f * strength
		for k in 3:
			var o := i * 3 + k
			col[o] = col[o] * (1.0 - f) + col[o] * warm[k] * f

## Paints a warm self-illumination halo (E60): the reference gets this from its
## beacon/lava lights, which are inert on this pipeline (E56-E58), so the halo is
## baked per vertex into the emission channel instead of relying on a light.
func warm_radial(cx: float, cz: float, radius: float, strength: float, warm_col: Color, expo: float = 2.0) -> void:
	if strength <= 0.0 or radius <= 0.0:
		return
	var n := pos.size() / 3
	for i in n:
		var dx := pos[i * 3] - cx
		var dz := pos[i * 3 + 2] - cz
		var f := 1.0 - clampf(sqrt(dx * dx + dz * dz) / radius, 0.0, 1.0)
		f = pow(f, expo) * strength
		if f <= 0.001:
			continue
		var o := i * 4
		warm[o] = warm_col.r
		warm[o + 1] = warm_col.g
		warm[o + 2] = warm_col.b
		warm[o + 3] = maxf(warm[o + 3], f)

func to_mesh(material: Material = null) -> ArrayMesh:
	var n := verts()
	var pv := PackedVector3Array(); pv.resize(n)
	var nv := PackedVector3Array(); nv.resize(n)
	var cv := PackedColorArray(); cv.resize(n)
	var tv := PackedVector2Array(); tv.resize(n)
	var c0 := PackedFloat32Array(); c0.resize(n * 4)
	var c1 := PackedFloat32Array(); c1.resize(n * 4)
	var i := 0
	while i < n:
		pv[i] = Vector3(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2])
		nv[i] = Vector3(nrm[i * 3], nrm[i * 3 + 1], nrm[i * 3 + 2])
		cv[i] = Color(col[i * 3], col[i * 3 + 1], col[i * 3 + 2], 1.0)
		tv[i] = Vector2(uv[i * 2], uv[i * 2 + 1])
		# per-vertex params: CUSTOM0 = (layer, rough, sway, emis) -- exactly `par`
		c0[i * 4] = par[i * 4]
		c0[i * 4 + 1] = par[i * 4 + 1]
		c0[i * 4 + 2] = par[i * 4 + 2]
		c0[i * 4 + 3] = par[i * 4 + 3]
		c1[i * 4] = warm[i * 4]
		c1[i * 4 + 1] = warm[i * 4 + 1]
		c1[i * 4 + 2] = warm[i * 4 + 2]
		c1[i * 4 + 3] = warm[i * 4 + 3]
		i += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pv
	arrays[Mesh.ARRAY_NORMAL] = nv
	arrays[Mesh.ARRAY_COLOR] = cv
	arrays[Mesh.ARRAY_TEX_UV] = tv
	arrays[Mesh.ARRAY_CUSTOM0] = c0
	arrays[Mesh.ARRAY_CUSTOM1] = c1
	var flags := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	if material != null:
		mesh.surface_set_material(0, material)
	return mesh


## Bounding box of the accumulated vertices (reference `frame()` equivalent).
func bbox() -> AABB:
	var box := AABB(Vector3(pos[0], pos[1], pos[2]), Vector3.ZERO)
	var i := 3
	while i < pos.size():
		box = box.expand(Vector3(pos[i], pos[i + 1], pos[i + 2]))
		i += 3
	return box

func dark_radial(cx: float, cz: float, r: float, amount: float) -> void:
	# E168: inverse of warm_radial — local albedo knock-down instead of a cast shadow.
	if amount <= 0.0 or r <= 0.0:
		return
	var vi := 0
	while vi + 2 < pos.size():
		var d := Vector2(pos[vi] - cx, pos[vi + 2] - cz).length()
		var k := 1.0 - d / r
		if k > 0.0:
			var ff := 1.0 - amount * k * k
			col[vi] *= ff
			col[vi + 1] *= ff
			col[vi + 2] *= ff
		vi += 3

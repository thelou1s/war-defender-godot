extends RefCounted
## Vertex-coloured geometry builder. Everything static in the world is welded
## into a handful of ArrayMeshes so the whole board is a few draw calls.

var verts: Array[Vector3] = []
var norms: Array[Vector3] = []
var cols: Array[Color] = []
var idx: Array[int] = []
# per-vertex wind weight: baked from height above `sway_origin`, scaled by
# `sway_mul`. Written into UV2.x so one shader can sway the whole prop batch.
var sw: Array[float] = []
var sway_origin := 0.0
var sway_ref := 2.0
var sway_mul := 0.0
var use_sway := false

static var _mat: StandardMaterial3D

static func flat_mat() -> Material:
	if WarDetail != null and WarDetail.material() != null:
		return WarDetail.material()
	if _mat == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.92
		m.metallic = 0.0
		m.cull_mode = BaseMaterial3D.CULL_BACK
		_mat = m
	return _mat

func clear() -> void:
	verts.clear()
	norms.clear()
	cols.clear()
	idx.clear()
	sw.clear()

func is_empty() -> bool:
	return idx.is_empty()

func _v(p: Vector3, n: Vector3, c: Color) -> int:
	verts.append(p)
	norms.append(n)
	cols.append(c)
	if use_sway:
		sw.append(clampf((p.y - sway_origin) / maxf(sway_ref, 0.001), 0.0, 1.0) * sway_mul)
	else:
		sw.append(0.0)
	return verts.size() - 1

## Marks where wind starts for the props being added and how hard they bend.
func wind_from(origin_y: float, ref_h: float, mul: float) -> void:
	use_sway = true
	sway_origin = origin_y
	sway_ref = ref_h
	sway_mul = mul

## A double-sided quad strip segment (willow / palm foliage).
func ribbon(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	quad(a, b, c, d, col)
	quad(a, d, c, b, col)

func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var i0 := _v(a, n, col)
	var i1 := _v(b, n, col)
	var i2 := _v(c, n, col)
	idx.append_array([i0, i1, i2])

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(a, b, c, col)
	tri(a, c, d, col)

func tri_c(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc2: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var i0 := _v(a, n, ca)
	var i1 := _v(b, n, cb)
	var i2 := _v(c, n, cc2)
	idx.append_array([i0, i1, i2])

func quad_c(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc2: Color, cd: Color) -> void:
	tri_c(a, b, c, ca, cb, cc2)
	tri_c(a, c, d, ca, cc2, cd)

func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, n: Vector3) -> void:
	var i0 := _v(a, n, col)
	var i1 := _v(b, n, col)
	var i2 := _v(c, n, col)
	var i3 := _v(d, n, col)
	idx.append_array([i0, i1, i2, i0, i2, i3])

func box(origin: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	var h := size * 0.5
	var p := [
		origin + basis * Vector3(-h.x, -h.y, -h.z),
		origin + basis * Vector3(h.x, -h.y, -h.z),
		origin + basis * Vector3(h.x, -h.y, h.z),
		origin + basis * Vector3(-h.x, -h.y, h.z),
		origin + basis * Vector3(-h.x, h.y, -h.z),
		origin + basis * Vector3(h.x, h.y, -h.z),
		origin + basis * Vector3(h.x, h.y, h.z),
		origin + basis * Vector3(-h.x, h.y, h.z),
	]
	var c2 := Color(col.r * 1.06, col.g * 1.06, col.b * 1.06)
	var c3 := Color(col.r * 0.88, col.g * 0.88, col.b * 0.88)
	quad(p[4], p[5], p[6], p[7], c2)
	quad(p[3], p[2], p[1], p[0], c3)
	quad(p[0], p[1], p[5], p[4], col)
	quad(p[2], p[3], p[7], p[6], col)
	quad(p[1], p[2], p[6], p[5], c3)
	quad(p[3], p[0], p[4], p[7], c2)

func _basis_from(dir: Vector3) -> Basis:
	var d := dir.normalized()
	var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x := up.cross(d).normalized()
	var z := x.cross(d).normalized()
	return Basis(x, d, z)

func cyl(a: Vector3, b: Vector3, ra: float, rb: float, seg: int, col: Color, caps := true) -> void:
	var axis := b - a
	if axis.length_squared() < 1e-10:
		return
	var bs := _basis_from(axis)
	var segs := maxi(seg, 3)
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var d0 := bs * Vector3(cos(t0 * TAU), 0.0, sin(t0 * TAU))
		var d1 := bs * Vector3(cos(t1 * TAU), 0.0, sin(t1 * TAU))
		var shade := 0.82 + 0.18 * float(i % 2)
		var c := Color(col.r * shade, col.g * shade, col.b * shade)
		quad(a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb, c)
	if caps:
		var top := Color(col.r * 1.08, col.g * 1.08, col.b * 1.08)
		var bot := Color(col.r * 0.8, col.g * 0.8, col.b * 0.8)
		for i in segs:
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var d0 := bs * Vector3(cos(t0 * TAU), 0.0, sin(t0 * TAU))
			var d1 := bs * Vector3(cos(t1 * TAU), 0.0, sin(t1 * TAU))
			if rb > 0.0001:
				tri(b, b + d0 * rb, b + d1 * rb, top)
			if ra > 0.0001:
				tri(a, a + d1 * ra, a + d0 * ra, bot)

func sphere(c: Vector3, r: float, seg: int, rings: int, col: Color, squash := Vector3.ONE, basis := Basis.IDENTITY) -> void:
	var segs := maxi(seg, 4)
	var rgs := maxi(rings, 2)
	for j in rgs:
		var v0 := float(j) / float(rgs)
		var v1 := float(j + 1) / float(rgs)
		var a0 := v0 * PI
		var a1 := v1 * PI
		var shade := 0.86 + 0.14 * float(j % 2)
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
		for i in segs:
			var u0 := float(i) / float(segs)
			var u1 := float(i + 1) / float(segs)
			var p00 := Vector3(sin(a0) * cos(u0 * TAU), cos(a0), sin(a0) * sin(u0 * TAU))
			var p01 := Vector3(sin(a0) * cos(u1 * TAU), cos(a0), sin(a0) * sin(u1 * TAU))
			var p10 := Vector3(sin(a1) * cos(u0 * TAU), cos(a1), sin(a1) * sin(u0 * TAU))
			var p11 := Vector3(sin(a1) * cos(u1 * TAU), cos(a1), sin(a1) * sin(u1 * TAU))
			var q00 := c + basis * (p00 * squash * r)
			var q01 := c + basis * (p01 * squash * r)
			var q10 := c + basis * (p10 * squash * r)
			var q11 := c + basis * (p11 * squash * r)
			quad(q00, q01, q11, q10, cc)

func cone(base: Vector3, dir: Vector3, r: float, h: float, seg: int, col: Color) -> void:
	cyl(base, base + dir.normalized() * h, r, 0.0, seg, col, true)

## A tapered blade of grass: two triangles forming a leaf.
func blade(base: Vector3, dir: Vector3, h: float, w: float, col: Color) -> void:
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 1e-6:
		side = Vector3.RIGHT
	side = side.normalized() * (w * 0.5)
	var tip := base + dir.normalized() * h
	var mid := base + dir.normalized() * (h * 0.55)
	tri(base - side, base + side, mid, col)
	tri(base - side * 0.7, base + side * 0.7, tip, col)

func disc(c: Vector3, r: float, seg: int, col: Color, basis := Basis.IDENTITY) -> void:
	for i in seg:
		var t0 := float(i) / float(seg)
		var t1 := float(i + 1) / float(seg)
		var p0 := c + basis * Vector3(cos(t0 * TAU) * r, 0.0, sin(t0 * TAU) * r)
		var p1 := c + basis * Vector3(cos(t1 * TAU) * r, 0.0, sin(t1 * TAU) * r)
		tri(c, p0, p1, col)

func ring(c: Vector3, r0: float, r1: float, seg: int, col: Color) -> void:
	for i in seg:
		var t0 := float(i) / float(seg)
		var t1 := float(i + 1) / float(seg)
		var a0 := c + Vector3(cos(t0 * TAU) * r0, 0.0, sin(t0 * TAU) * r0)
		var b0 := c + Vector3(cos(t0 * TAU) * r1, 0.0, sin(t0 * TAU) * r1)
		var a1 := c + Vector3(cos(t1 * TAU) * r0, 0.0, sin(t1 * TAU) * r0)
		var b1 := c + Vector3(cos(t1 * TAU) * r1, 0.0, sin(t1 * TAU) * r1)
		quad(a0, a1, b1, b0, col)

func commit(mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if idx.is_empty():
		return mesh
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(verts)
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(norms)
	arr[Mesh.ARRAY_COLOR] = PackedColorArray(cols)
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array(idx)
	if use_sway:
		var uv2 := PackedVector2Array()
		uv2.resize(sw.size())
		for i in sw.size():
			uv2[i] = Vector2(sw[i], 0.0)
		arr[Mesh.ARRAY_TEX_UV2] = uv2
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(mesh.get_surface_count() - 1, flat_mat())
	return mesh

func to_instance(node_name := "Geo") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = commit()
	return mi

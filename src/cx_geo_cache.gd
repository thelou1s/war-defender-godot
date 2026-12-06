extends RefCounted
## Base geometries for WarSoup, mirroring the three.js primitives the reference
## caches in `src/10-gfx.js:240-248`:
##   gBox()      BoxGeometry(1,1,1)
##   gCyl(n, rt) CylinderGeometry(rt, 1, 1, n, 1, open)
##   gIco(d)     IcosahedronGeometry(1, d)
##   gSph(w, h)  SphereGeometry(1, w, h)
##
## Each geometry is returned as a flat PackedFloat32Array of 9 floats per triangle
## (3 vertices), which is the layout `Soup.add()` consumes. Triangle order matches
## the three.js builders closely enough for per-prop silhouette comparison; the
## vertex counts are reported alongside the IoU so any drift stays visible.
class_name CxGeoCache

static var _cache := {}


static func box() -> PackedFloat32Array:
	if _cache.has("box"):
		return _cache["box"]
	# unit box centred on the origin, 6 faces x 2 triangles, CCW when seen from outside
	var f := PackedFloat32Array()
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	for face in faces:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var c := n * 0.5
		var p0 := c - u * 0.5 - v * 0.5
		var p1 := c + u * 0.5 - v * 0.5
		var p2 := c + u * 0.5 + v * 0.5
		var p3 := c - u * 0.5 + v * 0.5
		# three's BoxGeometry corner order here maps to this diagonal; measured
		# against the reference this order is the byte-exact one (E12).
		for p in [p0, p1, p2, p0, p2, p3]:
			f.append(p.x); f.append(p.y); f.append(p.z)
	_cache["box"] = f
	return f


static func cyl(n: int = 8, rt: float = 1.0) -> PackedFloat32Array:
	var key := "cyl%d_%.2f" % [n, rt]
	if _cache.has(key):
		return _cache[key]
	var f := PackedFloat32Array()
	var half := 0.5
	# side: n quads, CCW from outside
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var b0 := Vector3(sin(a0), -half, cos(a0))
		var b1 := Vector3(sin(a1), -half, cos(a1))
		var t0 := Vector3(sin(a0) * rt, half, cos(a0) * rt)
		var t1 := Vector3(sin(a1) * rt, half, cos(a1) * rt)
		for p in [b0, b1, t1, b0, t1, t0]:
			f.append(p.x); f.append(p.y); f.append(p.z)
	# top cap (fan), CCW seen from +Y
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var c0 := Vector3(sin(a0) * rt, half, cos(a0) * rt)
		var c1 := Vector3(sin(a1) * rt, half, cos(a1) * rt)
		for p in [Vector3(0, half, 0), c1, c0]:
			f.append(p.x); f.append(p.y); f.append(p.z)
	# bottom cap
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var c0 := Vector3(sin(a0), -half, cos(a0))
		var c1 := Vector3(sin(a1), -half, cos(a1))
		for p in [Vector3(0, -half, 0), c0, c1]:
			f.append(p.x); f.append(p.y); f.append(p.z)
	_cache[key] = f
	return f


static func ico(detail: int = 1) -> PackedFloat32Array:
	# THREE.PolyhedronGeometry splits every base face into (detail+1)^2 triangles
	# on a barycentric grid — NOT the quadtree 4^d subdivision used before, which
	# only agrees for detail 0 and 1 (detail 2: 180 vs 320 faces).
	var key := "ico%d" % detail
	if _cache.has(key):
		return _cache[key]
	var t := (1.0 + sqrt(5.0)) * 0.5
	var v := [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	for i in v.size():
		v[i] = (v[i] as Vector3).normalized()
	var faces := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	var f := PackedFloat32Array()
	var cols := detail + 1
	for face in faces:
		var a: Vector3 = v[face[0]]
		var b: Vector3 = v[face[1]]
		var c: Vector3 = v[face[2]]
		var grid := []
		for i in cols + 1:
			var row := []
			for j in cols + 1 - i:
				var p := a + (b - a) * (float(i) / float(cols)) + (c - a) * (float(j) / float(cols))
				row.append(p.normalized())
			grid.append(row)
		for i in cols:
			for j in cols - i:
				var v1: Vector3 = grid[i][j]
				var v2: Vector3 = grid[i][j + 1]
				var v3: Vector3 = grid[i + 1][j]
				f.append(v1.x); f.append(v1.y); f.append(v1.z)
				f.append(v2.x); f.append(v2.y); f.append(v2.z)
				f.append(v3.x); f.append(v3.y); f.append(v3.z)
				if j < cols - i - 1:
					var v4: Vector3 = grid[i + 1][j + 1]
					f.append(v2.x); f.append(v2.y); f.append(v2.z)
					f.append(v4.x); f.append(v4.y); f.append(v4.z)
					f.append(v3.x); f.append(v3.y); f.append(v3.z)
	_cache[key] = f
	return f


static func sph(w: int = 8, h: int = 6) -> PackedFloat32Array:
	var key := "sph%d_%d" % [w, h]
	if _cache.has(key):
		return _cache[key]
	var f := PackedFloat32Array()
	for iy in h:
		var v0 := float(iy) / float(h)
		var v1 := float(iy + 1) / float(h)
		var phi0 := v0 * PI
		var phi1 := v1 * PI
		for ix in w:
			var u0 := float(ix) / float(w)
			var u1 := float(ix + 1) / float(w)
			var th0 := u0 * TAU
			var th1 := u1 * TAU
			var p00 := _sphere_point(th0, phi0)
			var p01 := _sphere_point(th1, phi0)
			var p10 := _sphere_point(th0, phi1)
			var p11 := _sphere_point(th1, phi1)
			if iy > 0:
				for p in [p00, p01, p11]:
					f.append(p.x); f.append(p.y); f.append(p.z)
			if iy < h - 1:
				for p in [p00, p11, p10]:
					f.append(p.x); f.append(p.y); f.append(p.z)
	_cache[key] = f
	return f


static func _sphere_point(theta: float, phi: float) -> Vector3:
	# THREE.SphereGeometry vertex: phi is the azimuth (u), theta the polar angle
	# from +Y (v).  x = -cos(phi) sin(theta); z = sin(phi) sin(theta).  The minus
	# and the azimuth's start axis matter: with an odd width (7) a rotated ring
	# puts the vertices somewhere else and the silhouette changes.
	var st := sin(phi)
	return Vector3(-cos(theta) * st, cos(phi), sin(theta) * st)


static func dome(w: int = 8, h: int = 4) -> PackedFloat32Array:
	# THREE.SphereGeometry(1, w, h, 0, TAU, 0, HPI): a polar cap.  Only the TOP
	# row is a pole fan; the last row is the open equator, so unlike the full
	# sphere it keeps BOTH triangles there (src/10-gfx.js:244).
	var key := "dome%d_%d" % [w, h]
	if _cache.has(key):
		return _cache[key]
	var f := PackedFloat32Array()
	for iy in h:
		var phi0 := (float(iy) / float(h)) * (PI * 0.5)
		var phi1 := (float(iy + 1) / float(h)) * (PI * 0.5)
		for ix in w:
			var th0 := (float(ix) / float(w)) * TAU
			var th1 := (float(ix + 1) / float(w)) * TAU
			var p00 := _sphere_point(th0, phi0)
			var p01 := _sphere_point(th1, phi0)
			var p10 := _sphere_point(th0, phi1)
			var p11 := _sphere_point(th1, phi1)
			if iy > 0:
				for p in [p00, p01, p11]:
					f.append(p.x); f.append(p.y); f.append(p.z)
			for p in [p00, p11, p10]:
				f.append(p.x); f.append(p.y); f.append(p.z)
	_cache[key] = f
	return f


static func oct() -> PackedFloat32Array:
	var key := "oct"
	if _cache.has(key):
		return _cache[key]
	var v := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0),
		Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var faces := [
		[0, 2, 4], [0, 4, 3], [0, 3, 5], [0, 5, 2],
		[1, 4, 2], [1, 3, 4], [1, 5, 3], [1, 2, 5],
	]
	var f := PackedFloat32Array()
	for face in faces:
		for i in face:
			var p: Vector3 = v[i]
			f.append(p.x); f.append(p.y); f.append(p.z)
	_cache[key] = f
	return f


static func clear_cache() -> void:
	_cache.clear()

static func torus(n: int = 10, t: float = 0.2, m: int = 5) -> PackedFloat32Array:
	# THREE.TorusGeometry(1, t, radialSegments=m, tubularSegments=n): ring of
	# radius 1 in the XY plane, tube radius t, m segments around the tube.
	var key := "tor%d_%s_%d" % [n, str(t), m]
	if _cache.has(key):
		return _cache[key]
	var f := PackedFloat32Array()
	for j in n:
		var u0 := float(j) / float(n) * TAU
		var u1 := float(j + 1) / float(n) * TAU
		for i in m:
			var v0 := float(i) / float(m) * TAU
			var v1 := float(i + 1) / float(m) * TAU
			var p00 := _torus_point(u0, v0, t)
			var p01 := _torus_point(u1, v0, t)
			var p11 := _torus_point(u1, v1, t)
			var p10 := _torus_point(u0, v1, t)
			for p in [p00, p01, p11, p00, p11, p10]:
				f.append(p.x); f.append(p.y); f.append(p.z)
	_cache[key] = f
	return f


static func _torus_point(u: float, v: float, t: float) -> Vector3:
	var cu := cos(u)
	var su := sin(u)
	var rr := 1.0 + t * cos(v)
	return Vector3(cu * rr, su * rr, t * sin(v))

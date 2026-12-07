class_name CxWorld
extends RefCounted
## Adapter: expose the deepseek build's `layout` API (src/layout.gd) on top of the
## measured world (CxField / CxLayout, ported from the reference engine).
##
## The gameplay layer (game_state.gd / board.gd / hud.gd) only ever touches:
##   road, cum, length, pads[{pos,used,kind}], stream, spawn, gate, beacon,
##   pos_at(s), dir_at(s), normal_at(s), offset_point(s,lat), height(x,z),
##   pad_at(x,z), used_pads(), clamp_board(p,m), on_board(p,m), road_dist(x,z)
## Every one of those is answered from `field`, so nothing above has to change.

const BH := 18.0
const PAD_R := 0.95

var field: CxField = null
static var last_key := "ashen"
static var last_index := 0
var biome: Dictionary = {}
var biome_index := 0
var seed_value := 0

var road := PackedVector2Array()
var cum := PackedFloat32Array()
var length := 0.0
var pads: Array = []
var stream := PackedVector2Array()
var stream_cross := -1.0
var spawn := Vector3.ZERO
var gate := Vector3.ZERO
var beacon := Vector3.ZERO
var turn_total := 0.0

func _init(p_seed := 1235, p_biome: Dictionary = {}) -> void:
	seed_value = p_seed
	biome = p_biome
	biome_index = int(p_biome.get("index", 0))
	_generate()

func _generate() -> void:
	field = CxField.build(seed_value, biome_index)
	CxWorld.last_key = String(field.bio.get("key", "ashen"))
	CxWorld.last_index = biome_index
	var lay: Dictionary = field.lay
	var pts = lay["pts"]
	road = PackedVector2Array()
	for i in pts.size():
		road.append(Vector2(pts.x(i), pts.z(i)))
	_rebuild_cum()
	var sp = lay.get("stream", null)
	if sp != null and sp.size() > 1:
		stream = PackedVector2Array()
		for i in sp.size():
			stream.append(Vector2(sp.x(i), sp.z(i)))
		stream_cross = _stream_cross()
	pads = []
	for p in lay["pads"]:
		var q := Vector2(float(p["x"]), float(p["z"]))
		pads.append({
			"pos": Vector3(q.x, height(q.x, q.y), q.y),
			"used": false,
			"kind": "",
			"s": float(p.get("s", 1.0)),
		})
	beacon = field.beacon
	gate = field.gate
	if road.size() > 0:
		spawn = Vector3(road[0].x, height(road[0].x, road[0].y), road[0].y)

## the road parameter `s` closest to the stream: the gameplay layer bridges there.
## `lay["cross"]` is the reference's cross-section offsets array, not a scalar.
func _stream_cross() -> float:
	if stream.size() < 2 or road.size() < 2:
		return -1.0
	var best_s := -1.0
	var best_d := 1e9
	var s := 0.0
	while s < length:
		var p := pos_at(s)
		var d := 1e9
		for i in stream.size() - 1:
			var a := stream[i]
			var b := stream[i + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			d = minf(d, p.distance_to(a + ab * t))
		if d < best_d:
			best_d = d
			best_s = s
		s += 0.5
	return best_s

func _rebuild_cum() -> void:
	cum = PackedFloat32Array()
	cum.resize(road.size())
	var acc := 0.0
	for i in road.size():
		cum[i] = acc
		if i + 1 < road.size():
			acc += road[i].distance_to(road[i + 1])
	length = acc

func _seg(s: float) -> int:
	if road.size() < 2:
		return 0
	var lo := 0
	var hi := road.size() - 1
	while lo < hi - 1:
		var mid := (lo + hi) / 2
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	return lo

func pos_at(s: float) -> Vector2:
	if road.size() < 2:
		return Vector2.ZERO
	var i := _seg(s)
	var seg_len := maxf(cum[i + 1] - cum[i], 1e-5)
	var t := clampf((s - cum[i]) / seg_len, 0.0, 1.0)
	return road[i].lerp(road[i + 1], t)

func dir_at(s: float) -> Vector2:
	if road.size() < 2:
		return Vector2.RIGHT
	var i := _seg(s)
	return (road[i + 1] - road[i]).normalized()

func normal_at(s: float) -> Vector2:
	var d := dir_at(s)
	return Vector2(-d.y, d.x)

func offset_point(s: float, lat: float) -> Vector2:
	return pos_at(s) + normal_at(s) * lat

func height(x: float, z: float) -> float:
	if field == null:
		return 0.0
	return field.height_at(x, z)

func pad_at(x: float, z: float) -> int:
	var best := -1
	var bd := 1e9
	for i in pads.size():
		var p: Vector3 = pads[i]["pos"]
		var d := Vector2(p.x - x, p.z - z).length()
		if d < bd:
			bd = d
			best = i
	return best if bd <= PAD_R + 0.15 else -1

func used_pads() -> Array:
	var out: Array = []
	for i in pads.size():
		if pads[i]["used"]:
			out.append(i)
	return out

func clamp_board(p: Vector2, margin: float) -> Vector2:
	var lim := BH - margin
	return Vector2(clampf(p.x, -lim, lim), clampf(p.y, -lim, lim))

func on_board(p: Vector2, margin: float) -> bool:
	return absf(p.x) <= BH - margin and absf(p.y) <= BH - margin

func road_dist(x: float, z: float) -> float:
	var best := 1e9
	for i in road.size():
		best = minf(best, Vector2(road[i].x - x, road[i].y - z).length())
		if i + 1 < road.size():
			var a := road[i]
			var b := road[i + 1]
			var ab := b - a
			var t := clampf(Vector2(x, z).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			best = minf(best, Vector2(x, z).distance_to(a + ab * t))
	return best

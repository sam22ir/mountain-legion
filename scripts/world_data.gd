class_name WorldData
extends Resource
## What the rules need to know about the valley: the ground, where people can walk, where they can hide.

@export var origin := Vector2.ZERO
@export var size := Vector2i.ZERO
@export var heights: PackedFloat32Array
@export var blocked: PackedByteArray
## Low things to crouch behind: x, y, z, half length, half depth, turn.
@export var cover: Array[PackedFloat32Array] = []
## Bushes and tall grass: x, z, radius.
@export var hides: PackedVector3Array
@export var marks: Dictionary = {}
## Batches of plants and stones: "mesh|x|z" to twelve numbers for each copy.
@export var plants: Dictionary = {}

var grid: AStarGrid2D
var _buckets := {}


## A hanging bridge: x, near end, far end, height of its ends. Whoever stands over the gorge stands on it.
var deck: Array = []


func height(x: float, z: float) -> float:
	if deck.size() and z < deck[1] and z > deck[2] and absf(x - deck[0]) < 1.05:
		var y := clampf(minf(deck[1] - z, z - deck[2]) - 0.3, 0.0, 7.5)
		return deck[3] - 0.55 * (1.0 - pow(1.0 - y / 7.5, 2.0))
	return ground(x, z)


func ground(x: float, z: float) -> float:
	var fx := clampf(x - origin.x, 0.0, size.x - 1.001)
	var fz := clampf(z - origin.y, 0.0, size.y - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := heights[iz * size.x + ix]
	var b := heights[iz * size.x + ix + 1]
	var c := heights[(iz + 1) * size.x + ix]
	var d := heights[(iz + 1) * size.x + ix + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, height(p.x, p.z), p.z)


func prepare() -> void:
	grid = AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for i in blocked.size():
		if blocked[i] == 1:
			grid.set_point_solid(Vector2i(i % size.x, i / size.x))
		elif blocked[i] == 2:
			grid.set_point_weight_scale(Vector2i(i % size.x, i / size.x), 2.5)
	for h in hides:
		var k := Vector2i(floori(h.x / 6.0), floori(h.y / 6.0))
		if not _buckets.has(k):
			_buckets[k] = []
		_buckets[k].append(h)
	if marks.has("bridge"):
		hang(true)


## The rope bridge is there, or it has been cut.
func hang(there: bool) -> void:
	deck = marks.bridge if there else []
	var b: Array = marks.bridge
	for z in range(floori(b[2]) + 1, ceili(b[1])):
		grid.set_point_solid(cell(Vector3(b[0], 0, z)), not there)


func cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(p.x - origin.x), 0, size.x - 1), clampi(roundi(p.z - origin.y), 0, size.y - 1))


func is_free(p: Vector3) -> bool:
	return not grid.is_point_solid(cell(p))


func nearest_free(c: Vector2i) -> Vector2i:
	if not grid.is_point_solid(c):
		return c
	for r in range(1, 9):
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var q := c + Vector2i(x, y)
				if grid.region.has_point(q) and not grid.is_point_solid(q):
					return q
	return c


## A walkable line of points, already pulled straight.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := _from(from)
	var b := nearest_free(cell(to))
	var ids := grid.get_id_path(a, b, true)
	if ids.is_empty():
		return out
	var i := 0
	while i < ids.size() - 1:
		var j := mini(i + 14, ids.size() - 1)
		while j > i + 1 and not _clear(ids[i], ids[j]):
			j -= 1
		i = j
		out.append(on_ground(Vector3(origin.x + ids[i].x, 0, origin.y + ids[i].y)))
	if out.is_empty() or is_free(to):
		out.append(on_ground(to))
	return out


## The free square a man stands on or beside: never the one behind the wall he leans on.
func _from(p: Vector3) -> Vector2i:
	var c := cell(p)
	if not grid.region.has_point(c) or not grid.is_point_solid(c):
		return nearest_free(c)
	var best := INF
	var out := Vector2i(-1, -1)
	for x in range(-1, 2):
		for y in range(-1, 2):
			var q := c + Vector2i(x, y)
			var d := Vector2(origin.x + q.x - p.x, origin.y + q.y - p.z).length_squared()
			if d < best and grid.region.has_point(q) and not grid.is_point_solid(q):
				best = d
				out = q
	return out if best < INF else nearest_free(c)


func _clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for k in range(1, n):
		var p := Vector2(a).lerp(Vector2(b), float(k) / n)
		for o in [Vector2(0.3, 0.3), Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(-0.3, 0.3)]:
			if grid.is_point_solid(Vector2i((p + o).round())):
				return false
	return true


## True when someone low at p is swallowed by a bush or tall grass.
func hidden_at(p: Vector3) -> bool:
	var k := Vector2i(floori(p.x / 6.0), floori(p.z / 6.0))
	for x in range(-1, 2):
		for y in range(-1, 2):
			for h: Vector3 in _buckets.get(k + Vector2i(x, y), []):
				if Vector2(p.x - h.x, p.z - h.y).length_squared() < h.z * h.z:
					return true
	return false

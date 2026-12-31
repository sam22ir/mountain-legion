class_name LandData
extends WorldData
## The open land: a square kilometre. Too big to know all at once, so ways are only worked out in a window round the hero,
## and what stands on the ground is kept by squares of 64 metres.

const CHUNK := 64
const WINDOW := 192

## "3_7" to what stands there: [model, x, y, z, turn, size, lean].
@export var things: Dictionary = {}
@export var wire: Dictionary = {}
@export var trunks: Dictionary = {}
## "3_7" to {model: [first number, how many]} in green.
@export var index: Dictionary = {}
@export var green: PackedFloat32Array
## [model, x, y, z, turn, zone] and what each model holds.
@export var houses: Array = []
@export var buildings: Dictionary = {}
## What can be looked through under the open sky: [what, x, y, z, turn, half its width, half its depth].
@export var outdoor: Array = []
@export var zones: Dictionary = {}
@export var vehicles: Array = []
@export var river: PackedFloat32Array
@export var river_x: PackedFloat32Array
@export var roads: Dictionary = {}
@export var bridges: Array = []
## One square of four metres each: 1 where wheels run easily.
@export var road: PackedByteArray

## One square of four metres each: which region it is, by its place in REGIONS.
@export var region: PackedByteArray
## Hills with a name: [x, y, z].
@export var peaks: Dictionary = {}

## The waterfall: x, the water above, z, the water below. The two fords: [x, z].
@export var fall: Array = []
@export var fords: Array = []

const REGIONS := ["mountain", "dry", "farm", "river", "coast"]

## The corner of the window of known ways.
var corner := Vector2i.ZERO
var _next: AStarGrid2D
var _next_corner := Vector2i.ZERO
var _row := -1
var _cover_at := {}
var _doors := {}


func prepare() -> void:
	for h in hides:
		var k := Vector2i(floori(h.x / 6.0), floori(h.y / 6.0))
		if not _buckets.has(k):
			_buckets[k] = []
		_buckets[k].append(h)
	for c in cover:
		var k := Vector2i(floori(c[0] / 32.0), floori(c[2] / 32.0))
		if not _cover_at.has(k):
			_cover_at[k] = []
		_cover_at[k].append(c)
	look(Vector3.ZERO, true)


## On a bridge or a pier the planks are the ground.
func height(x: float, z: float) -> float:
	for b: Array in bridges:
		if absf(x - b[0]) < 6.4 and absf(z - b[1]) < 1.6:
			return b[2]
	if z > 398.2 and z < 410.0:
		for p: Array in marks.piers:
			if absf(x - p[0]) < 1.5:
				return 2.165
	return ground(x, z)


func road_at(p: Vector3) -> bool:
	var x := clampi(int((p.x - origin.x) / 4.0), 0, 255)
	var z := clampi(int((p.z - origin.y) / 4.0), 0, 255)
	return road[z * 256 + x] == 1


func region_at(p: Vector3) -> int:
	var x := clampi(int((p.x - origin.x) / 4.0), 0, 255)
	var z := clampi(int((p.z - origin.y) / 4.0), 0, 255)
	return region[z * 256 + x]


## Only the low walls near someone.
func cover_near(p: Vector3) -> Array:
	var out := []
	var k := Vector2i(floori(p.x / 32.0), floori(p.z / 32.0))
	for x in range(-1, 2):
		for y in range(-1, 2):
			out.append_array(_cover_at.get(k + Vector2i(x, y), []))
	return out


func _fresh(at: Vector2i) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = Rect2i(at, Vector2i(WINDOW, WINDOW))
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	return g


func _fill_row(g: AStarGrid2D, at: Vector2i, row: int) -> void:
	var z := at.y + row
	var i := z * size.x + at.x
	var from := -1
	# Whole runs at once: most of the land is open.
	for x in WINDOW:
		var b := blocked[i + x]
		if b == 1:
			if from < 0:
				from = x
		else:
			if from >= 0:
				g.fill_solid_region(Rect2i(at.x + from, z, x - from, 1))
				from = -1
			if b == 2:
				g.set_point_weight_scale(Vector2i(at.x + x, z), 2.5)
	if from >= 0:
		g.fill_solid_region(Rect2i(at.x + from, z, WINDOW - from, 1))


func _corner_for(p: Vector3) -> Vector2i:
	var c := cell(p)
	return Vector2i(clampi(snappedi(c.x - WINDOW / 2, 8), 0, size.x - WINDOW), clampi(snappedi(c.y - WINDOW / 2, 8), 0, size.y - WINDOW))


## Moves the window along with the hero, a few rows to a picture. now: all of it at once.
func look(p: Vector3, now := false) -> void:
	if now:
		corner = _corner_for(p)
		grid = _fresh(corner)
		for r in WINDOW:
			_fill_row(grid, corner, r)
		_next = null
		return
	if _next == null:
		var c := cell(p) - corner
		if mini(mini(c.x, c.y), mini(WINDOW - c.x, WINDOW - c.y)) > 66:
			return
		_next_corner = _corner_for(p)
		if _next_corner == corner:
			return
		_next = _fresh(_next_corner)
		_row = 0
		return
	for i in 10:
		if _row < WINDOW:
			_fill_row(_next, _next_corner, _row)
			_row += 1
	if _row >= WINDOW:
		grid = _next
		corner = _next_corner
		_next = null


func inside(c: Vector2i) -> bool:
	return c.x >= corner.x and c.y >= corner.y and c.x < corner.x + WINDOW and c.y < corner.y + WINDOW


func is_free(p: Vector3) -> bool:
	var c := cell(p)
	return blocked[c.y * size.x + c.x] != 1


func nearest_free(c: Vector2i) -> Vector2i:
	c = c.clamp(corner, corner + Vector2i(WINDOW - 1, WINDOW - 1))
	return super(c)


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not inside(cell(from)):
		return PackedVector3Array()
	return super(from, to)


func wet_at(p: Vector3) -> bool:
	var i := clampi(roundi(p.z - origin.y), 0, river.size() - 1)
	return (absf(p.x - river_x[i]) < 5.2 and p.y < river[i] + 0.1) or p.y < -0.02


func key_at(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - origin.x) / CHUNK), floori((p.z - origin.y) / CHUNK))


## The nearest place with a name, or nothing.
func zone_at(p: Vector3, more := 0.0) -> String:
	for n: String in zones:
		var z: Dictionary = zones[n]
		if Vector2(p.x - z.at[0], p.z - z.at[1]).length() < float(z.r) + more:
			return n
	return ""

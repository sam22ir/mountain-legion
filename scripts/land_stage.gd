class_name LandStage
extends Stage
## The open land with its light. Only the squares round the hero stand in the world; they are put together
## a few pieces to a picture. The hour goes round: the sun of the valley by day, the moon of the mountain by night.

const NEAR := 46.0
const FAR := 84.0
const TILE := 32.0
## Microseconds a picture may spend on putting the land together.
const BUDGET := 1500
## How high something solid stands. What is not in here is shaped like its model, or is not solid.
const HIGH := {"tent_a": 2.0, "tent_b": 2.4, "truck": 2.5, "well": 0.85, "bags_a": 1.0, "wall_a": 1.02, "wall_b": 0.9, "mast": 3.0, "flag": 1.0, "haystack": 1.6, "woodpile": 0.8, "washing": 0.3, "cart": 0.9,
	"grave": 0.4, "pen": 0.4, "fountain": 1.0, "stall_a": 0.95, "stall_b": 0.95, "fuel": 1.4, "lighthouse": 12.0, "street_lamp": 3.0, "bench": 0.8, "crate_wood": 0.75, "crate_ammo": 0.5, "barrel": 0.9, "cactus_a": 1.2, "cactus_b": 0.9, "wreck_a": 1.1, "wreck_b": 1.9,
	"fort_wall": 2.7, "fort_tower": 4.6, "blocks": 1.7, "minecart": 1.0, "net_rack": 1.8, "granary": 3.0, "hay_rack": 1.9, "kiln": 2.7, "hives": 0.9, "derrick": 5.0}
const HALF := {"tent_a": [1.9, 2.6], "tent_b": [2.4, 3.3], "truck": [1.25, 3.4], "well": [1.05, 1.05], "bags_a": [1.45, 0.40], "wall_a": [2.05, 0.35], "wall_b": [2.05, 0.35], "mast": [0.45, 0.45], "flag": [0.2, 0.2], "haystack": [1.2, 1.2], "woodpile": [0.9, 0.6],
	"washing": [2.2, 0.1], "cart": [1.1, 1.6], "grave": [0.5, 1.1], "pen": [2.0, 0.12], "fountain": [2.0, 2.0], "stall_a": [1.3, 0.55], "stall_b": [1.3, 0.55], "fuel": [1.2, 0.4], "lighthouse": [2.1, 2.1], "street_lamp": [0.12, 0.12], "bench": [0.5, 0.2],
	"crate_wood": [0.4, 0.4], "crate_ammo": [0.62, 0.32], "barrel": [0.3, 0.3], "cactus_a": [0.7, 0.5], "cactus_b": [0.5, 0.4], "wreck_a": [0.8, 1.7], "wreck_b": [1.1, 3.1],
	"fort_wall": [3.0, 0.55], "fort_tower": [2.0, 2.0], "blocks": [1.4, 0.5], "minecart": [0.5, 0.75], "net_rack": [1.9, 0.15], "granary": [1.1, 1.1], "hay_rack": [1.7, 0.5], "kiln": [1.6, 1.6], "hives": [1.8, 0.35], "derrick": [0.3, 0.3]}
const SHAPED := ["bridge", "pier", "tower", "plane", "house_ruin_a", "house_ruin_b", "house_ruin_c", "boulder_a", "boulder_b", "boulder_c", "boulder_d", "dead_trunk", "stump", "cliff_a", "water_tower", "boat_a", "boat_b", "fort_gate"]
## Whose leaves are thinned for their shadow.
const TREES := ["pine", "olive", "oak", "cypress", "poplar"]
## Grass and the like: no shadow of its own, and fewer of it on a slower phone.
const GRASS := ["tuft", "dune", "fern", "reed", "lavender"]
const NO_SHADOW := ["runway", "runway_line", "grave"]

var land: LandData
## 0 to 24.
var hour := 8.0
## 0 day, 1 deep night.
var gloom := 0.0
## Houses that stand in the world now: {rect, base, top, inside, name, id, at, deg}.
var homes: Array[Dictionary] = []
## The house the hero is in, or an empty one.
var home := {}
var _chunks := {}
## Pieces still to be made and set down.
var _jobs := []
## Every model of the land, kept in memory: reading one from the disk while someone runs would be felt.
var _kept := []
var _tiles: Array[MeshInstance3D] = []
var _tile_at := Vector2i(999, 999)
var _shapes := {}
var _part := 1.0
var _look := 0.0
## Which cloth hangs from the pole at a spot: Vector2i to the name of a material.
var _cloth := {}
## What has been blown up, by its spot.
var _burnt := {}
const BLOWN := ["mast", "fuel", "plane"]


static func raise() -> LandStage:
	var s := LandStage.new()
	s.name = "Stage"
	s.world = "land"
	s.land = load("res://world/land_data.res")
	s.data = s.land
	if s.land.grid == null:
		s.land.prepare()
	var v := Node3D.new()
	v.name = "Valley"
	s.add_child(v)
	s._remember()
	s._light()
	s._ground()
	s.set_hour(8.0)
	return s


func dark() -> bool:
	return false


func _remember() -> void:
	var names := {}
	for k: String in land.things:
		for t: Array in land.things[k]:
			names[t[0]] = true
	for b: String in land.buildings:
		names[b + "_top"] = true
		for q: Array in land.buildings[b].stuff:
			if q.size() > 5:
				names[Boxes.model(q[0])] = true
				for w: Array in Boxes.ALL[q[0]].parts:
					names[q[0] + "__" + w[0]] = true
			else:
				names[q[0]] = true
	for n: String in names:
		_kept.append(mesh_of(n))
	names.clear()
	for k: String in land.index:
		for w: String in land.index[k]:
			names[w] = true
	for w: String in names:
		var m: Mesh = load("res://world/mesh/%s.res" % w.replace("/", "_"))
		_kept.append(m)
		if _is(w, TREES):
			_bare(m)


func _ground() -> void:
	var img := Image.create_from_data(land.size.x, land.size.y, false, Image.FORMAT_RF, land.heights.to_byte_array())
	var high := ImageTexture.create_from_image(img)
	var mat: ShaderMaterial = load("res://world/mat/ground_land.tres")
	mat.set_shader_parameter("high", high)
	var sea: ShaderMaterial = load("res://world/mat/sea.tres")
	sea.set_shader_parameter("high", high)
	var sheet := _sheet(32, 1.0)
	sheet.surface_set_material(0, mat)
	for i in 49:
		var m := MeshInstance3D.new()
		m.mesh = sheet
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(m)
		_tiles.append(m)
	var water := _sheet(64, 2.0)
	water.surface_set_material(0, sea)
	for i in 9:
		var m := MeshInstance3D.new()
		m.mesh = water
		m.position = Vector3(-576 + i * 128, 0, 392)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := HeightMapShape3D.new()
	shape.map_width = land.size.x
	shape.map_depth = land.size.y
	shape.map_data = land.heights
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


## A flat sheet of n by n squares.
func _sheet(n: int, step: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var up := PackedVector3Array()
	var idx := PackedInt32Array()
	for z in n + 1:
		for x in n + 1:
			v.append(Vector3(x * step, 0, z * step))
			up.append(Vector3.UP)
	for z in n:
		for x in n:
			var a := z * (n + 1) + x
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = up
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _lay_tiles(p: Vector3) -> void:
	var t := Vector2i(floori(p.x / TILE), floori(p.z / TILE))
	if t == _tile_at:
		return
	_tile_at = t
	if _far_land:
		(_far_land.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("near_rect", Vector4((t.x - 3) * TILE, (t.y - 3) * TILE, (t.x + 4) * TILE, (t.y + 4) * TILE))
	for i in 49:
		var c := t + Vector2i(i % 7 - 3, i / 7 - 3)
		var m := _tiles[i]
		var x := c.x * TILE
		var z := c.y * TILE
		m.visible = x >= -512 and z >= -512 and x < 512 and z < 512
		m.position = Vector3(x, 0, z)
		var lo := INF
		var hi := -INF
		for a in 5:
			for b in 5:
				var h := land.ground(x + a * 8.0, z + b * 8.0)
				lo = minf(lo, h)
				hi = maxf(hi, h)
		m.custom_aabb = AABB(Vector3(0, lo - 3.0, 0), Vector3(TILE, hi - lo + 6.0, TILE))


# ---------------------------------------------------------------- the view over the shoulder

## The whole land as one coarse sheet, for the distance. Made when it is first asked for.
var _far_land: MeshInstance3D
const COARSE := 8
## How far off a square may lie (its middle) and still show its grass and pebbles.
const SMALL := 78.0
var _asked := 1.0


func open_up(on: bool) -> void:
	if on == open:
		return
	open = on
	if life:
		life._level = -1
	if on and _far_land == null:
		_far_land = _distance()
		add_child(_far_land)
	if _far_land:
		_far_land.visible = on
	for m: MultiMeshInstance3D in get_node("Valley").find_children("*", "MultiMeshInstance3D", true, false):
		if m.has_meta("small"):
			m.visibility_range_end = SMALL if on else 0.0
	thin(_asked)
	_tile_at = Vector2i(999, 999)
	env.fog_depth_curve = 0.9 if on else 1.3
	if on:
		_shut = env.fog_density
		env.fog_density = 0.95
	else:
		env.fog_density = _shut
	for h in homes:
		if is_instance_valid(h.top):
			h.top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	set_hour(hour)


var _shut := 0.5


func _distance() -> MeshInstance3D:
	var n := 1024 / COARSE
	var v := PackedVector3Array()
	var up := PackedVector3Array()
	var idx := PackedInt32Array()
	for z in n + 1:
		for x in n + 1:
			var px := clampf(-512.0 + x * COARSE, -511.0, 511.0)
			var pz := clampf(-512.0 + z * COARSE, -511.0, 511.0)
			v.append(Vector3(px, land.ground(px, pz) - 0.35, pz))
			var e := float(COARSE)
			up.append(Vector3(land.ground(maxf(px - e, -511.0), pz) - land.ground(minf(px + e, 511.0), pz), 2.0 * e, land.ground(px, maxf(pz - e, -511.0)) - land.ground(px, minf(pz + e, 511.0))).normalized())
	for z in n:
		for x in n:
			var a := z * (n + 1) + x
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = up
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var near: ShaderMaterial = load("res://world/mat/ground_land.tres")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/far.gdshader")
	for k: String in ["kinds", "splat", "blotch", "origin", "extent"]:
		mat.set_shader_parameter(k, near.get_shader_parameter(k))
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return mi


func _near() -> float:
	return NEAR * (1.9 if open else 1.0)


func _away() -> float:
	return FAR * (1.5 if open else 1.0)


# ---------------------------------------------------------------- squares that come and go

## Called while playing. where: the hero.
## see: the middle of what must be there, when he looks somewhere through his binoculars.
func follow(body: Vector3, delta: float, see := Vector3.INF) -> void:
	var where := body if see == Vector3.INF else see
	_lay_tiles(where)
	land.look(where)
	_look -= delta
	if _look <= 0.0:
		_look = 0.18
		_rooms(body)
	if _jobs.size():
		# A little at a time, so nothing jerks.
		var t := Time.get_ticks_usec()
		while _jobs.size() and Time.get_ticks_usec() - t < BUDGET:
			(_jobs.pop_front() as Callable).call()
		return
	for k: Vector2i in _chunks.keys():
		if _far(k, where) > _away():
			_lift(k)
			return
	var k := _wanted(where)
	if k.x >= 0:
		_plan(k)


func _wanted(where: Vector3) -> Vector2i:
	var best := _near()
	var out := Vector2i(-1, -1)
	var c := land.key_at(where)
	var wide := 2 if open else 1
	for x in range(-wide, wide + 1):
		for z in range(-wide, wide + 1):
			var k := c + Vector2i(x, z)
			if k.x >= 0 and k.y >= 0 and k.x < 16 and k.y < 16 and not _chunks.has(k) and _far(k, where) < best:
				best = _far(k, where)
				out = k
	return out


static func _far(k: Vector2i, p: Vector3) -> float:
	var x := -512.0 + k.x * 64.0
	var z := -512.0 + k.y * 64.0
	return Vector2(maxf(maxf(x - p.x, p.x - x - 64.0), 0.0), maxf(maxf(z - p.z, p.z - z - 64.0), 0.0)).length()


func _lift(k: Vector2i) -> void:
	var root: Node3D = _chunks[k]
	_chunks.erase(k)
	homes = homes.filter(func(h: Dictionary) -> bool: return not root.is_ancestor_of(h.node))
	root.queue_free()


## Everything round a place, before the picture opens: at the start, and when the hero comes to himself somewhere else.
func settle(where: Vector3) -> void:
	_finish()
	land.look(where, true)
	for k: Vector2i in _chunks.keys():
		if _far(k, where) > _away():
			_lift(k)
	var k := _wanted(where)
	while k.x >= 0:
		_plan(k)
		_finish()
		k = _wanted(where)
	_lay_tiles(where)
	_rooms(where)


func _finish() -> void:
	while _jobs.size():
		(_jobs.pop_front() as Callable).call()


static func mesh_of(what: String) -> Mesh:
	var p := "res://world/mesh/places_%s.res" % what
	return load(p if ResourceLoader.exists(p) else "res://world/mesh/props_%s.res" % what)


func _spread(mesh: Mesh, buf: PackedFloat32Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = buf.size() / 12
	mm.buffer = buf
	return mm


func _body(layer := 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	return b


func _box(size: Vector3) -> BoxShape3D:
	if not _shapes.has(size):
		var b := BoxShape3D.new()
		b.size = size
		_shapes[size] = b
	return _shapes[size]


## A square is put together piece by piece. Not in a worker thread: Godot's renderer does not promise that this is safe.
func _plan(k: Vector2i) -> void:
	var key := "%d_%d" % [k.x, k.y]
	var root := Node3D.new()
	root.name = "C%d_%d" % [k.x, k.y]
	get_node("Valley").add_child(root)
	_chunks[k] = root
	var put := func(make: Callable) -> void:
		_jobs.append(func() -> void:
			if is_instance_valid(root):
				var n: Node3D = make.call()
				if n:
					root.add_child(n))
	# What stops people and hides them comes first, the grass last.
	if land.trunks.has(key):
		put.call(_trunks_of.bind(land.trunks[key]))
	var rest := []
	for t: Array in land.things.get(key, []):
		if land.buildings.has(t[0]):
			put.call(_house_of.bind(t))
		else:
			rest.append(t)
	if rest.size():
		put.call(_solid_of.bind(rest))
		put.call(_stuff_of.bind(rest))
	if land.wire.has(key):
		put.call(_fence_of.bind(land.wire[key]))
	put.call(_river_of.bind(k))
	var green: Dictionary = land.index.get(key, {})
	for small: bool in [false, true]:
		for what: String in green:
			if _is_small(what) == small:
				put.call(_plants_of.bind(what, green[what]))


static func _is_small(what: String) -> bool:
	return _is(what, GRASS) or what.contains("rock") or what.contains("flower")


static func _is(what: String, names: Array) -> bool:
	return names.any(func(n: String) -> bool: return what.contains(n))


## What a man hides in stays thick enough to be believed.
func _share(what: String) -> float:
	return maxf(_part, 0.6) if what.contains("tuft_a") or what.contains("reed") else _part


func _plants_of(what: String, at: Array) -> Node3D:
	var buf := land.green.slice(int(at[0]), int(at[0]) + int(at[1]))
	var mesh: Mesh = load("res://world/mesh/%s.res" % what.replace("/", "_"))
	var mm := _spread(mesh, buf)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if _is_small(what):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("small", true)
		mi.visibility_range_end = SMALL if open else 0.0
	if _is(what, GRASS):
		var p := _share(what)
		mm.visible_instance_count = -1 if p >= 1.0 else ceili(mm.instance_count * p)
		mi.set_meta("tuft", what)
	if _is(what, TREES):
		var si := MultiMeshInstance3D.new()
		si.multimesh = _spread(_bare(mesh), buf)
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(si)
	return mi


func _trunks_of(list: Array) -> Node3D:
	var b := _body()
	if not _shapes.has("trunk"):
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.24
		cyl.height = 4.0
		_shapes["trunk"] = cyl
	for t: Array in list:
		var cs := CollisionShape3D.new()
		cs.shape = _shapes["trunk"]
		cs.position = Vector3(t[0], t[1] + 1.8, t[2])
		b.add_child(cs)
	return b


static func _stand(t: Array) -> Transform3D:
	var basis := Basis(Vector3.UP, deg_to_rad(t[4])) * Basis(Vector3.BACK, deg_to_rad(t[6]))
	return Transform3D(basis, Vector3(t[1], t[2], t[3]))


func _solid_of(list: Array) -> Node3D:
	var solid := _body()
	for t: Array in list:
		var what: String = t[0]
		var tr := _stand(t)
		var cs := CollisionShape3D.new()
		if HIGH.has(what):
			cs.shape = _box(Vector3(HALF[what][0] * 2.0 * t[5], HIGH[what], HALF[what][1] * 2.0 * t[5]))
			cs.transform = Transform3D(tr.basis, tr.origin + tr.basis.y * HIGH[what] * 0.5)
		elif what in SHAPED:
			if not _shapes.has(what):
				_shapes[what] = mesh_of(what).create_trimesh_shape()
			cs.shape = _shapes[what]
			cs.transform = Transform3D(tr.basis.scaled_local(Vector3.ONE * float(t[5])), tr.origin)
		else:
			cs.free()
			continue
		solid.add_child(cs)
	return solid


func _stuff_of(list: Array) -> Node3D:
	var many := {}
	var stuff := Node3D.new()
	for t: Array in list:
		var what: String = t[0]
		var tr := _stand(t)
		tr.basis = tr.basis.scaled_local(Vector3.ONE * float(t[5]))
		if what == "flag":
			var k := Vector2i(roundi(t[1]), roundi(t[3]))
			var pole := MeshInstance3D.new()
			pole.mesh = mesh_of(what)
			pole.transform = tr
			_dress_pole(pole, _cloth.get(k, "flag"))
			pole.set_meta("pole", k)
			stuff.add_child(pole)
			continue
		if what in BLOWN:
			var m := MeshInstance3D.new()
			m.mesh = mesh_of(what)
			m.set_meta("target", Vector2i(roundi(t[1]), roundi(t[3])))
			m.set_meta("whole", tr)
			m.set_meta("what", what)
			_ruin(m)
			stuff.add_child(m)
			continue
		if not many.has(what):
			many[what] = []
		many[what].append(tr)
	for what: String in many:
		var all: Array = many[what]
		var shade := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if what in NO_SHADOW else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if all.size() == 1:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh_of(what)
			mi.transform = all[0]
			mi.cast_shadow = shade
			stuff.add_child(mi)
		else:
			var buf := PackedFloat32Array()
			for tr: Transform3D in all:
				var b := tr.basis
				buf.append_array([b.x.x, b.y.x, b.z.x, tr.origin.x, b.x.y, b.y.y, b.z.y, tr.origin.y, b.x.z, b.y.z, b.z.z, tr.origin.z])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = _spread(mesh_of(what), buf)
			mi.cast_shadow = shade
			stuff.add_child(mi)
	return stuff


static func _dress_pole(pole: MeshInstance3D, cloth: String) -> void:
	for i in pole.mesh.get_surface_count():
		var m := pole.mesh.surface_get_material(i)
		if m and m.resource_path.get_file() == "flag.tres":
			pole.set_surface_override_material(i, null if cloth == "flag" else load("res://world/mat/%s.tres" % cloth))


## Black and out of its place when it has been blown up, as it was otherwise.
func _ruin(m: MeshInstance3D) -> void:
	var whole: Transform3D = m.get_meta("whole")
	var gone: bool = _burnt.has(m.get_meta("target"))
	m.material_override = load("res://world/mat/charred.tres") if gone else null
	if not gone:
		m.transform = whole
		return
	match m.get_meta("what"):
		"mast": m.transform = Transform3D(whole.basis * Basis(Vector3.BACK, -1.38), whole.origin + Vector3(0, 0.25, 0))
		"fuel": m.transform = Transform3D(whole.basis * Basis(Vector3.RIGHT, 0.22) * Basis(Vector3.BACK, 0.16), whole.origin - Vector3(0, 0.35, 0))
		_: m.transform = Transform3D(whole.basis * Basis(Vector3.BACK, 0.20) * Basis(Vector3.RIGHT, 0.09), whole.origin - Vector3(0, 0.45, 0))


## Blown up (on), or standing again; also when the hero comes back later.
func wreck(at: Vector3, on: bool) -> void:
	var k := Vector2i(roundi(at.x), roundi(at.z))
	if on:
		_burnt[k] = true
	else:
		_burnt.erase(k)
	for m: MeshInstance3D in get_node("Valley").find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("target") and m.get_meta("target") == k:
			_ruin(m)


## Another flag goes up at this spot, now and whenever the hero comes back.
func banner(at: Vector3, cloth: String) -> void:
	var k := Vector2i(roundi(at.x), roundi(at.z))
	_cloth[k] = cloth
	for m: MeshInstance3D in get_node("Valley").find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("pole") and m.get_meta("pole") == k:
			_dress_pole(m, cloth)


func _fence_of(list: Array) -> Node3D:
	var buf := PackedFloat32Array()
	# Wire stops people, not bullets.
	var body := _body(8)
	for w: Array in list:
		var b := Basis(Vector3.UP, deg_to_rad(w[3]))
		buf.append_array([b.x.x, b.y.x, b.z.x, w[0], b.x.y, b.y.y, b.z.y, w[1], b.x.z, b.y.z, b.z.z, w[2]])
		var cs := CollisionShape3D.new()
		cs.shape = _box(Vector3(4.05, 1.2, 0.9))
		cs.transform = Transform3D(b, Vector3(w[0], w[1] + 0.6, w[2]))
		body.add_child(cs)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _spread(mesh_of("wire"), buf)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	return body


func _house_of(t: Array) -> Node3D:
	var info: Dictionary = land.buildings[t[0]]
	var node := Node3D.new()
	node.position = Vector3(t[1], t[2], t[3])
	node.rotation.y = deg_to_rad(t[4])
	var base := MeshInstance3D.new()
	base.mesh = mesh_of(t[0])
	node.add_child(base)
	var top := MeshInstance3D.new()
	top.mesh = mesh_of(String(t[0]) + "_top")
	node.add_child(top)
	var inside := Node3D.new()
	inside.visible = false
	node.add_child(inside)
	var body := _body()
	for w: Array in info.walls:
		var cs := CollisionShape3D.new()
		cs.shape = _box(Vector3(w[2], float(w[4]) + 0.5, w[3]))
		cs.position = Vector3(w[0], float(w[4]) * 0.5 - 0.25, w[1])
		body.add_child(cs)
	# The roof stops a grenade and a bullet from above, and hides who is under it from nobody.
	node.add_child(body)
	var boxes: Array[Dictionary] = []
	var house_id := "%d_%d" % [t[1], t[3]]
	for i in info.stuff.size():
		var s: Array = info.stuff[i]
		var mi := MeshInstance3D.new()
		mi.mesh = mesh_of(Boxes.model(s[0]) if s.size() > 5 else s[0])
		mi.position = Vector3(s[1], s[4], s[2])
		mi.rotation.y = deg_to_rad(s[3])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inside.add_child(mi)
		if s.size() > 5:
			boxes.append(_box_of(mi, s, "%s_b%d" % [house_id, i], node))
	var turned := absf(sin(deg_to_rad(t[4]))) > 0.5
	var w: float = info.d if turned else info.w
	var d: float = info.w if turned else info.d
	homes.append({"node": node, "top": top, "inside": inside, "name": t[0], "rect": Rect2(t[1] - w * 0.5, t[3] - d * 0.5, w, d), "id": house_id, "at": node.position, "deg": float(t[4]), "boxes": boxes})
	return node


## A piece of furniture that opens: its doors, drawers and lid are meshes of their own, hung where their hinges are.
func _box_of(mi: MeshInstance3D, s: Array, id: String, node: Node3D) -> Dictionary:
	var kind: Dictionary = Boxes.ALL[s[0]]
	var parts := []
	for q: Array in kind.parts:
		var p := MeshInstance3D.new()
		p.mesh = mesh_of(String(s[0]) + "__" + q[0])
		p.position = q[1]
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(p)
		parts.append(p)
	var tr := Transform3D(Basis(Vector3.UP, node.rotation.y), node.position) * mi.transform
	var b := {"id": id, "what": s[0], "table": s[5], "at": tr.origin, "front": tr * Vector3(0, 0, kind.front), "top": tr * Vector3(0, mi.mesh.get_aabb().end.y + 0.25, 0), "parts": parts, "open": false}
	if opened.has(id):
		open_box(b, false)
	return b


## What he has opened stays open: Land tells which when the land is made.
var opened := {}


func open_box(b: Dictionary, slowly: bool) -> void:
	if b.get("open", false):
		return
	b["open"] = true
	opened[b.id] = true
	var kind: Dictionary = Boxes.ALL[b.what]
	for i in b.parts.size():
		var p: MeshInstance3D = b.parts[i]
		if not is_instance_valid(p):
			continue
		var q: Array = kind.parts[i]
		var to_turn := Vector3.ZERO
		var to: Vector3 = q[1]
		match q[2]:
			"turn": to_turn.y = q[3]
			"lid": to_turn.x = q[3]
			"slide": to.z += q[3]
			"aside":
				to += Vector3(0.10, 0.02, q[3])
				to_turn = Vector3(0.10, 0.35, 0)
		if slowly:
			var t := p.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			t.tween_property(p, "rotation", to_turn, 0.55).set_delay(i * 0.12)
			t.tween_property(p, "position", to, 0.50).set_delay(i * 0.12)
		else:
			p.rotation = to_turn
			p.position = to


## It has been filled again: closed as before.
func close_box(b: Dictionary) -> void:
	opened.erase(b.id)
	b["open"] = false
	for i in b.parts.size():
		if is_instance_valid(b.parts[i]):
			b.parts[i].rotation = Vector3.ZERO
			b.parts[i].position = Boxes.ALL[b.what].parts[i][1]


func _river_of(k: Vector2i) -> MeshInstance3D:
	var z0 := k.y * 64
	var x0 := -512.0 + k.x * 64.0
	var mid := land.river_x[z0 + 32]
	if mid < x0 or mid >= x0 + 64.0 or z0 > 940:
		return null
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var up := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in 33:
		var z := mini(z0 + i * 2, 1024)
		var x := land.river_x[z]
		var a := land.river_x[maxi(z - 2, 0)]
		var b := land.river_x[mini(z + 2, 1024)]
		var side := Vector3(4.0, 0, -(b - a)).normalized()
		for j in 5:
			v.append(Vector3(x, land.river[z] - 0.02, z - 512.0) + side * (j - 2) * 2.45)
			uv.append(Vector2(-z, j / 4.0))
			up.append(Vector3.UP)
		if i < 32:
			for j in 4:
				var q := i * 5 + j
				idx.append_array([q, q + 1, q + 5, q + 1, q + 6, q + 5])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = up
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, load("res://world/mat/river.tres"))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The roof is lifted off the house he is in, and furniture is only there when he is close.
func _rooms(where: Vector3) -> void:
	home = {}
	var p := Vector2(where.x, where.z)
	for h in homes:
		var r: Rect2 = h.rect
		var here: bool = r.grow(-0.05).has_point(p) and where.y < h.at.y + 2.0
		if here:
			home = h
		h.top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if here and not open else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		h.inside.visible = r.grow(9.0).has_point(p)


func thin(part: float) -> void:
	# The meadows of the open land are thicker than the story's: a phone draws a little less of them, about as many blades as in the village.
	_asked = part
	_part = part if part >= 1.0 else part * (0.85 if not open else 0.6)
	for m: MultiMeshInstance3D in get_node("Valley").find_children("*", "MultiMeshInstance3D", true, false):
		if m.has_meta("tuft"):
			var k := _share(m.get_meta("tuft"))
			m.multimesh.visible_instance_count = -1 if k >= 1.0 else ceili(m.multimesh.instance_count * k)


# ---------------------------------------------------------------- the hour

## The air of each region: mist, how far it lets one see, sun, how light the shade is, colour. In the order of LandData.REGIONS.
const AIR := [
	{"fog": Color(0.50, 0.57, 0.61), "near": 21.0, "far": 84.0, "sun": Color(0.95, 0.97, 1.0), "light": 0.94, "shade": 1.5, "full": 1.06},
	{"fog": Color(0.74, 0.63, 0.50), "near": 25.0, "far": 96.0, "sun": Color(1.0, 0.96, 0.88), "light": 1.04, "shade": 0.95, "full": 1.00},
	{"fog": Color(0.62, 0.62, 0.60), "near": 26.0, "far": 100.0, "sun": Color(1, 1, 1), "light": 1.0, "shade": 1.0, "full": 1.10},
	{"fog": Color(0.55, 0.64, 0.60), "near": 21.0, "far": 88.0, "sun": Color(0.97, 1.0, 0.95), "light": 0.97, "shade": 1.08, "full": 1.12},
	{"fog": Color(0.66, 0.71, 0.74), "near": 32.0, "far": 118.0, "sun": Color(1.0, 0.99, 0.97), "light": 1.07, "shade": 1.0, "full": 1.06}]
## How much of each region is in the air now.
var airs: Array[float] = []


## He walks from one region into another: the light follows him within half a minute.
func breathe(where: Vector3, dt: float) -> void:
	var here := land.region_at(where)
	if airs.is_empty():
		for i in AIR.size():
			airs.append(1.0 if i == here else 0.0)
		return
	for i in AIR.size():
		airs[i] = move_toward(airs[i], 1.0 if i == here else 0.0, dt / 14.0)


func _air(what: String) -> Variant:
	var sum := 0.0
	var out: Variant = null
	for i in airs.size():
		if airs[i] > 0.0:
			sum += airs[i]
			out = AIR[i][what] * airs[i] if out == null else out + AIR[i][what] * airs[i]
	return AIR[2][what] if out == null else out / sum


static func gloom_at(h: float) -> float:
	return clampf(1.0 - smoothstep(4.8, 6.6, h) + smoothstep(18.8, 20.6, h), 0.0, 1.0)


func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	gloom = gloom_at(hour)
	var fresh := Quality.engine_now() == "new"
	# Low sun, warm light: at eight in the morning less than at the edge of the night.
	var low := clampf(gloom * 2.0, 0.0, 1.0)
	if gloom < 0.5:
		sun.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(52.0), 0)
		sun.light_color = Color(1.0, 0.90, 0.74).lerp(Color(1.0, 0.52, 0.30), low)
		sun.light_color *= _air("sun")
		sun.light_energy = lerpf(2.3 * float(_air("light")), 0.0, low * low)
		sun.directional_shadow_max_distance = 40.0
	else:
		var m := (gloom - 0.5) * 2.0
		sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(-38.0), 0)
		sun.light_color = Color(0.62, 0.76, 1.0)
		sun.light_energy = lerpf(0.0, 0.70 if fresh else 0.48, m)
		sun.directional_shadow_max_distance = 32.0
	env.background_color = Color(0.60, 0.60, 0.58).lerp(Color(0.030, 0.045, 0.075), gloom)
	env.ambient_light_color = Color(0.50, 0.465, 0.42).lerp(Color(0.34, 0.44, 0.60), gloom)
	env.ambient_light_energy = lerpf(0.70 * float(_air("shade")), 0.34 if fresh else 0.22, gloom)
	var mist: Color = _air("fog")
	mist.a = 1.0
	env.fog_light_color = mist.lerp(Color(0.70, 0.48, 0.36), low * (1.0 - gloom)).lerp(Color(0.042, 0.062, 0.100), smoothstep(0.25, 1.0, gloom))
	env.fog_depth_begin = lerpf(_air("near"), 20.0, gloom)
	env.fog_depth_end = lerpf(_air("far"), 82.0, gloom)
	if open:
		env.fog_depth_begin *= 1.1
		env.fog_depth_end *= 2.4
	env.glow_intensity = lerpf(0.55, 0.8, gloom)
	env.adjustment_saturation = lerpf(_air("full"), 1.0, gloom)
	env.adjustment_contrast = lerpf(1.24, 1.12, gloom) if fresh else lerpf(1.06, 1.04, gloom)
	RenderingServer.global_shader_parameter_set("night", gloom)

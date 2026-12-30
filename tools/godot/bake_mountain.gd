extends "res://tools/godot/bake_world.gd"
## Builds the mountain of chapter two with the valley's tools.
##   godot --headless -s tools/godot/bake_mountain.gd && python3 tools/blender/bake_ground.py mountain
## South to north: the cave in the cedars, the stream and its ravine, the hut on the meadow, the ledges, the pass, the gorge.

const SPOTS := [
	# The shepherd's hut and its yard: walls to fight behind.
	["house_a", 22.0, -21.5, 180.0], ["wall_a", 11.5, -9.0, 4.0], ["wall_b", 16.2, -7.6, 14.0], ["wall_a", 25.0, -8.0, -8.0], ["wall_b", 7.6, -13.6, 84.0], ["wall_a", 8.0, -20.6, 92.0], ["wall_b", 30.6, -12.4, 100.0],
	["wall_a", 14.4, -14.2, 10.0], ["well", 27.0, -14.6, 0.0], ["haystack", 13.0, -24.0, 0.0], ["haystack", 10.0, -26.6, 50.0], ["woodpile", 18.0, -18.2, 8.0], ["cart", 19.6, -11.0, 70.0],
	["pen", 32.0, -23.0, 0.0], ["pen", 36.2, -23.0, 0.0], ["pen", 30.0, -25.2, 90.0], ["pen", 38.2, -25.2, 90.0], ["pen", 32.0, -27.4, 0.0], ["pen", 36.2, -27.4, 0.0],
	# The mule road up to the pass.
	["wall_b", -16.0, -34.6, 20.0], ["wall_a", -33.6, -46.0, 78.0], ["bags_a", -21.5, -52.4, 24.0], ["bags_a", -26.8, -55.0, 40.0],
	# The post on the pass.
	["tower", -23.0, -64.0, 180.0], ["tent_b", -21.0, -74.6, 90.0], ["tent_a", 1.6, -63.0, 90.0], ["tent_a", 2.4, -70.4, 90.0], ["flag", -14.6, -68.0, 0.0], ["bags_a", -12.6, -58.6, 0.0], ["bags_a", -5.6, -58.2, 6.0],
	["bags_a", -11.4, -80.4, 0.0], ["bags_a", -4.6, -80.4, 0.0], ["bags_a", 6.8, -77.4, 80.0], ["woodpile", -16.4, -78.6, 90.0],
	# Beyond the gorge.
	["cairn", -5.4, -104.6, 0.0], ["cairn", -12.0, -110.0, 0.0],
	# Marks along the mule road.
	["cairn", -35.6, 94.0, 0.0], ["cairn", -9.6, 74.6, 0.0], ["cairn", -33.0, 27.4, 0.0], ["cairn", -38.6, -4.6, 0.0], ["cairn", 40.0, -8.4, 0.0], ["cairn", 44.4, -34.0, 0.0],
]
const THINGS := [
	["fire_pit", -44.0, 101.0, 0.0, 0.0, 0.8], ["crate_ammo", -47.6, 101.4, 30.0, 0.0, 0.6], ["crate_wood", -42.0, 104.2, 10.0, 0.0, 0.5], ["bucket", -45.6, 103.4, 0.0, 0.0, 0.0],
	["bucket", 26.0, -13.2, 0.0, 0.0, 0.0], ["jar", 27.6, -19.6, 0.0, 0.0, 0.0], ["jar", 28.1, -19.2, 60.0, 0.0, 0.0], ["basket", 18.9, -18.0, 0.0, 0.0, 0.0], ["crate_wood", 20.0, -16.8, 15.0, 0.0, 0.5], ["spade", 12.6, -21.0, 30.0, 0.0, 0.0],
	["fire_pit", -8.0, -65.6, 0.0, 0.0, 0.8], ["table", -15.6, -72.6, 90.0, 0.0, 1.2], ["lantern", -15.6, -72.0, 0.0, 0.76, 0.0], ["crate_ammo", -2.0, -66.6, 20.0, 0.0, 0.9], ["crate_wood", -1.4, -75.6, 40.0, 0.0, 0.5], ["crate_wood", -0.6, -74.8, 10.0, 0.0, 0.5],
	["barrel", -18.0, -61.6, 0.0, 0.0, 0.4], ["barrel", -17.2, -61.2, 0.0, 0.0, 0.4], ["compressor", -19.4, -66.8, 90.0, 0.0, 0.9], ["jerrycan", -18.0, -67.8, 0.0, 0.0, 0.0], ["crate_ammo", -9.8, -78.6, 80.0, 0.0, 0.9],
	["lantern", -11.6, 60.4, 0.0, 0.0, 0.0], ["lantern", -31.4, 27.2, 0.0, 0.0, 0.0], ["lantern", -10.9, -81.4, 0.0, 0.0, 0.0], ["lantern", 0.2, -66.9, 0.0, 0.0, 0.0], ["lantern", 24.1, -18.3, 0.0, 0.0, 0.0], ["crate_ammo", 39.0, -4.6, 0.0, 0.0, 0.6],
	["dead_trunk", -26.0, 90.0, 30.0, 0.12, 0.0], ["dead_trunk", 4.0, 74.0, 100.0, 0.12, 0.0], ["dead_trunk", -2.0, 92.0, 160.0, 0.12, 0.0], ["dead_trunk", 46.0, -50.0, 60.0, 0.12, 0.0], ["stump", -31.0, 82.0, 0.0, 0.0, 0.7], ["stump", -16.0, 94.0, 0.0, 0.0, 0.7], ["stump", 12.0, 78.0, 0.0, 0.0, 0.7],
]
## Boulders that must be there: something to crouch behind along both ways.
const COVERS := [[-36, 86, 1.2], [-28, 78, 1.1], [-18, 88, 1.3], [-6, 80, 1.2], [4, 86, 1.0], [-2, 66, 1.2], [14, 70, 1.1], [-18, 62, 1.0], [12, 52, 0.9], [22, 41, 0.9], [30, 30, 1.0], [33, 24, 0.9], [40, 14, 1.2], [44, 2, 1.1], [33, -3, 1.1], [2, -16, 1.2], [-4, -8, 1.2], [0, -24, 1.1],
	[-12, -29, 1.2], [-24, -38, 1.2], [-36, -40, 1.2], [-31, -52, 1.0], [-14, -48, 1.3], [-4, -52, 1.1], [36, -31, 1.1], [49, -38, 1.2], [44, -47, 1.0], [38, -57, 1.2], [30, -62, 1.1], [21, -60, 1.2], [15, -68, 1.1], [10, -72, 1.0], [9, -80, 1.2], [-30, -70, 1.2], [-28, -80, 1.2]]
const CAMP := Vector2(-46, 104)
const MULE := [Vector2(-46, 103), Vector2(-38, 92), Vector2(-24, 84), Vector2(-12, 73), Vector2(-5, 60), Vector2(-14, 45), Vector2(-29, 30), Vector2(-41, 14), Vector2(-42, 0), Vector2(-28, -9), Vector2(-8, -12), Vector2(6, -11), Vector2(14, -11.5)]
const FALLS := [Vector2(32, 21), Vector2(35, 14), Vector2(40, 5), Vector2(41, -4), Vector2(34, -10), Vector2(24, -11.5)]
const UPROAD := [Vector2(6, -17), Vector2(-6, -26), Vector2(-20, -33), Vector2(-31, -42), Vector2(-28, -53), Vector2(-16, -61), Vector2(-9, -70), Vector2(-8, -84)]
const LEDGE := [Vector2(26, -26), Vector2(38, -29), Vector2(47, -40), Vector2(43, -53), Vector2(30, -65), Vector2(14, -72), Vector2(2, -78), Vector2(-7, -82)]
const BEYOND := [Vector2(-8, -98), Vector2(-8, -106), Vector2(-17, -114), Vector2(-24, -122)]
const WATER := [Vector2(26.5, 13.4), Vector2(28, 18), Vector2(25, 26), Vector2(26, 35), Vector2(16, 45), Vector2(7, 56), Vector2(-9, 64), Vector2(-33, 62), Vector2(-60, 67), Vector2(-90, 63), Vector2(-109, 69)]
## The spring above the fall.
const SPRING := [Vector2(18, -1), Vector2(23, 2.5), Vector2(26, 7), Vector2(26.5, 9.8)]
const HUT := Vector2(19, -15)
const PASS := Vector2(-9, -67)
const SPAN := Vector2(-8, -91)


func _initialize() -> void:
	world = "mountain"
	rng.seed = 1957
	hill.seed = 23
	hill.frequency = 0.014
	hill.fractal_octaves = 4
	fine.seed = 31
	fine.frequency = 0.08
	data.origin = Vector2(X0, Z0)
	data.size = Vector2i(W, D)
	data.heights.resize(W * D)
	data.blocked.resize(W * D)
	root_node.name = "Valley"
	_heights()
	_materials()
	_ground()
	_block_slopes()
	for p: Array in SPOTS:
		_place(p[0], p[1], p[2], p[3])
	for p: Array in THINGS:
		_prop(p[0], p[1], p[2], p[3], p[4], p[5])
	_cave()
	_rope_bridge()
	_big_lamp()
	# Kept for night.gd, which hangs it on the soldiers.
	_mesh("res://art/places/torch.glb")
	_nature()
	_lawn()
	_stream()
	_mist()
	_marks()
	_layout()
	_own(root_node)
	var scene := PackedScene.new()
	scene.pack(root_node)
	ResourceSaver.save(scene, "res://world/mountain.scn", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(data, "res://world/mountain_data.res", ResourceSaver.FLAG_COMPRESS)
	_check()
	root_node.free()
	quit()


## Every place the story needs can be walked to, and the short cuts that would spoil it are closed.
func _check() -> void:
	data.prepare()
	var legs := [["camp to water", CAMP, Vector2(7, 56)], ["camp by the mule road", CAMP, Vector2(-41, 10)], ["up the water", Vector2(7, 56), Vector2(34, 13)], ["falls to hut", Vector2(34, 13), HUT], ["mule road to hut", Vector2(-41, 10), HUT],
		["hut to pass by road", HUT, Vector2(-12, -63)], ["hut to ledge", HUT, Vector2(46, -42)], ["ledge to pass", Vector2(46, -42), Vector2(4, -77)], ["over the bridge", Vector2(-8, -80), Vector2(-8, -104)]]
	for l: Array in legs:
		var a := Vector3(l[1].x, 0, l[1].y)
		var b := Vector3(l[2].x, 0, l[2].y)
		var p := data.path(a, b)
		var n := 0.0
		var at := a
		for q in p:
			n += Vector2(q.x - at.x, q.z - at.z).length()
			at = q
		print("LOG way ", l[0], ": ", "NONE" if p.is_empty() else "%.0f m (straight %.0f)" % [n, l[1].distance_to(l[2])])
	print("LOG mountain saved: ", FileAccess.get_file_as_bytes("res://world/mountain.scn").size() / 1024, " KB, free cells ", data.blocked.count(0), ", hides ", data.hides.size(), ", cover ", data.cover.size(), ", heights ", data.height(CAMP.x, CAMP.y), " ", data.height(HUT.x, HUT.y), " ", data.height(PASS.x, PASS.y), " bottom ", data.height(-8, -91))


func _places() -> Array:
	return SPOTS


func _lines() -> Dictionary:
	return {"road": [], "track": MULE + [], "trails": UPROAD, "falls": FALLS, "ledge": LEDGE, "beyond": BEYOND, "water": WATER}


func _ways(p: Vector2) -> float:
	return minf(minf(_along(MULE, p), _along(FALLS, p)), minf(minf(_along(UPROAD, p), _along(LEDGE, p)), _along(BEYOND, p)))


static func _gorge(x: float) -> float:
	return -91.0 + (sin(x * 0.07) * 4.0 + sin(x * 0.031 + 2.0) * 3.0) * smoothstep(5.0, 22.0, absf(x + 8.0))


## Two walls of rock across the mountain; the only ways up are where they open.
func _step(x: float, z: float, at: float, gaps: Array, high: float) -> float:
	var open := 0.0
	for g: Array in gaps:
		open = maxf(open, smoothstep(g[1] * 2.0, g[1], absf(x - g[0])))
	var half := lerpf(1.7, 12.0, open)
	return high * smoothstep(at + half, at - half, z)


func _raw(x: float, z: float) -> float:
	var h := 3.0 + clampf((108.0 - z) / 190.0, 0.0, 1.0) * 23.0 + hill.get_noise_2d(x, z) * 5.5 + fine.get_noise_2d(x, z) * 0.35
	h += _step(x, z, 7.0 + sin(x * 0.06) * 4.0, [[38.0, 5.0], [-42.0, 5.0]], 5.0)
	h += _step(x, z, -41.0 + sin(x * 0.05 + 1.0) * 4.0, [[-30.0, 5.0], [46.0, 4.0]], 5.5)
	# Hogbacks that cut up the forest and the slopes.
	h += _bump(x, z, -62, 84, 13, 16, 7.0) + _bump(x, z, 34, 80, 14, 18, 8.0) + _bump(x, z, 10, 30, 11, 9, 5.0) + _bump(x, z, 58, 24, 16, 20, 9.0) + _bump(x, z, -14, 22, 13, 9, 4.5) + _bump(x, z, 10, -46, 15, 9, 6.0) + _bump(x, z, -56, -24, 14, 18, 8.0) + _bump(x, z, 66, -40, 14, 30, 10.0) + _bump(x, z, -48, -70, 14, 14, 8.0)
	var ex := maxf(absf(x) - 70.0, 0.0) / 36.0
	var ez := maxf(maxf(z - 112.0, -118.0 - z), 0.0) / 14.0
	var e := maxf(ex, ez) + hill.get_noise_2d(x * 1.7 + 90.0, z * 1.7) * 0.30
	h += smoothstep(0.12, 1.0, e) * (20.0 + hill.get_noise_2d(x * 2.0, z * 2.0 + 300.0) * 12.0)
	return h


func _heights() -> void:
	var pass_h := _raw(PASS.x, PASS.y) + 1.0
	var flats := [[CAMP.x, CAMP.y, 9.0, _raw(CAMP.x, CAMP.y)], [HUT.x, HUT.y, 15.0, _raw(HUT.x, HUT.y)], [PASS.x, PASS.y, 18.0, pass_h], [-8.0, -104.0, 7.0, pass_h], [-8.0, -84.0, 7.0, pass_h]]
	for iz in D:
		for ix in W:
			var x := X0 + ix
			var z := Z0 + iz
			var h := _raw(x, z)
			for f: Array in flats:
				var d := Vector2(x - f[0], z - f[1]).length()
				h = lerpf(h, f[3] + fine.get_noise_2d(x, z) * 0.22, smoothstep(f[2] * 1.6, f[2] * 0.85, d))
			data.heights[iz * W + ix] = h
	_smooth_line(MULE, 3.0)
	_smooth_line(UPROAD, 3.2)
	_smooth_line(BEYOND, 3.0)
	# The stream has cut itself in: shallow where the mule road crosses, a ravine further up.
	var bed := data.heights.duplicate()
	for iz in D:
		for ix in W:
			var p := Vector2(X0 + ix, Z0 + iz)
			var d := _along(WATER, p)
			if d < 9.0:
				var deep := lerpf(1.3, 3.1, smoothstep(54.0, 40.0, p.y))
				var wide := lerpf(7.0, 4.6, smoothstep(54.0, 40.0, p.y))
				data.heights[iz * W + ix] = bed[iz * W + ix] - deep * smoothstep(wide, 2.3, d) + (fine.get_noise_2d(p.x * 2.0, p.y * 2.0) * 0.18 if d < 3.0 else 0.0)
			d = _along(SPRING, p)
			if d < 4.0:
				data.heights[iz * W + ix] = bed[iz * W + ix] - 0.7 * smoothstep(3.2, 1.0, d)
	_smooth_line(FALLS, 2.6)
	_smooth_line(LEDGE, 2.4)
	# Both ends of the bridge at one height, whatever the roads made of them.
	for iz in D:
		for ix in W:
			var x := X0 + ix
			var z := Z0 + iz
			var d := Vector2(maxf(absf(x + 8.0) - 2.5, 0.0), maxf(absf(absf(z + 91.0) - 9.0) - 2.5, 0.0)).length()
			if d < 5.0:
				data.heights[iz * W + ix] = lerpf(pass_h, data.heights[iz * W + ix], smoothstep(0.0, 5.0, d))
	# The gorge.
	for iz in D:
		for ix in W:
			var x := X0 + ix
			var z := Z0 + iz
			var d := absf(z - _gorge(x))
			if d < 9.0:
				data.heights[iz * W + ix] -= 15.0 * smoothstep(7.1, 5.6, d) + fine.get_noise_2d(x * 1.5, z * 1.5) * 1.2 * smoothstep(6.0, 5.0, d)


func _paint(p: Vector2) -> Color:
	var n := fine.get_noise_2d(p.x, p.y)
	var road := maxf(smoothstep(2.3, 0.9, _along(MULE, p)), maxf(smoothstep(2.4, 1.0, _along(UPROAD, p)), 0.85 * smoothstep(1.7, 0.5, minf(minf(_along(FALLS, p), _along(LEDGE, p)), _along(BEYOND, p)))))
	road = maxf(road, smoothstep(17.0, 9.0, p.distance_to(PASS)) * (0.52 + n * 0.55))
	road = maxf(road, smoothstep(9.0, 4.0, p.distance_to(HUT + Vector2(1, 1))) * (0.40 + n * 0.55))
	road = maxf(road, smoothstep(7.0, 3.0, p.distance_to(CAMP + Vector2(2, -3))) * (0.45 + n * 0.5))
	var green := clampf(0.50 + hill.get_noise_2d(p.x * 2.2 + 500.0, p.y * 2.2) * 1.2 + n * 0.3 - smoothstep(-30.0, -80.0, p.y) * 0.22, 0.0, 1.0)
	green = lerpf(green, 0.72, smoothstep(17.0, 9.0, p.distance_to(HUT)) * 0.7)
	var bed := smoothstep(4.0, 2.2, minf(_along(WATER, p), _along(SPRING, p) + 1.0) + n * 0.8)
	bed = maxf(bed, smoothstep(6.0, 4.6, absf(p.y - _gorge(p.x))))
	if bed > 0.3:
		road *= 1.0 - bed
	return Color(road, green * (1.0 - bed), 0.0, bed)


func _cave() -> void:
	for c: Array in [["cliff_a", -53.0, 110.5, 220.0, -1.4, 1.0], ["cliff_b", -45.5, 116.0, 5.0, -1.6, 1.0], ["cliff_a", -38.6, 111.0, 140.0, -1.4, 0.95], ["boulder_b", -51.0, 103.0, 60.0, -0.3, 1.2], ["boulder_a", -40.4, 107.0, 10.0, -0.2, 1.3]]:
		_prop(c[0], c[1], c[2], c[3], c[4], 2.6, c[5])
	var hole := MeshInstance3D.new()
	hole.name = "Mouth"
	var s := SphereMesh.new()
	s.radius = 2.0
	s.height = 3.6
	hole.mesh = s
	hole.material_override = mats["dark"]
	hole.scale = Vector3(0.9, 0.85, 0.45)
	hole.position = Vector3(CAMP.x + 0.4, data.height(CAMP.x, CAMP.y) - 0.6, CAMP.y + 8.2)
	root_node.add_child(hole)


func _rope_bridge() -> void:
	var top := data.height(-8, -83.2) + 0.03
	var holder := Node3D.new()
	holder.name = "Ropes"
	root_node.add_child(holder)
	for s: Array in [["Near", -83.55, 0.0], ["Far", -98.45, PI]]:
		var mi := MeshInstance3D.new()
		mi.name = s[0]
		mi.mesh = _mesh("res://art/places/rope_half.glb")
		mi.position = Vector3(SPAN.x, top, s[1])
		# The model reaches out along Blender's +y, which is -z here.
		mi.rotation.y = s[2]
		holder.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Deck"
	body.collision_layer = 1
	body.collision_mask = 0
	holder.add_child(body)
	var sag := func(z: float) -> float:
		var y := clampf(minf(-83.55 - z, z + 98.45), 0.0, 7.5)
		return top - 0.55 * (1.0 - pow(1.0 - y / 7.5, 2.0))
	var n := 12
	for i in n:
		var z0 := -83.2 - i * 15.6 / n
		var z1 := z0 - 15.6 / n
		var a := Vector3(SPAN.x, sag.call(z0), z0)
		var b := Vector3(SPAN.x, sag.call(z1), z1)
		for side: float in [0.0, -0.95, 0.95]:
			var cs := CollisionShape3D.new()
			cs.name = "S%d_%d" % [i, roundi(side)]
			var box := BoxShape3D.new()
			box.size = Vector3(1.9, 0.24, (b - a).length() + 0.06) if side == 0.0 else Vector3(0.12, 1.3, (b - a).length() + 0.06)
			cs.shape = box
			cs.transform = Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), (a + b) * 0.5 + Vector3(side, -0.12 if side == 0.0 else 0.6, 0))
			body.add_child(cs)
	# Nobody plans a way through the gorge, everybody may use the planks.
	for ix in W:
		for iz in D:
			if absf(Z0 + iz - _gorge(X0 + ix)) < 8.0:
				data.blocked[iz * W + ix] = 1
	for z in range(-101, -80):
		data.blocked[(z - int(Z0)) * W + int(SPAN.x - X0)] = 0
	data.marks["bridge"] = [SPAN.x, -83.2, -98.8, top]


func _big_lamp() -> void:
	# On the tower, over the rail.
	var mi := MeshInstance3D.new()
	mi.name = "BeamLamp"
	mi.mesh = _mesh("res://art/places/beam_lamp.glb")
	mi.position = Vector3(-23.0, data.height(-23.0, -64.0) + 5.75, -62.4)
	mi.rotation.y = PI
	root_node.add_child(mi)


func _nature() -> void:
	var sets := {}
	var put := func(key: String, p: Vector2, scale: float, tilt := 0.0, sink := 0.0) -> void:
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt))
		var k := "%s|%d|%d" % [key, floori((p.x - X0) / 40.0), floori((p.y - Z0) / 40.0)]
		if key.contains("tuft"):
			k = "%s|%d|%d" % [key, 500 + floori((p.x - X0) / 20.0), floori((p.y - Z0) / 20.0)]
		if not sets.has(k):
			sets[k] = []
		sets[k].append(Transform3D(b.scaled(Vector3.ONE * scale), Vector3(p.x, data.height(p.x, p.y) - sink, p.y)))
	var free := func(p: Vector2, gap: float) -> bool:
		return _ways(p) > gap and _along(WATER, p) > gap + 2.2 and absf(p.y - _gorge(p.x)) > 8.5 and p.distance_to(HUT) > 15.0 and p.distance_to(PASS) > 17.0 and p.distance_to(CAMP) > 8.5
	var any := func() -> Vector2:
		return Vector2(rng.randf_range(X0 + 4, X0 + W - 5), rng.randf_range(Z0 + 4, Z0 + D - 5))
	var woods := FastNoiseLite.new()
	woods.seed = 5
	woods.frequency = 0.03
	var trunks: Array[Vector2] = []
	for i in 14000:
		if trunks.size() > 330:
			break
		var p: Vector2 = any.call()
		if not free.call(p, 2.6) or _normal(roundi(p.x - X0), roundi(p.y - Z0)).y < 0.66:
			continue
		# Thick below the stream, thinner with every step up; bare rock by the gorge.
		var dense := lerpf(0.10, 0.62, smoothstep(30.0, 74.0, p.y)) + woods.get_noise_2d(p.x, p.y) * 0.5 + (0.22 if absf(p.x) > 60.0 else 0.0) - (0.30 if p.y < -56.0 and absf(p.x) < 40.0 else 0.0)
		if rng.randf() > dense:
			continue
		# Leaves are the dearest thing a phone draws: a wood of 330 trees, not of 500.
		var gap := 5.6 if p.y > 56.0 else 6.4
		var crowd := false
		for t in trunks:
			if t.distance_squared_to(p) < gap * gap:
				crowd = true
				break
		if crowd:
			continue
		trunks.append(p)
		put.call("places/" + ["pine_a", "pine_b", "pine_c", "pine_c"].pick_random(), p, rng.randf_range(0.85, 1.2), 0.05)
		_block(p.x, p.y, 0.25, 0.25, 0.0, 0.3)
	_trunk_bodies(trunks)
	var stone := func(p: Vector2, grow: float) -> void:
		var kind: String = ["boulder_a", "boulder_b", "boulder_c", "boulder_d"].pick_random()
		grow *= 1.7 if kind in ["boulder_c", "boulder_d"] else 0.95
		var mi := _prop(kind, p.x, p.y, rng.randf() * 360.0, -0.12 * grow, 0.75 * grow, grow)
		if mi.mesh.get_aabb().size.y * grow > 0.7:
			data.cover.append(PackedFloat32Array([p.x, data.height(p.x, p.y), p.y, 0.9 * grow, 0.7 * grow, mi.rotation.y]))
	for c: Array in COVERS:
		stone.call(Vector2(c[0], c[1]), c[2])
	var big := 0
	for i in 3000:
		if big > 130:
			break
		var p: Vector2 = any.call()
		if free.call(p, 3.0) and not _near_place(p, 2.0) and (data.blocked[roundi(p.y - Z0) * W + roundi(p.x - X0)] == 0 or rng.randf() < 0.5):
			big += 1
			stone.call(p, rng.randf_range(0.8, 1.5))
	# Thick scrub where a quiet way should be.
	for q: Vector2 in [Vector2(-32, 95), Vector2(-20, 91), Vector2(-9, 86), Vector2(-26, 71), Vector2(-20, 77), Vector2(2, 78), Vector2(10, 62), Vector2(-4, 54), Vector2(1, 46), Vector2(20, 53), Vector2(13, 39), Vector2(31, 38), Vector2(19, 27), Vector2(37, 22), Vector2(-20, 38), Vector2(-36, 22), Vector2(-34, 2), Vector2(-18, -13), Vector2(4, -30),
			Vector2(-14, -39), Vector2(-24, -46), Vector2(-37, -48), Vector2(-34, -59), Vector2(42, -34), Vector2(51, -46), Vector2(37, -52), Vector2(33, -58), Vector2(24, -67), Vector2(16, -63), Vector2(9, -66), Vector2(8, -58), Vector2(-14, -84), Vector2(3, -83)]:
		for i in 6:
			_bush(put, q + Vector2(rng.randfn(0.0, 1.2), rng.randfn(0.0, 1.2)), rng.randf_range(0.95, 1.35))
	var bushes := 0
	for i in 2600:
		if bushes > 420:
			break
		var p: Vector2 = any.call()
		if free.call(p, 1.9) and not _near_place(p, 1.4) and data.blocked[roundi(p.y - Z0) * W + roundi(p.x - X0)] == 0:
			bushes += 1
			_bush(put, p, rng.randf_range(0.7, 1.35))
	for f: Array in [[-6.0, 90.0, 5.0], [-30.0, 66.0, 5.0], [16.0, 60.0, 5.0], [6.0, -5.0, 6.0], [32.0, -17.5, 4.0], [-12.0, -20.0, 6.0], [-36.0, -26.0, 6.0], [34.0, -36.0, 4.0], [-34.0, 44.0, 6.0]]:
		data.hides.append(Vector3(f[0], f[1], f[2] * 0.9))
		for i in int(f[2] * f[2] * 7.5):
			var a := rng.randf() * TAU
			var r: float = f[2] * sqrt(rng.randf()) * (1.0 + 0.12 * sin(a * 5.0))
			var p := Vector2(f[0] + cos(a) * r, f[1] + sin(a) * r)
			if _ways(p) > 1.4 and _along(WATER, p) > 2.6:
				put.call("places/tuft_a", p, rng.randf_range(1.5, 2.2), 0.1)
	for i in 17000:
		var p: Vector2 = any.call()
		var g := clampf(0.50 + hill.get_noise_2d(p.x * 2.2 + 500.0, p.y * 2.2) * 1.2, 0.0, 1.0)
		if g < 0.42 or _ways(p) < 1.7 or _along(WATER, p) < 3.4 or p.distance_to(PASS) < 13.0 or absf(p.y - _gorge(p.x)) < 7.5 or _near_place(p, 0.1) or _normal(roundi(p.x - X0), roundi(p.y - Z0)).y < 0.8:
			continue
		put.call("places/tuft_b" if rng.randf() < 0.7 else "places/tuft_c", p, rng.randf_range(0.7, 1.35), 0.1)
	# Ferns of the wood: the small bush, too low to hide a man. Stones in the water and under the cliffs.
	for i in 2200:
		var p: Vector2 = any.call()
		if free.call(p, 1.2) and p.y > 20.0 and not _near_place(p, 0.6):
			put.call("places/bush_b", p, rng.randf_range(0.28, 0.5), 0.2)
	for i in 2400:
		var j := rng.randi_range(0, WATER.size() - 2)
		var a: Vector2 = WATER[j]
		var b: Vector2 = WATER[j + 1]
		var p := a.lerp(b, rng.randf()) + (b - a).orthogonal().normalized() * rng.randfn(0.0, 1.9) if i < 1300 else any.call() as Vector2
		if p.x > X0 + 3 and p.x < X0 + W - 4 and not _near_place(p, 0.0) and p.distance_to(PASS) > 8.0 and absf(p.y - _gorge(p.x)) > 7.6:
			put.call("props/" + ["rock_a", "rock_b"].pick_random(), p, rng.randf_range(0.8, 2.6), 0.5, 0.02)
	_batches(sets)
	data.marks["shafts"] = PackedVector3Array()
	print("LOG trees ", trunks.size(), " boulders ", big, " groups ", sets.size())


func _inside(p: Vector2) -> bool:
	if _ways(p) < 1.4 or _along(WATER, p) < 3.0 or p.distance_to(PASS) < 12.0 or absf(p.y - _gorge(p.x)) < 7.5:
		return true
	for pl: Array in SPOTS:
		if FOOT.has(pl[0]):
			var f: Array = FOOT[pl[0]]
			var q := (p - Vector2(pl[1], pl[2])).rotated(deg_to_rad(pl[3]))
			if absf(q.x) < f[0] + 0.1 and absf(q.y) < f[1] + 0.1:
				return true
	return false


func _lawn() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1958
	var sets := {}
	for i in 42000:
		var p := Vector2(r.randf_range(X0 + 5, X0 + W - 6), r.randf_range(Z0 + 5, Z0 + D - 6))
		var clump := fine.get_noise_2d(p.x * 5.0, p.y * 5.0)
		var s := _paint(p)
		if s.g < 0.45 or s.r > 0.35 or clump < 0.12 - s.g * 0.35 or _inside(p) or _normal(roundi(p.x - X0), roundi(p.y - Z0)).y < 0.8:
			continue
		var k := "places/tuft_b|%d|%d" % [500 + floori((p.x - X0) / 20.0), floori((p.y - Z0) / 20.0)]
		if not sets.has(k):
			sets[k] = []
		var g := r.randf_range(0.8, 1.5)
		sets[k].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(g, g * r.randf_range(0.8, 1.2), g)), Vector3(p.x, data.height(p.x, p.y), p.y)))
	_batches(sets)


func _stream() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/stream.gdshader")
	m.set_shader_parameter("noise", load("res://world/blotch.png"))
	m.set_shader_parameter("runs", 1.0)
	m.render_priority = -3
	_keep("stream_mountain", m)
	var white := m.duplicate() as ShaderMaterial
	white.set_shader_parameter("foam", 1.0)
	_keep("fall_mountain", white)
	var all := PackedVector2Array()
	for bends: Array in [WATER, SPRING]:
		all.append_array(_brook(bends, 1.0 if bends == WATER else 0.6))
	data.marks["water"] = all
	# The fall at the head of the ravine, and the river at the bottom of the gorge.
	var v2 := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var idx2 := PackedInt32Array()
	var foot := data.height(26.5, 14.2) + 0.1
	var head := data.height(26.5, 9.2) + 0.12
	for i in 11:
		var k := i / 10.0
		for j in 5:
			v2.append(Vector3(26.5 + (j - 2) * lerpf(0.55, 0.85, k), lerpf(head, foot, k * k), 9.2 + sqrt(k) * 4.9))
			uv2.append(Vector2(k * 6.0, j / 4.0))
		if i < 10:
			for j in 4:
				var a := i * 5 + j
				idx2.append_array([a, a + 1, a + 5, a + 1, a + 6, a + 5])
	_strip("Fall", "fall_mountain", v2, uv2, PackedColorArray(), idx2, root_node)
	var x := X0 + 4
	while x < X0 + W - 6:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for i in 41:
			var px := minf(x + i, X0 + W - 5.0)
			for j in 5:
				v.append(Vector3(px, data.height(px, _gorge(px)) + 0.45, _gorge(px) + (j - 2) * 1.9))
				uv.append(Vector2(-px, j / 4.0))
			if i < 40:
				for j in 4:
					var a := i * 5 + j
					idx.append_array([a, a + 5, a + 1, a + 1, a + 5, a + 6])
		_strip("River", "stream_mountain", v, uv, PackedColorArray(), idx, root_node)
		x += 40.0


## Water along a line of bends. Returns its dots, a metre apart.
func _brook(bends: Array, wide_: float) -> Array[Vector2]:
	# A smooth line through the bends.
	var line: Array[Vector2] = []
	for w: Vector2 in bends:
		line.append(w)
	for k in 3:
		var next: Array[Vector2] = [line[0]]
		for i in line.size() - 1:
			next.append(line[i].lerp(line[i + 1], 0.25))
			next.append(line[i].lerp(line[i + 1], 0.75))
		next.append(line[-1])
		line = next
	var dots: Array[Vector2] = []
	for i in line.size() - 1:
		var n := maxi(int(line[i].distance_to(line[i + 1])), 1)
		for j in n:
			dots.append(line[i].lerp(line[i + 1], float(j) / n))
	var part := 0
	while part < dots.size() - 2:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		var to := mini(part + 40, dots.size() - 2)
		for i in range(part, to + 1):
			var d := (dots[i + 1] - dots[maxi(i - 1, 0)]).normalized().orthogonal()
			var wide := (1.55 + 0.4 * sin(i * 0.31)) * wide_
			# Water lies level from side to side.
			var y := data.height(dots[i].x, dots[i].y) + 0.13
			for j in 7:
				var p := dots[i] + d * (j - 3) / 3.0 * wide
				v.append(Vector3(p.x, maxf(y, data.height(p.x, p.y) + 0.05), p.y))
				uv.append(Vector2(i, j / 6.0))
			if i < to:
				var a := (i - part) * 7
				for j in 6:
					idx.append_array([a + j, a + j + 1, a + j + 7, a + j + 1, a + j + 8, a + j + 7])
		_strip("Stream", "stream_mountain", v, uv, PackedColorArray(), idx, root_node)
		part = to
	return dots


func _mist_depth(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := data.height(x, z)
	var around := 0.0
	for i in 8:
		var o := Vector2.from_angle(i * TAU / 8.0) * 11.0
		around += data.height(clampf(x + o.x, X0, X0 + W - 2), clampf(z + o.y, Z0, Z0 + D - 2)) / 8.0
	var d := 0.14 + smoothstep(0.1, 1.5, around - h) * 0.7
	d = maxf(d, smoothstep(10.0, 3.0, _along(WATER, p)) * 0.95)
	d = maxf(d, smoothstep(58.0, 84.0, z) * (0.62 + hill.get_noise_2d(x * 2.0, z * 2.0) * 0.6))
	d = maxf(d, smoothstep(8.0, 4.0, absf(z - _gorge(x))) * 1.0)
	d *= lerpf(0.35, 1.0, smoothstep(9.0, 18.0, p.distance_to(HUT))) * lerpf(0.30, 1.0, smoothstep(10.0, 20.0, p.distance_to(PASS)))
	return clampf(d, 0.0, 1.0)


func _marks() -> void:
	data.marks.merge({"cave": CAMP, "base": Rect2(-30, -84, 40, 32), "hut": HUT, "pass": PASS}, true)

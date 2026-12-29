extends SceneTree
## Builds the valley once and saves it, so the phone only has to load it.
##   godot --headless -s tools/godot/bake_world.gd
## Move a place: change its line in PLACES and run this again.

const X0 := -110.0
const Z0 := -130.0
const W := 221
const D := 261

## what, x, z, turn in degrees
const PLACES := [
	# Tala, the burned village.
	["house_ruin_a", -24.0, 92.0, 8.0], ["house_ruin_b", -9.0, 86.0, -20.0], ["house_ruin_c", -31.0, 78.0, 96.0], ["house_ruin_b", -14.0, 104.0, 170.0],
	["house_ruin_a", -40.0, 101.0, -75.0], ["well", -18.0, 83.5, 0.0],
	["wall_b", -3.0, 78.0, 15.0], ["wall_a", -7.2, 77.2, 4.0], ["wall_b", -21.0, 71.5, -6.0], ["wall_a", -25.2, 71.8, 0.0], ["wall_a", -1.0, 95.0, 85.0], ["wall_b", -0.6, 99.2, 92.0],
	# Below the bridge.
	["wall_b", 2.0, 62.0, 0.0], ["wall_a", 14.5, 60.5, 20.0], ["bridge", 8.0, 47.6, 0.0], ["bags_a", 4.2, 38.8, 8.0], ["bags_a", 12.4, 39.4, -14.0],
	# The road and the ambush.
	["wall_b", -12.0, 15.0, 8.0], ["wall_a", -17.5, 14.0, 12.0], ["wall_b", 3.0, 16.2, -10.0], ["wall_a", 10.0, -3.0, 8.0],
	# Shepherd's house, west. Old post, east.
	["house_a", -78.0, 36.0, 100.0], ["wall_a", -71.0, 41.0, 70.0], ["wall_b", -73.5, 29.0, -40.0],
	["house_ruin_b", 74.0, 58.0, 40.0], ["wall_b", 68.0, 63.0, -30.0], ["wall_b", 66.0, 2.0, 60.0],
	# The outpost.
	["tower", 13.0, -43.0, 180.0], ["tower", 48.0, -81.0, 0.0], ["tent_a", 22.0, -72.0, 90.0], ["tent_a", 22.0, -64.5, 90.0], ["tent_b", 42.0, -56.0, -90.0],
	["mast", 45.0, -68.5, 0.0], ["cell", 20.0, -82.0, -30.0], ["flag", 31.0, -62.0, 0.0], ["truck", 36.0, -73.5, 35.0],
	["bags_a", 25.0, -41.5, 0.0], ["bags_a", 36.0, -41.5, 0.0], ["bags_a", 30.5, -53.0, 0.0], ["bags_a", 26.5, -76.0, 80.0], ["bags_a", 40.2, -64.0, 90.0], ["bags_a", 15.0, -55.0, 90.0],
	["wall_a", -8.0, -42.0, 25.0], ["wall_b", -20.0, -62.0, 70.0], ["wall_b", 4.0, -25.0, -12.0], ["wall_a", 38.0, -22.0, 10.0],
]
## name, x, z, turn, height above the ground, footprint radius (0: walk through)
const PROPS := [
	["crate_ammo", -27.4, 86.8, 20.0, 0.0, 0.0], ["jar", -16.4, 84.6, 0.0, 0.0, 0.0], ["jar", -16.0, 84.2, 70.0, 0.0, 0.0], ["basket", -22.2, 88.0, 0.0, 0.0, 0.0], ["bucket", -17.2, 82.4, 0.0, 0.0, 0.0],
	["fire_pit", -44.0, 24.0, 0.0, 0.0, 0.8], ["crate_ammo", -46.2, 25.4, 60.0, 0.0, 0.6], ["crate_wood", 5.6, 37.6, 14.0, 0.0, 0.5],
	["barrel", 28.0, -54.4, 0.0, 0.0, 0.4], ["barrel", 28.7, -54.2, 40.0, 0.0, 0.4], ["barrel", 28.3, -55.1, 90.0, 0.0, 0.4], ["jerrycan", 34.0, -70.6, 20.0, 0.0, 0.0], ["jerrycan", 33.6, -70.9, 80.0, 0.0, 0.0],
	["crate_ammo", 25.0, -67.8, 10.0, 0.0, 0.7], ["crate_wood", 25.2, -66.8, 45.0, 0.0, 0.5], ["crate_ammo", 26.0, -60.0, 95.0, 0.0, 0.8], ["crate_ammo", 26.0, -60.0, 100.0, 0.32, 0.0],
	["table", 34.6, -57.5, 90.0, 0.0, 1.2], ["compressor", 44.0, -72.6, 10.0, 0.0, 0.9], ["tyre", 38.8, -71.0, 0.0, 0.0, 0.0], ["fire_pit", 27.0, -70.5, 0.0, 0.0, 0.8],
	["crate_wood", 42.0, -69.4, 0.0, 0.0, 0.5], ["radio", 42.0, -69.4, 180.0, 0.35, 0.0], ["crate_wood", -74.2, 38.4, 30.0, 0.0, 0.5], ["jar", -74.8, 33.0, 0.0, 0.0, 0.0],
	["dead_trunk", -52.0, 60.0, 40.0, 0.12, 0.0], ["dead_trunk", 48.0, 24.0, 110.0, 0.12, 0.0], ["stump", -58.0, -30.0, 0.0, 0.0, 0.7], ["stump", -30.0, -74.0, 80.0, 0.0, 0.7],
	["barrel", 39.6, -52.6, 0.0, 0.0, 0.4], ["barrel", 47.0, -58.0, 30.0, 0.0, 0.4], ["crate_ammo", 45.8, -52.4, 12.0, 0.0, 0.9], ["crate_wood", 18.6, -68.4, 10.0, 0.0, 0.5], ["crate_wood", 18.9, -67.4, 50.0, 0.0, 0.5], ["jerrycan", 26.2, -54.0, 10.0, 0.0, 0.0],
	["tyre", 39.6, -76.6, 60.0, 0.0, 0.0], ["tyre", 40.1, -76.2, 10.0, 0.0, 0.0], ["spade", 14.4, -58.2, 40.0, 0.0, 0.0], ["crate_ammo", 14.0, -46.4, 80.0, 0.0, 0.6], ["bucket", 28.8, -72.4, 0.0, 0.0, 0.0], ["medical_box", 36.2, -57.9, 20.0, 0.76, 0.0], ["lantern", 35.0, -56.8, 0.0, 0.76, 0.0],
	["crate_ammo", 70.5, -7.5, 20.0, 0.0, 0.6], ["crate_ammo", 77.0, 61.0, 70.0, 0.0, 0.6],
]
## Half sizes on the ground, in metres, of what blocks the way. Second pair: something to crouch behind.
const FOOT := {
	"house_ruin_a": [3.9, 3.2], "house_ruin_b": [3.1, 2.9], "house_ruin_c": [4.4, 2.9], "house_a": [3.4, 2.9], "well": [1.1, 1.1], "wall_a": [2.1, 0.4], "wall_b": [2.1, 0.4],
	"bags_a": [1.5, 0.45], "tower": [1.6, 1.6], "tent_a": [1.9, 2.6], "tent_b": [2.4, 3.3], "mast": [0.5, 0.5], "cell": [2.0, 1.8], "flag": [0.6, 0.6], "truck": [1.3, 3.5], "wire": [2.1, 0.7],
}
const LOW := ["wall_a", "wall_b", "bags_a", "well"]
const ROAD := [Vector2(118, 14), Vector2(80, 12), Vector2(50, 7), Vector2(25, 4), Vector2(0, 5.5), Vector2(-14, 2), Vector2(-20, -10), Vector2(-10, -22), Vector2(8, -30), Vector2(26, -35), Vector2(30.5, -44), Vector2(30.5, -58), Vector2(34, -68)]
const TRACK := [Vector2(-18, 118), Vector2(-17, 98), Vector2(-13, 80), Vector2(-4, 72), Vector2(5, 64), Vector2(8, 54), Vector2(8, 40), Vector2(4, 30), Vector2(6, 18), Vector2(4, 6)]
const TRAIL := [Vector2(4, 30), Vector2(-14, 27), Vector2(-30, 25), Vector2(-44, 27), Vector2(-60, 33), Vector2(-72, 36)]
const TRAIL_CAVE := [Vector2(-20, -10), Vector2(-34, -30), Vector2(-44, -52), Vector2(-60, -74), Vector2(-72, -92)]
const BASE := Rect2(8, -88, 46, 48)
const CAVE := Vector2(-74, -98)

var data := WorldData.new()
var hill := FastNoiseLite.new()
var fine := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var root_node := Node3D.new()
var mats := {}


func _initialize() -> void:
	rng.seed = 1954
	hill.seed = 7
	hill.frequency = 0.012
	hill.fractal_octaves = 4
	fine.seed = 11
	fine.frequency = 0.07
	data.origin = Vector2(X0, Z0)
	data.size = Vector2i(W, D)
	data.heights.resize(W * D)
	data.blocked.resize(W * D)
	root_node.name = "Valley"
	_heights()
	_materials()
	_ground()
	_block_slopes()
	for p: Array in PLACES:
		_place(p[0], p[1], p[2], p[3])
	_fence()
	_props()
	_cave()
	_nature()
	_marks()
	_own(root_node)
	var scene := PackedScene.new()
	scene.pack(root_node)
	ResourceSaver.save(scene, "res://world/valley.scn", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(data, "res://world/valley_data.res", ResourceSaver.FLAG_COMPRESS)
	var free := data.blocked.count(0)
	print("LOG valley saved: ", FileAccess.get_file_as_bytes("res://world/valley.scn").size() / 1024, " KB, free cells ", free, ", hides ", data.hides.size(), ", cover ", data.cover.size())
	root_node.free()
	quit()


func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = root_node
		_own(c)


static func _along(line: Array, p: Vector2) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return best


static func _river(x: float) -> float:
	return 47.5 + sin(x * 0.045) * 5.0 + sin(x * 0.017 + 1.0) * 4.0 - (sin(8 * 0.045) * 5.0 + sin(8 * 0.017 + 1.0) * 4.0)


func _raw(x: float, z: float) -> float:
	var h := 2.0 + hill.get_noise_2d(x, z) * 7.0 + fine.get_noise_2d(x, z) * 0.35
	# The land climbs to the north.
	h += smoothstep(40.0, -110.0, z) * 5.0
	# Mountains close the valley.
	var ex := maxf(absf(x) - 78.0, 0.0) / 32.0
	var ez := maxf(absf(z) - 108.0, 0.0) / 22.0
	var e := maxf(ex, ez) + hill.get_noise_2d(x * 1.7 + 90.0, z * 1.7) * 0.35
	h += smoothstep(0.15, 1.0, e) * (17.0 + hill.get_noise_2d(x * 2.0, z * 2.0 + 300.0) * 12.0)
	# Two ridges over the road.
	h += _bump(x, z, -44, 6, 17, 10, 5.0) + _bump(x, z, 68, -6, 12, 11, 5.5) + _bump(x, z, -46, -92, 16, 9, 7.0) + _bump(x, z, 70, -48, 14, 20, 8.0) + _bump(x, z, -84, -40, 14, 26, 8.0)
	return h


static func _bump(x: float, z: float, cx: float, cz: float, rx: float, rz: float, high: float) -> float:
	var d := Vector2((x - cx) / rx, (z - cz) / rz).length()
	return high * smoothstep(1.0, 0.35, d)


func _heights() -> void:
	var flats := [[-20.0, 90.0, 24.0], [-44.0, 25.0, 6.0], [-77.0, 36.0, 9.0], [74.0, 58.0, 8.0], [-72.0, -92.0, 7.0]]
	var level := {}
	for f: Array in flats:
		level[f] = _raw(f[0], f[1])
	var base_h := _raw(31, -64)
	for iz in D:
		for ix in W:
			var x := X0 + ix
			var z := Z0 + iz
			var h := _raw(x, z)
			for f: Array in flats:
				var d := Vector2(x - f[0], z - f[1]).length()
				h = lerpf(h, level[f] + fine.get_noise_2d(x, z) * 0.25, smoothstep(f[2] * 1.7, f[2] * 0.8, d))
			var bd := maxf(maxf(BASE.position.x - x, x - BASE.end.x), maxf(BASE.position.y - z, z - BASE.end.y))
			h = lerpf(h, base_h, smoothstep(14.0, 1.0, bd))
			data.heights[iz * W + ix] = h
	# Roads: cut level across, following the land along.
	_smooth_line(ROAD, 5.5)
	_smooth_line(TRACK, 3.5)
	_smooth_line(TRAIL, 3.0)
	_smooth_line(TRAIL_CAVE, 3.0)
	# The dry river.
	var bank := data.height(8, 40) * 0.5 + data.height(8, 55) * 0.5
	for iz in D:
		for ix in W:
			var x := X0 + ix
			var z := Z0 + iz
			var d := absf(z - _river(x))
			if d < 9.0:
				var i := iz * W + ix
				var side := smoothstep(9.0, 4.2, d)
				var here := data.heights[i]
				if absf(x - 8.0) < 7.0:
					here = lerpf(bank, here, smoothstep(3.0, 7.0, absf(x - 8.0)))
				data.heights[i] = here - side * 2.3 + (fine.get_noise_2d(x * 2.0, z * 2.0) * 0.25 if d < 4.0 else 0.0)


func _smooth_line(line: Array, wide: float) -> void:
	var src := data.heights.duplicate()
	for iz in D:
		for ix in W:
			var p := Vector2(X0 + ix, Z0 + iz)
			var best := INF
			var at := Vector2.ZERO
			for i in line.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
				if p.distance_to(q) < best:
					best = p.distance_to(q)
					at = q
			if best > wide * 2.2:
				continue
			var sum := 0.0
			var n := 0
			for a in range(-4, 5):
				for b in range(-4, 5):
					var cx := clampi(roundi(at.x - X0) + a, 0, W - 1)
					var cz := clampi(roundi(at.y - Z0) + b, 0, D - 1)
					sum += src[cz * W + cx]
					n += 1
			data.heights[iz * W + ix] = lerpf(data.heights[iz * W + ix], sum / n, smoothstep(wide * 2.2, wide * 0.6, best))


func _tex(path: String) -> Texture2D:
	return load("res://art/" + path)


func _materials() -> void:
	var noise := NoiseTexture2D.new()
	var solid: Shader = load("res://shaders/solid.gdshader")
	var leaf: Shader = load("res://shaders/leaf.gdshader")
	var add := func(name: String, tex: String, nrm: String, tint: Color, tile: float, rough := 0.92, dust := 0.18, bump := 1.0) -> void:
		var m := ShaderMaterial.new()
		m.shader = solid
		if tex != "":
			m.set_shader_parameter("albedo_tex", _tex(tex))
		if nrm != "":
			m.set_shader_parameter("normal_tex", _tex(nrm))
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("tile", tile)
		m.set_shader_parameter("roughness", rough)
		m.set_shader_parameter("dust", dust)
		m.set_shader_parameter("bump", bump)
		_keep(name, m)
	add.call("stone", "surfaces/stone_wall.jpg", "surfaces/stone_wall_n.jpg", Color(0.80, 0.74, 0.66), 0.42, 0.95, 0.30, 1.6)
	add.call("clay", "surfaces/clay.jpg", "surfaces/clay_n.jpg", Color(1.5, 1.3, 1.1), 0.5)
	add.call("wood", "surfaces/planks.jpg", "surfaces/planks_n.jpg", Color(1.05, 0.95, 0.82), 0.7)
	add.call("charred", "surfaces/planks.jpg", "surfaces/planks_n.jpg", Color(0.16, 0.14, 0.13), 0.7, 0.9, 0.05)
	add.call("bark", "surfaces/bark.jpg", "surfaces/bark_n.jpg", Color(1.5, 1.15, 0.9), 1.0)
	add.call("canvas", "surfaces/clay.jpg", "", Color(0.62, 0.78, 0.74), 1.0, 0.95, 0.12)
	add.call("sack", "surfaces/clay.jpg", "", Color(1.22, 1.18, 1.02), 1.0, 0.95, 0.12)
	add.call("army_paint", "surfaces/clay.jpg", "", Color(0.50, 0.68, 0.52), 0.4, 0.6, 0.20)
	add.call("steel", "", "", Color(0.16, 0.16, 0.16), 1.0, 0.5, 0.0)
	add.call("tin", "surfaces/clay.jpg", "", Color(0.62, 0.74, 0.90), 0.5, 0.55, 0.12)
	add.call("dark", "", "", Color(0.03, 0.03, 0.03), 1.0, 0.8, 0.05)
	add.call("rope", "", "", Color(0.45, 0.36, 0.24), 1.0)
	add.call("tyre", "", "", Color(0.05, 0.05, 0.05), 1.0, 0.95, 0.15)
	add.call("glass", "", "", Color(0.10, 0.13, 0.15), 1.0, 0.15, 0.10)
	add.call("flag", "surfaces/flag.jpg", "", Color(1, 1, 1), 1.0, 0.95, 0.0)
	var leaf_add := func(name: String, tex: String, tint: Color, dry: Color, sway: float, grass := false) -> void:
		var m := ShaderMaterial.new()
		m.shader = leaf
		m.set_shader_parameter("albedo_tex", _tex("cards/" + tex + ".png"))
		m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		m.set_shader_parameter("dry", Vector3(dry.r, dry.g, dry.b))
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("grass", grass)
		m.set_shader_parameter("fades", not grass)
		if grass:
			m.set_shader_parameter("cut", 0.3)
		_keep(name, m)
	leaf_add.call("leaf_pine_a", "pine_a", Color(0.95, 0.98, 0.76), Color(1.2, 1.05, 0.74), 0.010)
	leaf_add.call("leaf_pine_b", "pine_b", Color(0.95, 0.98, 0.76), Color(1.2, 1.05, 0.74), 0.010)
	leaf_add.call("leaf_bush_a", "bush_a", Color(0.95, 0.98, 0.88), Color(1.12, 1.04, 0.84), 0.018)
	leaf_add.call("leaf_bush_b", "bush_b", Color(0.95, 0.98, 0.88), Color(1.12, 1.04, 0.84), 0.018)
	leaf_add.call("leaf_tuft_a", "tuft_a", Color(2.3, 1.85, 1.05), Color(3.2, 2.5, 1.45), 0.16, true)
	leaf_add.call("leaf_tuft_b", "tuft_b", Color(1.35, 1.4, 0.72), Color(2.5, 2.05, 1.2), 0.12, true)
	noise = null


func _keep(name: String, m: Material) -> void:
	var path := "res://world/mat/%s.tres" % name
	ResourceSaver.save(m, path)
	m.take_over_path(path)
	mats[name] = m


func _normal(ix: int, iz: int) -> Vector3:
	var l := data.heights[iz * W + maxi(ix - 1, 0)]
	var r := data.heights[iz * W + mini(ix + 1, W - 1)]
	var u := data.heights[maxi(iz - 1, 0) * W + ix]
	var d := data.heights[mini(iz + 1, D - 1) * W + ix]
	return Vector3(l - r, 2.0, u - d).normalized()


func _ground() -> void:
	# What lies on the ground, two dots to the metre.
	var img := Image.create(W * 2, D * 2, false, Image.FORMAT_RGBA8)
	for py in D * 2:
		for px in W * 2:
			var p := Vector2(X0 + px * 0.5, Z0 + py * 0.5)
			var n := fine.get_noise_2d(p.x, p.y)
			var road := maxf(smoothstep(4.6, 2.4, _along(ROAD, p)), maxf(smoothstep(2.6, 1.0, _along(TRACK, p)), maxf(smoothstep(1.9, 0.6, _along(TRAIL, p)), smoothstep(1.9, 0.6, _along(TRAIL_CAVE, p))) * 0.9))
			var bd := maxf(maxf(BASE.position.x - p.x, p.x - BASE.end.x), maxf(BASE.position.y - p.y, p.y - BASE.end.y))
			road = maxf(road, smoothstep(3.0, -3.0, bd) * (0.50 + n * 0.55))
			var green := clampf(0.52 + hill.get_noise_2d(p.x * 2.2 + 500.0, p.y * 2.2) * 1.3 + n * 0.3, 0.0, 1.0)
			var burnt := 0.0
			for pl: Array in PLACES:
				if String(pl[0]).begins_with("house_ruin") and pl[2] > 70.0:
					burnt = maxf(burnt, smoothstep(8.0, 3.0, p.distance_to(Vector2(pl[1], pl[2])) + n * 3.0))
			# Wheels have cut two dark lines along the road.
			burnt = maxf(burnt, smoothstep(0.55, 0.1, absf(_along(ROAD, p) - 0.95)) * (0.42 + n * 0.25))
			var bed := smoothstep(5.5, 3.2, absf(p.y - _river(p.x)) + n * 1.2)
			if bed > 0.3:
				road = 0.0 if absf(p.x - 8.0) > 2.2 else road * (1.0 - bed)
			img.set_pixel(px, py, Color(road, green * (1.0 - bed), burnt, bed))
	img.save_png("res://world/splat.png")
	var blotch := FastNoiseLite.new()
	blotch.frequency = 0.02
	blotch.fractal_octaves = 5
	blotch.get_seamless_image(256, 256, false, false, 0.2).save_png("res://world/blotch.png")
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	for t in ["grass", "dirt", "path", "cliff", "burnt"]:
		m.set_shader_parameter(t + "_tex", _tex("surfaces/%s.jpg" % t))
	m.set_shader_parameter("dirt_n", _tex("surfaces/dirt_n.jpg"))
	m.set_shader_parameter("cliff_n", _tex("surfaces/cliff_n.jpg"))
	m.set_shader_parameter("splat", load("res://world/splat.png"))
	m.set_shader_parameter("blotch", load("res://world/blotch.png"))
	m.set_shader_parameter("origin", Vector2(X0, Z0) - Vector2(0.25, 0.25))
	m.set_shader_parameter("extent", Vector2(W, D))
	_keep("ground", m)
	var ground := Node3D.new()
	ground.name = "Ground"
	root_node.add_child(ground)
	var step := 20
	for cz in range(0, D - 1, step):
		for cx in range(0, W - 1, step):
			var v := PackedVector3Array()
			var nr := PackedVector3Array()
			var idx := PackedInt32Array()
			var nx := mini(step, W - 1 - cx) + 1
			var nz := mini(step, D - 1 - cz) + 1
			for iz in nz:
				for ix in nx:
					v.append(Vector3(X0 + cx + ix, data.heights[(cz + iz) * W + cx + ix], Z0 + cz + iz))
					nr.append(_normal(cx + ix, cz + iz))
			for iz in nz - 1:
				for ix in nx - 1:
					var a := iz * nx + ix
					idx.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = nr
			arr[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(0, m)
			var mi := MeshInstance3D.new()
			mi.name = "G%d_%d" % [cx / step, cz / step]
			mi.mesh = mesh
			ground.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := HeightMapShape3D.new()
	shape.map_width = W
	shape.map_depth = D
	shape.map_data = data.heights
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = shape
	body.position = Vector3(X0 + (W - 1) / 2.0, 0, Z0 + (D - 1) / 2.0)
	body.add_child(cs)
	root_node.add_child(body)


func _block_slopes() -> void:
	for iz in D:
		for ix in W:
			var i := iz * W + ix
			if ix < 3 or iz < 3 or ix > W - 4 or iz > D - 4 or _normal(ix, iz).y < 0.72:
				data.blocked[i] = 1


func _block(x: float, z: float, hx: float, hz: float, turn: float, grow := 0.35) -> void:
	var c := cos(turn)
	var s := sin(turn)
	var r := int(ceilf(maxf(hx, hz) * 1.5 + 1.0))
	for a in range(-r, r + 1):
		for b in range(-r, r + 1):
			var px := roundi(x - X0) + a
			var pz := roundi(z - Z0) + b
			if px < 0 or pz < 0 or px >= W or pz >= D:
				continue
			var dx := X0 + px - x
			var dz := Z0 + pz - z
			var lx := dx * c - dz * s
			var lz := dx * s + dz * c
			if absf(lx) < hx + grow and absf(lz) < hz + grow:
				data.blocked[pz * W + px] = 1


## A model with the shared materials on it, one mesh.
var _meshes := {}
func _mesh(path: String) -> Mesh:
	if _meshes.has(path):
		return _meshes[path]
	var n: Node = load(path).instantiate()
	var mesh: ArrayMesh = n.find_children("*", "MeshInstance3D", true, false)[0].mesh.duplicate()
	for i in mesh.get_surface_count():
		var name := mesh.surface_get_material(i).resource_name if mesh.surface_get_material(i) else ""
		if mats.has(name):
			mesh.surface_set_material(i, mats[name])
	n.free()
	_meshes[path] = mesh
	# Saved once and shared by every copy in the valley.
	var out := "res://world/mesh/%s_%s.res" % [path.get_base_dir().get_file(), path.get_file().get_basename()]
	DirAccess.make_dir_recursive_absolute("res://world/mesh")
	ResourceSaver.save(mesh, out, ResourceSaver.FLAG_COMPRESS)
	mesh.take_over_path(out)
	return mesh


var _shapes := {}
func _place(what: String, x: float, z: float, deg: float, lift := 0.0) -> MeshInstance3D:
	var turn := deg_to_rad(deg)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh("res://art/places/%s.glb" % what)
	var y := data.height(x, z)
	if what == "bridge":
		y = maxf(data.height(8, 41.5), data.height(8, 54.0)) + 0.02
	mi.name = what
	mi.position = Vector3(x, y + lift, z)
	mi.rotation.y = turn
	# Long low walls lean with the slope they stand on.
	if what in ["wall_a", "wall_b", "bags_a", "wire"]:
		var half: float = FOOT[what][0]
		var d := Vector3(cos(turn), 0, -sin(turn)) * half
		var rise := data.height(x + d.x, z + d.z) - data.height(x - d.x, z - d.z)
		mi.rotation.z = atan2(rise, half * 2.0)
	root_node.add_child(mi, true)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	if what in ["tent_a", "tent_b", "truck", "well", "bags_a", "wire", "wall_a", "wall_b", "mast", "flag"]:
		var box := BoxShape3D.new()
		var f: Array = FOOT[what]
		var high: float = {"tent_a": 2.0, "tent_b": 2.4, "truck": 2.5, "well": 0.85, "bags_a": 1.0, "wire": 1.1, "wall_a": 1.02, "wall_b": 0.9, "mast": 3.0, "flag": 1.0}[what]
		box.size = Vector3(f[0] * 2.0 - 0.1, high, f[1] * 2.0 - 0.1)
		cs.position.y = high / 2.0
		cs.shape = box
	else:
		if not _shapes.has(what):
			_shapes[what] = mi.mesh.create_trimesh_shape()
		cs.shape = _shapes[what]
	body.add_child(cs)
	mi.add_child(body)
	if what == "wire":
		# Wire stops people, not bullets.
		body.collision_layer = 8
	if FOOT.has(what):
		var f: Array = FOOT[what]
		_block(x, z, f[0], f[1], turn)
		if what in LOW:
			data.cover.append(PackedFloat32Array([x, data.height(x, z), z, f[0], f[1], turn]))
	return mi


func _fence() -> void:
	var r := BASE
	var gate := Vector2(27.0, 34.0)
	var x := r.position.x + 2.0
	while x < r.end.x:
		_place("wire", x, r.position.y, 180.0)
		if x + 2.0 < gate.x or x - 2.0 > gate.y:
			_place("wire", x, r.end.y, 0.0)
		x += 4.0
	var z := r.position.y + 2.0
	while z < r.end.y:
		# A gap cut in the wire on the west side: the quiet way in.
		if absf(z + 70.0) > 2.1:
			_place("wire", r.position.x, z, -90.0)
		_place("wire", r.end.x, z, 90.0)
		z += 4.0


func _props() -> void:
	for p: Array in PROPS:
		_prop(p[0], p[1], p[2], p[3], p[4], p[5])


func _prop(what: String, x: float, z: float, deg: float, lift := 0.0, radius := 0.0, grow := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh("res://art/props/%s.glb" % what)
	mi.name = what
	mi.position = Vector3(x, data.height(x, z) + lift, z)
	mi.rotation.y = deg_to_rad(deg)
	mi.scale = Vector3.ONE * grow
	root_node.add_child(mi, true)
	if radius > 0.0:
		var body := StaticBody3D.new()
		body.name = "Body"
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = mi.mesh.create_convex_shape(true, true)
		body.add_child(cs)
		mi.add_child(body)
		_block(x, z, radius, radius, 0.0, 0.2)
	return mi


func _cave() -> void:
	# Two cliffs lean together over the dark mouth.
	for c: Array in [["cliff_a", -80.5, -102.5, 40.0, -1.2, 1.0], ["cliff_b", -73.0, -109.5, 175.0, -1.6, 1.0], ["cliff_a", -67.5, -103.0, -40.0, -1.2, 0.95], ["boulder_b", -78.5, -96.0, 60.0, -0.3, 1.3], ["boulder_a", -69.4, -97.5, 10.0, -0.2, 1.4]]:
		_prop(c[0], c[1], c[2], c[3], c[4], 2.6, c[5])
	var hole := MeshInstance3D.new()
	hole.name = "Mouth"
	var s := SphereMesh.new()
	s.radius = 2.0
	s.height = 3.6
	hole.mesh = s
	hole.material_override = mats["dark"]
	hole.scale = Vector3(0.9, 0.85, 0.45)
	hole.position = Vector3(CAVE.x, data.height(CAVE.x, CAVE.y) - 0.7, CAVE.y - 8.2)
	root_node.add_child(hole)


func _near_place(p: Vector2, gap: float) -> bool:
	for pl: Array in PLACES:
		var f: Array = FOOT.get(pl[0], [2.0, 5.0])
		if p.distance_to(Vector2(pl[1], pl[2])) < maxf(f[0], f[1]) + gap:
			return true
	return false


func _nature() -> void:
	var sets := {}
	var put := func(key: String, p: Vector2, scale: float, tilt := 0.0, sink := 0.0) -> void:
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt))
		var k := "%s|%d|%d" % [key, floori((p.x - X0) / 40.0), floori((p.y - Z0) / 40.0)]
		if not sets.has(k):
			sets[k] = []
		sets[k].append(Transform3D(b.scaled(Vector3.ONE * scale), Vector3(p.x, data.height(p.x, p.y) - sink, p.y)))
	var trunks: Array[Vector2] = []
	var open := func(p: Vector2, road_gap: float) -> bool:
		return _along(ROAD, p) > road_gap + 1.5 and _along(TRACK, p) > road_gap and _along(TRAIL, p) > road_gap * 0.8 and _along(TRAIL_CAVE, p) > road_gap * 0.8 and not BASE.grow(5.0).has_point(p) and absf(p.y - _river(p.x)) > 5.0
	# Trees: pines on the high ground and to the north-west, olives by the village.
	var woods := FastNoiseLite.new()
	woods.seed = 3
	woods.frequency = 0.022
	for i in 9000:
		var p := Vector2(rng.randf_range(X0 + 4, X0 + W - 5), rng.randf_range(Z0 + 4, Z0 + D - 5))
		if trunks.size() > 430:
			break
		if not open.call(p, 3.0) or _near_place(p, 3.0) or p.distance_to(CAVE) < 9.0:
			continue
		var village := p.distance_to(Vector2(-20, 90)) < 44.0
		var dense := woods.get_noise_2d(p.x, p.y) + smoothstep(20.0, -90.0, p.y) * 0.25 + (0.25 if absf(p.x) > 72.0 or absf(p.y) > 104.0 else 0.0) + (0.22 if p.x < -28.0 and p.y < -20.0 else 0.0)
		var gap := 3.4 if dense > 0.3 else 6.5
		if dense < (0.12 if not village else -0.15) or rng.randf() > dense + 0.45:
			continue
		var crowd := false
		for t in trunks:
			if t.distance_squared_to(p) < gap * gap:
				crowd = true
				break
		if crowd:
			continue
		var ny := _normal(roundi(p.x - X0), roundi(p.y - Z0)).y
		if ny < 0.62:
			continue
		trunks.append(p)
		if village or (p.y > 10.0 and rng.randf() < 0.45):
			put.call("places/" + ["olive_a", "olive_b"].pick_random(), p, rng.randf_range(0.85, 1.2), 0.05)
		else:
			put.call("places/" + ["pine_a", "pine_b", "pine_c"].pick_random(), p, rng.randf_range(0.8, 1.15), 0.05)
		_block(p.x, p.y, 0.25, 0.25, 0.0, 0.3)
	_trunk_bodies(trunks)
	# Boulders stand alone or lean on the slopes; the bigger ones are cover.
	var big := 0
	for i in 3000:
		if big > 150:
			break
		var p := Vector2(rng.randf_range(X0 + 6, X0 + W - 7), rng.randf_range(Z0 + 6, Z0 + D - 7))
		if not open.call(p, 3.2) or _near_place(p, 2.0) or data.blocked[roundi(p.y - Z0) * W + roundi(p.x - X0)] == 1 and rng.randf() < 0.6 or p.distance_to(CAVE) < 9.0:
			continue
		big += 1
		var kind: String = ["boulder_a", "boulder_b", "boulder_c", "boulder_d"].pick_random()
		var grow := rng.randf_range(0.8, 1.5) * (1.7 if kind in ["boulder_c", "boulder_d"] else 0.95)
		var mi := _prop(kind, p.x, p.y, rng.randf() * 360.0, -0.12 * grow, 0.75 * grow, grow)
		var high := mi.mesh.get_aabb().size.y * grow
		if high > 0.7:
			data.cover.append(PackedFloat32Array([p.x, data.height(p.x, p.y), p.y, 0.9 * grow, 0.7 * grow, mi.rotation.y]))
	for b: Array in [[-38.0, 14.5, "boulder_b", 1.2], [-32.5, 13.0, "boulder_a", 1.3], [-27.0, 12.0, "boulder_b", 1.0], [-22.0, 13.5, "boulder_a", 1.2]]:
		var mi := _prop(b[2], b[0], b[1], rng.randf() * 60.0, -0.1, 1.0, b[3])
		data.cover.append(PackedFloat32Array([b[0], data.height(b[0], b[1]), b[1], 1.2, 0.8, mi.rotation.y]))
	# Bushes: thin everywhere, thick where a quiet way should be.
	var quiet := [Vector2(-1, 66), Vector2(3, 58), Vector2(17, 57), Vector2(20, 44), Vector2(17, 36), Vector2(-3, 37), Vector2(1, -34), Vector2(-3, -48), Vector2(3, -56), Vector2(2, -66), Vector2(4, -74), Vector2(12, -36), Vector2(-14, -50), Vector2(-16, 18), Vector2(-7, 18), Vector2(14, -92)]
	for q: Vector2 in quiet:
		for i in 7:
			var p: Vector2 = q + Vector2(rng.randfn(0.0, 1.3), rng.randfn(0.0, 1.3))
			_bush(put, p, rng.randf_range(0.95, 1.35))
	for i in 640:
		var p := Vector2(rng.randf_range(X0 + 6, X0 + W - 7), rng.randf_range(Z0 + 6, Z0 + D - 7))
		if open.call(p, 2.4) and not _near_place(p, 1.4) and data.blocked[roundi(p.y - Z0) * W + roundi(p.x - X0)] == 0:
			_bush(put, p, rng.randf_range(0.7, 1.4))
	# Tall dry grass: fields a crouching man disappears in.
	for f: Array in [[-2.0, 68.0, 5.0], [16.0, 66.0, 5.5], [-30.0, 62.0, 7.0], [-10.0, 38.0, 5.0], [22.0, 28.0, 7.0], [-22.0, 34.0, 5.0], [16.0, -14.0, 7.0], [-6.0, -36.0, 6.0], [0.0, -78.0, 5.0], [-26.0, -44.0, 8.0], [44.0, -30.0, 6.0], [40.0, 40.0, 7.0], [-60.0, 48.0, 7.0]]:
		data.hides.append(Vector3(f[0], f[1], f[2] * 0.9))
		var n := int(f[2] * f[2] * 7.5)
		for i in n:
			var a := rng.randf() * TAU
			var r: float = f[2] * sqrt(rng.randf()) * (1.0 + 0.12 * sin(a * 5.0))
			var p := Vector2(f[0] + cos(a) * r, f[1] + sin(a) * r)
			if _along(TRACK, p) > 1.6 and _along(ROAD, p) > 3.4:
				put.call("places/tuft_a", p, rng.randf_range(1.5, 2.2), 0.1)
	for i in 24000:
		var p := Vector2(rng.randf_range(X0 + 4, X0 + W - 5), rng.randf_range(Z0 + 4, Z0 + D - 5))
		var g := clampf(0.52 + hill.get_noise_2d(p.x * 2.2 + 500.0, p.y * 2.2) * 1.3, 0.0, 1.0)
		if g < 0.42 or _along(ROAD, p) < 3.4 or _along(TRACK, p) < 1.8 or BASE.grow(1.0).has_point(p) or absf(p.y - _river(p.x)) < 4.5 or _near_place(p, 0.1):
			continue
		if _normal(roundi(p.x - X0), roundi(p.y - Z0)).y < 0.8:
			continue
		put.call("places/tuft_b" if rng.randf() < 0.75 else "places/tuft_a", p, rng.randf_range(0.7, 1.35), 0.1)
	# Loose stones, mostly along the river.
	for i in 2600:
		var x := rng.randf_range(X0 + 4, X0 + W - 5)
		var p := Vector2(x, _river(x) + rng.randfn(0.0, 2.6)) if i < 1300 else Vector2(x, rng.randf_range(Z0 + 4, Z0 + D - 5))
		if BASE.has_point(p) or _near_place(p, 0.0):
			continue
		put.call("props/" + ["rock_a", "rock_b"].pick_random(), p, rng.randf_range(0.8, 2.4), 0.5, 0.02)
	for k: String in sets:
		var key := k.get_slice("|", 0)
		var list: Array = sets[k]
		# Kept as plain numbers: the engine fills the real batches when the valley loads.
		var buf := PackedFloat32Array()
		for t: Transform3D in list:
			buf.append_array([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z])
		data.plants[k] = buf
		_mesh("res://art/%s.glb" % key)
	print("LOG trees ", trunks.size(), " boulders ", big, " groups ", sets.size())


func _bush(put: Callable, p: Vector2, s: float) -> void:
	put.call("places/" + ["bush_a", "bush_b"].pick_random(), p, s, 0.12)
	data.hides.append(Vector3(p.x, p.y, 1.05 * s))


func _trunk_bodies(trunks: Array[Vector2]) -> void:
	var body := StaticBody3D.new()
	body.name = "Trunks"
	body.collision_mask = 0
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.24
	cyl.height = 4.0
	for i in trunks.size():
		var cs := CollisionShape3D.new()
		cs.name = "T%d" % i
		cs.shape = cyl
		cs.position = Vector3(trunks[i].x, data.height(trunks[i].x, trunks[i].y) + 1.8, trunks[i].y)
		body.add_child(cs)
	root_node.add_child(body)


func _marks() -> void:
	# The bridge is walkable though it hangs over the river bed.
	for z in range(42, 55):
		for x in [7, 8, 9]:
			data.blocked[(z - int(Z0)) * W + x - int(X0)] = 0
	data.marks = {"road": PackedVector2Array(ROAD), "cave": CAVE, "base": BASE}

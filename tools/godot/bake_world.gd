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
	["wall_b", 2.0, 62.0, 0.0], ["wall_a", 14.5, 60.5, 20.0], ["bridge", 8.0, 47.5, 0.0], ["bags_a", 4.2, 38.8, 8.0], ["bags_a", 12.4, 39.4, -14.0],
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
	"haystack": [1.3, 1.3], "woodpile": [0.95, 0.65], "washing": [2.3, 0.2], "cart": [1.2, 1.7], "grave": [0.6, 1.2], "cairn": [0.45, 0.45], "pen": [2.1, 0.2], "beam_lamp": [0.3, 0.3],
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
## Another land built with the same tools (bake_mountain.gd) has its own name and its own answers to the functions below.
var world := "valley"


func _places() -> Array:
	return PLACES


## For the layout: what the wheels and boots press into the ground, and where water runs.
func _lines() -> Dictionary:
	return {"road": ROAD, "track": TRACK, "trails": TRAIL}


func _file(what: String) -> String:
	return "res://world/%s%s" % [what, "" if world == "valley" else "_" + world]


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
	_fill()
	_lawn()
	_stream()
	_mist()
	_marks()
	_layout()
	_own(root_node)
	var scene := PackedScene.new()
	scene.pack(root_node)
	ResourceSaver.save(scene, "res://world/valley.scn", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(data, "res://world/valley_data.res", ResourceSaver.FLAG_COMPRESS)
	var free := data.blocked.count(0)
	print("LOG valley saved: ", FileAccess.get_file_as_bytes("res://world/valley.scn").size() / 1024, " KB, free cells ", free, ", hides ", data.hides.size(), ", cover ", data.cover.size())
	root_node.free()
	quit()


## Where everything stands, for tools/blender/bake_ground.py, which works out how much sky each spot of ground sees.
func _layout() -> void:
	var out := {"origin": [X0, Z0], "size": [W, D], "heights": Array(data.heights), "things": [], "plants": {}, "road": [], "track": [], "trails": []}
	for m in root_node.get_children():
		if m is MeshInstance3D and m.mesh and m.mesh.resource_path.begins_with("res://world/mesh/"):
			var name: String = m.mesh.resource_path.get_file().get_basename()
			var t: Transform3D = m.transform
			out.things.append([name.replace("places_", "places/").replace("props_", "props/"), [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]])
	for k: String in data.plants:
		var key := k.get_slice("|", 0).get_file()
		if not out.plants.has(key):
			out.plants[key] = []
		var b: PackedFloat32Array = data.plants[k]
		for i in range(0, b.size(), 12):
			out.plants[key].append([snappedf(b[i + 3], 0.01), snappedf(b[i + 11], 0.01), snappedf(Vector3(b[i], b[i + 4], b[i + 8]).length(), 0.01)])
	var lines := _lines()
	for l: String in lines:
		out[l] = []
		for p: Vector2 in lines[l]:
			out[l].append([p.x, p.y])
	out["world"] = world
	var f := FileAccess.open("res://build/layout%s.json" % ("" if world == "valley" else "_" + world), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))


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
	# Where the bridge stands both banks are brought to one height, the way runs level up to it, and the cut is as
	# steep as a wall: the bridge reaches from edge to edge. Elsewhere the banks can be climbed.
	var bank := data.height(8, 37) * 0.5 + data.height(8, 58) * 0.5
	for iz in D:
		for ix in W:
			var x := X0 + ix
			var z := Z0 + iz
			var d := absf(z - _river(x))
			if d < 17.0:
				var i := iz * W + ix
				var by := 1.0 - smoothstep(2.6, 6.5, absf(x - 8.0))
				var side := lerpf(smoothstep(9.0, 4.2, d), smoothstep(4.95, 3.9, d), by)
				var here := lerpf(data.heights[i], bank, by * smoothstep(17.0, 6.0, d))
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
	add.call("stone", "surfaces/stone_wall.jpg", "surfaces/stone_wall_n.jpg", Color(1.08, 1.05, 1.0), 0.42, 0.93, 0.08, 1.6)
	add.call("rock", "surfaces/rock.jpg", "surfaces/rock_n.jpg", Color(1.18, 1.13, 1.05), 0.55, 0.90, 0.08, 1.6)
	add.call("plaster", "surfaces/plaster.jpg", "surfaces/plaster_n.jpg", Color(1.10, 1.08, 1.04), 0.45, 0.93, 0.0, 1.2)
	add.call("clay", "surfaces/clay.jpg", "surfaces/clay_n.jpg", Color(1.7, 1.5, 1.3), 0.5)
	add.call("wood", "surfaces/planks.jpg", "surfaces/planks_n.jpg", Color(1.30, 1.18, 1.02), 0.7, 0.82, 0.10, 1.4)
	add.call("charred", "surfaces/planks.jpg", "surfaces/planks_n.jpg", Color(0.20, 0.18, 0.17), 0.7, 0.62, 0.02, 2.0)
	add.call("bark", "surfaces/bark.jpg", "surfaces/bark_n.jpg", Color(1.7, 1.4, 1.15), 1.0, 0.92, 0.05, 1.6)
	add.call("canvas", "surfaces/canvas.jpg", "surfaces/canvas_n.jpg", Color(0.76, 0.79, 0.74), 1.6, 0.88, 0.06, 1.2)
	add.call("sack", "surfaces/sack.jpg", "surfaces/sack_n.jpg", Color(0.90, 0.90, 0.88), 1.0, 0.92, 0.08, 1.2)
	add.call("army_paint", "surfaces/paint.jpg", "surfaces/paint_n.jpg", Color(0.92, 0.95, 0.88), 0.5, 0.46, 0.16, 1.0)
	add.call("steel", "", "", Color(0.34, 0.35, 0.36), 1.0, 0.36, 0.0)
	add.call("tin", "surfaces/tin.jpg", "surfaces/tin_n.jpg", Color(1.25, 1.42, 1.50), 0.5, 0.42, 0.10, 1.6)
	add.call("dark", "", "", Color(0.03, 0.03, 0.03), 1.0, 0.8, 0.05)
	add.call("rope", "", "", Color(0.45, 0.36, 0.24), 1.0)
	add.call("tyre", "", "", Color(0.05, 0.05, 0.05), 1.0, 0.95, 0.15)
	add.call("lamp_glass", "", "", Color(1.0, 0.93, 0.74), 1.0, 0.2, 0.0)
	add.call("glass", "", "", Color(0.10, 0.13, 0.15), 1.0, 0.15, 0.10)
	add.call("flag", "surfaces/flag.jpg", "", Color(1, 1, 1), 1.0, 0.95, 0.0)
	add.call("cactus", "surfaces/clay.jpg", "", Color(0.62, 0.80, 0.50), 1.4, 0.75, 0.10)
	add.call("fruit", "", "", Color(0.62, 0.13, 0.10), 1.0, 0.6, 0.0)
	add.call("straw", "surfaces/straw.jpg", "surfaces/straw_n.jpg", Color(1.22, 1.14, 0.92), 0.8, 0.95, 0.05, 1.3)
	add.call("earth", "surfaces/dirt.jpg", "surfaces/dirt_n.jpg", Color(0.95, 0.82, 0.70), 0.5, 0.95, 0.0, 1.4)
	add.call("cloth_white", "surfaces/cloth.jpg", "surfaces/cloth_n.jpg", Color(1.30, 1.26, 1.14), 2.0, 0.92, 0.03)
	add.call("cloth_red", "surfaces/cloth.jpg", "surfaces/cloth_n.jpg", Color(0.92, 0.60, 0.20), 2.0, 0.92, 0.03)
	add.call("cloth_blue", "surfaces/cloth.jpg", "surfaces/cloth_n.jpg", Color(0.24, 0.42, 0.66), 2.0, 0.92, 0.03)
	for n: String in ["steel", "tin"]:
		mats[n].set_shader_parameter("metallic", 0.6)
		_keep(n, mats[n])
	mats["glass"].set_shader_parameter("metallic", 0.4)
	_keep("glass", mats["glass"])
	var blade := ShaderMaterial.new()
	blade.shader = load("res://shaders/blade.gdshader")
	_keep("blade", blade)
	var leaf_add := func(name: String, tex: String, tint: Color, dry: Color, sway: float, grass := false) -> void:
		var m := ShaderMaterial.new()
		m.shader = leaf
		m.set_shader_parameter("albedo_tex", _tex("cards/" + tex + ".png"))
		m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		m.set_shader_parameter("dry", Vector3(dry.r, dry.g, dry.b))
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("fades", true)
		if grass:
			m.set_shader_parameter("cut", 0.3)
		_keep(name, m)
	leaf_add.call("leaf_pine_a", "pine_a", Color(0.95, 0.98, 0.76), Color(1.2, 1.05, 0.74), 0.010)
	leaf_add.call("leaf_pine_b", "pine_b", Color(0.95, 0.98, 0.76), Color(1.2, 1.05, 0.74), 0.010)
	leaf_add.call("leaf_bush_a", "bush_a", Color(0.95, 0.98, 0.88), Color(1.12, 1.04, 0.84), 0.018)
	leaf_add.call("leaf_bush_b", "bush_b", Color(0.95, 0.98, 0.88), Color(1.12, 1.04, 0.84), 0.018)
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


## r path, g grass, b burnt, a stones of the river bed
func _paint(p: Vector2) -> Color:
	var n := fine.get_noise_2d(p.x, p.y)
	var road := maxf(smoothstep(4.6, 2.4, _along(ROAD, p)), maxf(smoothstep(2.6, 1.0, _along(TRACK, p)), maxf(smoothstep(1.9, 0.6, _along(TRAIL, p)), smoothstep(1.9, 0.6, _along(TRAIL_CAVE, p))) * 0.9))
	var bd := maxf(maxf(BASE.position.x - p.x, p.x - BASE.end.x), maxf(BASE.position.y - p.y, p.y - BASE.end.y))
	road = maxf(road, smoothstep(3.0, -3.0, bd) * (0.50 + n * 0.55))
	var green := clampf(0.52 + hill.get_noise_2d(p.x * 2.2 + 500.0, p.y * 2.2) * 1.3 + n * 0.3, 0.0, 1.0)
	var burnt := 0.0
	for pl: Array in PLACES:
		if String(pl[0]).begins_with("house_ruin") and pl[2] > 70.0:
			burnt = maxf(burnt, smoothstep(8.0, 3.0, p.distance_to(Vector2(pl[1], pl[2])) + n * 3.0))
	var bed := smoothstep(5.5, 3.2, absf(p.y - _river(p.x)) + n * 1.2)
	if bed > 0.3:
		road = 0.0 if absf(p.x - 8.0) > 2.2 else road * (1.0 - bed)
	return Color(road, green * (1.0 - bed), burnt, bed)


func _ground() -> void:
	# What lies on the ground, two dots to the metre.
	var img := Image.create(W * 2, D * 2, false, Image.FORMAT_RGBA8)
	for py in D * 2:
		for px in W * 2:
			img.set_pixel(px, py, _paint(Vector2(X0 + px * 0.5, Z0 + py * 0.5)))
	img.save_png(_file("splat") + ".png")
	if world == "valley":
		var blotch := FastNoiseLite.new()
		blotch.frequency = 0.02
		blotch.fractal_octaves = 5
		blotch.get_seamless_image(256, 256, false, false, 0.2).save_png("res://world/blotch.png")
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	for t in ["grass", "soil", "stones", "path", "bed", "burnt"]:
		m.set_shader_parameter(t + "_tex", _tex("surfaces/g_%s.webp" % t))
	m.set_shader_parameter("cliff_tex", _tex("surfaces/cliff.jpg"))
	m.set_shader_parameter("detail", load(_file("detail") + ".png") if ResourceLoader.exists(_file("detail") + ".png") else load("res://world/detail.png"))
	m.set_shader_parameter("splat", load(_file("splat") + ".png") if ResourceLoader.exists(_file("splat") + ".png") else load("res://world/splat.png"))
	m.set_shader_parameter("blotch", load("res://world/blotch.png"))
	m.set_shader_parameter("origin", Vector2(X0, Z0) - Vector2(0.25, 0.25))
	m.set_shader_parameter("extent", Vector2(W, D))
	_keep(_file("ground").get_file(), m)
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


## A bought model gets the valley's own material: quieter colours, the shadows of clouds, and it opens before the hero.
func _calm(old: BaseMaterial3D, what: String, i: int) -> Material:
	var whole := what
	if old == null or old.albedo_texture == null or old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return old
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/solid.gdshader")
	var rock := what.begins_with("boulder") or what.begins_with("rock") or what.begins_with("cliff") or what == "fire_pit"
	m.set_shader_parameter("albedo_tex", old.albedo_texture)
	if old.normal_texture:
		m.set_shader_parameter("normal_tex", old.normal_texture)
	what = what.get_slice("__", 0)
	m.set_shader_parameter("grey", 0.06 if what.begins_with("it_") or what in ["dresser", "drawers", "cabinet", "nightstand", "locker", "toolbox"] else 1.0 if what.begins_with("rock") else 0.62 if rock else {"crate_ammo": 0.50, "crate_wood": 0.42, "table": 0.35, "medical_box": 0.0, "barrel": 0.30, "bucket": 0.4, "basket": 0.3, "stump": 0.4, "dead_trunk": 0.45}.get(what, 0.25))
	m.set_shader_parameter("tint", Color(1.55, 1.52, 1.46) if what.begins_with("rock") else Color(1.05, 1.03, 0.98) if rock else (Color(0.92, 0.95, 0.90) if what.begins_with("crate") or what == "table" else Color(1, 1, 1)))
	m.set_shader_parameter("roughness", 0.92 if rock else (0.5 if what in ["barrel", "jerrycan", "compressor", "radio", "lantern", "spade"] else 0.85))
	m.set_shader_parameter("dust", 0.10)
	m.set_shader_parameter("bump", 1.2)
	_keep("prop_%s_%d" % [whole, i], m)
	return m


## Without the coarser copies the importer makes: grass with half its blades melted together looks like nothing.
func _plain(from: ArrayMesh) -> ArrayMesh:
	var to := ArrayMesh.new()
	for i in from.get_surface_count():
		to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, from.surface_get_arrays(i))
		to.surface_set_material(i, from.surface_get_material(i))
	return to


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
		elif path.contains("/props/"):
			mesh.surface_set_material(i, _calm(mesh.surface_get_material(i), path.get_file().get_basename(), i))
	n.free()
	if mesh.surface_get_material(0) == mats["blade"]:
		mesh = _plain(mesh)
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
	if what in ["wall_a", "wall_b", "bags_a", "wire", "pen", "washing"]:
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
	if what in ["tent_a", "tent_b", "truck", "well", "bags_a", "wire", "wall_a", "wall_b", "mast", "flag", "haystack", "woodpile", "washing", "cart", "grave", "cairn", "pen"]:
		var box := BoxShape3D.new()
		var f: Array = FOOT[what]
		var high: float = {"tent_a": 2.0, "tent_b": 2.4, "truck": 2.5, "well": 0.85, "bags_a": 1.0, "wire": 1.1, "wall_a": 1.02, "wall_b": 0.9, "mast": 3.0, "flag": 1.0,
			"haystack": 1.6, "woodpile": 0.8, "washing": 0.3, "cart": 0.9, "grave": 0.4, "cairn": 1.1, "pen": 0.4}[what]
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
	for pl: Array in _places():
		var f: Array = FOOT.get(pl[0], [2.0, 5.0])
		if p.distance_to(Vector2(pl[1], pl[2])) < maxf(f[0], f[1]) + gap:
			return true
	return false


func _nature() -> void:
	var sets := {}
	var put := func(key: String, p: Vector2, scale: float, tilt := 0.0, sink := 0.0) -> void:
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt))
		var k := "%s|%d|%d" % [key, floori((p.x - X0) / 40.0), floori((p.y - Z0) / 40.0)]
		if key.contains("tuft"):
			# Grass is many corners: in smaller squares, so little is worked out that is not on the screen.
			k = "%s|%d|%d" % [key, 500 + floori((p.x - X0) / 20.0), floori((p.y - Z0) / 20.0)]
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
		put.call("places/tuft_b" if rng.randf() < 0.75 else "places/tuft_c", p, rng.randf_range(0.7, 1.35), 0.1)
	# Loose stones, mostly along the river.
	for i in 2600:
		var x := rng.randf_range(X0 + 4, X0 + W - 5)
		var p := Vector2(x, _river(x) + rng.randfn(0.0, 2.6)) if i < 1300 else Vector2(x, rng.randf_range(Z0 + 4, Z0 + D - 5))
		if BASE.has_point(p) or _near_place(p, 0.0):
			continue
		put.call("props/" + ["rock_a", "rock_b"].pick_random(), p, rng.randf_range(0.8, 2.4), 0.5, 0.02)
	_batches(sets)
	print("LOG trees ", trunks.size(), " boulders ", big, " groups ", sets.size())
	_shafts(trunks)


## Grass where the ground is green, weeds at the foot of every wall and stone and along the paths. Its own dice.
func _lawn() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1956
	var sets := {}
	var put := func(key: String, p: Vector2, scale: float) -> void:
		var i := roundi(p.y - Z0) * W + roundi(p.x - X0)
		if p.x < X0 + 4 or p.y < Z0 + 4 or p.x > X0 + W - 5 or p.y > Z0 + D - 5 or _normal(roundi(p.x - X0), roundi(p.y - Z0)).y < 0.8 or i < 0:
			return
		var k := "%s|%d|%d" % [key, 500 + floori((p.x - X0) / 20.0), floori((p.y - Z0) / 20.0)]
		if not sets.has(k):
			sets[k] = []
		sets[k].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(scale, scale * r.randf_range(0.8, 1.2), scale)), Vector3(p.x, data.height(p.x, p.y), p.y)))
	var img := (load("res://world/splat.png") as Texture2D).get_image()
	img.decompress()
	var n := 0
	for i in 60000:
		var p := Vector2(r.randf_range(X0 + 5, X0 + W - 6), r.randf_range(Z0 + 5, Z0 + D - 6))
		var s := img.get_pixel(clampi(int((p.x - X0) * 2.0), 0, W * 2 - 1), clampi(int((p.y - Z0) * 2.0), 0, D * 2 - 1))
		var clump := fine.get_noise_2d(p.x * 5.0, p.y * 5.0)
		if s.g < 0.45 or s.r > 0.35 or s.b > 0.4 or clump < 0.12 - s.g * 0.35 or _inside(p):
			continue
		put.call("places/tuft_b", p, r.randf_range(0.8, 1.5))
		n += 1
	for m: Node in root_node.get_children():
		if not m is MeshInstance3D:
			continue
		var w := String(m.name)
		var foot: Array = []
		for k: String in FOOT:
			if w.begins_with(k):
				foot = FOOT[k]
		if w.begins_with("boulder"):
			foot = [0.9 * m.scale.x, 0.8 * m.scale.x]
		if foot.is_empty() or w.begins_with("wire") or w.begins_with("washing") or w.begins_with("bags") or w.begins_with("truck"):
			continue
		for i in int((foot[0] + foot[1]) * 5.5):
			var a := r.randf() * TAU
			var e := Vector2(cos(a), sin(a))
			e /= maxf(absf(e.x), absf(e.y))
			var q := Vector3(e.x * (foot[0] + r.randf_range(0.02, 0.35)), 0, e.y * (foot[1] + r.randf_range(0.02, 0.35)))
			q = m.transform.basis.orthonormalized() * q + m.position
			put.call("places/tuft_c" if r.randf() < 0.55 else "places/tuft_b", Vector2(q.x, q.z), r.randf_range(0.6, 1.15))
	for line: Array in [[ROAD, 3.6], [TRACK, 1.9], [TRAIL, 1.5], [TRAIL_CAVE, 1.5]]:
		for i in 1500:
			var j := r.randi_range(0, line[0].size() - 2)
			var a: Vector2 = line[0][j]
			var b: Vector2 = line[0][j + 1]
			var p := a.lerp(b, r.randf()) + (b - a).orthogonal().normalized() * (float(line[1]) + absf(r.randfn(0, 0.8))) * (1.0 if r.randf() < 0.5 else -1.0)
			if fine.get_noise_2d(p.x * 3.0, p.y * 3.0) > -0.05 and _along(line[0], p) > line[1] - 0.2 and not BASE.grow(1.0).has_point(p) and not _inside(p) and absf(p.y - _river(p.x)) > 4.5:
				put.call("places/tuft_c" if r.randf() < 0.4 else "places/tuft_b", p, r.randf_range(0.6, 1.2))
	_batches(sets)
	print("LOG lawn ", n)


func _inside(p: Vector2) -> bool:
	if BASE.grow(1.0).has_point(p) or absf(p.y - _river(p.x)) < 4.2 or _along(ROAD, p) < 3.0 or _along(TRACK, p) < 1.5:
		return true
	for pl: Array in PLACES + FILL:
		if FOOT.has(pl[0]):
			var f: Array = FOOT[pl[0]]
			var q := (p - Vector2(pl[1], pl[2])).rotated(deg_to_rad(pl[3]))
			if absf(q.x) < f[0] + 0.1 and absf(q.y) < f[1] + 0.1:
				return true
	return false


func _batches(sets: Dictionary) -> void:
	for k: String in sets:
		var key := k.get_slice("|", 0)
		var list: Array = sets[k]
		# Kept as plain numbers: the engine fills the real batches when the valley loads.
		var buf: PackedFloat32Array = data.plants.get(k, PackedFloat32Array())
		for t: Transform3D in list:
			buf.append_array([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z])
		data.plants[k] = buf
		_mesh("res://art/%s.glb" % key)


## Where the low sun gets through between the trees.
func _shafts(trunks: Array[Vector2]) -> void:
	var out := PackedVector3Array()
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in trunks.size() * 2:
		# In little bundles on the shaded side of the trees.
		var p: Vector2 = trunks[i / 2] + Vector2(-2.2, -1.7) + Vector2(r.randfn(0, 1.3), r.randfn(0, 1.3))
		out.append(Vector3(p.x, data.height(clampf(p.x, X0 + 1, X0 + W - 3), clampf(p.y, Z0 + 1, Z0 + D - 3)), p.y))
	data.marks["shafts"] = out


## Everything that was added later so the valley does not feel empty. Its own dice: what stood before stays where it was.
const KEEP_CLEAR := [Vector2(-42.5, 26.5), Vector2(-14.5, 16.4), Vector2(-22.2, 15.4), Vector2(-26.8, 14.0), Vector2(8, 42), Vector2(-27.5, 97.5), Vector2(-21, 85), Vector2(-15, 80), Vector2(-37, -36), Vector2(-33.5, -39),
	Vector2(-24, -14), Vector2(-22, -40), Vector2(-10, -60), Vector2(2, -70), Vector2(-74, -95), Vector2(-34, 27), Vector2(5.6, 37.6), Vector2(-74.2, 38.4), Vector2(-76, 31), Vector2(-29, 85.6), Vector2(70.5, -7.5), Vector2(77, 61)]
const FILL := [
	["haystack", -35.0, 69.0, 0.0], ["haystack", -38.6, 65.6, 40.0], ["haystack", 13.5, 71.5, 0.0], ["haystack", -69.0, 25.0, 0.0], ["haystack", -65.4, 22.6, 80.0], ["haystack", 29.0, 29.0, 0.0], ["haystack", 32.6, 32.0, 20.0], ["haystack", 68.0, 53.0, 0.0], ["haystack", -46.0, 74.0, 0.0],
	["woodpile", -29.3, 92.5, 98.0], ["woodpile", -82.6, 32.0, 100.0], ["woodpile", 24.6, -74.4, 30.0], ["woodpile", -13.0, 89.5, 60.0],
	["washing", -5.4, 92.3, 18.0], ["washing", -78.0, 27.5, 10.0], ["washing", -33.5, 84.6, 100.0],
	["cart", -3.0, 83.4, 35.0], ["cart", 21.0, 11.5, 110.0], ["cart", -69.0, 31.0, 160.0],
	["cairn", -31.5, -24.5, 0.0], ["cairn", -46.8, -51.0, 0.0], ["cairn", -57.0, -76.5, 0.0], ["cairn", -21.0, 30.2, 0.0], ["cairn", -52.0, 33.5, 0.0], ["cairn", 0.5, 26.5, 0.0], ["cairn", -24.5, -11.5, 0.0],
	["pen", -72.0, 51.5, 0.0], ["pen", -68.0, 51.5, 0.0], ["pen", -72.0, 59.5, 0.0], ["pen", -68.0, 59.5, 0.0], ["pen", -74.0, 53.5, 90.0], ["pen", -74.0, 57.5, 90.0], ["pen", -66.0, 57.5, 90.0],
]
func _fill() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1955
	var sets := {}
	var put := func(key: String, p: Vector2, scale: float, tilt := 0.0) -> void:
		var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-tilt, tilt))
		var k := "%s|%d|%d" % [key, floori((p.x - X0) / 40.0), floori((p.y - Z0) / 40.0)]
		if not sets.has(k):
			sets[k] = []
		sets[k].append(Transform3D(b.scaled(Vector3.ONE * scale), Vector3(p.x, data.height(p.x, p.y), p.y)))
	for f: Array in FILL:
		_place(f[0], f[1], f[2], f[3])
	# The new graves above the village: two rows, all of the same week.
	for i in 9:
		_place("grave", -37.5 + (i % 5) * 2.0 + r.randf_range(-0.2, 0.2), 107.5 + (i / 5) * 3.4, 90.0 + r.randf_range(-6, 6) - 90.0)
	var free := func(p: Vector2, gap: float) -> bool:
		if p.x < X0 + 6 or p.y < Z0 + 6 or p.x > X0 + W - 7 or p.y > Z0 + D - 7 or data.blocked[roundi(p.y - Z0) * W + roundi(p.x - X0)] == 1:
			return false
		for q: Vector2 in KEEP_CLEAR:
			if q.distance_to(p) < 3.0 + gap:
				return false
		for q: Array in FILL:
			if Vector2(q[1], q[2]).distance_to(p) < 2.2 + gap * 0.5:
				return false
		return _along(ROAD, p) > 3.6 + gap and _along(TRACK, p) > 1.8 + gap and _along(TRAIL, p) > 1.5 + gap and _along(TRAIL_CAVE, p) > 1.5 + gap and not BASE.grow(3.0).has_point(p) and not _near_place(p, 0.6 + gap)
	# Old terraces: dry walls that follow the slope, the way every hillside was farmed.
	var made := 0
	var tries := 0
	while made < 11 and tries < 900:
		tries += 1
		var p := Vector2(r.randf_range(-70, 70), r.randf_range(-35, 104))
		var row: Array[Vector3] = []
		for i in r.randi_range(3, 5):
			var n := _normal(roundi(p.x - X0), roundi(p.y - Z0))
			if n.y > 0.992 or n.y < 0.90 or not free.call(p, 3.0) or absf(p.y - _river(p.x)) < 9.0:
				break
			var along := Vector2(-n.z, n.x).normalized()
			if row.size() and along.dot(Vector2(p.x - row[-1].x, p.y - row[-1].y)) < 0.0:
				along = -along
			row.append(Vector3(p.x, p.y, rad_to_deg(atan2(-along.y, along.x))))
			p += along * 4.05
		if row.size() >= 3:
			made += 1
			for i in row.size():
				_place("wall_b" if (i + made) % 3 else "wall_a", row[i].x, row[i].y, row[i].z, -0.12)
	# Prickly pear: hedges round the village and the farms, single ones by the paths.
	var pears := 0
	for c: Array in [[-40, 94, 9], [-34, 100, 7], [-2, 104, 8], [2, 90, 8], [-24, 70, 6], [-42, 82, 7], [5, 74, 6], [-66, 34, 7], [-84, 44, 6], [66, 60, 6], [18, 24, 5], [-12, 32, 5], [-50, 30, 5], [28, 16, 5], [-30, 4, 5], [2, -14, 5], [-16, -30, 5], [-44, -44, 4], [58, 6, 5], [-6, 60, 5]]:
		var a := r.randf() * TAU
		for i in int(c[2]):
			var p: Vector2 = Vector2(c[0], c[1]) + Vector2.from_angle(a) * (i - c[2] * 0.5) * 1.5 + Vector2(r.randfn(0, 0.45), r.randfn(0, 0.45))
			if free.call(p, 0.4) and absf(p.y - _river(p.x)) > 5.0:
				put.call("places/" + ("cactus_a" if r.randf() < 0.45 else "cactus_b"), p, r.randf_range(0.85, 1.3), 0.06)
				_block(p.x, p.y, 0.45, 0.45, 0.0, 0.2)
				pears += 1
	# Fallen trees and stumps in the woods.
	var logs := 0
	for i in 400:
		if logs >= 22:
			break
		var p := Vector2(r.randf_range(-95, 95), r.randf_range(-110, 100))
		if free.call(p, 1.6) and absf(p.y - _river(p.x)) > 6.0 and _normal(roundi(p.x - X0), roundi(p.y - Z0)).y > 0.93:
			logs += 1
			if logs % 2:
				_prop("dead_trunk", p.x, p.y, r.randf() * 360.0, 0.12, 0.0)
				_block(p.x, p.y, 0.5, 0.5, 0.0, 0.2)
			else:
				_prop("stump", p.x, p.y, r.randf() * 360.0, 0.0, 0.7, r.randf_range(0.7, 1.0))
	# Low scrub, too small to hide a man, and spring flowers in drifts.
	var small := 0
	for i in 2600:
		var p := Vector2(r.randf_range(X0 + 6, X0 + W - 7), r.randf_range(Z0 + 6, Z0 + D - 7))
		if free.call(p, -0.4) and absf(p.y - _river(p.x)) > 4.0:
			put.call("places/bush_b", p, r.randf_range(0.30, 0.52), 0.2)
			small += 1
	for i in 85:
		var c := Vector2(r.randf_range(-85, 85), r.randf_range(-70, 112))
		for j in r.randi_range(14, 34):
			var p := c + Vector2(r.randfn(0, 2.0), r.randfn(0, 1.5))
			if free.call(p, 0.0) and absf(p.y - _river(p.x)) > 4.0:
				put.call("places/flower", p, r.randf_range(0.5, 0.95), 0.12)
	_batches(sets)
	print("LOG filled: terraces ", made, " prickly pears ", pears, " logs ", logs, " scrub ", small)


func _strip(name: String, mat: String, v: PackedVector3Array, uv: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array, to: Node) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var up := PackedVector3Array()
	up.resize(v.size())
	up.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = up
	if uv.size():
		arr[Mesh.ARRAY_TEX_UV] = uv
	if col.size():
		arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, mats[mat])
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi, true)


## A thin run of water in the middle of the river bed.
func _stream() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/stream.gdshader")
	m.set_shader_parameter("noise", load("res://world/blotch.png"))
	m.render_priority = -3
	_keep("stream", m)
	var x := X0 + 6
	while x < X0 + W - 8:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for i in 41:
			var px := minf(x + i, X0 + W - 7.0)
			var mid := _river(px) + sin(px * 0.33) * 0.9 + sin(px * 0.11 + 2.0) * 0.8
			var wide := 1.35 + 0.55 * sin(px * 0.21 + 1.0) + 0.3 * sin(px * 0.67)
			for j in 7:
				var z := mid + (j - 3) / 3.0 * wide
				v.append(Vector3(px, data.height(px, z) + 0.09, z))
				uv.append(Vector2(px, j / 6.0))
			if i < 40:
				for j in 6:
					var a := i * 7 + j
					idx.append_array([a, a + 7, a + 1, a + 1, a + 7, a + 8])
		_strip("Stream", "stream", v, uv, PackedColorArray(), idx, root_node)
		x += 40.0


func _mist_depth(x: float, z: float) -> float:
	var h := data.height(x, z)
	var around := 0.0
	for i in 8:
		var o := Vector2.from_angle(i * TAU / 8.0) * 11.0
		around += data.height(clampf(x + o.x, X0, X0 + W - 2), clampf(z + o.y, Z0, Z0 + D - 2)) / 8.0
	var d := 0.16 + smoothstep(0.1, 1.5, around - h) * 0.75
	d = maxf(d, smoothstep(12.0, 4.0, absf(z - _river(x))) * 0.95)
	d = maxf(d, smoothstep(30.0, 12.0, Vector2(x + 20, z - 90).length()) * 0.42)
	if x < -24.0 and z < -16.0:
		d = maxf(d, 0.60 + hill.get_noise_2d(x * 2.0, z * 2.0) * 0.5)
	d = maxf(d, smoothstep(72.0, 92.0, absf(x)) * 0.8)
	d = maxf(d, smoothstep(98.0, 114.0, absf(z)) * 0.8)
	var bd := maxf(maxf(BASE.position.x - x, x - BASE.end.x), maxf(BASE.position.y - z, z - BASE.end.y))
	return clampf(d * lerpf(0.30, 1.0, smoothstep(-4.0, 9.0, bd)), 0.0, 1.0)


## The cloth the fog is made of: thick where cold air would gather, thin in the outpost where you need your eyes.
func _mist() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mist.gdshader")
	m.set_shader_parameter("noise", load("res://world/blotch.png"))
	m.render_priority = -2
	_keep("mist", m)
	var holder := Node3D.new()
	holder.name = "Mist"
	root_node.add_child(holder)
	for cz in range(0, D - 1, 40):
		for cx in range(0, W - 1, 40):
			var nx := mini(20, (W - 1 - cx) / 2) + 1
			var nz := mini(20, (D - 1 - cz) / 2) + 1
			var v := PackedVector3Array()
			var c := PackedColorArray()
			var idx := PackedInt32Array()
			for iz in nz:
				for ix in nx:
					var x := X0 + cx + ix * 2
					var z := Z0 + cz + iz * 2
					# Over the highest of its neighbours, so no hump sticks out of it.
					var top := data.height(x, z)
					for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
						top = maxf(top, data.height(x + o.x, z + o.y) - 0.15)
					v.append(Vector3(x, top, z))
					c.append(Color(1, 1, 1, _mist_depth(x, z)))
			for iz in nz - 1:
				for ix in nx - 1:
					var a := iz * nx + ix
					idx.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
			_strip("M", "mist", v, PackedVector2Array(), c, idx, holder)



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
	# Nobody plans a way from the river bed up through its planks.
	for z in range(43, 53):
		for x in [6, 10]:
			data.blocked[(z - int(Z0)) * W + x - int(X0)] = 1
	data.marks.merge({"road": PackedVector2Array(ROAD), "cave": CAVE, "base": BASE}, true)

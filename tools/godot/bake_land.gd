extends "res://tools/godot/bake_world.gd"
## Packs what tools/land/make_land.py drew: the materials and models of the open land, and one file for the rules.
##   godot --headless -s tools/godot/bake_land.gd

const DIR := "res://build/land/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://world/mesh")
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "land.json"))
	var d := LandData.new()
	d.origin = Vector2(j.origin[0], j.origin[1])
	d.size = Vector2i(int(j.size[0]), int(j.size[1]))
	d.heights = FileAccess.get_file_as_bytes(DIR + "heights.bin").to_float32_array()
	d.blocked = FileAccess.get_file_as_bytes(DIR + "blocked.bin")
	d.river = FileAccess.get_file_as_bytes(DIR + "river.bin").to_float32_array()
	d.river_x = FileAccess.get_file_as_bytes(DIR + "river_x.bin").to_float32_array()
	d.green = FileAccess.get_file_as_bytes(DIR + "plants.bin").to_float32_array()
	d.road = FileAccess.get_file_as_bytes(DIR + "road.bin")
	d.region = FileAccess.get_file_as_bytes(DIR + "region.bin")
	d.peaks = j.peaks
	d.fall = j.fall
	d.fords = j.fords
	d.index = j.index
	d.zones = j.zones
	d.outdoor = j.outdoor
	d.vehicles = j.vehicles
	d.houses = j.houses
	d.buildings = j.buildings
	d.bridges = j.bridges
	for r: String in j.roads:
		var line := PackedVector2Array()
		for p: Array in j.roads[r]:
			line.append(Vector2(p[0], p[1]))
		d.roads[r] = line
	for c: Array in j.cover:
		d.cover.append(PackedFloat32Array(c))
	for h: Array in j.hides:
		d.hides.append(Vector3(h[0], h[1], h[2]))
	d.marks = {"camp": Vector2(j.camp[0], j.camp[1]), "piers": j.piers, "crows": j.crows.map(func(c: Array) -> Vector2: return Vector2(c[0], c[1])), "goats": j.goats.map(func(g: Array) -> Array: return [Vector2(g[0][0], g[0][1]), int(g[1])])}
	data = d
	_materials()
	_more_materials()
	var models := {}
	for t: Array in j.things:
		_into(d.things, t[1], t[3], t)
		models[t[0]] = true
	for w: Array in j.wire:
		_into(d.wire, w[0], w[2], w)
	models["wire"] = true
	for k: String in j.trunks:
		d.trunks[k] = j.trunks[k]
	for n: String in j.buildings:
		models[n + "_top"] = true
		for s: Array in j.buildings[n].stuff:
			if s.size() > 5:
				models[Boxes.model(s[0])] = true
				for q: Array in Boxes.ALL[s[0]].parts:
					models[s[0] + "__" + q[0]] = true
			else:
				models[s[0]] = true
	for f: String in DirAccess.get_files_at("res://art/props"):
		if f.begins_with("it_") and f.ends_with(".glb"):
			models[f.get_basename()] = true
	for n: String in ["jail_door", "mill_wheel", "mound", "trap_wire", "trap_mine", "jeep", "truck", "motorbike", "tent_camp", "chest", "bag", "flask", "bread", "rags", "sack_bag", "coat", "rounds", "tins", "dates", "cans", "medical_box", "ammo_box", "jerrycan", "bucket", "basket", "suitcase"]:
		models[n] = true
	for n: String in models:
		_mesh(_model(n))
	for k: String in j.index:
		for key: String in j.index[k]:
			_mesh("res://art/%s.glb" % key)
	ResourceSaver.save(d, "res://world/land_data.res", ResourceSaver.FLAG_COMPRESS)
	print("LOG land saved: ", FileAccess.get_file_as_bytes("res://world/land_data.res").size() / 1024, " KB, models ", models.size())
	quit()


static func _model(n: String) -> String:
	return "res://art/%s/%s.glb" % ["places" if ResourceLoader.exists("res://art/places/%s.glb" % n) else "props", n]


func _into(to: Dictionary, x: float, z: float, what: Array) -> void:
	var k := "%d_%d" % [clampi(floori((x + 512.0) / 64.0), 0, 15), clampi(floori((z + 512.0) / 64.0), 0, 15)]
	if not to.has(k):
		to[k] = []
	to[k].append(what)


func _more_materials() -> void:
	var add := func(name: String, tex: String, nrm: String, tint: Color, tile: float, rough: float, dust: float, bump: float, grey := 0.0) -> void:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/solid.gdshader")
		if tex != "":
			m.set_shader_parameter("albedo_tex", _tex(tex))
			m.set_shader_parameter("normal_tex", _tex(nrm))
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("tile", tile)
		m.set_shader_parameter("roughness", rough)
		m.set_shader_parameter("dust", dust)
		m.set_shader_parameter("bump", bump)
		m.set_shader_parameter("grey", grey)
		_keep(name, m)
	add.call("tiles", "surfaces/tiles.jpg", "surfaces/tiles_n.jpg", Color(1.02, 0.98, 0.94), 0.36, 0.85, 0.10, 1.5, 0.42)
	add.call("lime", "surfaces/plaster.jpg", "surfaces/plaster_n.jpg", Color(1.16, 1.15, 1.12), 0.45, 0.93, 0.05, 1.2, 0.72)
	add.call("roof_clay", "surfaces/clay.jpg", "surfaces/clay_n.jpg", Color(1.30, 1.20, 1.06), 0.5, 0.95, 0.10, 1.0, 0.45)
	add.call("concrete", "surfaces/concrete.jpg", "surfaces/concrete_n.jpg", Color(1.42, 1.38, 1.30), 0.40, 0.92, 0.12, 1.2)
	add.call("rusted", "surfaces/tin.jpg", "surfaces/tin_n.jpg", Color(1.04, 1.02, 0.98), 0.7, 0.95, 0.10, 1.6, 0.18)
	add.call("cave_rock", "surfaces/cliff.jpg", "surfaces/cliff_n.jpg", Color(1.05, 1.02, 0.98), 0.75, 0.95, 0.05, 1.8, 0.45)
	# Leaves of the regions: oak, cypress, poplar, thorn.
	for l: Array in [["leaf_oak", "bush_b", Color(0.66, 0.74, 0.46), Color(0.82, 0.80, 0.46), 0.012], ["leaf_cypress", "bush_a", Color(0.40, 0.52, 0.34), Color(0.47, 0.56, 0.34), 0.006],
			["leaf_poplar", "bush_b", Color(1.02, 1.20, 0.60), Color(1.22, 1.18, 0.58), 0.016], ["leaf_thorn", "bush_a", Color(1.12, 1.02, 0.80), Color(1.34, 1.08, 0.74), 0.008]]:
		var lm := ShaderMaterial.new()
		lm.shader = load("res://shaders/leaf.gdshader")
		lm.set_shader_parameter("albedo_tex", _tex("cards/%s.png" % l[1]))
		lm.set_shader_parameter("tint", Vector3(l[2].r, l[2].g, l[2].b))
		lm.set_shader_parameter("dry", Vector3(l[3].r, l[3].g, l[3].b))
		lm.set_shader_parameter("sway", l[4])
		lm.set_shader_parameter("fades", true)
		_keep(l[0], lm)
	add.call("painted", "", "", Color(0.80, 0.79, 0.76), 1.0, 0.62, 0.14, 1.0)
	add.call("water", "", "", Color(0.10, 0.22, 0.24), 1.0, 0.08, 0.0, 1.0)
	mats["water"].set_shader_parameter("metallic", 0.5)
	_keep("water", mats["water"])
	for f: String in ["flag_free", "flag_other"]:
		var c := ShaderMaterial.new()
		c.shader = mats["flag"].shader
		c.set_shader_parameter("albedo_tex", _tex("surfaces/%s.jpg" % f))
		c.set_shader_parameter("tint", Color(1, 1, 1))
		c.set_shader_parameter("roughness", 0.95)
		c.set_shader_parameter("dust", 0.0)
		_keep(f, c)
	var p := ShaderMaterial.new()
	p.shader = load("res://shaders/palm.gdshader")
	_keep("palm", p)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/land.gdshader")
	for t in ["grass", "soil", "stones", "path", "bed", "pave", "sand", "needles", "red", "straw", "meadow"]:
		m.set_shader_parameter(t + "_tex", _tex("surfaces/g_%s.webp" % t))
	m.set_shader_parameter("cliff_tex", _tex("surfaces/cliff.jpg"))
	m.set_shader_parameter("detail", load("res://world/detail_land.png"))
	m.set_shader_parameter("splat", load("res://world/splat_land.png"))
	m.set_shader_parameter("kinds", load("res://world/kinds_land.png"))
	m.set_shader_parameter("blotch", load("res://world/cloudy.png"))
	m.set_shader_parameter("origin", Vector2(-512, -512))
	m.set_shader_parameter("extent", Vector2(1024, 1024))
	_keep("ground_land", m)
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/sea.gdshader")
	s.set_shader_parameter("noise", load("res://world/blotch.png"))
	s.set_shader_parameter("origin", Vector2(-512, -512))
	s.render_priority = -3
	_keep("sea", s)
	var r := ShaderMaterial.new()
	r.shader = load("res://shaders/stream.gdshader")
	r.set_shader_parameter("noise", load("res://world/blotch.png"))
	r.set_shader_parameter("runs", 1.0)
	r.set_shader_parameter("play", 0.35)
	r.render_priority = -3
	_keep("river", r)
	var fall := r.duplicate() as ShaderMaterial
	fall.set_shader_parameter("foam", 1.0)
	fall.set_shader_parameter("play", 1.0)
	_keep("fall_land", fall)

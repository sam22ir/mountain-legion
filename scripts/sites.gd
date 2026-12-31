class_name Sites
extends Node
## The places worth finding in the open land, and what is special about each: the old fort with its prisoners, the cave that can become
## a second home, the lighthouse one can look out from, the watermill, the waterfall. What lies in them is Loot; where they are, make_land.py.

const FORT := "fort"
## Hours until the army has filled the cells again.
const FILL := 96.0
const CELLS := 3
const TRADES := ["medic", "scout", "gunner"]
## Who may sit in a cell: names nobody on the roads has.
const NAMES := ["Mebarek", "Lakhdar", "Azzedine", "Yazid", "Cherif", "Tayeb", "Messaoud", "Hamid", "Rachid", "Bachir", "Zoubir", "Idris"]
const FACES := ["farmer", "drifter_b", "drifter_a", "drifter_c"]
## Ways into a cell: seconds, how far it is heard.
const WAYS := {"keys": [1.1, 4.0], "crowbar": [3.6, 21.0]}
const DEN_ROOM := 28
## From the top of the lighthouse: how far the land comes onto the map, and how far his eye goes.
const TOP_INK := 230.0
const TOP_EYE := 118.0

var g: Land
## One for each cell: {called, who, trade}, or empty once he is out.
var cells: Array = []
var filled := -999.0
## The key turns in every door once it is out of the pack.
var key := false
## The cave, once he has made it his: {"chest": Bag}.
var den := {}
var mill_day := -1
var news := 0
var told := false
var up := false
var _men: Array = []
var _doors: Array = []
var _busy := false
var _house := {}
var _miller: Comrade
var _nodes := {}
var _den_nodes: Array[Node] = []
var _spin := 0.0


func back(d: Dictionary) -> void:
	cells = d.get("cells", [])
	filled = d.get("filled", -999.0)
	key = d.get("key", false)
	mill_day = d.get("mill_day", -1)
	news = d.get("news", 0)
	told = d.get("told", false)
	if d.has("den"):
		den = {"chest": Bag.back(d.den)}
	for h: Array in g.ground.houses:
		if h[0] in ["cells", "mill", "cave"]:
			_house[h[0]] = Transform3D(Basis(Vector3.UP, deg_to_rad(h[4])), Vector3(h[1], h[2], h[3]))
	if cells.is_empty() or g.clock - filled > FILL:
		_fill()


func keep() -> Dictionary:
	var d := {"cells": cells, "filled": filled, "key": key, "mill_day": mill_day, "news": news, "told": told}
	if den.size():
		d["den"] = den.chest.keep()
	return d


## A point of one of the houses: x right, z out of its door.
func spot(house: String, x: float, z: float, y := 0.0) -> Vector3:
	return _house[house] * Vector3(x, y, z)


func _fill() -> void:
	filled = g.clock
	key = false
	cells = []
	var names := NAMES.duplicate()
	for q in g.crowd:
		names.erase(q.called)
	for q: Dictionary in g.camp.get("guards", []) if g.camp.size() else []:
		names.erase(q.called)
	names.shuffle()
	var trades := TRADES.duplicate()
	trades.shuffle()
	for i in CELLS:
		cells.append({"called": names[i % names.size()], "who": FACES[(i + int(g.clock / FILL)) % FACES.size()], "trade": trades[i]})


func captives() -> int:
	return cells.filter(func(c: Dictionary) -> bool: return c.size() > 0).size()


## A free village tells him where its men have been taken.
func rumour() -> void:
	if told or captives() == 0:
		return
	told = true
	await g._wait(7.0)
	if g.over or not g.hero.alive:
		return
	g.chart.find(FORT, true)
	g.glass.banner(Tr.t("fort_told") % cells.filter(func(c: Dictionary) -> bool: return c.size() > 0)[0].called, Tr.t("fort_told_sub"))
	Sfx.ui("paper")


# ---------------------------------------------------------------- as he comes near

func tick(dt: float) -> void:
	var h := g.hero.global_position
	_prison(h)
	_mill(h)
	_water(h)
	_light(h)
	_cave(h)
	_arm_friends(dt)
	if g.clock - filled > FILL and h.distance_to(spot("cells", 0, 0)) > 150.0 and g._left_in(FORT) > 3:
		_fill()


func _near(h: Vector3, at: Vector3, far: float, was: bool) -> bool:
	return Vector2(h.x - at.x, h.z - at.z).length() < far + (16.0 if was else 0.0)


func _prison(h: Vector3) -> void:
	var near := _near(h, spot("cells", 0, 0), 54.0, _doors.size() > 0)
	if near and _doors.is_empty():
		for i in CELLS:
			_doors.append(_door(i))
			_men.append(_captive(i))
	elif not near and _doors.size():
		_clear()


func _clear() -> void:
	for d: Node in _doors:
		d.queue_free()
	for i in _men.size():
		if is_instance_valid(_men[i]):
			g._put_away(_men[i])
	_doors.clear()
	_men.clear()


func _door(i: int) -> Node3D:
	var m := MeshInstance3D.new()
	m.mesh = LandStage.mesh_of("jail_door")
	g.add_child(m)
	var x := (i - 1) * 4.0
	m.global_transform = Transform3D(_house.cells.basis, spot("cells", x - 0.85, 0.0, 0.05))
	var b := StaticBody3D.new()
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 2.2, 0.16)
	cs.shape = box
	cs.position = Vector3(0.85, 1.1, 0)
	b.add_child(cs)
	m.add_child(b)
	if cells[i].is_empty():
		m.rotate_object_local(Vector3.UP, -1.7)
	m.reset_physics_interpolation()
	return m


func _captive(i: int) -> Comrade:
	if cells[i].is_empty():
		return null
	var c := g._add(Comrade.new(), cells[i].who, spot("cells", (i - 1) * 4.0, -1.5) * Vector3(1, 0, 1), PI) as Comrade
	c.hold_at = c.global_position
	c.gentle = true
	c.figure.stay("tired")
	c.set_meta("called", cells[i].called)
	return c


# ---------------------------------------------------------------- what he can do there

func at_hand(h: Vector3) -> Dictionary:
	if _busy:
		return {}
	for i in _doors.size():
		if cells[i].size() and Vector2(h.x - spot("cells", (i - 1) * 4.0, 0.5).x, h.z - spot("cells", (i - 1) * 4.0, 0.5).z).length() < 1.5:
			var w := way()
			if w == "":
				g.hint("h_cell")
				return {"key": "do_unlock", "icon": "lock", "text": cells[i].called, "do": func() -> void:
					Sfx.at("lock", g.hero.global_position + Vector3.UP, -6.0)
					g.hud.toast(Tr.t("cell_locked"))}
			return {"key": "do_unlock", "icon": "unlock", "text": cells[i].called, "do": unlock.bind(i, w)}
	if _miller and is_instance_valid(_miller) and _miller.global_position.distance_to(h) < 2.4 and int(g.clock / 24.0) > mill_day and not g.hunted():
		return {"key": "do_talk", "icon": "talk", "do": _talk}
	if not g.fought() and Vector2(h.x - _top().x, h.z - _top().z - 2.6).length() < 2.6:
		return {"key": "do_climb", "icon": "light", "do": climb}
	if g.land.home.get("name", "") == "cave":
		if den.is_empty():
			if h.distance_to(spot("cave", 2.6, -2.2)) < 2.0:
				return {"key": "do_den", "icon": "camp", "do": settle}
		else:
			if den_chest().distance_to(h) < 1.7:
				return {"key": "do_open", "do": func() -> void: g.glass.open_bag()}
			if h.distance_to(spot("cave", -1.9, -1.9)) < 1.9 and g.land.gloom > 0.35:
				return {"key": "do_sleep", "do": g._sleep}
	return {}


func way() -> String:
	if key or g.pack.count("keys") > 0:
		return "keys"
	return "crowbar" if g.pack.count("crowbar") > 0 else ""


## Opens a cell. The key is quiet and turns in all three; the crowbar is heard in the yard.
func unlock(i: int, w: String) -> void:
	_busy = true
	var h := g.hero
	h._yaw = Person.yaw_of(spot("cells", (i - 1) * 4.0, -1.0) - h.global_position)
	var left: float = WAYS[w][0]
	h.busy = left + 0.1
	while left > 0.0:
		h.figure.play_upper("interact", 1.4)
		Sfx.at("lock" if w == "keys" else "pry", h.global_position + Vector3.UP, -4.0 if w == "keys" else 0.0)
		g.noise(h.global_position, WAYS[w][1], h, false)
		if w != "keys":
			g.shake(0.06)
			Quality.buzz(25, 0.4)
		var part := minf(left, 1.15)
		left -= part
		await g._wait(part)
		if not h.alive or g.over:
			_busy = false
			return
	if w == "keys" and not key:
		g.pack.take("keys", 1)
		key = true
	_busy = false
	if _doors.is_empty() or cells[i].is_empty():
		return
	g.deed()
	Sfx.at("open_metal", h.global_position + Vector3.UP, 1.0)
	var d: Node3D = _doors[i]
	d.create_tween().tween_property(d, "rotation:y", d.rotation.y - 1.7, 0.5)
	_let_out(i)


func _let_out(i: int) -> void:
	var who: Dictionary = cells[i]
	cells[i] = {}
	var at := spot("cells", (i - 1) * 4.0, -1.5)
	if is_instance_valid(_men[i]):
		at = _men[i].global_position
		g._put_away(_men[i])
	_men[i] = null
	var room: bool = g.team().size() + g.away().size() < Stranger.MOST
	var id := 100
	for q in g.crowd:
		id = maxi(id, int(q.id) + 1)
	var q := {"id": id, "called": who.called, "who": who.who, "temper": Stranger.Temper.KIND, "bond": "ally" if room else "calm", "trust": 4, "trade": who.trade, "bag": Bag.make(12, [["rags", 1]]).keep(), "gun": "", "hp": 70.0, "met": true,
		"at": at, "trail": PackedVector2Array(), "trail_i": 0, "stay": Vector3.INF}
	g.crowd.append(q)
	g._silent = true
	q["man"] = g._stranger(q)
	g._silent = false
	(q.man as Stranger).say("r_free")
	g.stats["rescued"] = int(g.stats.get("rescued", 0)) + 1
	g.front.fame += 1
	g._worth("rescue_%d_%d" % [int(filled), i], 1)
	if room:
		g.hud.toast(Tr.t("cell_joins") % who.called)
		g.hint("h_unarmed")
	else:
		# Three walk with him already: this one goes his own way, and tells what he has heard.
		g.hud.toast(Tr.t("cell_home") % who.called)
		var z := g.chart.unknown(g.hero.global_position, ["village", "post", "town", "base", "quarry", "cave", "light"])
		if z != "":
			g.chart.find(z)
	if captives() == 0:
		g.glass.banner(Tr.t("fort_empty"), Tr.t("fort_empty_sub"))
		Sfx.ui("freed")
		g.chart.happened("rescued", at, FORT)
	g._save()


## A friend without a gun takes one from his pack, or from a dead man beside him.
func _arm_friends(_dt: float) -> void:
	for c in g.team():
		var s := c as Stranger
		if s.gun != "" or s.bleed >= 0.0 or s.seated:
			continue
		for w: String in ["smg", "rifle", "scoped", "pistol", "lmg", "silent"]:
			if s.bag.take(w, 1):
				_give(s, w)
				break
		if s.gun != "":
			continue
		for b in g.bodies:
			if String(b.gun) != "" and b.at.distance_to(s.global_position) < 5.0:
				_give(s, b.gun)
				b.gun = ""
				if is_instance_valid(b.who) and is_instance_valid(b.who.fallen_gun):
					b.who.fallen_gun.visible = false
				break


func _give(s: Stranger, w: String) -> void:
	s.arm(w, -1, 40)
	s.figure.play_upper("interact", 1.4)
	Sfx.at("bolt", s.global_position + Vector3.UP, -4.0)
	g.hud.toast(Tr.t("armed_himself") % [s.called, Items.label(w)])


# ---------------------------------------------------------------- the mill

func _mill(h: Vector3) -> void:
	var at := spot("mill", 0, 0)
	var near := _near(h, at, 70.0, _nodes.has("wheel"))
	if near and not _nodes.has("wheel"):
		var m := MeshInstance3D.new()
		m.mesh = LandStage.mesh_of("mill_wheel")
		g.add_child(m)
		m.global_position = spot("mill", -4.0, -0.4, 1.05)
		m.create_tween().set_loops().tween_property(m, "rotation:x", TAU, 11.0).from(0.0)
		_nodes["wheel"] = m
		Sfx.place("stream", m, m.global_position, -3.0, 26.0)
	elif not near and _nodes.has("wheel"):
		_nodes.wheel.queue_free()
		_nodes.erase("wheel")
	var close := _near(h, at, 50.0, _miller != null)
	if close and _miller == null:
		_miller = g._add(Comrade.new(), "farmer", spot("mill", 1.4, 4.6) * Vector3(1, 0, 1), 0.0) as Comrade
		_miller.hold_at = _miller.global_position
		_miller.look_at_yaw = PI
		_miller.gentle = true
	elif not close and _miller != null:
		if is_instance_valid(_miller):
			g._put_away(_miller)
		_miller = null


## Once a day: bread, and something he has heard from those who bring their grain.
func _talk() -> void:
	mill_day = int(g.clock / 24.0)
	g.hero._yaw = Person.yaw_of(_miller.global_position - g.hero.global_position)
	_miller.look_at_yaw = Person.yaw_of(g.hero.global_position - _miller.global_position)
	_miller.figure.play_upper("talk", 1.0)
	g.hero.figure.play_upper("interact", 1.4)
	Sfx.ui("take")
	var over := g.pack.add("bread", 2)
	if over:
		g.lay("bread", over, g.hero.global_position + g.hero.forward() * 0.7)
	g.hud.toast("+ " + Items.label("bread", 2))
	await g._wait(1.6)
	var word := "mill_none"
	if not g.chart.knows("cave"):
		g.chart.find("cave", true)
		word = "mill_cave"
	elif not g.chart.knows(FORT) or not told and captives():
		told = true
		g.chart.find(FORT, true)
		word = "mill_fort"
	elif not g.chart.knows("fall"):
		g.chart.find("fall", true)
		word = "mill_fall"
	elif not g.chart.knows("quarry"):
		g.chart.find("quarry", true)
		word = "mill_quarry"
	elif not g.convoy.known and news % 2 == 0:
		g.hear_of_convoy()
		word = "mill_convoy"
	else:
		var z := g.chart.unknown(g.hero.global_position, ["village", "post", "town", "base", "light", "hut"])
		if z != "":
			g.chart.report(z)
			word = "mill_place"
	news += 1
	g.glass.banner(Tr.t("miller"), Tr.t(word))
	Sfx.ui("paper")


# ---------------------------------------------------------------- the waterfall

func _water(h: Vector3) -> void:
	var f: Array = g.ground.fall
	var at := Vector3(f[0], f[3], f[2])
	var near := _near(h, at, 72.0, _nodes.has("fall"))
	if near and not _nodes.has("fall"):
		_nodes["fall"] = _sheet(f)
	elif not near and _nodes.has("fall"):
		_nodes.fall.queue_free()
		_nodes.erase("fall")


## The falling water: two sheets one behind the other, and spray at its foot.
func _sheet(f: Array) -> Node3D:
	var root := Node3D.new()
	g.add_child(root)
	for n in 2:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var up_ := PackedVector3Array()
		var idx := PackedInt32Array()
		var wide := 1.18 if n == 0 else 0.86
		for i in 13:
			var k := i / 12.0
			for j in 7:
				var x := (j - 3) * wide * lerpf(1.0, 1.10, k)
				# It leaves the edge flat and then drops.
				v.append(Vector3(f[0] + x, lerpf(f[1] + 0.05, f[3] - 0.1, pow(k, 1.9)), f[2] - 1.6 + sqrt(k) * (2.9 + n * 0.45) + 0.12 * sin(j * 2.1)))
				uv.append(Vector2(k * 6.0, j / 6.0))
				up_.append(Vector3(0, 0.5, 1).normalized())
			if i < 12:
				for j in 6:
					var a := i * 7 + j
					idx.append_array([a, a + 1, a + 7, a + 1, a + 8, a + 7])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = up_
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, load("res://world/mat/fall_land.tres"))
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.add_child(_spray(Vector3(f[0], f[3] + 0.1, f[2] + 1.6)))
	Sfx.place("stream", root, Vector3(f[0], f[3] + 1.0, f[2] + 1.0), 7.0, 58.0)
	return root


func _spray(at: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 20
	p.lifetime = 2.6
	p.preprocess = 2.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.4, 0.1, 0.5)
	p.direction = Vector3(0, 0.7, 1)
	p.spread = 24.0
	p.gravity = Vector3(0.1, -0.15, 0.1)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.6
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.anim_offset_max = 1.0
	var c := Gradient.new()
	c.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	c.colors = PackedColorArray([Color(0.8, 0.86, 0.9, 0.0), Color(0.8, 0.86, 0.9, 0.26), Color(0.8, 0.86, 0.9, 0.0)])
	p.color_ramp = c
	var q := QuadMesh.new()
	q.material = g.fx.look("smoke")
	p.mesh = q
	p.position = at
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Nobody hears a step beside the falling water.
func hush(at: Vector3) -> float:
	var f: Array = g.ground.fall
	return lerpf(0.35, 1.0, clampf((Vector2(at.x - f[0], at.z - f[2]).length() - 9.0) / 22.0, 0.0, 1.0))


# ---------------------------------------------------------------- the lighthouse

func _top() -> Vector3:
	if not _nodes.has("top"):
		var t: Array = g._all_of("lighthouse")[0]
		_nodes["top"] = Vector3(t[1], t[2], t[3])
	return _nodes.top


## Two arms of light go round over the coast at night.
func _light(h: Vector3) -> void:
	var on := g.land.gloom > 0.45 and _near(h, _top(), 95.0, _nodes.has("beam"))
	if on and not _nodes.has("beam"):
		var root := Node3D.new()
		g.add_child(root)
		root.global_position = _top() + Vector3(0, 11.9, 0)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/beam.gdshader")
		m.set_shader_parameter("strength", 0.20)
		for s: float in [0.0, PI]:
			var mi := MeshInstance3D.new()
			mi.mesh = _cone(46.0, 4.2)
			mi.material_override = m
			mi.rotation = Vector3(-0.10, s, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		root.create_tween().set_loops().tween_property(root, "rotation:y", TAU, 14.0).from(0.0)
		_nodes["beam"] = root
	elif not on and _nodes.has("beam"):
		_nodes.beam.queue_free()
		_nodes.erase("beam")


## A cone along -z.
static func _cone(long: float, wide: float) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		var p := [Vector3(cos(a) * 0.5, sin(a) * 0.5, 0), Vector3(cos(b) * 0.5, sin(b) * 0.5, 0), Vector3(cos(b) * wide, sin(b) * wide, -long), Vector3(cos(a) * wide, sin(a) * wide, -long)]
		for q: int in [0, 1, 2, 0, 2, 3]:
			var c := b if q in [1, 2] else a
			s.set_normal(Vector3(cos(c), sin(c), 0.1).normalized())
			s.set_uv(Vector2(0, 0.0 if q < 2 else 1.0))
			s.add_vertex(p[q])
	return s.commit()


## Up the stairs: the coast comes onto his map, and he looks round from the gallery as through the binoculars.
func climb() -> void:
	if _busy or g.talking:
		return
	_busy = true
	g.talking = true
	g.glass.blink(1.0)
	Sfx.at("step_wood", g.hero.global_position, 0.0)
	await g._wait(1.0)
	var top := _top()
	g.chart.draw_in(top, TOP_INK)
	for z: String in g.ground.zones:
		var q: Dictionary = g.ground.zones[z]
		if Vector2(q.at[0] - top.x, q.at[1] - top.z).length() < TOP_INK:
			g.chart.find(z, true)
	var n := 0
	for s in g._spots:
		if Vector2(s.at.x - top.x, s.at.z - top.z).length() < TOP_INK and g._manned(s) and not g.states[s.zone].dead.has(s.i):
			g.chart.note("%s|%d" % [s.zone, s.i], g.data.on_ground(s.at), g.chart._kind_at(s))
			n += 1
	g.chart.count += 1
	g.talking = false
	_busy = false
	g.glass.blink(0.0)
	if not g.hero.alive:
		return
	g.scout.from_top(top)
	g.glass.banner(Tr.t("light_top"), Tr.t("light_top_sub") % n)
	Sfx.ui("paper")


# ---------------------------------------------------------------- the cave

func den_chest() -> Vector3:
	return spot("cave", 2.9, -2.7, 0.05)


func hearth() -> Vector3:
	return spot("cave", 0.2, 0.3, 0.05)


func by_fire(h: Vector3) -> bool:
	return den.size() > 0 and hearth().distance_to(h) < 4.5


func settle() -> void:
	den = {"chest": Bag.make(DEN_ROOM)}
	g.hero.figure.play_full("kneel_work", 1.0)
	g.hero.busy = 1.4
	Sfx.at("cloth", g.hero.global_position, 2.0)
	await g._wait(1.3)
	if g.hero.alive:
		g.hero.figure.stop_actions()
	g.glass.banner(Tr.t("den_mine"), Tr.t("den_mine_sub"))
	g._worth("den", 1)
	g._save()


func _cave(h: Vector3) -> void:
	var near := den.size() > 0 and _near(h, spot("cave", 0, 0), 40.0, _den_nodes.size() > 0)
	if near and _den_nodes.is_empty():
		for q: Array in [["chest", den_chest(), 0.0], ["fire_pit", hearth(), 0.4]]:
			var m := MeshInstance3D.new()
			m.mesh = LandStage.mesh_of(q[0])
			g.add_child(m)
			m.global_position = q[1]
			m.rotation.y = q[2]
			m.reset_physics_interpolation()
			_den_nodes.append(m)
		var f := Node3D.new()
		g.add_child(f)
		g.fx.fire(hearth() + Vector3(0, 0.15, 0), f)
		Sfx.place("fire", f, hearth() + Vector3(0, 0.4, 0), -5.0, 14.0)
		_den_nodes.append(f)
	elif not near and _den_nodes.size():
		for n in _den_nodes:
			n.queue_free()
		_den_nodes.clear()
	for i in _den_nodes.size():
		# The roof of the cave hides its fire while he is outside.
		_den_nodes[i].visible = g.land.home.get("name", "") == "cave"


## What stands beside the task on the glass.
func side_line() -> String:
	if _doors.size() and captives() and g.chart.knows(FORT):
		return Tr.t("cell_count") % [CELLS - captives(), CELLS]
	return ""

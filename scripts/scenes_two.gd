class_name NightScenes
extends Cine
## The films of the second chapter. As in scenes.gd: fixed marks, and every scene ends well when skipped at any moment.


func _night() -> Night:
	return (game as Mountain).night


## Midnight at the cave: the lamps in the wood, the fire goes out, two brothers leave.
func camp() -> void:
	open("night", true, true)
	Sfx.film(true, 0.0)
	var pit := Vector3(-44, 0, 101)
	var at_l := Vector3(-45.5, 0, 100.0)
	var at_m := Vector3(-43.6, 0, 102.6)
	var at_y := Vector3(-45.7, 0, 102.2)
	var at_z := Vector3(-42.6, 0, 100.1)
	var away := Vector3(-36, 0, 88)
	for i in 6:
		var s := actor("s%d" % i, ["soldier", "sergeant", "soldier", "soldier", "grenadier", "soldier"][i], Vector3(-39.0 + i * 3.6, 0, 76.0 + (i % 2) * 2.2), Vector3(-37.0 + i * 4.6, 0, 90), "rifle", "hands")
		_night().hang_on(s)
		s.go([Vector3(-40.0 + i * 3.4, 0, 88.0)], 0.9)
	var l := actor("lakhdar", "lakhdar", at_l, at_m, "rifle")
	var m := actor("mourad", "mourad", at_m, pit, "rifle")
	var y := actor("yanis", "yanis", at_y, pit)
	y.settle("sit")
	var z := actor("meziane", "meziane", Vector3(-52.0, 0, 97.0), at_z, "rifle")
	var n := game.fx.get_child_count()
	burn(g(pit.x, 0.12, pit.z), true, 0.0)
	var glow := lamp(g(pit.x, 1.1, pit.z), Color(1.0, 0.68, 0.42), 1.3, 5.0)
	for x: Extra in [l, m]:
		x.gaze.at = g(pit.x, 0.4, pit.z)
	# The wood, full of lamps.
	shot(g(-44.6, 2.2, 98.6), g(-34.0, 1.6, 84.0), {"to": g(-43.4, 2.9, 96.8), "fov": 40.0, "time": 9.0})
	await hold(0.4)
	fade(0.0, 1.8)
	Sfx.at("bark", g(-26, 1, 82), -4.0)
	await title(Tr.t("film_ch2"), Tr.t("film_ch2_low"), 3.0)
	Sfx.at("bark", g(-20, 1, 82), -2.0)
	await hold(1.0)

	z.place(Vector3(-37.2, 0, 95.0), Person.yaw_of(at_z - Vector3(-37.2, 0, 95.0)))
	z.go([at_z], 4.2)
	shot(g(-47.6, 1.0, 104.6), g(-43.4, 1.2, 100.4), {"to": g(-47.2, 1.1, 104.0), "fov": 40.0, "time": 5.0})
	await hold(1.3)
	z.place(at_z)
	z.face(at_l)
	z.gaze.at = l.head()
	l.gaze.at = z.head()
	m.gaze.at = z.head()
	glow.light_energy = 0.7
	lamp(by(z, 1.0, 1.8, 1.3), Color(1.0, 0.74, 0.50), 0.35, 3.2)
	face_of(z, 1.0, 31.0, 5.0)
	await line("meziane", "t2_1", 0.3)
	l.face(m.position)
	lamp(by(l, 0.9, 1.9, 1.2), Color(1.0, 0.64, 0.38), 0.25, 3.2)
	face_of(l, 1.0, 26.0, 4.0)
	await line("lakhdar", "t2_2", 0.2)
	# Out.
	for i in range(game.fx.get_child_count() - 1, n - 1, -1):
		var c := game.fx.get_child(i)
		if c is CPUParticles3D:
			c.emitting = false
		else:
			c.visible = false
	glow.visible = false
	game.fx.puff("dust", g(pit.x, 0.2, pit.z))
	Sfx.at("dirt", g(pit.x, 0.2, pit.z), 2.0)
	shot(g(-41.0, 1.5, 104.6), g(-44.6, 1.2, 101.0), {"to": g(-41.3, 1.5, 104.3), "fov": 40.0, "time": 5.0})
	m.gaze.at = l.head()
	l.gaze.at = m.head()
	await hold(1.2)
	var cold := Color(0.62, 0.76, 1.0)
	lamp(by(l, 0.9, 2.0, 1.3), cold, 0.55, 3.2)
	lamp(by(m, 0.8, 2.0, 1.3), cold, 0.55, 3.2)
	m.face(at_l)
	over(m, l, -1.0, 9.0)
	await line("lakhdar", "t2_3", 0.4)
	face_of(m, 1.0, 25.0, 3.0)
	await line("mourad", "t2_4", 0.3)
	face_of(l, 1.0, 24.0, 5.0)
	await line("lakhdar", "t2_5", 0.5)
	# They go.
	y.figure.stay("")
	y.place(Vector3(-44.6, 0, 98.2), Person.yaw_of(away - at_m))
	m.place(Vector3(-43.2, 0, 97.6), Person.yaw_of(away - at_m))
	m.gaze.at = Vector3.INF
	y.gaze.at = Vector3.INF
	m.go([away], 1.5)
	y.go([away + Vector3(-1.4, 0, 0.4)], 1.35)
	l.gaze.at = g(-38, 1.2, 90)
	shot(g(-46.8, 1.75, 101.6), g(-39.0, 1.0, 91.0), {"to": g(-47.0, 2.1, 102.2), "fov": 38.0, "time": 5.0})
	await hold(2.4)
	await close({game.hero: [Vector3(-42.4, 0, 96.4), away], game.yanis: [Vector3(-43.6, 0, 97.4), away]}, 1.8)


## A stop at the shepherd's hut. What they wanted from him.
func hut() -> void:
	await curtain()
	open("night", true, true)
	Sfx.film(true, 20.0)
	_night().stage_at = game.data.on_ground(Vector3(22, 0, -16))
	var at_y := Vector3(22.9, 0, -17.5)
	var at_m := Vector3(21.5, 0, -15.9)
	var y := actor("yanis", "yanis", at_y, at_m)
	y.settle("sit")
	var m := actor("mourad", "mourad", at_m + Vector3(-1.6, 0, 2.2), at_y, "rifle")
	m.go([at_m], 1.1)
	y.gaze.at = g(21.6, 0.4, -15.6)
	var warm := Color(1.0, 0.70, 0.42)
	lamp(g(23.5, 1.2, -16.2), warm, 0.55, 3.4)
	shot(g(17.6, 1.1, -11.6), g(22.4, 1.0, -17.4), {"to": g(18.2, 1.1, -12.2), "fov": 38.0, "time": 6.0})
	await raise_curtain()
	await hold(2.0)
	m.place(at_m)
	m.face(at_y)
	m.gaze.at = y.head()
	lamp(by(m, 0.8, 1.4, 1.3), warm, 0.5, 3.0)
	shot(g(23.7, 1.05, -17.0), m, {"to": g(23.6, 1.1, -16.9), "fov": 30.0, "time": 4.0, "hand": 0.7})
	await line("mourad", "t2_6", 0.4)
	y.gaze.at = m.head()
	shot(g(21.7, 0.92, -15.8), y, {"to": g(21.85, 0.92, -16.0), "fov": 25.0, "time": 8.0, "hand": 0.7})
	await line("yanis", "t2_7", 0.6)
	y.gaze.at = g(21.0, 0.3, -15.4)
	await line("yanis", "t2_8", 0.4)
	shot(g(23.7, 1.05, -17.0), m, {"to": g(23.55, 1.1, -16.9), "fov": 25.0, "time": 3.0, "hand": 0.7})
	await line("mourad", "t2_9", 0.3)
	y.gaze.at = m.head()
	shot(g(21.7, 0.92, -15.8), y, {"to": g(21.9, 0.9, -16.05), "fov": 22.0, "time": 5.0, "hand": 0.6})
	await line("yanis", "t2_10", 0.5)
	# And then the dogs again.
	for i in 3:
		var s := actor("s%d" % i, "soldier", Vector3(37.0 + i * 1.6, 0, 6.0 + i * 1.5), HUTWARD, "rifle", "hands")
		_night().hang_on(s)
		s.go([Vector3(33 + i, 0, -8)], 1.6)
	Sfx.at("bark", g(28, 1, -8), 2.0)
	m.face(Vector3(36, 0, 4))
	m.gaze.at = g(36, 1.0, 4)
	y.gaze.at = g(34, 1.0, 0)
	shot(g(20.3, 1.5, -17.4), m, {"to": g(20.4, 1.52, -17.3), "at2": g(30, 1.2, -5), "fov": 34.0, "time": 1.6, "soft": true})
	await hold(1.6)
	shot(g(29.0, 1.6, -7.4), g(37.5, 1.3, 5.0), {"to": g(28.6, 1.6, -7.8), "fov": 32.0, "time": 3.0})
	await hold(2.2)
	_night().stage_at = Vector3.INF
	await close({game.hero: [Vector3(19.4, 0, -13.0), Vector3(34, 0, 2)], game.yanis: [Mountain.SHELTER, Vector3(20, 0, -10)]}, 1.5)


const HUTWARD := Vector3(19, 0, -13.5)


## The pass. He waits for them.
func captain() -> void:
	await curtain()
	var land := game as Mountain
	land.change_guard()
	open("night", true, true)
	Sfx.film(true, 0.0)
	_night().stage_at = game.data.on_ground(Vector3(-16, 0, -68))
	_night().power = false
	var at := Vector3(-14.3, 0, -71.9)
	var c := actor("officer", "officer", Vector3(-11.4, 0, -70.4), at)
	var s := actor("sergeant", "sergeant", Vector3(-13.0, 0, -73.4), at, "smg", "hands")
	var a := actor("g1", "soldier", Vector3(-9.4, 0, -62.0), Vector3(-10, 0, -50), "rifle", "hands")
	a.go([Vector3(-13.0, 0, -60.4)], 0.9)
	c.go([at], 1.0)
	s.gaze.at = c.head()
	c.gaze.at = g(-15.6, 0.9, -72.4)
	var warm := Color(1.0, 0.72, 0.42)
	lamp(g(-15.4, 1.35, -72.0), warm, 0.6, 4.2)
	shot(g(-17.6, 1.15, -74.2), g(-13.0, 1.35, -70.8), {"to": g(-17.3, 1.2, -73.9), "fov": 40.0, "time": 6.0})
	await raise_curtain()
	await hold(2.2)
	c.place(at)
	c.face(Vector3(-16.4, 0, -73.4))
	c.gaze.at = g(-15.6, 0.95, -72.3)
	shot(g(-16.6, 1.35, -72.9), c, {"to": g(-16.4, 1.38, -72.8), "fov": 27.0, "time": 7.0})
	await line("officer", "t2_11", 0.5)
	c.gaze.at = g(-8, 3.0, -50)
	c.face(Vector3(-8, 0, -50))
	face_of(c, 1.0, 25.0, 4.0)
	await line("officer", "t2_12", 0.3)
	# The big lamp wakes up.
	_night().power = true
	Sfx.at("lock", g(-23, 5.5, -64), 6.0)
	shot(g(-15.4, 1.0, -52.6), g(-22.6, 5.0, -63.4), {"to": g(-15.0, 1.2, -52.0), "at2": g(-21.8, 4.0, -60.0), "fov": 44.0, "time": 4.0})
	await hold(3.2)
	_night().power = true
	_night().stage_at = Vector3.INF
	var up := Vector3(4, 0, -26)
	await close({game.hero: [Vector3(9.0, 0, -18.4), up], game.yanis: [Vector3(10.4, 0, -17.6), up]}, 1.5)


## First light. The bridge is gone, and somebody knew.
func dawn() -> void:
	await curtain()
	open("dawn", true, true)
	Sfx.film(true, 10.0)
	_night().visible = false
	var over_there := Vector3(-8, 0, -82.4)
	var at_m := Vector3(-8.7, 0, -103.0)
	var at_y := Vector3(-7.0, 0, -103.6)
	var c := actor("officer", "officer", Vector3(-8.6, 0, -78.0), at_m)
	var s := actor("g1", "sergeant", Vector3(-6.4, 0, -78.2), at_m, "smg", "hands")
	var b := actor("g2", "soldier", Vector3(-10.6, 0, -78.6), at_m, "rifle", "hands")
	c.go([over_there], 1.1)
	s.go([Vector3(-5.9, 0, -81.8)], 1.1)
	b.go([Vector3(-10.4, 0, -81.4)], 1.1)
	var m := actor("mourad", "mourad", at_m, over_there, "rifle")
	var y := actor("yanis", "yanis", at_y, over_there)
	m.gaze.at = g(over_there.x, 1.6, over_there.z)
	y.gaze.at = g(over_there.x, 1.6, over_there.z)
	shot(g(-10.8, 2.0, -107.0), g(-8.0, 1.0, -86.0), {"to": g(-10.4, 2.2, -107.4), "fov": 42.0, "time": 7.0})
	await hold(0.1)
	fade(0.0, 1.6)
	await hold(3.0)
	c.place(over_there)
	c.face(at_m)
	c.gaze.at = m.head()
	lamp(by(c, 0.8, 1.9, 1.3), Color(1.0, 0.74, 0.56), 0.35, 3.2)
	face_of(c, 1.0, 26.0, 5.0)
	await line("officer", "t2_13", 0.7)
	lamp(by(m, -0.8, 1.9, 1.3), Color(1.0, 0.74, 0.56), 0.35, 3.2)
	face_of(m, -1.0, 25.0, 3.0)
	await hold(1.4)
	y.face(at_m)
	m.face(at_y)
	y.gaze.at = m.head()
	m.gaze.at = y.head()
	over(m, y, 1.0, 6.0)
	await line("yanis", "t2_14", 0.6)
	m.gaze.at = g(-8, 1.0, -88)
	face_of(m, -1.0, 24.0, 4.0)
	await line("mourad", "t2_15", 1.0)
	# What is tied to the branch.
	var red := Mountain.RED
	var stick := MeshInstance3D.new()
	stick.mesh = load("res://world/mesh/places_bush_b.res")
	add_child(stick)
	stick.position = g(red.x, -0.05, red.z)
	stick.scale = Vector3.ONE * 0.8
	_made.append(stick)
	_thread(g(red.x + 0.10, 0.72, red.z + 0.34))
	m.place(Vector3(-17.6, 0, -115.2))
	y.place(Vector3(-16.3, 0, -115.0))
	m.gaze.at = Vector3.INF
	y.gaze.at = Vector3.INF
	m.go([Vector3(-24, 0, -122)], 0.95)
	y.go([Vector3(-22.6, 0, -122)], 0.9)
	shot(g(red.x + 1.0, 0.85, red.z + 1.75), g(red.x + 0.1, 0.72, red.z + 0.3), {"to": g(red.x + 0.75, 0.82, red.z + 1.30), "fov": 34.0, "time": 7.0, "hand": 0.8})
	await hold(5.4)
	await fade(1.0, 0.8)
	await title(Tr.t("film_end2"), "", 2.4)
	_night().visible = true
	end_black()


## Red wool, tied round a twig, its two ends in the wind.
func _thread(at: Vector3) -> void:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.72, 0.03, 0.03)
	mt.roughness = 0.95
	mt.emission_enabled = true
	mt.emission = Color(0.34, 0.01, 0.01)
	var n := Node3D.new()
	add_child(n)
	n.position = at
	_made.append(n)
	for p: Array in [[Vector3(0, 0, 0), Vector3(0.026, 0.024, 0.026), Vector3(0.3, 0.5, 0)], [Vector3(0.035, -0.055, 0.0), Vector3(0.006, 0.09, 0.004), Vector3(0.1, 0, 0.62)], [Vector3(-0.014, -0.085, 0.01), Vector3(0.006, 0.17, 0.004), Vector3(-0.1, 0.2, -0.16)]]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[1]
		b.material = mt
		mi.mesh = b
		mi.position = p[0]
		mi.rotation = p[2]
		n.add_child(mi)
	# The twig itself.
	var t := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.008
	c.bottom_radius = 0.016
	c.height = 0.9
	c.radial_segments = 6
	c.material = load("res://world/mat/bark.tres")
	t.mesh = c
	t.position = Vector3(-0.02, -0.18, -0.03)
	t.rotation = Vector3(0.12, 0, -0.42)
	n.add_child(t)

class_name Scenes
extends Cine
## The films of the first chapter. Marks are fixed places in the valley, whatever the player was doing a moment ago.
## Every scene must end well when skipped at any moment: nothing the game needs may happen only inside one.


## The morning Tala burned. Ends on the hero at the edge of the village.
func tala() -> void:
	open("smoke", true, true)
	Sfx.film(true, 0.0)
	var home := Vector3(-27.5, 0, 97.5)
	# The village burns higher than the player will find it.
	for f: Vector3 in [g(-13.0, 0.2, 86.2), g(-20.4, 0.2, 90.6), g(-9.0, 1.6, 84.4), g(-26.0, 1.4, 90.0), g(-17.6, 0.2, 103.0), g(-29.4, 0.3, 79.4)]:
		burn(f, true, 1.6)
	burn(g(-31, 1.0, 78), false, 2.0)
	# They leave the way they came, along the track to the bridge.
	var file: Array[Extra] = []
	for i in 7:
		var side := 0.75 if i % 2 else -0.75
		var s := actor("s%d" % i, ["soldier", "grenadier", "soldier", "soldier", "gunner", "soldier", "soldier"][i], Vector3(-13.6 + side - i * 0.35, 0, 80.0 + i * 1.9), Vector3(-4, 0, 72), "smg" if i == 1 else "rifle", "back" if i in [2, 5] else "hands")
		s.go([Vector3(-12.6 + side, 0, 79.0), Vector3(-4.0 + side * 0.6, 0, 72.0 + side), Vector3(5 + side, 0, 64), Vector3(8, 0, 54)], 1.35)
		file.append(s)
	# Those of the later pictures wait out of sight.
	var at_y := Vector3(-11.6, 0, 78.4)
	var m := actor("mourad", "mourad", Vector3(-17.6, 0, 119.4), Vector3(-15, 0, 88))
	m.gaze.at = g(-15, 1.0, 88)
	for i in 3:
		var a: Array = [[-19.6, 118.9, 0.7], [-15.3, 119.3, 2.4], [-19.0, 121.0, 4.0]][i]
		Life.dress_goat(prop("res://art/places/goat_%s.glb" % ["a", "b", "a"][i], g(a[0], 0, a[1]), a[2]), i + 1)
	var y := actor("yanis", "yanis", Vector3(-15, 0, 112), Vector3(-6, 0, 106))
	var l := actor("g1", "soldier", Vector3(-14, 0, 112), Vector3(-6, 0, 106), "rifle", "hands")
	var r := actor("g2", "sergeant", Vector3(-13, 0, 112), Vector3(-6, 0, 106), "smg", "hands")
	file[3].gaze.at = g(-9, 1.0, 86)
	shot(g(-12.9, 0.5, 74.6), g(-13.6, 1.5, 86.0), {"to": g(-12.0, 0.8, 74.0), "at2": g(-12.6, 1.5, 84.0), "fov": 42.0, "time": 9.5})
	await hold(0.4)
	fade(0.0, 1.8)
	await title(Tr.t("film_ch"), Tr.t("film_ch_low"), 3.0)
	await line("mourad", "t_open_1", 0.7)

	# He was up on the hill, with the goats.
	shot(g(-23.6, 2.35, 123.6), g(-17.0, 2.6, 96), {"to": g(-22.6, 2.0, 121.6), "fov": 38.0, "time": 7.0})
	await line("mourad", "t_open_2", 0.5)
	shot(by(m, -0.75, 1.42, 2.1), m, {"to": by(m, -0.68, 1.44, 1.9), "fov": 26.0, "time": 4.0})
	lamp(by(m, 0.8, 2.0, 1.4), Color(1.0, 0.70, 0.45), 0.8)
	await hold(1.9)

	# Yanis, between two of them.
	y.place(at_y)
	l.place(at_y + Vector3(-1.0, 0, -1.0))
	r.place(at_y + Vector3(0.6, 0, 1.5))
	for x: Extra in [y, l, r]:
		x.face(x.position + Vector3(7.6, 0, -6.4))
		x.figure.rotation.y = x.yaw
	for x: Extra in [y, l, r]:
		var off := x.position - y.position
		x.go([Vector3(-4, 0, 72) + off, Vector3(5, 0, 64) + off, Vector3(8, 0, 54) + off], 1.25)
	shot(g(-13.6, 1.5, 80.6), g(-8.0, 1.3, 75.6), {"to": g(-12.2, 1.55, 78.9), "at2": g(-4.0, 1.35, 71.4), "fov": 33.0, "time": 6.5})
	_look_back(y)
	await line("mourad", "t_open_3", 1.0)

	# And then there is no one left to wait for.
	m.place(Vector3(-25.4, 0, 108.0), Person.yaw_of(home - Vector3(-25.4, 0, 108.0)))
	m.gaze.at = Vector3.INF
	m.go([home], 3.6)
	shot(g(-29.4, 0.75, 95.4), m, {"to": g(-29.8, 1.1, 96.0), "fov": 38.0, "time": 4.0})
	await hold(2.7)
	m.gaze.at = g(-23, 0.6, 92)
	await hold(1.1)
	await close({game.hero: [home, Vector3(-22, 0, 90)]}, 2.2)


func _look_back(y: Extra) -> void:
	await get_tree().create_timer(1.9, false).timeout
	if is_instance_valid(y):
		y.gaze.ease_time = 0.5
		y.gaze.at = g(-21.0, 1.7, 90.0)
		await get_tree().create_timer(1.7, false).timeout
		if is_instance_valid(y):
			y.gaze.at = Vector3.INF


## Si Lakhdar gives him a rifle.
func rifle() -> void:
	await curtain()
	open("smoke", true, true)
	Sfx.film(true, 0.0)
	var at_l := Vector3(-20.6, 0, 84.6)
	var at_m := Vector3(-21.3, 0, 86.5)
	var l := actor("lakhdar", "lakhdar", at_l, at_m, "rifle", "back")
	var m := actor("mourad", "mourad", Vector3(-22.4, 0, 89.4), at_m)
	m.go([at_m], 1.3)
	l.gaze.at = g(-21.8, 1.5, 88.0)
	burn(g(-26.0, 0.4, 90.6), true, 1.2)
	lamp(g(-22.4, 2.2, 85.0), Color(1.0, 0.76, 0.52), 0.6, 4.5)
	shot(g(-16.4, 0.95, 82.4), g(-20.9, 1.25, 85.7), {"to": g(-17.0, 1.05, 82.0), "fov": 34.0, "time": 5.0})
	await raise_curtain()
	await hold(1.5)
	m.place(at_m)
	m.face(at_l)
	l.face(at_m)
	m.gaze.at = l.head()
	l.gaze.at = m.head()
	over(m, l, 1.0, 5.0)
	await line("lakhdar", "t_l_1", 0.3)
	face_of(m, -1.0, 25.0, 5.0)
	await line("mourad", "t_i_1", 0.5)
	over(m, l, -1.0, 7.0)
	await line("lakhdar", "t_l_2", 0.3)
	# The rifle that was his.
	l.give("rifle", "hands")
	l.gaze.at = g(-20.9, 1.0, 85.6)
	shot(g(-21.9, 1.05, 85.5), g(-20.75, 1.12, 84.9), {"to": g(-21.95, 1.45, 85.7), "at2": g(-20.65, 1.45, 84.75), "fov": 34.0, "time": 7.5, "soft": true})
	await line("lakhdar", "t_l_3", 0.3)
	l.give("")
	m.give("rifle", "hands")
	m.gaze.at = g(-21.0, 0.95, 85.9)
	shot(g(-20.1, 1.30, 85.2), g(-21.25, 1.36, 86.4), {"to": g(-20.2, 1.52, 85.1), "at2": g(-21.3, 1.52, 86.5), "fov": 30.0, "time": 5.0})
	await hold(0.8)
	await line("mourad", "t_i_2", 0.5)
	m.gaze.at = l.head()
	l.gaze.at = m.head()
	shot(g(-21.6, 1.42, 86.2), l, {"to": g(-21.45, 1.44, 86.0), "fov": 24.0, "time": 6.0})
	await line("lakhdar", "t_l_5", 0.5)
	l.face(Vector3(-8, 0, 70))
	l.gaze.at = g(-4, 2.0, 66)
	m.gaze.at = g(-4, 2.0, 66)
	shot(g(-24.6, 1.8, 87.6), g(-12.0, 1.2, 76.6), {"to": g(-24.4, 2.1, 87.8), "fov": 38.0, "time": 5.0})
	await line("lakhdar", "t_l_4", 0.2)
	game.hero.give("rifle", 10)
	await close({game.hero: [at_m, at_l], game.lakhdar: [at_l, Vector3(-8, 0, 70)]}, 1.6)


## The men on the ridge, and what comes down the road.
func ridge() -> void:
	await curtain()
	open("day", true, true)
	Sfx.film(true, 20.0)
	var fire := Vector3(-44, 0, 24)
	var at_m := Vector3(-41.6, 0, 26.6)
	var at_l := Vector3(-44.0, 0, 26.3)
	var at_z := Vector3(-42.2, 0, 24.0)
	var l := actor("lakhdar", "lakhdar", at_l, at_z, "rifle")
	var z := actor("meziane", "meziane", at_z, at_m, "rifle")
	var m := actor("mourad", "mourad", Vector3(-38.6, 0, 27.2), at_m, "rifle")
	for i in 6:
		actor("p%d" % i, ["sergeant", "soldier", "soldier", "grenadier", "soldier", "soldier"][i], Vector3(17.0 + i * 1.8, 0, 5.3 if i % 2 else 3.5), Vector3(-9, 0, 5), "smg" if i in [0, 3] else "rifle", "hands")
	m.go([at_m], 1.4)
	z.gaze.at = m.head()
	l.gaze.at = m.head()
	shot(g(-46.8, 0.8, 28.4), g(-42.6, 1.1, 25.2), {"to": g(-46.5, 0.9, 28.0), "fov": 38.0, "time": 5.0})
	await raise_curtain()
	await hold(1.3)
	z.gaze.at = l.head()
	m.place(at_m)
	m.face(at_z)
	face_of(z, 1.0)
	await line("meziane", "t_r_1", 0.3)
	# The road, far below: boots first.
	for i in 6:
		var side := 0.9 if i % 2 else -0.9
		cast["p%d" % i].go([Vector3(0, 0, 5.4 + side), Vector3(-12, 0, 3 + side)], 1.7)
	shot(g(9.0, 0.32, 7.6), g(16.0, 0.9, 4.6), {"to": g(7.2, 0.5, 7.4), "at2": g(13.0, 1.2, 4.6), "fov": 36.0, "time": 6.5})
	await line("lakhdar", "t_r_2", 0.4)
	z.gaze.at = m.head()
	l.gaze.at = m.head()
	l.face(at_m)
	m.face(at_l)
	m.gaze.at = l.head()
	over(m, l, 1.0)
	await line("lakhdar", "t_r_3", 0.2)
	m.gaze.at = g(-14, 0, 12)
	face_of(m, -1.0, 24.0, 3.0)
	await hold(1.3)
	await close({game.hero: [at_m, Vector3(-14, 0, 14)], game.lakhdar: [at_l, at_m], game.meziane: [at_z, at_m]}, 1.5)


## After the ambush. The bodies on the road are the ones the player left there.
func ambush() -> void:
	await curtain()
	open("day", true, true)
	Sfx.film(true, 8.0)
	var at_m := Vector3(-15.4, 0, 10.6)
	var at_l := Vector3(-17.4, 0, 11.0)
	var at_z := Vector3(-16.9, 0, 8.6)
	var wood := Vector3(-28, 0, -6)
	var m := actor("mourad", "mourad", at_m, at_l, "rifle", "hands")
	var l := actor("lakhdar", "lakhdar", Vector3(-20.4, 0, 12.4), at_m, "rifle")
	var z := actor("meziane", "meziane", Vector3(-19.6, 0, 9.4), at_m, "rifle")
	l.go([at_l], 1.3)
	z.go([at_z], 1.3)
	m.gaze.at = g(-9, 0, 3)
	burn(g(-9.5, 0.1, 3.4), false, 0.7)
	shot(g(-12.6, 0.6, 12.8), g(-17.2, 1.2, 10.2), {"to": g(-12.2, 0.8, 12.9), "fov": 38.0, "time": 5.0})
	await raise_curtain()
	await hold(2.0)
	l.place(at_l)
	z.place(at_z)
	l.face(at_m)
	z.face(at_m)
	m.gaze.at = l.head()
	m.face(at_l)
	l.gaze.at = m.head()
	z.gaze.at = m.head()
	over(m, l, -1.0, 7.0)
	await line("lakhdar", "t_a_1", 0.3)
	# The outpost, with its mast.
	shot(g(34.5, 3.4, -36.5), g(38.5, 3.2, -62.0), {"to": g(33.6, 4.0, -38.0), "at2": g(42.5, 3.8, -66.0), "fov": 34.0, "fov2": 24.0, "time": 8.0, "soft": true})
	await line("lakhdar", "t_a_2", 0.3)
	face_of(m, 1.0, 24.0, 4.0)
	await line("mourad", "t_a_3", 0.3)
	face_of(l, 1.0, 24.0, 7.0)
	await line("lakhdar", "t_a_4", 0.2)
	l.gaze.at = Vector3.INF
	z.gaze.at = Vector3.INF
	l.go([Vector3(-19, 0, 7), wood], 1.5)
	z.go([Vector3(-19.5, 0, 5), wood + Vector3(1.5, 0, 1)], 1.6)
	m.gaze.at = g(-22, 1.2, 2)
	shot(g(-12.4, 1.7, 13.6), g(-19.5, 1.0, 5.0), {"to": g(-12.0, 2.2, 14.2), "fov": 36.0, "time": 4.0})
	await hold(2.6)
	await close({game.hero: [at_m, wood]}, 1.5)


## The mast comes down. The fight stands still while it does.
func radio(at: Vector3) -> void:
	open("day", false)
	var valley := game.stage.get_node("Valley")
	var mast: Node3D = valley.get_node_or_null("mast")
	shot(at + Vector3(7.6, 0.9, 5.6), at + Vector3(0, 2.4, 0), {"to": at + Vector3(8.8, 1.3, 6.6), "at2": at + Vector3(0.6, 1.6, -1.6), "fov": 50.0, "time": 3.2, "hand": 6.0})
	_bars = 1.0
	burn(at + Vector3(0, 0.3, 0), true, 1.6)
	burn(at + Vector3(-1.1, 0.2, 0.6), true, 0.0)
	await hold(0.12)
	game.fx.blast(at + Vector3(0, 0.4, 0))
	if mast:
		game._fell_mast(false)
	await hold(1.0)
	for i in 3:
		game.fx.puff("dust", at + Vector3(-2.0 - i * 1.6, 0.3, -0.8 * i))
	await hold(1.9)
	if skipped:
		game._fell_mast(true)
	await close({}, 0.9)


## Two brothers.
func cell() -> void:
	await curtain()
	open("cell", true, true)
	Sfx.film(true, 0.0)
	var turn := Basis(Vector3.UP, deg_to_rad(-30.0))
	var c := game.data.on_ground(Game.CELL)
	var at := func(x: float, up: float, z: float) -> Vector3: return c + turn * Vector3(x, up, z)
	var flat := func(x: float, z: float) -> Vector3: return (c + turn * Vector3(x, 0, z)) * Vector3(1, 0, 1)
	var door := game._cell_door
	var shut := deg_to_rad(-30.0)
	door.rotation.y = shut
	var y := actor("yanis", "yanis", flat.call(-0.55, -0.20), flat.call(0.3, 1.6))
	y.settle("sit")
	var m := actor("mourad", "mourad", flat.call(0.1, 2.5), flat.call(0, 0), "rifle", "back")
	y.gaze.at = at.call(0.2, 0.2, 0.6)
	lamp(at.call(0.5, 1.7, 0.2), Color(0.62, 0.72, 0.9), 0.35, 3.0)
	# From inside: light falls in with the door.
	shot(at.call(0.98, 0.80, -1.30), at.call(-0.22, 0.92, 1.4), {"to": at.call(0.92, 0.86, -1.27), "fov": 60.0, "time": 4.0, "hand": 0.6})
	await raise_curtain()
	await hold(0.5)
	create_tween().tween_property(door, "rotation:y", shut - 1.9, 1.1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	await hold(0.9)
	y.gaze.at = at.call(0.1, 1.5, 2.2)
	m.go([flat.call(0.05, 1.75)], 1.2)
	await hold(0.9)
	shot(at.call(0.34, 1.12, 0.62), y, {"to": at.call(0.28, 1.06, 0.48), "fov": 32.0, "time": 4.0, "hand": 0.7})
	await line("yanis", "t_y_1", 0.5)
	m.gaze.at = y.head()
	lamp(at.call(0.9, 1.8, 0.7), Color(1.0, 0.86, 0.68), 0.5, 3.0)
	shot(at.call(-0.55, 0.95, -0.1), m, {"to": at.call(-0.5, 1.0, 0.0), "fov": 34.0, "time": 5.0, "hand": 0.7})
	await line("mourad", "t_y_2", 0.4)
	y.figure.stay("")
	y.place(flat.call(0.35, 3.3), Person.yaw_of(flat.call(-0.5, 2.0) - flat.call(0.35, 3.3)))
	m.place(flat.call(-0.75, 2.75), Person.yaw_of(flat.call(0.4, 3.3) - flat.call(-0.75, 2.75)))
	y.gaze.at = at.call(-0.75, 1.62, 2.75)
	m.gaze.at = at.call(0.35, 1.62, 3.3)
	shot(at.call(-1.6, 1.62, 3.5), y, {"to": at.call(-1.5, 1.62, 3.65), "fov": 27.0, "time": 4.0})
	await line("yanis", "t_y_3", 0.6)
	door.rotation.y = shut - 1.9
	await close({game.hero: [flat.call(-0.75, 2.75), flat.call(0.4, 6.0)], game.yanis: [flat.call(0.35, 3.3), flat.call(0.4, 6.0)]}, 1.2)
	door.rotation.y = shut - 1.9


## The mountain, at sundown; and the outpost, where someone else begins his own hunt.
func ending() -> void:
	await curtain()
	open("dusk", true, true)
	Sfx.film(true, 10.0)
	var o := Vector3(-70.0, 0, -83.0)
	var at_l := o + Vector3(-1.5, 0, 0.4)
	var at_m := o + Vector3(0.3, 0, 0.9)
	var at_y := o + Vector3(1.6, 0, 0.1)
	var at_z := o + Vector3(-3.0, 0, -0.9)
	var far := Vector3(-30, 0, -50)
	var l := actor("lakhdar", "lakhdar", at_l, far, "rifle")
	var m := actor("mourad", "mourad", at_m + Vector3(0.6, 0, -3.4), far, "rifle")
	var y := actor("yanis", "yanis", at_y + Vector3(0.9, 0, -3.8), far)
	var z := actor("meziane", "meziane", at_z, far, "rifle")
	m.go([at_m], 1.2)
	y.go([at_y], 1.2)
	burn(Vector3(-38, 7.0, -52), false, 2.4)
	for x: Extra in [l, z]:
		x.gaze.at = g(far.x, 1.0, far.z)
	shot(g(-73.6, 1.3, -89.2), g(-66.0, 1.7, -78.0), {"to": g(-73.0, 1.5, -88.4), "fov": 40.0, "time": 7.0})
	await hold(0.1)
	fade(0.0, 1.6)
	await hold(2.6)
	m.place(at_m)
	m.face(far)
	y.place(at_y)
	y.face(far)
	l.gaze.at = m.head()
	lamp(g(-68.4, 2.0, -80.6), Color(1.0, 0.62, 0.36), 0.9, 5.0)
	face_of(l, 1.0)
	await line("lakhdar", "t_c_1", 0.5)
	m.gaze.at = l.head()
	face_of(m, -1.0)
	await line("mourad", "t_c_2", 0.6)
	face_of(l, 1.0, 20.0)
	await line("lakhdar", "t_c_3", 0.8)
	for x: Extra in [l, z, y, m]:
		x.gaze.at = g(far.x, 1.0, far.z)
	shot(g(-70.2, 1.75, -87.4), g(-60.0, 1.6, -72.0), {"to": g(-70.4, 4.6, -91.0), "at2": g(-58.0, 0.6, -70.0), "fov": 38.0, "time": 9.0, "soft": true})
	await line("yanis", "t_c_4", 0.4)
	await line("mourad", "t_c_5", 1.6)
	await fade(1.0, 0.9)

	# The other side.
	light("dusk")
	for f: Vector3 in [g(43.4, 0.2, -67.6), g(40.6, 0.2, -70.8), g(46.8, 0.2, -72.4)]:
		burn(f, true, 1.5)
	var c := actor("officer", "officer", Vector3(38.6, 0, -61.6), Vector3(44, 0, -68))
	var a := actor("g1", "soldier", Vector3(36.6, 0, -62.4), Vector3(44, 0, -68), "rifle", "hands")
	var b := actor("g2", "soldier", Vector3(38.2, 0, -59.6), Vector3(44, 0, -68), "rifle", "hands")
	c.go([Vector3(40.4, 0, -64.2)], 0.9)
	c.gaze.at = g(45, 0.4, -69)
	a.gaze.at = g(45, 0.4, -69)
	b.gaze.at = g(45, 0.4, -69)
	shot(g(36.4, 1.5, -58.4), g(42.6, 1.5, -67.4), {"to": g(36.8, 1.5, -59.0), "fov": 36.0, "time": 5.0})
	fade(0.0, 0.8)
	await hold(3.0)
	lamp(g(42.4, 1.6, -65.0), Color(1.0, 0.60, 0.34), 0.22, 4.5)
	c.place(Vector3(40.4, 0, -64.2))
	c.face(Vector3(30.0, 0, -63.0))
	c.gaze.at = g(-10, 14.0, -70)
	face_of(c, -1.0, 25.0, 5.0)
	await hold(1.4)
	await line("officer", "t_o_1", 0.9)
	await fade(1.0, 0.25)
	await title(Tr.t("film_end"), "", 2.4)
	# The last picture stays black: the list of what was done comes over it.
	_say_nothing()
	strike()
	_black = 1.0
	_black_to = 0.0
	_black_time = 1.2
	_card_to = 0.0
	_card_k = 0.0
	Sfx.film(false)
	game.settle_camera()
	game.camera.current = true
	_dome.visible = false
	game.stage.life.film(false)
	game.talking = false
	game.filming = false
	on = false

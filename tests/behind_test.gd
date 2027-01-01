extends Node
## The view over the shoulder, played with fingers on the glass. Needs a window, like touch.tscn:
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x720 --fixed-fps 60 res://tests/behind_test.tscn
var main: Node
var g: Game
var h: Hero
var fails := 0


func _touch(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = at
	e.pressed = down
	Input.parse_input_event(e)


func _drag(i: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = at
	Input.parse_input_event(e)


func _tap(n: String) -> void:
	var at: Vector2 = g.hud._buttons()[n][0]
	_touch(7, at, true)
	await _wait(0.05)
	_touch(7, at, false)
	await _wait(0.05)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _ok(what: String, good: bool) -> void:
	print("LOG ", "ok   " if good else "FAIL ", what)
	if not good:
		fails += 1


func _clear() -> void:
	for p: Person in g.people.duplicate():
		if p != h:
			(g as Land)._put_away(p)
	g.hunt = {}
	h.hp = 100.0


func _man(o: Vector3, alive_ := false) -> Soldier:
	var s := g._soldier((h.global_position + o) * Vector3(1, 0, 1), [] as Array[Vector3], 0.0, "rifle", "soldier")
	s.set_physics_process(alive_)
	return s


func _look_at(yaw: float, pitch := -0.05) -> void:
	g.behind.yaw = yaw
	g.behind.pitch = pitch
	await _wait(0.1)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	# Nothing has to be drawn: ten times as fast.
	RenderingServer.render_loop_enabled = false
	Quality.view = "above"
	Quality.aim = "lock"
	Quality.turn = 1.0
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Keep.drop(Land.FILE)
	await main.play({"mode": "land", "at": Vector3(0, 0, 150), "clock": 12.0, "pack": [14, [["rounds", 40], ["grenade", 3], ["binoculars", 1]]], "food": 90.0, "water": 90.0, "warm": 90.0, "hp": 100.0, "guns": {"rifle": 5}, "gun": "rifle"})
	g = main.game
	h = g.hero
	g.hud.touch = true
	h.armour = 0.0
	g.weather.forced = 0
	await _wait(0.5)
	var e := g.stage.env
	var was := [e.fog_density, e.fog_depth_end, e.fog_depth_curve, g.camera.near, g.camera.far, g.camera.fov]
	var squares := (g as Land).land._chunks.size()
	await _tap("view")
	await _wait(2.0)
	_ok("the eye button puts the camera behind him", g.behind.active() and g.camera.global_position.distance_to(h.global_position) < 5.0 and g.behind._dome.visible)
	_ok("more land stands round him (%d squares, %d before)" % [(g as Land).land._chunks.size(), squares], (g as Land).land._chunks.size() > squares)
	_clear()
	# Walking goes as the eye looks.
	for yaw: float in [0.0, PI * 0.5, 2.5]:
		await _look_at(yaw)
		var from := h.global_position
		_touch(0, Vector2(200, 500), true)
		_drag(0, Vector2(200, 425))
		await _wait(0.9)
		_touch(0, Vector2(200, 425), false)
		var d := (h.global_position - from) * Vector3(1, 0, 1)
		_ok("thumb up walks where the eye looks (%.1f m)" % d.length(), d.length() > 1.5 and d.normalized().dot(Vector3(-sin(yaw), 0, -cos(yaw))) > 0.95)
		await _wait(0.4)
	# The right thumb turns the eye.
	await _look_at(0.0)
	_touch(1, Vector2(900, 380), true)
	_drag(1, Vector2(1100, 380))
	await _wait(0.1)
	_ok("right thumb to the right turns right (%.2f)" % g.behind.yaw, g.behind.yaw < -0.5)
	var p := g.behind.pitch
	_drag(1, Vector2(1100, 330))
	await _wait(0.1)
	_ok("up looks up", g.behind.pitch > p + 0.1)
	_ok("looking is not aiming", not h.aiming)
	_touch(1, Vector2(1100, 330), false)
	# Aiming and the swing to the man.
	await _look_at(0.0)
	_clear()
	var s := _man(Vector3(2.2, 0, -14))
	await _wait(0.3)
	await _tap("aim")
	await _wait(0.1)
	await _wait(0.6)
	_ok("the aim button raises the gun and takes the man", h.aiming and g.behind.aim and h.target == s)
	var mid := g.hud.size * 0.5
	_ok("the cross stands on him (%.0f off)" % g.hud._to_screen(s.chest()).distance_to(mid), absf(g.hud._to_screen(s.chest()).x - mid.x) < 14.0)
	await _tap("fire")
	await _wait(0.7)
	_ok("one tap, one round, and it hits (%d left, he has %.0f)" % [h.in_mag, s.hp if is_instance_valid(s) else 0.0], h.in_mag == 4 and (not is_instance_valid(s) or s.hp < s.max_hp))
	await _tap("aim")
	await _wait(1.6)
	_ok("pressed again the gun comes down", not h.aiming and not g.behind.aim)
	# By hand: the round goes exactly where the cross is.
	Quality.aim = "free"
	var hits := 0
	for i in 6:
		_clear()
		await _look_at(0.0, 0.0)
		s = _man(Vector3(0.9, 0, -20))
		h.in_mag = 5
		h.cool = 0.0
		await _tap("aim")
		await _wait(0.9)
		var to := s.chest() - g.camera.global_position
		for k in 12:
			to = s.chest() - g.camera.global_position
			g.behind.yaw = Person.yaw_of(to)
			g.behind.pitch = atan2(to.y, Vector2(to.x, to.z).length())
			await get_tree().process_frame
		await _wait(0.5)
		await _tap("fire")
		await _wait(0.4)
		hits += 1 if not is_instance_valid(s) or not s.alive or s.hp < s.max_hp else 0
		if g.behind.aim:
			await _tap("aim")
		await _wait(1.2)
	_ok("by hand at 20 m the round goes where the cross is (%d of 6)" % hits, hits >= 5)
	Quality.aim = "lock"
	# A man behind him.
	_clear()
	await _look_at(0.0)
	h.armour = 0.0
	s = _man(Vector3(0, 0, 11), true)
	s._yaw = 0.0
	s.alert(h.global_position, h)
	s.foe = h
	s.mood = Soldier.Mood.FIGHT
	var t := 0.0
	var mag := s.in_mag
	while t < 14.0 and s.in_mag == mag:
		await _wait(0.1)
		t += 0.1
	_ok("a man behind his back shoots, but not at once (%.1f s)" % t, t > 1.8 and t < 14.0)
	# The grenade goes where he looks.
	_clear()
	await _look_at(PI * 0.5, -0.15)
	h.grenades = 2
	g.nades.clear()
	await _tap("grenade")
	await _wait(0.6)
	if g.nades.size():
		var d: Vector3 = (g.nades[-1].at - h.global_position) * Vector3(1, 0, 1)
		_ok("a grenade lands where he looks (%.0f m)" % d.length(), d.normalized().dot(Vector3.LEFT) > 0.9)
	else:
		_ok("a grenade lands where he looks", false)
	await _wait(3.0)
	# Nothing between the eye and him, wherever he turns, beside a house.
	_clear()
	var l := g as Land
	var house: Array = l.ground.houses[30]
	h.global_position = l.data.on_ground(l.open_spot(Vector3(house[1], 0, house[3]) + Vector3(0, 0, 7)))
	l.land.settle(h.global_position)
	await _wait(0.3)
	var bad := 0
	for i in 24:
		await _look_at(i * TAU / 24.0, -0.1)
		var c := g.camera.global_position
		var r := g.ray(h.global_position + Vector3(0, 1.5, 0), c, 1)
		if not r.is_empty() and not r.collider is CharacterBody3D or c.y < g.data.height(c.x, c.z) + 0.1:
			bad += 1
	_ok("no wall between the eye and him in 24 ways (%d bad)" % bad, bad == 0)
	# Wheels.
	h.global_position = l.data.on_ground(Vector3(0, 0, 150))
	l.land.settle(h.global_position)
	l._parked.append({"kind": "jeep", "at": l.data.on_ground(h.global_position + Vector3(2.5, 0, 0)) + Vector3(0, 0.2, 0), "yaw": 0.0, "fuel": 9.0, "id": l._parked.size()})
	l._wheels(true)
	await _wait(0.4)
	l._get_on(l.rides[-1])
	await _wait(0.5)
	g.behind.yaw = l.riding.yaw
	_touch(0, Vector2(200, 500), true)
	_drag(0, Vector2(200, 425))
	await _wait(2.0)
	_ok("in the jeep the thumb drives on (%.1f m/s), the eye stays back %.1f m" % [l.riding.speed, g.camera.global_position.distance_to(h.global_position)], l.riding.speed > 2.0 and g.camera.global_position.distance_to(h.global_position) > 3.0 and not g.hud._buttons().has("aim"))
	_touch(0, Vector2(200, 425), false)
	await _wait(1.5)
	l._get_off()
	await _wait(0.6)
	# Binoculars: the old eye, then back.
	_clear()
	l.scout.toggle()
	await _wait(0.6)
	_ok("through the binoculars the eye from above looks", l.scout.on and not g.behind.active() and is_equal_approx(g.camera.fov, 34.0) and not g.behind._dome.visible)
	l.scout.put_away()
	await _wait(0.5)
	_ok("and afterwards it is behind him again", g.behind.active() and g.behind._dome.visible and h.figure.visible)
	# And back: everything as it was.
	await _tap("view")
	await _wait(1.5)
	l._watch(0.0)
	var now := [e.fog_density, e.fog_depth_end, e.fog_depth_curve, g.camera.near, g.camera.far, g.camera.fov]
	_ok("from above everything is as it was %s" % str(now), not g.behind.active() and not g.behind._dome.visible and is_equal_approx(now[0], was[0]) and absf(now[1] - was[1]) < 12.0 and now.slice(2) == was.slice(2) and absf(g.camera.global_position.y - h.global_position.y) > 9.0)
	_ok("and the right stick is there", not g.hud._buttons().has("aim"))
	# The story: films, and its own air.
	await main.play({"step": 1, "at": Vector3(-15, 0, 80), "guns": {"rifle": {"mag": 5, "spare": 5}}, "gun": "rifle", "grenades": 1, "bandages": 1, "hp": 90.0})
	g = main.game
	h = g.hero
	g.hud.touch = true
	e = g.stage.env
	var air := e.fog_depth_end
	g.hud.change_view()
	await _wait(0.5)
	g.film.ridge()
	await _wait(2.5)
	_ok("a film runs over it", g.filming)
	g.film.skipped = true
	await _wait(3.0)
	_ok("and gives the picture back", not g.filming and g.camera.current and g.behind._dome.visible and g.camera.global_position.distance_to(h.global_position) < 6.0)
	g.hud.change_view()
	await _wait(0.5)
	_ok("the valley has its own air again", is_equal_approx(e.fog_depth_end, air))
	Quality.set_view("above")
	print("LOG behind test ", "PASSED" if fails == 0 else "FAILED %d" % fails)
	get_tree().quit(fails)

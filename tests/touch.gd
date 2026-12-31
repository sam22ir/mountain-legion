extends Node
## Presses the real glass: touches, drags and buttons, in each language, with pictures.
##   godot --fixed-fps 60 res://tests/touch.tscn -- shots=/tmp/t
var main: Node
var fails := 0
var dir := ""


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


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _ok(what: String, good: bool) -> void:
	print("LOG ", "ok   " if good else "FAIL ", what)
	if not good:
		fails += 1


func _snap(n: String) -> void:
	if dir != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			dir = a.substr(6)
	# Without pictures to take nothing has to be drawn: ten times as fast.
	RenderingServer.render_loop_enabled = dir != ""
	Keep.drop(Game.SAVE)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	for l: String in ["fr", "ar", "en"]:
		Tr.set_lang(l)
		main._title()
		await _wait(0.4)
		await _snap("title_" + l)
	await _menus()
	Quality.aim = "free"
	main.play({"step": 1, "at": Vector3(-15, 0, 80), "guns": {"rifle": {"mag": 5, "spare": 5}, "smg": {"mag": 32, "spare": 32}}, "gun": "rifle", "grenades": 2, "bandages": 1, "hp": 70.0})
	await _wait(1.0)
	var g: Game = main.game
	var h: Hero = g.hero
	# This test is about fingers, not about staying alive.
	h.armour = 0.0
	if OS.get_cmdline_user_args().has("only=buttons"):
		await _film(g)
		await _arrange(g, h)
		print("LOG touch test ", "PASSED" if fails == 0 else "FAILED %d" % fails)
		get_tree().quit(fails)
		return
	var s: Vector2 = g.hud.size
	var from := h.global_position
	_touch(0, Vector2(200, s.y - 180), true)
	_drag(0, Vector2(200, s.y - 255))
	await _wait(1.0)
	_ok("left thumb walks north", h.global_position.z < from.z - 2.0)
	_drag(0, Vector2(200, s.y - 330))
	await _wait(0.8)
	_ok("pushed further he sprints (%.1f m/s)" % h.speed_flat(), h.speed_flat() > 5.0)
	_touch(0, Vector2(200, s.y - 330), false)
	await _wait(0.5)
	_ok("letting go stops him", h.speed_flat() < 0.3)
	_touch(1, Vector2(s.x - 180, s.y - 180), true)
	_drag(1, Vector2(s.x - 130, s.y - 180))
	await _wait(0.9)
	_ok("right thumb aims", h.aiming and absf(wrapf(h.aim_yaw + PI / 2, -PI, PI)) < 0.2 and h.in_mag == 5)
	await _snap("aim")
	_drag(1, Vector2(s.x - 60, s.y - 180))
	await _wait(0.8)
	_ok("pushed to the edge he still only aims", h.aiming and h.in_mag == 5)
	# Thumb on the aim, a finger of the left hand fires.
	var left: Vector2 = g.hud._buttons()["fire_l"][0]
	_touch(3, left, true)
	await _wait(0.1)
	_touch(3, left, false)
	await _wait(0.3)
	_ok("left fire button shoots while the thumb aims", h.in_mag == 4 and h.aiming)
	await _snap("fire_left")
	_touch(1, Vector2(s.x - 60, s.y - 180), false)
	await _wait(0.9)
	_ok("the gun stays up after the thumb lifts", h.aiming and absf(wrapf(h.aim_yaw + PI / 2, -PI, PI)) < 0.25)
	var fire: Vector2 = g.hud._buttons()["fire"][0]
	_touch(1, fire, true)
	await _wait(0.05)
	_touch(1, fire, false)
	await _wait(0.4)
	_ok("same thumb taps the red button: one round, same way", h.in_mag == 3 and absf(wrapf(h.aim_yaw + PI / 2, -PI, PI)) < 0.25)
	await _wait(2.4)
	_ok("then the gun comes down", not h.aiming and h.in_mag == 3)
	_touch(1, fire, true)
	await _wait(0.05)
	_touch(1, fire, false)
	await _wait(0.5)
	_ok("a tap with the gun down raises it and fires once", h.in_mag == 2)
	await _wait(1.6)
	_touch(1, fire, true)
	_drag(1, fire + Vector2(0, -70))
	await _wait(0.5)
	_ok("held and dragged, the red button steers too", h.in_mag == 1 and absf(wrapf(h.aim_yaw, -PI, PI)) < 0.2)
	await _snap("fire_right")
	_touch(1, fire + Vector2(0, -70), false)
	await _wait(1.2)
	for b: Array in [["low", func() -> bool: return h.low], ["load", func() -> bool: return h.reloading > 0.0]]:
		var at: Vector2 = g.hud._buttons()[b[0]][0]
		_touch(2, at, true)
		_touch(2, at, false)
		await _wait(0.15)
		_ok("button " + b[0], b[1].call())
	await _wait(3.0)
	for b: Array in [["bandage", func() -> bool: return h.bandages == 0], ["swap", func() -> bool: return h.gun == "smg"], ["grenade", func() -> bool: return h.grenades == 1], ["stone", func() -> bool: return h._stone > 0.0]]:
		var at: Vector2 = g.hud._buttons()[b[0]][0]
		_touch(2, at, true)
		_touch(2, at, false)
		await _wait(0.2)
		_ok("button " + b[0], b[1].call())
		await _wait(2.6)
	_ok("the bandage healed him (%.0f)" % h.hp, h.hp > 95.0)
	# Lock-on: nobody steers, the red button finds the man.
	Quality.aim = "lock"
	h.swap()
	await _wait(1.0)
	h.in_mag = 5
	# A guard the grenade of a moment ago may have found is no use here.
	var one: Soldier = g._guards[0] if g._guards[0].alive else g._guards[1]
	var here := h.global_position
	for a in 24:
		var spot := g.data.on_ground(here + Vector3(cos(a * TAU / 24), 0, sin(a * TAU / 24)) * 7.0)
		one.global_position = spot + Vector3(0, 0.1, 0)
		await get_tree().physics_frame
		if g.data.is_free(spot) and g.seen(h.eye(), one) and g.plain(one.chest()):
			break
	var stand := one.global_position
	# Not set_physics_process: Game._sleepers() turns that on again.
	one.process_mode = Node.PROCESS_MODE_DISABLED
	one.figure.visible = true
	one.global_position = g.data.on_ground(here + Vector3(0, 0, 11)) + Vector3(0, 0.1, 0)
	await _wait(0.4)
	_ok("a man outside the picture is not marked", not g.on_screen(one, 1.0) and h.mark != one)
	one.global_position = stand
	await _wait(0.4)
	_ok("the nearest enemy is marked by itself", h.mark == one)
	await _snap("lock_mark")
	_touch(1, fire, true)
	await _wait(0.03)
	await _snap("lock_0")
	_touch(1, fire, false)
	await _wait(0.12)
	_ok("one tap takes hold of him", h.locked == one)
	await _wait(0.5)
	# The first quick shot may go wide, and he is held so that he cannot run from the next two.
	for i in 2:
		if one.alive and one.hp >= 100.0:
			await _wait(0.9)
			_touch(1, fire, true)
			await _wait(0.15)
			_touch(1, fire, false)
			await _wait(0.5)
	one.process_mode = Node.PROCESS_MODE_INHERIT
	_ok("and the round finds him (%.0f)" % one.hp, not one.alive or one.hp < 100.0)
	await _wait(0.6)
	_ok("a dead man is let go", h.locked != one)
	# Behind a guard, the knife.
	var guard: Soldier = g._guards[1]
	if not guard.alive:
		# The grenade had found the other one, so this one was shot in his place.
		guard = g._soldier(Vector3(9.5, 0, 38), [] as Array[Vector3], 0.0)
	guard.set_physics_process(true)
	await _wait(1.5)
	guard._change(Soldier.Mood.POST)
	guard.notice = 0.0
	guard.global_position = g.data.on_ground(Vector3(9.5, 0, 38)) + Vector3(0, 0.1, 0)
	h.low = true
	h.global_position = g.data.on_ground(guard.global_position - guard.forward() * 1.15) + Vector3(0, 0.1, 0)
	await _wait(0.25)
	_ok("behind a guard the knife is offered", g.action.get("key", "") == "do_knife")
	await _snap("knife_0")
	if g.action.has("key"):
		var k: Vector2 = g.hud._buttons()["act"][0]
		_touch(2, k, true)
		_touch(2, k, false)
		for i in 4:
			await _wait(0.16)
			await _snap("knife_%d" % (i + 1))
		await _wait(1.0)
	_ok("and it is enough", not guard.alive)
	# The grenade is dragged to where it should land; dragged back, it stays in the hand.
	var gb: Vector2 = g.hud._buttons()["grenade"][0]
	h.grenades = 3
	h.low = false
	_touch(2, gb, true)
	_drag(2, gb + Vector2(-90, -60))
	await _wait(0.3)
	await _snap("grenade")
	var aimed: Vector3 = g.hud._gren_to()
	_drag(2, gb)
	await _wait(0.1)
	_touch(2, gb, false)
	await _wait(0.2)
	_ok("dragged back, the grenade is kept", h.grenades == 3)
	_touch(2, gb, true)
	_drag(2, gb + Vector2(-90, -60))
	await _wait(0.1)
	_touch(2, gb + Vector2(-90, -60), false)
	await _wait(0.7)
	_ok("let go, it flies to the ring", h.grenades == 2 and g.nades.size() == 1 and g.nades[0].at.distance_to(aimed) < 1.5)
	await _wait(3.0)
	# A comrade with orders.
	g.companion = g.meziane
	g._join_hero(g.meziane)
	g.meziane.global_position = g.data.on_ground(h.global_position + Vector3(-2, 0, 1)) + Vector3(0, 0.1, 0)
	await _wait(0.3)
	for b: Array in [["ord_go", func() -> bool: return g.holding()], ["ord_go", func() -> bool: return not g.holding()]]:
		var at: Vector2 = g.hud._buttons()[b[0]][0]
		_touch(2, at, true)
		_touch(2, at, false)
		await _wait(0.2)
		_ok("order button", b[1].call())
	await _snap("orders")
	g.companion = null
	var mb: Vector2 = g.hud._buttons()["map"][0]
	_touch(2, mb, true)
	_touch(2, mb, false)
	await _wait(0.4)
	_ok("the map opens and the game waits", get_tree().paused)
	var sheet: MapView = main.menu.find_children("*", "MapView", true, false)[0]
	var mid := sheet.mid
	var on := sheet.get_global_rect().get_center()
	_touch(2, on, true)
	for i in 5:
		_drag(2, on + Vector2(30 * i, 40 * i))
		await get_tree().process_frame
	_touch(2, on + Vector2(120, 160), false)
	await _wait(0.1)
	_ok("a finger pushes the sheet", sheet.mid != mid)
	var map: MapScreen = main.menu.get_child(0)
	for i in 5:
		await _tap(map._keys.less.get_global_rect().get_center())
	await _wait(0.5)
	_ok("and the key shows all of it", sheet.zoom < 1.05)
	await _snap("map")
	await _tap(map._keys.me.get_global_rect().get_center())
	await _wait(0.8)
	_ok("another goes back to him", sheet.zoom > 1.2 and sheet.hole.has_point(sheet._spot(h.global_position)))
	# A tap on the bare paper, and a mark there.
	var bare := sheet.get_global_rect().position + sheet._spot(h.global_position + Vector3(14, 0, 9))
	await _tap(bare)
	_ok("a tap asks what is there", map.side == "card")
	var set_it: bool = await _press(Tr.t("m_pin"))
	_ok("a mark is set with one touch", set_it and g.chart.pin != Vector3.INF)
	await _press(Tr.t("m_unpin"))
	_ok("and taken away with another", g.chart.pin == Vector3.INF)
	if map.side != "":
		map._shut_strip()
	# The pencil: one finger draws, and the sheet lies still.
	await _tap(map._keys.pencil.get_global_rect().get_center())
	_ok("he takes the pencil", sheet.pencil)
	mid = sheet.mid
	var pen := sheet.get_global_rect().position + sheet._spot(h.global_position)
	_touch(2, pen, true)
	for i in 12:
		_drag(2, pen + Vector2(14 * i, 8 * i))
		await get_tree().process_frame
	_touch(2, pen + Vector2(160, 90), false)
	await _wait(0.2)
	_ok("a finger draws a way (%d points)" % g.chart.route.size(), g.chart.route.size() > 4 and sheet.mid == mid and not sheet.pencil and g.chart.pin != Vector3.INF)
	await _snap("map_way")
	await _tap(map._keys.rubber.get_global_rect().get_center())
	_ok("and it is rubbed out", g.chart.route.is_empty() and g.chart.pin == Vector3.INF)
	for n: String in ["tasks", "signs"]:
		await _tap(map._keys[n].get_global_rect().get_center())
		_ok("the strip opens: " + n, map.side == n)
	_ok("nothing of it is left behind", map.get_children().filter(func(c: Node) -> bool: return c is Parts.Paper).size() <= 3)
	var tick: Parts.Tick = map.find_children("*", "Button", true, false).filter(func(c: Node) -> bool: return c is Parts.Tick)[0]
	await _tap(tick.get_global_rect().get_center())
	_ok("signs are hidden with a touch", not sheet.sees("foe"))
	await _tap(tick.get_global_rect().get_center())
	Gear.set_block_signals(true)
	var keep := [Gear.points, Gear.have.duplicate()]
	Gear.points = 6
	main._gear(main._map)
	await _wait(0.3)
	await _snap("gear")
	Tr.set_lang("ar")
	main._gear(main._map)
	await _wait(0.3)
	await _snap("gear_ar")
	Tr.set_lang("en")
	Gear.points = keep[0]
	Gear.have = keep[1]
	main._resume()
	await _wait(0.3)
	await _film(g)
	await _arrange(g, h)
	var p: Vector2 = g.hud._buttons()["pause"][0]
	_touch(2, p, true)
	_touch(2, p, false)
	await _wait(0.3)
	_ok("pause stops the game", get_tree().paused)
	await _snap("pause")
	main._resume()
	await _wait(0.2)
	_ok("and it goes on", not get_tree().paused)
	Tr.set_lang("ar")
	g.say([["lakhdar", "t_l_3"]])
	await _wait(4.0)
	await _snap("talk_ar")
	Tr.set_lang("en")
	await _wait(4.0)
	g.stats = {"time": 754.0, "kills": 17, "seen": 0, "shots": 23, "letters": ["letter_1", "letter_2"]}
	g.over = true
	main._end(true, g.stats)
	await _wait(0.4)
	await _snap("won")
	print("LOG touch test ", "PASSED" if fails == 0 else "FAILED %d" % fails)
	get_tree().quit(fails)


## The player moves the fire button, makes it bigger, turns the glass round, and it works like that in the game.
func _arrange(g: Game, h: Hero) -> void:
	var mine := [Layout.moved.duplicate(true), Layout.mirror]
	Layout.reset()
	Layout.save()
	main._pause()
	main._arrange(main._pause)
	await _wait(0.4)
	var e: ButtonEditor = main.menu.find_children("*", "ButtonEditor", true, false)[0] if main.menu.find_children("*", "ButtonEditor", true, false).size() else main.menu.get_child(main.menu.get_child_count() - 1)
	await _snap("buttons")
	_ok("as delivered no two buttons touch", e.crowded().is_empty())
	var from: Vector2 = Layout.all(e.safe)["fire"][0]
	var to := from + Vector2(-120, -40)
	_touch(3, from, true)
	for i in 6:
		_drag(3, from.lerp(to, (i + 1) / 6.0))
		await get_tree().process_frame
	_touch(3, to, false)
	await _wait(0.2)
	_ok("the fire button follows the finger", Layout.all(e.safe)["fire"][0].distance_to(to) < 4.0)
	for i in 5:
		Layout.grow("fire", 0.1)
	Layout.fade("fire", -0.4)
	e._show()
	await _snap("buttons_moved")
	Tr.set_lang("ar")
	main._arrange(main._pause)
	await _wait(0.3)
	await _snap("buttons_ar")
	Tr.set_lang("en")
	main._arranged()
	main._resume()
	await _wait(0.3)
	g.hud.touch = true
	Layout._read = false
	Layout.moved = {}
	var b: Array = g.hud._buttons()["fire"]
	_ok("it is still there after a new start, bigger and fainter", b[0].distance_to(to) < 4.0 and absf(b[1] - 75.0) < 1.0 and absf(b[2] - 0.6) < 0.01)
	h.in_mag = 5
	h.cool = 0.0
	h.reloading = 0.0
	var was := h.shots
	_touch(3, to, true)
	await _wait(0.9)
	_touch(3, to, false)
	await _wait(0.2)
	_ok("and shoots from its new place", h.shots > was)
	Layout.set_mirror(true)
	await _wait(0.2)
	var stood := h.global_position
	var s: Vector2 = g.hud._rest_l()
	_ok("left-handed: walking is on the right", s.x > g.hud.size.x * 0.6)
	_touch(1, s, true)
	_drag(1, s + Vector2(0, 70))
	await _wait(0.9)
	await _snap("left_handed")
	_touch(1, s + Vector2(0, 70), false)
	_ok("and he walks", h.global_position.distance_to(stood) > 0.8)
	var ed := ButtonEditor.new()
	ed.main = main
	add_child(ed)
	ed.visible = false
	Layout.moved = {}
	_ok("left-handed no two buttons touch", ed.crowded().is_empty())
	ed.queue_free()
	Layout.moved = mine[0]
	Layout.mirror = mine[1]
	Layout.count += 1
	Layout.save()


## A touch goes on to the next line, a touch on "Skip" ends the scene.
func _film(g: Game) -> void:
	g.film.ambush()
	await _wait(3.6)
	var said := g.film._words.text
	await _snap("film")
	_touch(4, Vector2(500, 300), true)
	_touch(4, Vector2(500, 300), false)
	await _wait(0.7)
	_ok("film: a touch goes on to the next line", said != "" and g.film.on and g.film._words.text != said)
	var at := g.film._skip_area().get_center()
	_touch(4, at, true)
	_touch(4, at, false)
	await _wait(0.8)
	_ok("film: Skip ends it and the game goes on", not g.film.on and not g.talking and g.hud.visible and g.camera.current)


func _tap(at: Vector2) -> void:
	_touch(5, at, true)
	await _wait(0.06)
	_touch(5, at, false)
	await _wait(0.3)


## Taps what carries these words.
func _press(words: String) -> bool:
	for c in main.menu.find_children("*", "Button", true, false):
		if c.get("words") == words and c.is_visible_in_tree():
			await _tap(c.get_global_rect().get_center())
			return true
	return false


## Every sheet of the menu is reached with a finger, and left again.
func _menus() -> void:
	main._title()
	await _wait(0.3)
	for n: String in ["story_mode", "land_mode", "gear", "options"]:
		var there: bool = await _press(Tr.t(n))
		_ok("menu: " + n, there and main._up.is_valid())
		var back: Button = main.menu.find_children("*", "Button", true, false)[0]
		await _tap(back.get_global_rect().get_center())
		_ok("and back to the title", main._screen == "title" and not main._up.is_valid())
	await _press(Tr.t("options"))
	var was := Quality.mini
	for c in main.menu.find_children("*", "Control", true, false):
		if c is Parts.Choice and c.all == [Tr.t("off"), Tr.t("on")]:
			# The second one with yes and no on the right: the small map.
			var r: Rect2 = c.get_global_rect()
			if r.position.x > main.menu.size.x * 0.5 and r.position.y > 180.0:
				await _tap(r.position + r.size * Vector2(0.25 if was else 0.75, 0.5))
				break
	_ok("a choice is made with one touch", Quality.mini != was)
	Quality.set_mini(was)
	for c in main.menu.find_children("*", "Control", true, false):
		if c is Parts.Choice and "العربية" in c.all:
			var r: Rect2 = c.get_global_rect()
			await _tap(r.position + r.size * Vector2(0.5, 0.5))
			break
	_ok("the language too, and the sheet turns round", Tr.lang == "ar" and main.menu.is_layout_rtl())
	Tr.set_lang("en")
	main._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.2)
	_ok("the phone's own way back leads one step back", main._screen == "title")

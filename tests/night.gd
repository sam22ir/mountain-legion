extends Node
## The rules of the dark, one by one.   godot --headless --fixed-fps 60 res://tests/night.tscn
var main: Node
var g: Mountain
var bad := 0


func _say(ok: bool, what: String, more := "") -> void:
	print("LOG ", "ok   " if ok else "FAIL ", what, "  ", more)
	bad += 0 if ok else 1


func _wait(t: float) -> void:
	for i in int(t * 60):
		await get_tree().physics_frame


## An empty mountain: nobody but the hero, Yanis and those the test puts there.
func _fresh(at: Vector3, step := -1) -> void:
	await main.play({"chapter": 2, "step": step, "at": at, "hp": 100.0, "grenades": 0, "bandages": 1, "gun": "rifle", "guns": {"rifle": {"mag": 5, "spare": 25}}})
	g = main.game
	g.step = -1
	g.hud.set_meta("bot", true)
	for p in g.people.duplicate():
		if p is Soldier:
			g.people.erase(p)
			p.queue_free()
	g.hero.global_position = g.data.on_ground(at) + Vector3(0, 0.1, 0)
	g.yanis.global_position = g.data.on_ground(at + Vector3(-1, 0, 1)) + Vector3(0, 0.1, 0)
	g.yanis.hold_at = g.yanis.global_position
	await _wait(0.3)


func _man(at: Vector3, look: float, lamp: bool) -> Soldier:
	var s := g._lit_man(at, [], look) if lamp else g._soldier(at, [], look)
	s.look_yaw_now(look)
	s.set_physics_process(true)
	return s


func _ready() -> void:
	get_window().size = Vector2i(1600, 720)
	seed(5)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	# Open ground on the hut meadow: he stands north, the guard south of him looks at him.
	var here := Vector3(4, 0, -11)
	await _fresh(here)
	_say(g.light_sign() == 0, "dark without a lamp", str(g.night.on(g.hero)))
	var s := _man(here + Vector3(13, 0, 0), PI * 0.5, false)
	await _wait(4.0)
	_say(s.mood == Soldier.Mood.POST and s.notice < 0.05, "a man without a lamp does not see 13 m into the dark", "notice %.2f" % s.notice)
	g.people.erase(s); s.queue_free()
	s = _man(here + Vector3(6, 0, 0), PI * 0.5, false)
	await _wait(2.5)
	_say(s.mood == Soldier.Mood.FIGHT, "but he sees at 6 m", "mood %d" % s.mood)
	await _fresh(here)
	s = _man(here + Vector3(7.5, 0, 0), PI * 0.5, true)
	await _wait(0.4)
	_say(g.light_sign() > 0, "the lamp shows him", "light %.2f" % g.night.on(g.hero))
	await _wait(1.5)
	_say(s.mood == Soldier.Mood.FIGHT, "in the lamp's light he is found at once", "mood %d" % s.mood)
	# A stone.
	await _fresh(here)
	s = _man(here + Vector3(14, 0, 0), -PI * 0.5, false)
	g.hero.throw_stone(here + Vector3(8, 0, -5))
	await _wait(2.2)
	_say(s.mood == Soldier.Mood.WONDER and s.last_seen.distance_to(g.data.on_ground(here + Vector3(8, 0, -5))) < 2.0, "a stone makes him go and look", "mood %d" % s.mood)
	# The trail.
	await _fresh(Vector3(9, 0, -11))
	var m := _man(Vector3(-11, 0, -12.6), 0.0, true)
	var d := g._dog(m)
	d.set_physics_process(true)
	g.scent.clear()
	for i in 14:
		g._smell_id += 1
		g.scent.append({"id": g._smell_id, "at": g.data.on_ground(Vector3(-9.0 + i * 1.1, 0, -12)), "t": g.stats.time, "cut": false})
	g._sleep_t = 99.0
	await _wait(2.6)
	_say(d.trail >= 0 or d.mood != Soldier.Mood.POST, "the dog finds the trail", "piece %d" % d.trail)
	await _wait(9.0)
	_say(d.global_position.distance_to(g.hero.global_position) < 9.0 or d.mood != Soldier.Mood.POST, "and follows it to him", "%.0f m, mood %d" % [d.global_position.distance_to(g.hero.global_position), d.mood])
	await _fresh(Vector3(-46, 0, 101))
	m = _man(Vector3(-11, 0, -12.6), 0.0, true)
	d = g._dog(m)
	d.set_physics_process(true)
	m.set_physics_process(true)
	g.scent.clear()
	for i in 14:
		g._smell_id += 1
		g.scent.append({"id": g._smell_id, "at": g.data.on_ground(Vector3(-9.0 + i * 0.8 + (7.0 if i > 5 else 0.0), 0, -12)), "t": g.stats.time, "cut": i == 6})
	for i in 14:
		g._sleep_t = 99.0
		await _wait(1.0)
	_say(d.trail < 0 and d.global_position.distance_to(Vector3(-9, d.global_position.y, -12)) < 8.0, "water breaks the trail", "piece %d at %s" % [d.trail, d.global_position.round()])
	_say(g.wet(Vector3(7, 0, 56)) and not g.wet(Vector3(16, 0, 66)), "the stream is wet, the wood is not")
	# Yanis.
	await _fresh(here)
	for i in 4:
		g.yanis.take_hit(100.0, here, null)
	_say(g.yanis.bleed > 0.0, "he goes down", "bleed %.0f" % g.yanis.bleed)
	g.hero.global_position = g.yanis.global_position + Vector3(1.2, 0.1, 0)
	await _wait(0.3)
	_say(g.action.get("key", "") == "do_raise", "he can be helped up", str(g.action.get("key", "")))
	g.act()
	await _wait(2.6)
	_say(g.yanis.bleed < 0.0 and g.yanis.hp > 50.0, "and stands again")
	for i in 4:
		g.yanis.take_hit(100.0, here, null)
	g.yanis.bleed = 0.5
	await _wait(4.0)
	_say(g.over and g.why == "dead_yanis", "time runs out", g.why)
	# The big lamp and the generator.
	await _fresh(Vector3(9, 0, -18))
	g._naming = ""
	g._hold_pass()
	await _wait(0.3)
	g.hero.global_position = g.data.on_ground(Vector3(-31, 0, -38)) + Vector3(0, 0.1, 0)
	g.night.spot = g.hero.global_position
	g.night._rest = 9.0
	await _wait(0.3)
	_say(g.light_sign() == 2, "the big lamp shows him from far", "light %.2f" % g.night.on(g.hero))
	g.night.cut_power()
	await _wait(0.6)
	_say(g.night.on(g.hero) < 0.7, "without the generator it does not", "light %.2f" % g.night.on(g.hero))
	print("LOG night ", "PASSED" if bad == 0 else "FAILED %d" % bad)
	get_tree().quit(bad)

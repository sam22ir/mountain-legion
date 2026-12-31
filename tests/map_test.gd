extends Node
## Every rule of the map, one after another.
##   godot --headless --fixed-fps 60 res://tests/map_test.tscn [-- only=ink,scout]
var main: Node
var g: Land
var h: Hero
var c: Chart
var bad := 0
var only := []


func ok(what: String, yes: bool, more: Variant = "") -> void:
	print("LOG %s  %s  %s" % ["ok  " if yes else "FAIL", what, more])
	if not yes:
		bad += 1


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func begin(saved: Dictionary) -> void:
	await main.play(saved)
	g = main.game
	h = g.hero
	c = g.chart
	h.armour = 0.0
	g.hud.set_meta("bot", true)
	g.hud.touch = true


func put(at: Vector3) -> void:
	g._starting = true
	h.global_position = g.data.on_ground(at) + Vector3(0, 0.1, 0)
	g.land.settle(at)
	await wait(0.8)
	g._starting = false


func calm_down() -> void:
	for p in g.people.duplicate():
		if p != h and p.alive:
			g._put_away(p)
	for s in g._spots:
		s.man = null
	for q in g.crowd:
		q["man"] = null
		if q.bond != "ally":
			# Far away: they have no part in this.
			q["gone"] = g.clock + 500.0


func want(n: String) -> bool:
	return only.is_empty() or n in only


func friend(i: int, name_: String, at: Vector3) -> Dictionary:
	var q := g._newcomer(i, Vector3.ZERO)
	q.bond = "ally"
	q.called = name_
	q.gun = "rifle"
	q.at = g.data.on_ground(at)
	g.crowd[i] = q
	q["man"] = g._stranger(q)
	return q


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.trim_prefix("only=").split(","))
	seed(11)
	get_window().size = Vector2i(1600, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Keep.drop(Land.FILE)
	Quality.map_live = false
	Quality.map_off = []
	await begin({"mode": "land"})
	await wait(0.6)
	for t: Array in [["ink", _ink], ["men", _men], ["pencil", _pencil], ["scout", _scout], ["attack", _attack], ["officer", _officer], ["past", _past], ["cards", _cards], ["live", _live], ["keep", _keep], ["old", _old], ["story", _story]]:
		if want(t[0]):
			await t[1].call()
	print("LOG END ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	Keep.drop(Land.FILE)
	get_tree().quit(1 if bad else 0)


func _ink() -> void:
	ok("the map begins almost empty", c.ink_part() < 0.02 and c.places.size() <= 1, [c.ink_part(), c.places])
	ok("a village is only a rumour", not c.knows("cross") and g.aim_zone != "")
	calm_down()
	var was := c.ink_part()
	await put(Vector3(-60, 0, 200))
	await wait(0.6)
	ok("a farm comes onto it when he is there", c.knows("farm0") and c.inked(Vector3(-60, 0, 200)), c.places.keys())
	ok("and the land round him is inked in", c.ink_part() > was and not c.inked(Vector3(-60, 0, 330)))
	var line: PackedVector2Array = g.ground.roads["main"]
	ok("nothing far away came with it", not c.knows("town") and not c.inked(Vector3(line[-1].x, 0, line[-1].y)))
	g.states.harbour.own = "free"
	c.told_by("harbour")
	ok("the people of a free place tell of what is near", c.knows("post2") and c.knows("farm2") and not c.knows("high"), c.places.keys())
	var z := c.unknown(h.global_position, ["village", "post", "town", "base"])
	g.tell()
	ok("a prisoner shows one place more", c.knows(z) and c.men_in(z).size() == 2 and c.men_in(z)[0] == g._left_in(z), [z, c.men_in(z)])


func _men() -> void:
	calm_down()
	c.notes.clear()
	g.told_t = 0.0
	await put(Vector3(-120, 0, 60))
	var a := g._soldier(h.global_position * Vector3(1, 0, 1) + Vector3(5, 0, -5), [] as Array[Vector3], 0.0)
	var b := g._soldier(h.global_position * Vector3(1, 0, 1) + Vector3(8, 0, -5), [] as Array[Vector3], 0.0)
	for s: Soldier in [a, b]:
		s.set_physics_process(false)
		s.process_mode = Node.PROCESS_MODE_DISABLED
	await wait(0.9)
	var l := c.groups()
	ok("two men in the picture are one group of two", l.size() == 1 and l[0].n == 2, l)
	ok("and the place grows dangerous", c._heat[c._night()].has(0.0) and Array(c._heat[c._night()]).max() > 0.0)
	var t: float = l[0].t
	await put(Vector3(-120, 0, 160))
	await wait(0.6)
	l = c.groups()
	ok("he keeps them where he last saw them", l.size() == 1 and l[0].n == 2 and absf(l[0].t - t) < 0.2, l)
	g.clock += 18.0
	ok("the news grows old", c.groups()[0].old > 0.4 and c.stamp(t) != Tr.t("m_now"), [c.groups()[0].old, c.stamp(t)])
	a.global_position += Vector3(60, 0, 0)
	b.global_position += Vector3(60, 0, 0)
	await put(Vector3(-120, 0, 60))
	await wait(0.8)
	ok("who is not there any more is rubbed out", c.groups().is_empty(), c.groups())
	c.note("x|1", Vector3.ZERO)
	c.notes["x|1"].t = g.clock - Chart.FORGET - 1.0
	await wait(0.6)
	ok("and after a day and a half he has forgotten", not c.notes.has("x|1"))
	c.note(Chart.key_of(a), a.global_position)
	a.process_mode = Node.PROCESS_MODE_INHERIT
	a.take_hit(500.0, h.global_position, h)
	ok("a dead man leaves the map", not c.notes.has(Chart.key_of(a)))
	calm_down()


func _pencil() -> void:
	calm_down()
	await put(Vector3(-120, 0, 160))
	var at := h.global_position
	c.set_route(PackedVector2Array([Vector2(at.x, at.z), Vector2(at.x + 6, at.z), Vector2(at.x + 12, at.z), Vector2(at.x + 18, at.z), Vector2(at.x + 24, at.z), Vector2(at.x + 30, at.z), Vector2(at.x + 36, at.z)]))
	ok("where the line ends the mark is", c.pin != Vector3.INF and absf(c.pin.x - at.x - 36.0) < 0.1 and absf(c.long() - 36.0) < 1.0, [c.pin, c.long()])
	h.global_position = g.data.on_ground(at + Vector3(20, 0, 0))
	await wait(0.9)
	ok("what he has walked is behind him", c.walked >= 3 and c.long() < 20.0, [c.walked, c.long()])
	h.global_position = g.data.on_ground(at + Vector3(34, 0, 0))
	await wait(0.9)
	ok("at the mark it is gone, and the line too", c.pin == Vector3.INF and c.route.is_empty())
	c.set_pin(at + Vector3(80, 0, 0))
	c.rub_out()
	ok("the rubber leaves a mark that is not at the end of a line", c.pin != Vector3.INF)
	c.set_pin(Vector3.INF)


func _scout() -> void:
	calm_down()
	c.notes.clear()
	g.states.cross = {"own": "army", "dead": {}, "gift": -9}
	await put(Vector3(-66, 0, 60))
	var q := friend(2, "Scout", h.global_position + Vector3(2, 0, 2))
	await wait(0.3)
	var m: Stranger = q.man
	var to := g.data.on_ground(Vector3(-64, 0, -16))
	ok("he may watch far away, but not attack there", g.may_send(m, to, "watch") == "" and g.may_send(m, to, "attack") == "m_no_far", [g.may_send(m, to, "watch"), g.may_send(m, to, "attack")])
	g.send(m, to, "watch")
	ok("he has his errand", m.errand == "watch" and q.errand.what == "watch" and m.hold_at != Vector3.INF)
	var t := 0.0
	var left := false
	while t < 70.0 and not q.errand.get("there", false):
		await wait(0.5)
		t += 0.5
		left = left or g.away().size() == 1
	ok("he walks out of the picture and gets there", left and q.errand.get("there", false), "%.1f s" % t)
	ok("and sees who holds the place", c.men_in("cross").size() == 2 and c.men_in("cross")[0] >= 3 and c.knows("cross"), [c.men_in("cross"), g._left_in("cross")])
	g._store(false)
	var kept := Land.read()
	var e: Array = kept.crowd.filter(func(k: Dictionary) -> bool: return k.get("called", "") == "Scout")
	ok("a save knows where he is", e.size() == 1 and e[0].errand.there and not e[0].has("man"))
	g.call_back_far(q)
	t = 0.0
	while t < 60.0 and not (q.get("man") is Object and is_instance_valid(q.man)):
		await wait(0.5)
		t += 0.5
	ok("called back he comes", q.get("man") is Object and is_instance_valid(q.man) and not q.has("errand") and q.man.hold_at == Vector3.INF, "%.1f s" % t)
	await wait(6.0)
	ok("and walks with him again", q.man.global_position.distance_to(h.global_position) < 40.0, q.man.global_position.distance_to(h.global_position))
	# Left waiting while the hero goes far away.
	g.order("go")
	ok("holds", q.man.hold_at != Vector3.INF)
	var spot: Vector3 = q.man.hold_at
	await put(Vector3(-66, 0, 260))
	await wait(1.6)
	ok("a friend left behind waits where he was told", g.away().size() == 1 and q.errand.what == "wait" and q.at.distance_to(spot) < 3.0, [q.get("errand"), g.away().size()])
	g.order("go")
	ok("one order calls him", q.errand.what == "back")
	g.crowd[2].bond = "calm"
	g.crowd[2].erase("errand")
	calm_down()


func _attack() -> void:
	calm_down()
	await put(Vector3(-120, 0, 160))
	var q := friend(3, "Amar", h.global_position + Vector3(2, 0, 2))
	await wait(0.4)
	var m: Stranger = q.man
	var s := g._soldier(h.global_position * Vector3(1, 0, 1) + Vector3(0, 0, -24), [] as Array[Vector3], 0.0)
	s.hp = 30.0
	ok("a friend with a gun may attack near him", g.may_send(m, s.global_position, "attack") == "")
	g.send(m, s.global_position + Vector3(0, 0, 9), "attack")
	ok("he does not wait for the first shot", not m.quiet)
	var t := 0.0
	while t < 40.0 and s.alive:
		await wait(0.5)
		t += 0.5
	ok("and he shoots by himself", not s.alive, "%.1f s" % t)
	g.call_back(m)
	ok("back at his side he holds his fire", m.quiet and m.errand == "" and m.hold_at == Vector3.INF)
	m.gun = ""
	ok("nobody attacks with empty hands", g.may_send(m, h.global_position, "attack") == "m_no_gun")
	q.bond = "calm"
	calm_down()


func _officer() -> void:
	calm_down()
	c.places.clear()
	c.patrols = {}
	var s := g._soldier(h.global_position * Vector3(1, 0, 1) + Vector3(6, 0, 0), [] as Array[Vector3], 0.0, "smg", "officer")
	ok("an officer carries a map", g._carried(s).count("army_map") == 1)
	var b := Bag.make(12, [["army_map", 1]])
	b.pour(g.pack)
	await wait(0.3)
	ok("it is copied and takes no place", g.pack.count("army_map") == 0 and c.patrols.size() == 2 and c.patrols.names.size() == Land.WATCHED, c.patrols)
	ok("it shows the roads they really watch", c.patrols.names == g.watched())
	ok("two places and the next convoy", c.places.size() >= 2 and (g.convoy.known or not g.convoy.active()), [c.places.keys(), g.convoy.known])
	var line: PackedVector2Array = g.ground.roads[c.patrols.names[0]]
	ok("and where it is dangerous", c.danger(Vector3(line[12].x, 0, line[12].y), 0) > 0)
	var clock := g.clock
	g.clock = float(c.patrols.until) + 0.1
	await wait(0.6)
	ok("the army changes its roads, his map forgets them", c.patrols.is_empty())
	g.clock = clock
	calm_down()


func _past() -> void:
	var n := c.past.size()
	g._fall_of("cross", "other")
	ok("a lost place is written down", c.past.size() == n + 1 and c.past[-1].what == "lost" and c.past[-1].z == "cross")
	g.states.cross.own = "army"
	g.front.fall("fuel_town")
	ok("so is what he blew up", c.past[-1].what == "blown")
	var kept := Front.renew({"clock": 200.0, "crowd": [], "chart": c.keep(), "food": 1.0, "water": 1.0})
	ok("the next season keeps the ink and the past", kept.chart.has("ink") and kept.chart.past.size() == c.past.size() and not kept.chart.has("notes"))
	for i in 60:
		c.happened("held", Vector3.ZERO, "west")
	ok("not for ever", c.past.size() == Chart.PAST)


func _cards() -> void:
	calm_down()
	await put(Vector3(-66, 0, 60))
	g.camp = {"at": g.data.on_ground(Vector3(-90, 0, 80)), "yaw": 0.0, "chest": Bag.make(28)}
	g._raise_camp()
	g._parked[0]["seen"] = true
	g.convoy.plan(10.0)
	g.convoy.known = true
	for w: String in Officers.ORDER:
		g.officers.all[w].known = true
		g.officers.all[w].level = 1
		g.chart.find(Officers.HOME[w], true)
	g.stash = {"at": g.data.on_ground(Vector3(-20, 0, 20)), "bag": Bag.make(4), "stash": true, "mine": false}
	g.leave_pile(g.data.on_ground(Vector3(-30, 0, 60)), Bag.make(4, [["bread", 1]]), true)
	g.crowd[4]["thief"] = true
	for z: String in g.ground.zones:
		c.find(z, true)
	c.report("cross")
	c.happened("fell", Vector3(-100, 0, 30))
	c.set_pin(Vector3(-140, 0, 60))
	var q := friend(3, "Amar", h.global_position + Vector3(2, 0, 2))
	q.gun = "rifle"
	var far := g._newcomer(5, Vector3.ZERO)
	far.bond = "ally"
	far.at = g.data.on_ground(Vector3(-200, 0, 85))
	far["errand"] = {"what": "watch", "to": g.data.on_ground(Vector3(-230, 0, 110))}
	far["man"] = null
	g.crowd[5] = far
	await wait(0.4)
	for lang: String in Tr.LANGS:
		Tr.set_lang(lang)
		main._map()
		await wait(0.5)
		var m: MapScreen = main.menu.get_child(0)
		var kinds := {}
		var lone := []
		m.view._find_signs()
		for s: Dictionary in m.view.signs.duplicate():
			m._tapped(s)
			kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
			for l: Label in m._strip.find_children("*", "Label", true, false):
				if l.text == "" or l.text.contains("%s") or l.text.contains("%d") or l.text.begins_with("m_"):
					lone.append([s.kind, l.text])
		m._tapped({"kind": "spot", "at": Vector3(0, 10, 0)})
		m._turn("tasks")
		m._turn("signs")
		ok("every sign has its card (%s)" % lang, lone.is_empty() and kinds.size() >= 15, [kinds, lone])
		main._resume()
		await wait(0.1)
	Tr.set_lang("en")
	q.bond = "calm"
	g.crowd[5].bond = "calm"
	g.crowd[5].erase("errand")
	g.crowd[4].erase("thief")
	g.stash = {}
	calm_down()


func _live() -> void:
	calm_down()
	h.hp = 100.0
	main._map()
	ok("the game waits behind the map", get_tree().paused)
	var m: MapScreen = main.menu.get_child(0)
	m._set_live(true)
	var t := g.clock
	await wait(0.6)
	ok("unless he wants it to go on", not get_tree().paused and g.clock > t and m.live)
	g.hud.remove_meta("bot")
	h.stick = Vector2(1, 0)
	await wait(0.2)
	ok("he stands still over his map", h.stick == Vector2.ZERO)
	g.hud.set_meta("bot", true)
	h.take_hit(4.0, h.global_position + Vector3(3, 0, 0), null)
	h.hp -= 5.0
	await wait(0.2)
	ok("a hit takes it out of his hands", main.menu == null and main._screen == "" and g.hud.visible and not g.glass.reading)
	Quality.set_map_live(false)


func _keep() -> void:
	calm_down()
	c.places["west"] = 9.0
	c.note("west|1", Vector3(-300, 20, -16), "officer")
	c.set_pin(Vector3(40, 0, 40))
	c.warm(Vector3(40, 0, 40), 0.5, 1)
	c.draw_in(Vector3(100, 0, 100), 60.0)
	var part := c.ink_part()
	var before := [c.places.duplicate(), c.past.size(), c.pin]
	g._store(false)
	await begin(Land.read())
	ok("what is on the map is there again", c.places == before[0] and c.past.size() == before[1] and c.pin == before[2] and c.notes.has("west|1") and c.danger(Vector3(40, 0, 40), 1) == 2)
	ok("and the ink to the last square", absf(c.ink_part() - part) < 0.004, [part, c.ink_part()])


func _old() -> void:
	g._store(false)
	var kept := Land.read()
	kept.erase("chart")
	kept.states.west = {"own": "free", "dead": {}, "gift": -9}
	kept.states.east = {"own": "army", "dead": {}, "gift": -9}
	kept.clock = 60.0
	await begin(kept)
	ok("a game from before knows what he freed, and no more", c.knows("west") and not c.knows("east") and c.inked(Vector3(-300, 0, -16)), c.places.keys())


func _story() -> void:
	Keep.drop(Game.SAVE)
	await main.play({"step": 4, "along": true, "at": Vector3(-14, 0, 17), "guns": {"rifle": {"mag": 5, "spare": 18}}, "gun": "rifle", "grenades": 1, "bandages": 1, "hp": 100.0})
	var s: Game = main.game
	await wait(1.0)
	ok("in the valley the whole sheet is known", s.chart.inked(Vector3(60, 0, 9)))
	s._join_hero(s.meziane)
	s.companion = s.meziane
	await wait(0.3)
	var m := s.meziane
	ok("a comrade of the story stays near", s.may_send(m, s.hero.global_position + Vector3(0, 0, 90), "wait") == "m_no_leash" and s.may_send(m, s.hero.global_position + Vector3(9, 0, 5), "watch") == "")
	s.send(m, s.hero.global_position + Vector3(6, 0, 6), "watch")
	ok("and goes where he is sent", m.hold_at != Vector3.INF and s.holding())
	s.order("go")
	ok("the button calls him back", m.hold_at == Vector3.INF and m.errand == "")
	s.chart.set_pin(s.hero.global_position + Vector3(20, 0, 0))
	s._save()
	ok("the mark is saved", Keep.read(Game.SAVE).get("chart", {}).get("pin", Vector3.INF) == s.chart.pin)
	main._map()
	await wait(0.3)
	ok("his map opens there, too", main.menu.get_child(0) is MapScreen)
	main._map_shut()
	Keep.drop(Game.SAVE)

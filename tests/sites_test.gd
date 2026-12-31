extends "res://tests/ruse_test.gd"
## The places worth finding (0.23): the fort and its prisoners, the cave, the mill, the lighthouse, the waterfall, the quarry.
##   godot --headless --fixed-fps 60 res://tests/sites_test.tscn [-- only=fort,mill,cave,light,fall,keep]


func _run() -> void:
	for n: String in ["fort", "mill", "cave", "light", "fall", "keep"]:
		if want(n):
			alone()
			await call("_" + n)


func clear_out() -> void:
	for s in g._spots:
		g.states[s.zone].dead[s.i] = 9999.0
	for m in g.people.duplicate():
		if m is Soldier:
			g._put_away(m)
	g._queue.clear()


func stand(at: Vector3) -> void:
	h.global_position = Vector3(at.x, g.data.height(at.x, at.z) + 0.1, at.z)
	await wait(0.7)
	g._find_action()


func _fort() -> void:
	var men := {}
	for s in g._spots:
		if s.zone == "fort":
			men[s.i] = s
	ok("the fort is manned", men.size() == 11 and g.states.fort.own == "army", men.size())
	ok("a village sends him there", not g.chart.knows("fort"))
	g.sites.rumour()
	await wait(8.0)
	ok("the fort is on his map", g.chart.knows("fort"))
	clear_out()
	await put(Vector3(20, 0, -330))
	await wait(1.0)
	var s: Sites = g.sites
	ok("three sit in the cells", s._men.filter(func(c: Variant) -> bool: return c is Comrade).size() == 3 and s.captives() == 3, s.cells)
	await stand(s.spot("cells", -4.0, 0.8))
	ok("inside the prison", g.land.home.get("name", "") == "cells", g.land.home.get("name"))
	ok("a locked door without key or iron", g.action.get("key", "") == "do_unlock" and s.way() == "", g.action)
	g.pack.add("keys", 1)
	await stand(s.spot("cells", -4.0, 0.8))
	g.action.do.call()
	await wait(2.4)
	ok("the key opens it", s.captives() == 2 and g.team().size() == 1, [s.captives(), g.team().size()])
	var first := g.team()[0] as Stranger
	ok("he has no gun yet, but a trade", first.gun == "" and first.trade in Sites.TRADES, [first.called, first.trade])
	first.bag.add("rifle", 1)
	await wait(1.2)
	ok("he takes the gun out of his pack", first.gun == "rifle" and first.bag.count("rifle") == 0, first.gun)
	await stand(s.spot("cells", 0.0, 0.8))
	ok("the same key turns again", s.way() == "keys" and g.pack.count("keys") == 0)
	g.action.do.call()
	await wait(2.4)
	ok("two are out", s.captives() == 1 and g.team().size() == 2)
	s.key = false
	g.pack.add("crowbar", 1)
	await stand(s.spot("cells", 4.0, 0.8))
	g.action.do.call()
	await wait(4.6)
	ok("the crowbar opens the last", s.captives() == 0 and g.team().size() == 3, s.captives())
	var out := true
	await stand(Vector3(20, 0, -326))
	await wait(9.0)
	for c in g.team():
		out = out and c.global_position.distance_to(h.global_position) < 6.0
	for c in g.team():
		print("LOG where ", (c as Stranger).called, " ", c.global_position, " hold ", c.hold_at, " foe ", c.foe, " path ", c._path.size(), " free ", g.data.is_free(c.global_position), " busy ", c.busy)
	ok("they come out of the cells to him", out, g.team().map(func(c: Comrade) -> float: return snappedf(c.global_position.distance_to(h.global_position), 0.1)))
	g._save()
	var kept := Land.read()
	ok("who they are is kept", kept.crowd.filter(func(q: Dictionary) -> bool: return int(q.id) >= 100 and q.trade != "").size() == 3 and kept.sites.cells.all(func(c: Dictionary) -> bool: return c.is_empty()))
	s.filled = g.clock - Sites.FILL - 1.0
	g.states.fort.dead = {}
	await put(FIELD)
	await wait(1.2)
	ok("later the cells are full again", s.captives() == 3, s.captives())
	for q in g.crowd:
		if int(q.id) >= 100:
			q["done"] = true
			if q.get("man") is Object and is_instance_valid(q.man):
				g._put_away(q.man)
	await wait(1.4)


func _mill() -> void:
	await put(Vector3(-163, 0, 79))
	await wait(1.4)
	ok("the wheel turns and the miller stands there", g.sites._nodes.has("wheel") and g.sites._miller != null)
	await stand(g.sites._miller.global_position + Vector3(0.8, 0, 1.2))
	ok("he can be spoken to", g.action.get("key", "") == "do_talk", g.action)
	var bread := g.pack.count("bread")
	g.action.do.call()
	await wait(2.4)
	ok("bread and news", g.pack.count("bread") == bread + 2 and g.chart.knows("cave"))
	g._find_action()
	ok("once a day", g.action.get("key", "") != "do_talk", g.action.get("key"))


func _cave() -> void:
	await put(Vector3(-430, 0, 38))
	h.stick = Vector2(0, -1)
	for i in 190:
		h.stick = Vector2(0, -1)
		await get_tree().physics_frame
	h.stick = Vector2.ZERO
	await wait(0.4)
	ok("he walks into the cave", g.land.home.get("name", "") == "cave", h.global_position)
	await stand(g.sites.spot("cave", 1.9, -1.8))
	ok("it can be his", g.action.get("key", "") == "do_den", g.action)
	g.action.do.call()
	await wait(2.6)
	await stand(g.sites.den_chest() + Vector3(-0.9, 0, 0.6))
	ok("his chest stands there", g.action.get("key", "") == "do_open" and g.near_box()[1] == g.sites.den.chest, g.action)
	g.sites.den.chest.add("gold", 2)
	g.warm = 40.0
	await wait(2.0)
	ok("the fire warms him", g.warm > 42.0, g.warm)
	g.clock = 23.0
	g.land.set_hour(23.0)
	await stand(g.sites.spot("cave", -1.6, -1.6))
	ok("he can sleep there", g.action.get("key", "") == "do_sleep", g.action)
	g._save()
	ok("waking up there is a choice", "den" in Land.beds(Land.read()) and Bag.back(Land.read().sites.den).count("gold") == 2)
	g.clock = 32.0
	g.land.set_hour(g.clock)


func _light() -> void:
	await put(Vector3(400, 0, 427.5))
	g._find_action()
	ok("the stairs of the lighthouse", g.action.get("key", "") == "do_climb", g.action)
	var before := g.chart.ink_part()
	g.action.do.call()
	await wait(3.0)
	ok("he looks round from the top", g.scout.on and g.scout.top and not h.figure.visible)
	ok("the coast is on his map", g.chart.ink_part() > before + 0.03, [before, g.chart.ink_part()])
	for i in 90:
		h.look_stick = Vector2(-1, -0.4)
		await get_tree().physics_frame
	ok("his eye goes far", g.scout.at.distance_to(h.global_position) > 60.0, g.scout.at.distance_to(h.global_position))
	h.look_stick = Vector2.ZERO
	h.stick = Vector2(0, 1)
	await wait(0.3)
	h.stick = Vector2.ZERO
	await wait(0.6)
	ok("and he climbs down", not g.scout.on and h.figure.visible and h.global_position.distance_to(Vector3(400, h.global_position.y, 428)) < 4.0, h.global_position)
	g.clock = 47.0
	g.land.set_hour(g.clock)
	await wait(1.2)
	ok("its light goes round at night", g.sites._nodes.has("beam"))
	g.clock = 56.0
	g.land.set_hour(g.clock)


func _fall() -> void:
	var f: Array = g.ground.fall
	await put(Vector3(f[0] + 7.0, 0, f[2] + 9.0))
	await wait(1.0)
	ok("the water falls", g.sites._nodes.has("fall") and float(f[1]) - float(f[3]) > 6.0, f)
	ok("it covers his steps", g.sites.hush(h.global_position) < 0.6 and g.sites.hush(FIELD) == 1.0)
	# Through the river to the foot of the fall, on his own feet.
	for i in 420:
		var to := Vector2(f[0] - h.global_position.x, f[2] + 2.6 - h.global_position.z)
		h.stick = to.normalized() if to.length() > 0.4 else Vector2.ZERO
		await get_tree().physics_frame
	h.stick = Vector2.ZERO
	await wait(0.4)
	g._find_action()
	ok("something is behind the water", g.action.get("key", "") == "do_search" and g.action.get("text", "") == Tr.t("s_hollow"), [g.action, h.global_position])
	var r := RandomNumberGenerator.new()
	var charges := 0
	for i in 200:
		r.seed = i
		for q: Array in Loot.roll("blast", 2, r):
			charges += q[1] if q[0] == "charge" else 0
	ok("the shed of the quarry is worth the way", charges > 180, charges / 200.0)


func _keep() -> void:
	g._save()
	await begin(Land.read())
	await wait(1.0)
	ok("what is his stays his", g.sites.den.size() > 0 == Land.read().sites.has("den") and g.sites.cells.size() == 3)

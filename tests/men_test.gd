extends "res://tests/ruse_test.gd"
## His men (0.24): volunteers, trades, and the orders "attack together", "cover me", "hold fire".
##   godot --headless --fixed-fps 60 res://tests/men_test.tscn [-- only=join,trades,orders,keep]


func _run() -> void:
	for n: String in ["join", "trades", "orders", "keep"]:
		if want(n):
			disband()
			alone()
			await put(FIELD)
			alone()
			await call("_" + n)


func disband() -> void:
	for q in g.crowd.duplicate():
		if q.get("man") is Object and is_instance_valid(q.man):
			g._put_away(q.man)
		q["man"] = null
		q.erase("errand")
		if int(q.id) >= 100:
			g.crowd.erase(q)
		elif q.bond == "ally":
			q.bond = "calm"
	g.men._stop()
	g.men.calm = false
	g._heat = 0.0


func friend(trade: String, gun := "rifle", at := Vector3(1.6, 0, 1.6)) -> Stranger:
	return g.men.enlist({"called": "M%d" % g.crowd.size(), "who": "farmer", "trade": trade}, h.global_position + at, true, gun)


func _join() -> void:
	g.front.fame = 0
	g.states.cross = {"own": "free", "dead": {}, "gift": 999}
	g._banner("cross")
	await put(g._flags.cross + Vector3(2, 0, 3))
	await wait(3.0)
	var folk: Array = g._folk.get("cross", [])
	ok("people come out in a free village", folk.size() >= 2, folk.size())
	h.global_position = folk[-1].global_position + Vector3(0.9, 0.1, 0.9)
	await wait(0.4)
	g._find_action()
	ok("one of them would join, a medic in this village", g.action.get("key", "") == "do_recruit" and g.states.cross.vol.trade == "medic", g.action)
	g.action.do.call()
	await wait(0.6)
	ok("he walks with him", g.team().size() == 1 and (g.team()[0] as Stranger).trade == "medic", g.men.list())
	g._find_action()
	ok("the next one only days later", g.action.get("key", "") != "do_recruit" and g.men.volunteer("cross").is_empty(), g.action.get("key"))
	friend("")
	friend("")
	ok("three at first", not g.men.room() and g.men.most() == 3)
	g.front.fame = 3
	ok("a fourth when he is known", g.men.room() and g.men.most() == 4)
	g.front.fame = 9
	ok("and a fifth", g.men.most() == 5)
	friend("scout")
	friend("gunner")
	await wait(4.0)
	var spread := true
	for a in g.team():
		for b in g.team():
			spread = spread and (a == b or a.global_position.distance_to(b.global_position) > 0.5)
	ok("five walk with him, each in his place", g.team().size() == 5 and spread, g.team().map(func(c: Comrade) -> Vector3: return (c.global_position - h.global_position).snapped(Vector3.ONE * 0.1)))


func _trades() -> void:
	g.front.fame = 9
	var m := friend("medic")
	var v := friend("", "rifle", Vector3(-3, 0, 2))
	await wait(0.5)
	v._go_down()
	await wait(8.0)
	ok("the medic lifts up a fallen friend", v.alive and v.bleed < 0.0 and v.hp > 40.0, [v.bleed, v.hp])
	h.hp = 40.0
	h._calm = 0.0
	g.bleeding = true
	g.pack.add("rags", 2)
	var rags := g.men.rags(m)
	await wait(7.0)
	ok("and binds the wounds of the hero", h.hp > 65.0 and not g.bleeding and g.men.rags(m) == rags - 1, [h.hp, g.bleeding, rags, g.men.rags(m)])
	disband()
	alone()
	var s := friend("scout")
	h._yaw = PI
	var far := man(33.0)
	far.beat_look = 0.0
	far._yaw = 0.0
	await wait(2.5)
	ok("the scout marks a soldier far off", g.scout.has(far), far.global_position.distance_to(s.global_position))
	g._put_away(far)
	disband()
	# The same gun in two hands.
	var hits := {}
	for who: String in ["gunner", ""]:
		alone()
		disband()
		seed(5)
		var c := friend(who, "smg", Vector3(0, 0, -1))
		c.quiet = false
		var t := man(17.0)
		t.hp = 5000.0
		t.max_hp = 5000.0
		t.set_physics_process(false)
		t.fixed = true
		c.prey = t
		for i in 300:
			# He never loses heart, and never dies.
			t.fixed = true
			await wait(0.1)
		hits[who] = 5000.0 - t.hp
		g._put_away(t)
	ok("a gunner hits more", hits.gunner > hits[""] * 1.15, hits)
	disband()
	var a := friend("", "")
	a.bag.add("rifle", 1)
	await wait(1.6)
	ok("a man without a gun takes one from his pack", a.gun == "rifle")
	a.bag.add("lmg", 1)
	await wait(1.6)
	ok("the machine gun is not for him", a.gun == "rifle" and a.bag.count("lmg") == 1, a.gun)
	a.trade = "gunner"
	await wait(1.6)
	ok("but for a gunner it is", a.gun == "lmg" and a.bag.count("rifle") == 1, a.gun)


func _orders() -> void:
	g.front.fame = 9
	var all := [friend("gunner"), friend("", "rifle", Vector3(-2, 0, 1)), friend("", "rifle", Vector3(3, 0, 1))]
	h._yaw = PI
	var foes := [man(24.0, "soldier", "rifle", -5.0), man(25.0, "soldier", "rifle", 1.0), man(24.0, "soldier", "rifle", 7.0)]
	for f: Soldier in foes:
		f.beat_look = 0.0
		f._yaw = 0.0
	await wait(0.4)
	g.men.order("o_attack")
	var marks := {}
	for c: Comrade in g.men._marks:
		marks[g.men._marks[c]] = true
	ok("each takes another man", g.men.plan == "attack" and marks.size() >= 2, [g.men.plan, marks.size()])
	await wait(4.0)
	ok("they wait for his shot", g.men.plan == "attack" and all.all(func(c: Stranger) -> bool: return c.in_mag == int(Person.GUNS[c.gun].mag)), g.men.plan)
	ok("and nobody has noticed", foes.all(func(f: Soldier) -> bool: return f.alive and f.mood != Soldier.Mood.FIGHT))
	g.noise(h.global_position, 60.0, h, true)
	await wait(0.2)
	ok("his shot is the sign", g.men.plan == "" and all.all(func(c: Stranger) -> bool: return c.prey != null))
	await wait(28.0)
	if foes.filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.alive).size() > 1:
		for c: Variant in all:
			print("LOG man ", [c.called, c.hp, c.bleed, c.gun, c.in_mag, c.prey, c.foe, c.hold_at, c.global_position - h.global_position] if is_instance_valid(c) else "gone")
		for f: Variant in foes:
			print("LOG foe ", [f.hp, f.alive, f.mood, f.global_position - h.global_position] if is_instance_valid(f) else "gone")
	ok("together they win it", foes.filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.alive).size() <= 1, foes.filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.alive).size())
	alone()
	disband()
	await wait(0.3)
	all = [friend("gunner"), friend("", "rifle", Vector3(-2, 0, 1))]
	for c: Stranger in all:
		c.hp = 900.0
	h.armour = 0.0
	var f := man(20.0)
	f.hp = 4000.0
	f.max_hp = 4000.0
	f.alert(h.global_position, h)
	await wait(0.5)
	g.men.order("o_quiet")
	var mags := all.map(func(c: Stranger) -> int: return c.in_mag)
	await wait(4.0)
	ok("hold fire is hold fire", g.men.calm and all.map(func(c: Stranger) -> int: return c.in_mag) == mags, mags)
	g.men.order("o_cover")
	await wait(1.0)
	ok("covering lifts it", not g.men.calm and g.men.plan == "cover" and all.all(func(c: Stranger) -> bool: return c.hold_at != Vector3.INF))
	var down := 0
	for i in 60:
		await wait(0.1)
		down += 1 if f._duck > 0.0 or f.low else 0
	ok("they keep his head down", down > 40 or down > 18 and f.hp < 4000.0, [down, f.hp])
	h.global_position += Vector3(0, 0, 60)
	await wait(1.2)
	ok("when he is through they come after him", g.men.plan == "" and all.all(func(c: Stranger) -> bool: return c.hold_at == Vector3.INF), g.men.plan)
	g.men.order("o_stay")
	ok("stay", all.all(func(c: Stranger) -> bool: return c.hold_at != Vector3.INF))
	g.men.order("o_follow")
	ok("follow", all.all(func(c: Stranger) -> bool: return c.hold_at == Vector3.INF))


func _keep() -> void:
	g.front.fame = 9
	friend("medic")
	friend("scout")
	await wait(0.5)
	g._save()
	await begin(Land.read())
	await wait(2.0)
	ok("they are still with him", g.team().size() == 2 and g.team().map(func(c: Comrade) -> String: return (c as Stranger).trade).has("medic"), g.men.list())

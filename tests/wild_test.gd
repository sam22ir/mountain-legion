extends "res://tests/boss_test.gd"
## Hunting, fishing and cooking (0.26).
##   godot --headless --fixed-fps 60 res://tests/wild_test.tscn [-- only=comes,creep,hare,covey,boar,bait,fish,cook,meals,save]


func _run() -> void:
	for n: String in ["comes", "creep", "hare", "covey", "boar", "bait", "fish", "cook", "meals", "save"]:
		if want(n):
			quiet_()
			await put(FIELD)
			quiet_()
			h.hp = h.max_hp
			await call("_" + n)


func quiet_() -> void:
	clear_all()
	g.wild.herd.clear()
	for q: Dictionary in g.wild.down:
		if is_instance_valid(q.who):
			q.who.queue_free()
	g.wild.down.clear()
	g.wild.baits.clear()
	g.wild.next = 9000.0
	g.fishing.stop()
	g.kitchen.meal.clear()
	h.low = false


func beast(kind: String, d: float, turn := 0.0) -> Beast:
	g.wild.set_down(kind, h.global_position + Vector3(0, 0, -d).rotated(Vector3.UP, turn))
	while g._queue.size():
		await wait(0.1)
	await wait(0.2)
	return g.wild.herd[0]


func _comes() -> void:
	var seen := {}
	for i in 5:
		quiet_()
		g.wild.next = 0.0
		var t := 0.0
		while g.wild.herd.is_empty() and t < 40.0:
			await wait(0.5)
			t += 0.5
			g.wild.next = minf(g.wild.next, 0.5)
		if g.wild.herd.size():
			seen[g.wild.herd[0].kind] = true
			if i == 0:
				var b: Beast = g.wild.herd[0]
				ok("something feeds not far away, out of the picture", b.global_position.distance_to(h.global_position) > 20.0 and not g.in_view(b.chest(), 0.95), [b.kind, b.global_position.distance_to(h.global_position)])
	ok("not always the same", seen.size() >= 2, seen)
	var all := {}
	g.clock = floorf(g.clock / 24.0) * 24.0 + 20.0
	for i in 60:
		all[g.wild.pick(Vector3(60, 0, -60))] = true
	ok("no birds at night", not all.has("partridge"), all)
	g.clock += 14.0


func _creep() -> void:
	var b := await beast("hare", 11.0)
	for i in 30:
		h.low = true
		await wait(0.1)
	ok("crouched and still: it goes on feeding", b.mood == Beast.Mood.GRAZE and b.fear < 0.1, [b.mood, b.fear])
	h.low = false
	h.stick = Vector2(0, -0.9)
	var t := 0.0
	while b.mood != Beast.Mood.FLEE and t < 6.0 and b.alive:
		await wait(0.1)
		t += 0.1
	h.stick = Vector2.ZERO
	ok("walking up to it: it is off", b.mood == Beast.Mood.FLEE, [b.mood, b.fear, t])
	await wait(1.5)
	ok("and fast", is_instance_valid(b) and b.speed_flat() > 5.0, b.speed_flat())
	var t2 := 0.0
	while g.wild.herd.size() and t2 < 20.0:
		await wait(0.5)
		t2 += 0.5
	ok("soon out of the land", g.wild.herd.is_empty(), t2)


func _hare() -> void:
	var b := await beast("hare", 9.0)
	h.low = true
	await wait(0.3)
	ok("he can take aim at it", h.mark == b, h.mark)
	var s := man(11.0, "soldier", "rifle", 2.0)
	s.beat_look = 0.0
	s._yaw = 0.0
	await wait(0.3)
	ok("but a soldier comes first", h.mark == s or not g.on_screen(s), [h.mark, g.on_screen(s), g.seen(h._tall(), s), s.global_position - h.global_position])
	ok("no soldier minds a hare", s.foe == null)
	g._put_away(s)
	var kills: int = g.stats.kills
	b.take_hit(100.0, h.global_position, h)
	await wait(0.6)
	ok("one shot", not b.alive and g.wild.down.size() == 1 and g.stats.kills == kills and g.bodies.is_empty())
	h.global_position = g.wild.down[0].at + Vector3(0.8, 0.1, 0.4)
	await wait(0.3)
	g._find_action()
	ok("the meat can be taken", g.action.get("key", "") == "do_skin", g.action)
	g.pack.take("meat_raw", 99)
	g.action.do.call()
	await wait(2.6)
	ok("one piece", g.pack.count("meat_raw") == 1 and g.wild.down.is_empty(), g.pack.count("meat_raw"))


func _covey() -> void:
	var b := await beast("partridge", 12.0)
	ok("a covey", g.wild.herd.size() >= 3 and b.flock.size() == g.wild.herd.size(), g.wild.herd.size())
	var all := g.wild.herd.duplicate()
	b.fear = 1.0
	await wait(1.4)
	ok("one goes up, all go up", all.all(func(o: Variant) -> bool: return not is_instance_valid(o) or o.flying), all.map(func(o: Variant) -> Variant: return o.flying if is_instance_valid(o) else "gone"))
	var up := all.filter(func(o: Variant) -> bool: return is_instance_valid(o) and g.people.has(o))
	ok("into the air", up.size() > 0 and up[0].global_position.y > g.data.height(up[0].global_position.x, up[0].global_position.z) + 0.8)
	if up.size():
		up[0].take_hit(60.0, h.global_position, h)
		await wait(0.5)
		ok("and can be shot down", g.wild.down.size() == 1 and absf(g.wild.down[0].who.global_position.y - g.wild.down[0].at.y) < 0.3)


func _boar() -> void:
	var b := await beast("boar", 10.0)
	b.take_hit(100.0, h.global_position, h)
	ok("one round is not enough", b.alive and b.mood == Beast.Mood.CHARGE, [b.hp, b.mood])
	h.armour = 1.0
	var t := 0.0
	while h.hp == h.max_hp and t < 7.0:
		await wait(0.1)
		t += 0.1
	ok("it comes at him", h.hp < h.max_hp and h.alive and t > 0.8, [h.hp, t])
	await wait(0.5)
	ok("and runs on", b.mood == Beast.Mood.FLEE)
	b.take_hit(200.0, h.global_position, h)
	await wait(0.5)
	h.global_position = g.wild.down[0].at + Vector3(0.8, 0.1, 0.4)
	h.busy = 0.0
	await wait(0.3)
	g._find_action()
	g.pack.take("bait", 99)
	if g.action.has("do"):
		g.action.do.call()
	await wait(3.3)
	ok("meat for dogs, not for him", g.pack.count("bait") >= 3 and g.pack.count("meat_raw") <= 1, g.pack.slots)
	h.armour = 0.0
	g.bleeding = false
	h.hp = h.max_hp


func _bait() -> void:
	var s := man(20.0, "soldier", "rifle", 6.0)
	s._yaw = PI * 0.5
	s.beat_look = -PI * 0.5
	var d := g._dog(s)
	d.alert(h.global_position, h)
	g.pack.add("bait", 1)
	h.busy = 0.0
	ok("he lays it down", g.use("bait") and g.wild.baits.size() == 1)
	var at: Vector3 = g.wild.baits[0].at
	var hp := h.hp
	h.global_position += Vector3(0, 0, 7)
	var t := 0.0
	while d.global_position.distance_to(at) > 1.4 and t < 12.0:
		await wait(0.2)
		t += 0.2
	ok("the dog goes to the meat", d.global_position.distance_to(at) < 1.5 and d.mood == Soldier.Mood.POST, [d.global_position.distance_to(at), d.mood])
	await wait(4.0)
	ok("and stays with it", d.global_position.distance_to(at) < 1.5 and g.wild.baits[0].left < 38.0, g.wild.baits[0].left)


func _fish() -> void:
	var f := g.fishing
	var p: Array = g.ground.marks.piers[0]
	await put(Vector3(p[0], 0, 405))
	g.states.town.own = "free"
	quiet_()
	h.global_position = Vector3(p[0], 2.3, 408.3)
	h.busy = 0.0
	g.pack.take("fish_raw", 99)
	await wait(0.5)
	g._find_action()
	ok("at the end of a pier", g.action.get("key", "") == "do_fish", [g.action, h.global_position])
	if not g.action.has("do"):
		return
	g.action.do.call()
	await wait(0.2)
	ok("he sits down to it", f.on and g.glass.fishing())
	f.press(true)
	ok("too early is too early", f.phase == Fishing.REST)
	f.press(false)
	await wait(1.1)
	f.press(true)
	f.press(false)
	ok("he casts again", f.phase == Fishing.WAIT)
	var t := 0.0
	while f.phase == Fishing.WAIT and t < 9.0:
		await wait(0.05)
		t += 0.05
	ok("something bites", f.phase == Fishing.BITE, t)
	await wait(1.2)
	ok("whoever sleeps misses it", f.phase == Fishing.REST)
	# A player who follows the fish with a hand that is not perfect.
	var won := 0
	var lost_ := 0
	var long := 0.0
	for round_ in 14:
		if f._left(0) <= 0 or not f.on:
			break
		f._t = minf(f._t, 0.0)
		if f.phase == Fishing.REST:
			f.press(true)
			f.press(false)
		f._t = minf(f._t, 0.1)
		while f.phase == Fishing.WAIT:
			await wait(0.05)
		f.press(true)
		var late := []
		var had := g.pack.count("fish_raw") + g.piles.size()
		while f.phase == Fishing.REEL:
			await wait(0.1)
			long += 0.1
			# He sees it a quarter of a second late.
			late.append(f.fish)
			f.press(late[maxi(late.size() - 4, 0)] > f.green + f._v * 0.2)
		if g.pack.count("fish_raw") + g.piles.size() > had:
			won += 1
		else:
			lost_ += 1
		f.press(false)
		await wait(0.1)
	ok("a fair game", won >= 4 and long / maxf(won + lost_, 1) < 14.0, {"won": won, "lost": lost_, "seconds": long / maxf(won + lost_, 1)})
	ok("the fish are his", g.pack.count("fish_raw") >= 4, g.pack.count("fish_raw"))
	f.left[0][1] = 0
	f.stop()
	await wait(0.3)
	g._find_action()
	if g.action.has("do"):
		g.action.do.call()
	ok("not without end", not f.on)
	f.left[0] = [-1, 0]
	f.start(0)
	ok("tomorrow again", f.on)
	h.take_hit(5.0, h.global_position + Vector3(0, 0, -5), null)
	h.armour = 1.0
	h.take_hit(5.0, h.global_position + Vector3(0, 0, -5), null)
	await wait(0.2)
	h.armour = 0.0
	ok("a shot ends it", not f.on and h.figure._stay_target == 0.0)
	var n := 0
	for q in f.spots:
		n += 1 if not g.data.wet_at(q.at) and q.to.distance_to(q.at) > 2.0 else 0
	ok("dry places on every bank", n == f.spots.size() and n >= 11, [n, f.spots.size()])
	var q: Dictionary = f.spots[7]
	g.fishing.stop()
	await put(q.at)
	quiet_()
	h.global_position = q.at + Vector3(0, 0.1, 0)
	h.busy = 0.0
	await wait(0.4)
	g._find_action()
	ok("the river has fish too", g.action.get("key", "") == "do_fish", g.action.get("key"))


func _camped() -> void:
	g.camp = {"at": g.data.on_ground(FIELD + Vector3(0, 0, -3)), "yaw": 0.0, "chest": Bag.make(28), "built": [], "guards": []}
	g._raise_camp()
	h.global_position = g._hearth() + Vector3(0.9, 0.1, 0.9)
	h.busy = 0.0
	await wait(0.5)


func _cook() -> void:
	await _camped()
	for w: String in ["meat_raw", "fish_raw", "wood", "can", "flask", "roast", "fish_grilled", "soup"]:
		g.pack.take(w, 99)
	g._find_action()
	ok("nothing to cook: the camp", g.action.get("key", "") == "do_camp", g.action.get("key"))
	g.pack.add("meat_raw", 2)
	g.camp.chest.add("fish_raw", 2)
	g.camp.chest.add("wood", 4)
	g._find_action()
	ok("raw meat: the fire", g.action.get("key", "") == "do_cook", g.action.get("key"))
	g.action.do.call()
	await wait(0.2)
	ok("its window", g.glass.view is CookView)
	ok("raw meat is not eaten", not g.use("meat_raw"))
	g.glass.view.queue_free()
	await wait(0.2)
	g.kitchen.cook(0)
	await wait(3.6)
	ok("roast meat", g.pack.count("roast") == 1 and g.pack.count("meat_raw") == 1 and g.camp.chest.count("wood") == 3, g.pack.slots)
	h.busy = 0.0
	g.kitchen.cook(1)
	await wait(3.6)
	ok("grilled fish", g.pack.count("fish_grilled") == 1 and g.camp.chest.count("fish_raw") == 1)
	h.busy = 0.0
	ok("no soup without a can", not g.kitchen.enough(Kitchen.DISHES[2][1]))
	g.pack.add("can", 1)
	g.pack.add("flask", 1)
	g.kitchen.cook(2)
	await wait(3.6)
	ok("soup, and the flask is left", g.pack.count("soup") == 1 and g.pack.count("flask_empty") >= 1 and g.pack.count("can") == 0, g.pack.slots)
	h.busy = 0.0
	g._strike_camp()
	await wait(0.3)
	g.camp = {}


func _meals() -> void:
	for w: String in ["roast", "fish_grilled", "soup"]:
		g.pack.take(w, 9)
		g.pack.add(w, 1)
	g.food = 20.0
	h.busy = 0.0
	ok("he eats", g.use("roast") and g.food > 75.0 and g.kitchen.has("mend"), g.food)
	h.busy = 0.0
	g.water = 90.0
	h.hp = 50.0
	h._calm = 20.0
	await wait(4.0)
	ok("his wounds close", h.hp > 55.0, h.hp)
	var a := g.food
	await wait(4.0)
	var plain := a - g.food
	h.busy = 0.0
	g.use("fish_grilled")
	a = g.food
	await wait(4.0)
	ok("hungry half as fast", g.food < 99.9 and (a - g.food) < plain * 0.7 or a >= 99.9, [plain, a - g.food])
	disband()
	var c := friend("")
	c.hp = 30.0
	h.busy = 0.0
	g.use("soup")
	ok("soup for everyone", c.hp > 70.0, c.hp)
	g.clock = floorf(g.clock / 24.0) * 24.0 + 24.0
	g.kitchen.meal.warm = g.clock + 5.0
	g.worn.clear()
	g.warm = 60.0
	await wait(6.0)
	ok("warm in the night", g.warm > 60.0, [g.warm, g.land.gloom])
	g.kitchen.meal.clear()
	g.warm = 60.0
	await wait(6.0)
	ok("cold without it", g.warm < 60.0, g.warm)
	g.clock += 10.0
	disband()


func _save() -> void:
	g.kitchen.meal = {"warm": g.clock + 6.0}
	g.fishing.left[1] = [int(g.clock / 24.0), 2]
	g._save()
	await begin(Land.read())
	await wait(1.0)
	ok("meals and fish are kept", g.kitchen.has("warm") and g.fishing._left(1) == 2, [g.kitchen.meal, g.fishing.left])

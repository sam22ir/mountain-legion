extends "res://tests/men_test.gd"
## The officers with a name and the surprises of the road (0.25).
##   godot --headless --fixed-fps 60 res://tests/boss_test.tscn [-- only=posts,hound,eye,wall,flight,search,hurt,trap,truck,store]


func _run() -> void:
	for n: String in ["posts", "hound", "eye", "wall", "flight", "search", "hurt", "trap", "truck", "store"]:
		if want(n):
			clear_all()
			await put(FIELD)
			clear_all()
			h.hp = h.max_hp
			await call("_" + n)


func clear_all() -> void:
	g.officers.hunt = {}
	g.officers.men.clear()
	if g.roadside.now.size():
		g.roadside._clear()
	g.roadside.next = g.clock + 500.0
	g._queue.clear()
	disband()
	alone()
	g.bodies.clear()
	g.piles.clear()
	g._patrol_t = 9000.0
	g._meet_t = 9000.0
	g.bleeding = false
	h.busy = 0.0
	h.stick = Vector2.ZERO
	h.aim_stick = Vector2.ZERO
	for w: String in Officers.ORDER:
		g.officers.all[w] = {"state": "home", "level": 0, "next": 0.0, "known": false, "met": false, "times": 0}


func boss(w: String, d: float) -> Officer:
	var at := h.global_position + Vector3(0, 0, -d)
	return g.officers.make(w, at * Vector3(1, 0, 1), [], PI)


func _posts() -> void:
	for w: String in Officers.ORDER:
		var z: String = Officers.HOME[w]
		var s: Array = g._spots.filter(func(q: Dictionary) -> bool: return q.zone == z and q.i == Officers.spot(z))
		var kinds: Array = Land.POSTS[g.ground.zones[z].kind]
		ok("%s has a post" % w, s.size() == 1 and kinds[Officers.spot(z) % kinds.size()][0] == "officer" and g._manned(s[0]), [z, s.size()])
		s[0].man = false
		g._stand_up(s[0])
		ok("and he is the one who stands there", s[0].man is Officer and s[0].man.habit == w and s[0].man.who == w, s[0].man)
		if w == "hound":
			ok("with a dog", s[0].dog is Dog)
		alone()
	g.told_t = 0.0
	ok("a prisoner names one", g.officers.tell() and g.officers.living().filter(func(w: String) -> bool: return g.officers.all[w].known).size() == 1, g.officers.lines())
	ok("the map knows where", g.officers.at("hound") != Vector3.INF, g.officers.at("hound"))


func _hound() -> void:
	var o := boss("hound", 17.0)
	g._dog(o)
	o.alert(h.global_position, h)
	var whistles := 0
	var was := -1.0
	for i in 420:
		await wait(0.1)
		h.hp = h.max_hp
		if o.whistle > 0.0 and was <= 0.0:
			whistles += 1
		was = o.whistle
	ok("he whistles more than once", whistles >= 2, whistles)
	ok("others come", g.people.filter(func(p: Person) -> bool: return p is Soldier and p.squad == "help").size() > 0 or not g.front.wired())


func _eye() -> void:
	var o := boss("eye", 16.0)
	o.alert(h.global_position, h)
	var first := -1.0
	var shots := []
	var hits := 0
	var mag := o.in_mag
	var t := 0.0
	var places := []
	while t < 45.0 and shots.size() < 5:
		var hp := h.hp
		await wait(0.05)
		t += 0.05
		if o.glint > 0.0 and first < 0.0:
			first = t
		elif o.glint <= 0.0 and o.in_mag == mag:
			first = -1.0
		if o.in_mag < mag:
			shots.append(t - first if first >= 0.0 else 0.0)
			places.append(o.global_position)
			first = -1.0
		mag = o.in_mag
		if h.hp < hp:
			hits += 1
			h.hp = h.max_hp
	ok("he shoots", shots.size() >= 3, [shots.size(), t])
	ok("always after his light has flashed long enough", shots.size() > 0 and shots.min() > 1.0, shots)
	ok("each time from another place", places.size() > 1 and range(1, places.size()).all(func(i: int) -> bool: return places[i].distance_to(places[i - 1]) > 2.5), places.map(func(p: Vector3) -> Vector3: return (p - h.global_position).snapped(Vector3.ONE)))


func _wall() -> void:
	var o := boss("wall", 14.0)
	o.alert(h.global_position, h)
	await wait(1.2)
	var a := o.hp
	o.take_hit(100.0, h.global_position, h)
	var front_ := a - o.hp
	a = o.hp
	o.take_hit(100.0, o.global_position * 2.0 - h.global_position, h)
	ok("his chest is steel, his back is not", front_ < 60.0 and a - o.hp > 95.0, [front_, a - o.hp])
	a = o.hp
	var d := o.global_position.distance_to(h.global_position)
	h.max_hp = 9000.0
	h.hp = 9000.0
	await wait(3.5)
	ok("he walks on", o.global_position.distance_to(h.global_position) < d - 2.0 and not o.low, [d, o.global_position.distance_to(h.global_position)])
	ok("and shoots as he walks", h.hp < 9000.0 or o.in_mag < 55, [h.hp, o.in_mag])
	o.in_mag = 0
	await wait(0.4)
	a = o.hp
	o.take_hit(50.0, h.global_position, h)
	ok("open while he loads", o.reloading > 0.0 and a - o.hp > 45.0, [o.reloading, a - o.hp])
	h.max_hp = 100.0
	h.hp = 100.0


func _flight() -> void:
	var o := boss("hound", 15.0)
	o.alert(h.global_position, h)
	await wait(0.6)
	o.take_hit(o.max_hp * 0.5, h.global_position, h)
	await wait(0.2)
	ok("hurt enough, he runs", o.leaving and g.officers.all.hound.met)
	var fame := g.front.fame
	var t := 0.0
	while t < 60.0 and g.officers.all.hound.state == "home":
		await wait(0.5)
		t += 0.5
	var q: Dictionary = g.officers.all.hound
	ok("and is gone", q.state == "away" and q.level == 1 and q.next > g.clock + 10.0 and not is_instance_valid(g.officers.man("hound")), [t, q])
	o = boss("hound", 12.0)
	ok("next time he is harder", o.max_hp > 240.0, o.max_hp)
	o.take_hit(o.max_hp * 0.7, h.global_position, h)
	ok("he runs again", o.leaving)
	var at := o.global_position
	o.take_hit(900.0, h.global_position, h)
	await wait(0.4)
	ok("unless he is stopped", g.officers.all.hound.state == "dead" and g.front.fame == fame + 2, [g.officers.all.hound, g.front.fame])
	var pile: Array = g.piles.filter(func(p: Dictionary) -> bool: return p.at.distance_to(at) < 4.0)
	ok("what he had is good", pile.size() == 1 and pile[0].bag.count("gold") > 0 and pile[0].bag.count("medkit") > 0, pile[0].bag.slots if pile.size() else "")
	ok("nobody stands there for him", g.officers.at_post("high", 5) == "")
	ok("the list says so", g.officers.lines().any(func(l: Array) -> bool: return l[1] == 1), g.officers.lines())
	# A gun in his back does not make him give up.
	var e := boss("eye", 1.4)
	e._yaw = 0.0
	h._yaw = 0.0
	for i in 20:
		h.aim_stick = Vector2(0, -1)
		await wait(0.1)
	ok("none of them gives up", not e.yielded)
	h.aim_stick = Vector2.ZERO


func _search() -> void:
	g.clock = floorf(g.clock / 24.0) * 24.0 + 34.0
	g.officers.all.eye = {"state": "away", "level": 1, "next": g.clock - 1.0, "known": true, "met": true, "times": 1}
	var t := 0.0
	while g.officers.hunt.is_empty() and t < 20.0:
		await wait(0.25)
		t += 0.25
	ok("he sets out", g.officers.hunt.size() > 0 and g.officers.hunt.who == "eye", t)
	if g.officers.hunt.is_empty():
		return
	while g.officers.hunt.size() and g.officers.hunt.due > 0:
		await wait(0.2)
	var all: Array = g.officers.hunt.men
	ok("with three others", all.size() == 4, all.size())
	var d0: float = all.map(func(s: Soldier) -> float: return s.global_position.distance_to(h.global_position)).min()
	var near := d0
	t = 0.0
	while t < 50.0 and near > 22.0 and g.officers.hunt.size():
		await wait(0.5)
		h.hp = h.max_hp
		t += 0.5
		for s: Variant in all:
			if is_instance_valid(s) and s.alive:
				near = minf(near, s.global_position.distance_to(h.global_position))
	ok("they find him", d0 > 38.0 and near < 26.0, [d0, near, t])
	# He is far away: they give it up.
	clear_all()
	g.officers.all.wall = {"state": "away", "level": 0, "next": g.clock - 1.0, "known": true, "met": true, "times": 1}
	await put(FIELD)
	t = 0.0
	while (g.officers.hunt.is_empty() or g.officers.hunt.due > 0) and t < 20.0:
		await wait(0.25)
		t += 0.25
	h.global_position = g.data.on_ground(FIELD + Vector3(-60, 0, -165)) + Vector3(0, 0.1, 0)
	await wait(3.0)
	ok("whoever goes far away is left alone", g.officers.hunt.is_empty() and g.officers.all.wall.state == "away" and g.officers.all.wall.next > g.clock + 5.0, g.officers.all.wall)
	ok("none of them is left behind", g.people.filter(func(p: Person) -> bool: return p is Soldier and p.squad == "hunters").is_empty(), g.people.filter(func(p: Person) -> bool: return p is Soldier).map(func(p: Soldier) -> Array: return [p.squad, p.who, p.mood, p.alive, p.global_position.distance_to(h.global_position)]))


func _on_road() -> void:
	# Somewhere on a road, well away from every place.
	for r: String in g.ground.roads:
		var line: PackedVector2Array = g.ground.roads[r]
		for i in range(10, line.size() - 10, 5):
			var p := Vector3(line[i].x, 0, line[i].y)
			if g.roadside._lonely(p) and not g.data.wet_at(p):
				await put(p)
				clear_all()
				return


func _placed(kind: String) -> void:
	await _on_road()
	var rs := g.roadside
	rs.count = Roadside.DECK.find(kind)
	rs.next = g.clock - 1.0
	g.clock = floorf(g.clock / 24.0) * 24.0 + 10.0
	rs.next = 0.0
	var t := 0.0
	while rs.now.is_empty() and t < 12.0:
		await wait(0.25)
		t += 0.25
	if rs.now.is_empty():
		var n := [0, 0, 0, 0, 0]
		for r: String in g.ground.roads:
			for q: Vector2 in g.ground.roads[r]:
				var p := Vector3(q.x, 0, q.y)
				var d := p.distance_to(h.global_position * Vector3(1, 0, 1))
				if d > 60 and d < 86:
					n[0] += 1
					n[1] += 1 if rs._lonely(p) else 0
					n[2] += 1 if rs._open(p) else 0
					n[3] += 1 if not g.data.wet_at(p) else 0
					n[4] = maxf(n[4], absf(g.data.height(p.x, p.z) - g.data.ground(p.x, p.z)))
		print("LOG places ", n, " may ", rs._may(), " next ", rs.next - g.clock, " heat ", g._heat, g.war, g.officers.hunt.size(), g.convoy.phase)
	ok("something waits by the road: " + kind, rs.now.size() > 0 and rs.now.kind == kind and rs.now.at.distance_to(h.global_position) > 50.0 and rs._lonely(rs.now.at), rs.now.get("at"))
	await wait(1.5)


func _hurt() -> void:
	var seen := {}
	for n in 3:
		await _placed("hurt")
		var rs := g.roadside
		if rs.now.is_empty():
			return
		rs.count = 1 + n * 2
		ok("there is blood under him", rs._blood.size() >= 5)
		g.pack.add("rags", 1)
		var at: Vector3 = rs.now.at
		h.global_position = g.data.on_ground(at + Vector3(-sin(rs.now.yaw), 0, -cos(rs.now.yaw)) * 1.8) + Vector3(0, 0.1, 0)
		await wait(1.0)
		g._find_action()
		ok("he can be bound", g.action.get("key", "") == "do_bind", g.action)
		if not g.action.has("do"):
			continue
		var was := [g.team().size(), g.piles.size(), g.stash.size() + g.spies.size() + g.officers.living().filter(func(w: String) -> bool: return g.officers.all[w].known).size()]
		g.action.do.call()
		await wait(6.0)
		var now_ := [g.team().size(), g.piles.size(), g.stash.size() + g.spies.size() + g.officers.living().filter(func(w: String) -> bool: return g.officers.all[w].known).size()]
		for i in 3:
			if now_[i] > was[i]:
				seen[i] = true
		ok("he is thankful", now_ != was, [was, now_])
	ok("three kinds of thanks", seen.size() >= 2, seen)


func _trap() -> void:
	await _placed("trap")
	var rs := g.roadside
	if rs.now.is_empty():
		return
	await wait(1.0)
	ok("three men lie in wait", rs.now.band.size() == 3 and rs.now.band.all(func(s: Stranger) -> bool: return s.has_meta("hidden") and s.bond != "foe"), rs.now.band.size())
	ok("and there is no blood", rs._blood.is_empty())
	var to: Vector3 = Vector3(-sin(rs.now.yaw), 0, -cos(rs.now.yaw))
	var at: Vector3 = rs.now.at
	h.global_position = g.data.on_ground(at + to * 12.0) + Vector3(0, 0.1, 0)
	await wait(4.0)
	ok("they wait until he is close", rs.now.state == "" and h.hp == h.max_hp, [rs.now.state, h.hp, rs.now.who.global_position.distance_to(h.global_position), rs.now.band.map(func(o: Stranger) -> float: return o.hp)])
	var s := friend("scout", "rifle", Vector3(1.5, 0, 0.5))
	await wait(1.2)
	ok("a scout sees it", rs.now.has("warned") and rs.now.band.all(func(o: Stranger) -> bool: return o.has_meta("found")), s.words)
	disband()
	h.global_position = g.data.on_ground(at + to * 3.6) + Vector3(0, 0.1, 0)
	await wait(1.2)
	ok("close to him it springs", rs.now.state == "sprung" and rs.now.band.all(func(o: Variant) -> bool: return not is_instance_valid(o) or o.bond == "foe"), rs.now.state)
	h.max_hp = 5000.0
	h.hp = 5000.0
	await wait(8.0)
	ok("and they shoot", h.hp < 5000.0, h.hp)
	h.max_hp = 100.0
	h.hp = 100.0
	# Whoever looks twice turns it round.
	clear_all()
	await _placed("trap")
	if rs.now.is_empty():
		return
	at = rs.now.at
	to = Vector3(-sin(rs.now.yaw), 0, -cos(rs.now.yaw))
	h.global_position = g.data.on_ground(at + to * 9.0) + Vector3(0, 0.1, 0)
	await wait(0.6)
	var liar: Stranger = rs.now.who
	h.aiming = true
	h.target = liar
	liar.hear_words("p_hands")
	# In the game the word takes a moment to reach him; here the aim must still be there.
	ok("hands up: he gives in", liar.bond == "beaten", liar.bond)
	await wait(2.4)
	ok("the others come out late", rs.now.state == "sprung" and rs.now.band.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.bond == "foe").size() == 3)


func _truck() -> void:
	await _placed("truck")
	var rs := g.roadside
	if rs.now.is_empty():
		return
	var at: Vector3 = rs.now.at
	h.global_position = g.data.on_ground(at + Vector3(0, 0, 9)) + Vector3(0, 0.1, 0)
	await wait(2.5)
	var r: Array = g.rides.filter(func(q: Ride) -> bool: return q.broken)
	ok("a broken truck", r.size() == 1 and is_instance_valid(r[0]._smoke), r.size())
	if r.is_empty():
		return
	ok("three soldiers round it", rs.now.band.size() == 3)
	alone()
	h.hp = h.max_hp
	var t: Ride = r[0]
	h.global_position = t._beside(0) + Vector3(0, 0.1, 0)
	await wait(0.4)
	g._find_action()
	ok("it must be mended", g.action.get("key", "") == "do_repair", g.action)
	g.pack.take("scrap", 99)
	g.action.do.call()
	await wait(0.3)
	ok("not with empty hands", t.broken)
	g.pack.add("scrap", 3)
	g._find_action()
	g.action.do.call()
	await wait(4.6)
	ok("mended", not t.broken and g.pack.count("scrap") == 0)
	h.busy = 0.0
	g._find_action()
	g.action.do.call()
	await wait(0.2)
	var from := t.global_position
	h.stick = Vector2(-sin(t.yaw), -cos(t.yaw))
	await wait(3.0)
	ok("and it drives", g.riding == t and t.global_position.distance_to(from) > 4.0, t.global_position.distance_to(from))
	h.stick = Vector2.ZERO
	await wait(2.0)
	g._get_off()


func _store() -> void:
	g.officers.all.wall = {"state": "away", "level": 2, "next": g.clock + 9.0, "known": true, "met": true, "times": 2}
	g.officers.all.eye.state = "dead"
	g.roadside.count = 4
	g.roadside.wiser = true
	g._save()
	await begin(Land.read())
	await wait(1.0)
	ok("everything is kept", g.officers.all.wall.level == 2 and g.officers.all.eye.state == "dead" and g.officers.all.hound.state == "home" and g.roadside.count == 4 and g.roadside.wiser, g.officers.all)
	# A save from before: Bahra is free, nobody with a name was there.
	var old := Land.read()
	old.erase("officers")
	old.erase("roadside")
	old.states.town = {"own": "free", "dead": {}, "gift": -9}
	await begin(old)
	await wait(1.0)
	ok("an older save: he comes for the one who took his town", g.officers.all.wall.state == "away" and g.officers.all.hound.state == "home", g.officers.all.wall)

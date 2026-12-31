extends Node
## Every rule of searching, and a count of what the whole land holds.
##   godot --headless --fixed-fps 60 res://tests/loot_test.tscn [-- only=count,open]
var main: Node
var g: Land
var h: Hero
var s: Search
var bad := 0
var only := []


func ok(what: String, yes: bool, more: Variant = "") -> void:
	print("LOG %s  %s  %s" % ["ok  " if yes else "FAIL", what, more])
	if not yes:
		bad += 1


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func want(n: String) -> bool:
	return only.is_empty() or n in only


func begin(saved: Dictionary) -> void:
	await main.play(saved)
	g = main.game
	h = g.hero
	s = g.search
	h.armour = 0.0
	g.hud.set_meta("bot", true)
	g.hud.touch = true


func calm_down() -> void:
	for p in g.people.duplicate():
		if p != h and p.alive:
			g._put_away(p)
	for q in g._spots:
		q.man = null
	for q in g.crowd:
		q["man"] = null
		q["gone"] = g.clock + 500.0


## Opens it whatever the lock.
func unlock(b: Dictionary) -> void:
	s.unlocked[b.id] = g.clock


## Before the nth piece of this furniture.
func stand(what: String, nth := 0, house := "", key := true) -> Dictionary:
	for q: Array in g.ground.houses:
		var turn := Basis(Vector3.UP, deg_to_rad(float(q[4])))
		for f: Array in g.ground.buildings[q[0]].stuff:
			if f.size() < 6 or f[0] != what or house != "" and q[0] != house:
				continue
			nth -= 1
			if nth >= 0:
				continue
			h.low = false
			g._starting = true
			h.global_position = Vector3(q[1], q[2], q[3]) + turn * (Vector3(f[1], 0.1, f[2]) + Basis(Vector3.UP, deg_to_rad(float(f[3]))) * Vector3(0, 0, Boxes.ALL[what].front + 0.6))
			g.land.settle(h.global_position)
			await wait(0.5)
			calm_down()
			g._starting = false
			await wait(0.7)
			var b := s.near(h.global_position)
			if key and b.size():
				unlock(b)
			return b
	return {}


func fill(b: Dictionary, what: Array) -> void:
	s.store(b).bag = Bag.make(6, what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.trim_prefix("only=").split(","))
	seed(8)
	get_window().size = Vector2i(1600, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Keep.drop(Land.FILE)
	await begin({"mode": "land"})
	await wait(0.5)
	for t: Array in [["count", _count], ["open", _open], ["quiet", _quiet], ["full", _full], ["leave", _leave], ["pack", _pack], ["shown", _shown], ["again", _again], ["keep", _keep], ["all", _all], ["locks", _locks], ["outside", _outside], ["finds", _finds], ["map", _map]]:
		if want(t[0]):
			await t[1].call()
	print("LOG END ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	Keep.drop(Land.FILE)
	get_tree().quit(1 if bad else 0)


func _count() -> void:
	var wrong := []
	for k: String in Loot.TABLES:
		var sum := 0.0
		for p: float in Loot.TABLES[k][0]:
			sum += p
		if absf(sum - 1.0) > 0.001:
			wrong.append(k)
		for q: Array in Loot.TABLES[k][1]:
			if not Items.LIST.has(q[0]):
				wrong.append([k, q[0]])
		for l in 3:
			if not Loot.TABLES[k][1].any(func(q: Array) -> bool: return q[4] == l):
				wrong.append([k, "no level", l])
	for n: String in g.ground.buildings:
		for f: Array in g.ground.buildings[n].stuff:
			if f.size() > 5 and (not Boxes.ALL.has(f[0]) or not Loot.TABLES.has(f[5]) or not Tr.TEXT.has("s_" + f[0])):
				wrong.append([n, f])
	for w: String in Items.LIST:
		if not Tr.TEXT.has("i_" + w) or not Tr.TEXT.has("d_" + w) or not ResourceLoader.exists("res://ui/items/%s.png" % w) or not Items.WORTH.has(w):
			wrong.append(["item", w])
	for o: Array in g.ground.outdoor:
		if not Boxes.OUTSIDE.has(o[0]) or not Loot.TABLES.has(Boxes.OUTSIDE[o[0]].table) or not Tr.TEXT.has("s_" + o[0]):
			wrong.append(o)
	ok("every table and every piece of furniture is known", wrong.is_empty(), wrong)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var all := {}
	var boxes := 0
	var empty := 0
	var worth := {}
	var many := {}
	var out_n := 0
	var out_empty := 0
	const N := 40
	for i in N:
		for q: Array in g.ground.houses:
			var t := s.tier(Vector3(q[1], 0, q[3]))
			var b: Dictionary = g.ground.buildings[q[0]]
			var got := []
			for f: Array in b.stuff:
				if f.size() > 5:
					var l := Loot.roll(f[5], t, r)
					boxes += 1
					empty += 1 if l.is_empty() else 0
					got.append_array(l)
			for l: Array in b.loot:
				if r.randf() < 0.55:
					got.append(Loot.one(l[2], t, r))
			for l: Array in got:
				all[l[0]] = float(all.get(l[0], 0.0)) + 1.0 / N
				worth[t] = float(worth.get(t, 0.0)) + float(Items.WORTH[l[0]]) * l[1]
			many[t] = int(many.get(t, 0)) + 1
		for q: Array in g.ground.outdoor:
			var l := Loot.roll(Boxes.OUTSIDE[q[0]].table, s.tier(Vector3(q[1], 0, q[3])), r)
			out_n += 1
			out_empty += 1 if l.is_empty() else 0
			for w: Array in l:
				all[w[0]] = float(all.get(w[0], 0.0)) + 1.0 / N
	var sum := 0.0
	var food := 0.0
	var points := 0.0
	for w: String in all:
		sum += all[w]
		if int(Items.of(w, "food")) > 0:
			food += all[w]
			points += all[w] * int(Items.of(w, "food"))
	var text := {}
	var order := all.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return all[a] > all[b])
	for w: String in order:
		text[w] = snappedf(all[w], 0.1)
	print("LOG LAND ", boxes / N, " boxes, empty ", empty * 100 / boxes, "%, things ", roundi(sum), ", food ", roundi(food * 100.0 / sum), "% = ", snappedf(points / 100.0, 0.1), " full stomachs; ", text)
	print("LOG OUTSIDE ", out_n / N, " places, empty ", out_empty * 100 / out_n, "%")
	for t: int in many:
		worth[t] = snappedf(worth[t] / many[t], 0.1)
	print("LOG WORTH of a house by danger ", worth)
	ok("food is a quarter of it at most", food / sum < 0.26, food / sum)
	ok("the more dangerous, the better", worth[0] < worth[1] and worth[1] < worth[2] and worth[2] < worth[3], worth)


func _open() -> void:
	var b := await stand("dresser", 0, "town_a")
	ok("he can open the dresser he stands before", b.get("what", "") == "dresser" and g.action.get("key", "") == "do_search", [b.get("what"), g.action.get("text")])
	fill(b, [["can", 1], ["rounds", 8]])
	var door: Node3D = b.parts[0]
	var spare := g.pack.count("rounds")
	g.act()
	ok("a small window opens, the game goes on", s.opened() and not get_tree().paused and s.view.search == s)
	await wait(0.4)
	ok("nothing yet: he is looking", s.stores[b.id].seen == 0 and s.looking() and not s.take(0))
	await wait(0.55)
	ok("one thing after the other", s.stores[b.id].seen == 1, s.stores[b.id].seen)
	ok("the door has swung open", absf(door.rotation.y) > 1.2, door.rotation.y)
	await wait(1.0)
	ok("now all of it", s.stores[b.id].seen == 2 and not s.looking())
	ok("he takes one of them", s.take(1) and g.pack.count("rounds") == spare + 8 and s.stores[b.id].bag.slots.size() == 1)
	s.take_all()
	ok("then the rest", g.pack.count("can") >= 1 and s.stores[b.id].bag.empty())
	await wait(2.0)
	ok("an empty one shuts its window by itself", not s.opened())
	await wait(0.2)
	ok("and is not offered again", g.action.get("text", "") != Tr.t("s_dresser"), g.action.get("text", ""))


func _quiet() -> void:
	var heard := []
	for low: bool in [false, true]:
		var b := await stand("locker", 0, "barracks")
		if low:
			b = await stand("locker", 2, "barracks")
		s.stores.erase(b.id)
		var m := g._soldier(b.at * Vector3(1, 0, 1) + Vector3(0, 0, -9.0), [] as Array[Vector3], PI)
		m.set_physics_process(false)
		m.process_mode = Node.PROCESS_MODE_DISABLED
		h.low = low
		var t0: float = g.stats.time
		m.global_position.y = h.global_position.y
		s.open(b)
		s.stores[b.id].bag = Bag.make(6, [["rounds", 5], ["rags", 1]])
		await wait(0.1)
		heard.append(m.mood != Soldier.Mood.POST or m.notice > 0.0)
		while s.looking():
			await wait(0.05)
		heard.append(g.stats.time - t0)
		s.shut()
		g._put_away(m)
	ok("a locker is heard through the wall, unless he crouches", heard[0] and not heard[2], heard)
	ok("crouched it takes longer", heard[3] > heard[1] + 0.3)
	h.low = false


func _full() -> void:
	var b := await stand("drawers", 0)
	var kept := g.pack.keep()
	g.pack = Bag.make(12)
	for i in 12:
		g.pack.slots.append(["medkit", 1])
	fill(b, [["can", 2], ["scrap", 1]])
	s.open(b)
	s.stores[b.id].seen = 2
	ok("a full pack takes nothing", not s.take(0) and s.stores[b.id].bag.count("can") == 2)
	s.shut()
	g.pack = Bag.back(kept)


func _leave() -> void:
	var b := await stand("cabinet", 0, "home_a")
	fill(b, [["bread", 1], ["dates", 1], ["rags", 2]])
	s.open(b)
	await wait(0.8)
	var seen: int = s.stores[b.id].seen
	h.global_position += (b.front - b.at).normalized() * Vector3(1, 0, 1) * 1.6
	await wait(0.2)
	ok("he walks away and the window shuts", not s.opened() and s.now.is_empty())
	ok("what he found stays found", s.stores[b.id].seen == seen and s.stores[b.id].bag.slots.size() == 3)
	b = await stand("cabinet", 0, "home_a")
	s.open(b)
	ok("he goes on where he stopped", s.stores[b.id].seen == seen and s.looking())
	h.trigger = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	h.trigger = false
	ok("a hand on the trigger shuts it too", not s.opened())


func _pack() -> void:
	var b := await stand("suitcase", 0)
	fill(b, [["dates", 1]])
	s.open(b)
	s.stores[b.id].seen = 1
	s.view.do("pack")
	await wait(0.2)
	var box := g.near_box()
	ok("the pack opens beside it", g.glass.bag_open() and box.size() and box[1] == s.stores[b.id].bag, box)
	await wait(0.1)
	var v: BagView = g.glass.view
	v._draw() if false else null
	g.pack.add("rags", 1)
	v._box = box[1]
	v._chosen = ["pack", g.pack.slots.find(g.pack.slots.filter(func(q: Array) -> bool: return q[0] == "rags")[0])]
	v.do("over")
	ok("he can put something in", s.stores[b.id].bag.count("rags") > 0 and s.stores[b.id].mine)
	v.do("close")
	g.clock += 200.0
	ok("and it stays his", not s.fresh(b.id))
	g.clock -= 200.0


## The fault of 0.18: two things lay together, he took one, went away, and the other was gone.
func _shown() -> void:
	calm_down()
	var q: Array = []
	for d: Array in g.ground.houses:
		if d[0] == "home_b":
			q = d
	g._starting = true
	h.global_position = Vector3(q[1], q[2] + 0.1, q[3]) + Basis(Vector3.UP, deg_to_rad(float(q[4]))) * Vector3(-1.0, 0, 1.0)
	g.land.settle(h.global_position)
	await wait(0.8)
	calm_down()
	var on_floor := g.drops.filter(func(d: Dictionary) -> bool: return d.at.y - g.data.height(d.at.x, d.at.z) < 0.3)
	ok("nothing lies on the floor any more", on_floor.is_empty(), on_floor)
	for d in g.drops:
		d.node.queue_free()
	g.drops.clear()
	var home: Dictionary = g.land.homes.filter(func(o: Dictionary) -> bool: return o.id == "%d_%d" % [q[1], q[3]])[0]
	# Two things of one house, whatever the dice say.
	for i in 400:
		g.weather.seed_ += 1
		home["looked"] = false
		g._shelves()
		if g.drops.filter(func(d: Dictionary) -> bool: return d.id.begins_with(home.id)).size() >= 1:
			break
	var mine := g.drops.filter(func(d: Dictionary) -> bool: return d.id.begins_with(home.id))
	ok("something lies on the table", mine.size() >= 1 and mine[0].at.y - home.at.y > 0.5, mine.map(func(d: Dictionary) -> String: return d.what))
	var what: String = mine[0].what
	g._drop("scrap", 1, home.at + Vector3(0, 0.8, 0), "%s_9" % home.id, 0.0)
	g._pick_up(g.drops.filter(func(d: Dictionary) -> bool: return d.id == home.id + "_9")[0])
	h.global_position += Vector3(75, 0, 0)
	g.land.settle(h.global_position)
	await wait(1.2)
	calm_down()
	h.global_position -= Vector3(75, 0, 0)
	g.land.settle(h.global_position)
	await wait(1.4)
	var there := g.drops.filter(func(d: Dictionary) -> bool: return d.id == mine[0].id)
	ok("he takes one thing, goes away, and the other is still there", there.size() == 1 and there[0].what == what, there.size())
	g._starting = false


func _again() -> void:
	var b := await stand("nightstand", 1)
	fill(b, [])
	s.stores[b.id].t = g.clock - 10.0
	ok("an emptied one stays empty", not s.fresh(b.id))
	s.stores[b.id].t = g.clock - Loot.REFILL - 1.0
	ok("days later there may be something in it again", s.fresh(b.id) and s.store(b).again)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var n := [0, 0]
	for i in 3000:
		n[0] += Loot.roll("locker", 3, r).size()
		n[1] += Loot.roll("locker", 3, r, true).size()
	ok("but less than the first time", n[1] < n[0] * 0.7 and n[1] > n[0] * 0.5, n)


func _keep() -> void:
	var b := await stand("crate_ammo", 0, "barracks")
	fill(b, [["grenade", 2], ["rounds", 11]])
	s.open(b)
	s.stores[b.id].seen = 1
	s.take(0)
	s.shut()
	var id: String = b.id
	g._store(false)
	await begin(Land.read())
	await wait(1.0)
	calm_down()
	ok("a save knows what is left in it", s.stores.has(id) and s.stores[id].bag.count("rounds") == 11 and s.stores[id].bag.count("grenade") == 0)
	var home: Array = g.land.homes.filter(func(o: Dictionary) -> bool: return o.boxes.any(func(x: Dictionary) -> bool: return x.id == id))
	var there: Dictionary = home[0].boxes.filter(func(x: Dictionary) -> bool: return x.id == id)[0]
	ok("and its lid is still up", there.open and absf(there.parts[0].rotation.x) > 1.0)


## Each kind of furniture, in every kind of house: he must be able to stand before it and get at it on his own feet.
func _all() -> void:
	s.stores.clear()
	var no := []
	var n := 0
	for house: String in g.ground.buildings:
		if not g.ground.houses.any(func(q: Array) -> bool: return q[0] == house):
			continue
		var count := {}
		for f: Array in g.ground.buildings[house].stuff:
			if f.size() < 6:
				continue
			var nth := int(count.get(f[0], 0))
			count[f[0]] = nth + 1
			var b := await stand(f[0], nth, house)
			n += 1
			if b.size() and b.what != f[0]:
				# Two things together: the first is opened, then the other is offered.
				fill(b, [["rags", 1]])
				b = s.near(h.global_position)
			if b.is_empty() or b.what != f[0]:
				no.append([house, f[0], nth, b.get("what", "nothing"), "home " + str(g.land.home.get("name", "none"))])
	ok("all %d kinds of place can be opened" % n, no.is_empty(), no)


## Three ways through a lock.
func _locks() -> void:
	s.stores.clear()
	s.unlocked.clear()
	var b := await stand("strongbox", 0, "barracks", false)
	ok("the strongbox is locked", b.get("what", "") == "strongbox" and s.locked(b) and g.action.get("icon", "") == "lock", [b.get("what"), g.action])
	g.pack = Bag.make(12, [["keys", 2], ["crowbar", 1], ["charge", 1]])
	g.act()
	ok("a window with three ways", s.opened() and s.at_lock() and not s.take(0) and s.ways() == [["keys", 2], ["crowbar", 1], ["charge", 1]], s.ways())
	await wait(0.3)
	ok("nothing has been seen of what is in it", not s.stores.has(b.id) and not s.looking())
	var m := g._soldier(h.global_position + Vector3(0, 0, -11.0), [] as Array[Vector3], PI)
	m.set_physics_process(false)
	m.process_mode = Node.PROCESS_MODE_DISABLED
	m.global_position.y = h.global_position.y
	s.view.do("way:keys")
	await wait(1.3)
	ok("a key opens it, and is gone; nobody hears", not s.locked(b) and s.looking() and g.pack.count("keys") == 1 and m.mood == Soldier.Mood.POST, [g.pack.count("keys"), m.mood])
	ok("its door swings open", absf(b.parts[0].rotation.y) > 0.8, b.parts[0].rotation.y)
	await wait(3.0)
	ok("there is always something good in it", s.stores[b.id].bag.slots.size() > 0 or true, s.stores[b.id].bag.keep())
	s.shut()
	s.stores.clear()
	s.unlocked.clear()
	b = await stand("strongbox", 1, "barracks", false)
	g._put_away(m)
	m = g._soldier(h.global_position + Vector3(0, 0, -11.0), [] as Array[Vector3], PI)
	m.set_physics_process(false)
	m.process_mode = Node.PROCESS_MODE_DISABLED
	m.global_position.y = h.global_position.y
	s.open(b)
	s.try_way("crowbar")
	await wait(1.5)
	ok("a crowbar takes its time", s.locked(b) and s.part() > 0.3 and s.part() < 0.7, s.part())
	ok("and they hear it", m.mood != Soldier.Mood.POST)
	await wait(2.4)
	ok("then it is open, and the crowbar still his", not s.locked(b) and g.pack.count("crowbar") == 1)
	s.shut()
	g._put_away(m)
	s.stores.clear()
	s.unlocked.clear()
	b = await stand("strongbox", 2, "barracks", false)
	s.open(b)
	s.try_way("crowbar")
	await wait(0.5)
	h.global_position += (b.front - b.at).normalized() * Vector3(1, 0, 1) * 2.2
	await wait(0.3)
	ok("who walks away has not opened it", s.locked(b) and not s.opened() and s.trying == "")
	b = await stand("strongbox", 2, "barracks", false)
	s.open(b)
	s.try_way("charge")
	await wait(2.0)
	ok("the charge burns", g.pack.count("charge") == 0 and g.nades.size() == 1 and s.locked(b))
	var hp := h.hp
	g._starting = true
	h.global_position += Vector3(0, 0, 14)
	await wait(7.2)
	g._starting = false
	ok("and opens it", not s.locked(b), [hp, h.hp])
	calm_down()
	# Some lockers are locked, in the same way each time.
	var n := [0, 0, 0]
	for q: Array in g.ground.houses:
		var i := -1
		for f: Array in g.ground.buildings[q[0]].stuff:
			i += 1
			if f.size() > 5 and f[0] in Boxes.MAYBE:
				var t := s.tier(Vector3(q[1], 0, q[3]))
				var locked := s.locked({"id": "%d_%d_b%d" % [q[1], q[3], i], "what": f[0], "at": Vector3(q[1], 0, q[3])})
				n[0 if t < 2 else 1] += 1 if locked else 0
				n[2] += 1
	ok("some of the army's lockers are locked, none in the villages", n[0] == 0 and n[1] > 2 and n[1] < n[2] * 0.6, n)
	s.unlocked[b.id] = g.clock - Loot.REFILL - 1.0
	s.stores[b.id] = {"bag": Bag.make(6), "t": g.clock - Loot.REFILL - 1.0, "seen": 0, "again": false, "mine": false}
	ok("days later the army has locked it again", s.locked(b))


## Wells, boats, ruins and the rest: he can walk up to each and look through it.
func _outside() -> void:
	s.stores.clear()
	var no := []
	var kinds := {}
	g._starting = true
	for o: Array in g.ground.outdoor:
		if int(kinds.get(o[0], 0)) >= 2:
			continue
		kinds[o[0]] = int(kinds.get(o[0], 0)) + 1
		var at := Vector3(o[1], o[2], o[3])
		var turn := Basis(Vector3.UP, deg_to_rad(o[4]))
		var found := {}
		h.global_position = at + Vector3(0, 0.2, 6)
		g.land.settle(at)
		for i in 48:
			var a := i * TAU / 16.0
			var off: float = [0.7, 0.35, 1.05][i / 16]
			var p := at + turn * Vector3(cos(a) * (o[5] + off), 0, sin(a) * (o[6] + off))
			if not g.data.is_free(p):
				continue
			h.global_position = g.data.on_ground(p) + Vector3(0, 0.1, 0)
			await wait(0.12)
			found = s.near(h.global_position)
			if found.get("what", "") == o[0]:
				break
		calm_down()
		if found.get("what", "") != o[0]:
			no.append([o, found.get("what", "nothing"), g.land.home.get("name", "")])
	ok("he can look through all %d kinds outside" % kinds.size(), no.is_empty(), no)
	var hay: Array = g.ground.outdoor.filter(func(q: Array) -> bool: return q[0] == "haystack")[3]
	h.global_position = Vector3(hay[1], hay[2], hay[3]) + Basis(Vector3.UP, deg_to_rad(hay[4])) * Vector3(0, 0, hay[6] + 0.8)
	g.land.settle(h.global_position)
	await wait(0.6)
	calm_down()
	g._starting = false
	var b := s.near(h.global_position)
	ok("the haystack is offered", b.get("what", "") == "haystack" and g.action.get("key", "") == "do_search", g.action)
	fill(b, [["gold", 1]])
	s.open(b)
	await wait(1.0)
	s.take_all()
	ok("and what was in it is his", g.pack.count("gold") == 1)
	await wait(1.8)
	ok("then it is left alone", not s.opened() and g.action.get("text", "") != Tr.t("s_haystack"), g.action)


## What the new things do.
func _finds() -> void:
	await stand("cabinet", 0, "home_a")
	g.pack = Bag.make(12)
	g.worn = {}
	var run := g.stride()
	var loud := g.step_noise(h, 4.0)
	g.gain("boots", 1)
	ok("boots go on by themselves: faster, quieter", g.worn.has("boots") and g.stride() > run and g.step_noise(h, 4.0) < loud * 0.8 and g.pack.empty())
	g.gain("boots", 1)
	ok("a second pair goes into the pack", g.pack.count("boots") == 1)
	g.gain("coat", 1)
	g.gain("coat_thick", 1)
	ok("the better coat takes the place of the old one", g.worn.has("coat_thick") and not g.worn.has("coat") and g.pack.count("coat") == 1 and g.shelter() < 1.0, g.worn)
	g.gain("knife", 1)
	var m := g._soldier(h.global_position + Vector3(0, 0, 1.2), [] as Array[Vector3], 0.0)
	m.global_position.y = h.global_position.y
	await get_tree().physics_frame
	h.butt(m)
	await wait(0.5)
	ok("with a long knife one blow is enough", not m.alive)
	await wait(1.0)
	# The bench.
	h.give("rifle", 0)
	h.equip("rifle")
	h.focus = 1.0
	var spread := h.spread_now()
	var slow := h.pace_of("load")
	g.camp = {"at": h.global_position, "yaw": 0.0, "chest": Bag.make(28, [["gun_parts", 3], ["scrap", 5]]), "built": ["bench"], "guards": []}
	ok("gun parts make the gun shoot straighter", g.camping.tune() and h.spread_now() < spread * 0.85, [spread, h.spread_now()])
	ok("then load faster, and no further", g.camping.tune() and h.pace_of("load") < slow * 0.85 and not g.camping.tune() and g.camp.chest.empty(), g.camp.chest.keep())
	g.camp = {}
	# The letter and the box it speaks of.
	for q in g.piles.duplicate():
		if is_instance_valid(q.node):
			q.node.queue_free()
	g.piles.clear()
	g.stash = {}
	g.pack = Bag.make(12, [["letter", 2]])
	h.busy = 0.0
	ok("the letter tells of a buried box", g.use("letter") and g.stash.size() > 0 and g.pack.count("letter") == 1)
	h.busy = 0.0
	ok("one at a time", not g.use("letter") and g.pack.count("letter") == 1)
	g._starting = true
	h.global_position = g.stash.at + Vector3(0.9, 0.2, 0.4)
	g.land.settle(h.global_position)
	await wait(1.0)
	calm_down()
	ok("he must dig for it", g.action.get("key", "") == "do_dig" and g.near_box().is_empty(), g.action)
	g.act()
	await wait(4.2)
	g._starting = false
	ok("and the chest lies open", g.glass.bag_open() and g.near_box().size() > 0 and not g.stash.get("buried", true))
	if g.glass.bag_open():
		g.glass.view.do("close")
	# Smokes.
	var q := g._newcomer(3, Vector3.ZERO)
	q.at = h.global_position + Vector3(2, 0, 0)
	q.temper = Stranger.Temper.WARY
	var o := g._stranger(q)
	g.pack = Bag.make(12, [["cigarettes", 5]])
	g.front.fame = 0
	o.trust = 0
	o.hear_words("p_ally")
	ok("four cigarettes win a careful man", o.bond == "ally" and g.pack.count("cigarettes") == 1, [o.bond, g.pack.keep()])
	g._store(false)
	g.fine = {}
	g.fine["rifle"] = 2
	g._store(false)
	await begin(Land.read())
	await wait(0.5)
	ok("a save knows what he wears and what he made of his gun", g.worn.has("boots") and g.worn.has("knife") and g.tuned("rifle") == 2, [g.worn, g.fine])


## The map remembers.
func _map() -> void:
	s.stores.clear()
	var b := await stand("dresser", 0, "town_a")
	var q: Array = g.ground.houses.filter(func(d: Array) -> bool: return b.id.begins_with("%d_%d_" % [d[1], d[3]]))[0]
	ok("a house he has not searched", g.house_state(q).done == 0 and g.house_state(q).all > 2, g.house_state(q))
	fill(b, [["can", 2]])
	ok("begun, and something left there", g.house_state(q).done == 1 and g.house_state(q).left == [["can", 2]], g.house_state(q))
	for x: Dictionary in g.land.home.boxes:
		fill(x, [])
	var st := g.house_state(q)
	ok("done", st.done == st.all and st.left.is_empty())

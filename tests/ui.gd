extends Node
## A picture of every screen of the game, one run for each language.
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x720 --fixed-fps 30 res://tests/ui.tscn -- out=/tmp/u [lang=ar] [only=title,bag]
var main: Node
var o := {"out": "/tmp/u", "lang": "en", "only": ""}


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _snap(n: String) -> void:
	# Drawing is off while the game plays on: many times as fast. It needs --fixed-fps.
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [o.out, n, o.lang], 0.93)
	RenderingServer.render_loop_enabled = false
	print("LOG ", n)


func want(list: Array) -> bool:
	return o.only == "" or list.any(func(n: String) -> bool: return n in o.only.split(","))


## Calls a screen and takes its picture, if that screen is wanted.
func _screen(n: String, f: Callable, t := 0.6) -> void:
	if want([n]):
		f.call()
		await _wait(t)
		await _snap(n)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	DirAccess.make_dir_recursive_absolute(o.out)
	Tr.lang = o.lang
	seed(4)
	Keep.drop(Game.SAVE)
	Keep.drop(Land.FILE)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	RenderingServer.render_loop_enabled = false
	Gear.set_block_signals(true)
	Gear.points = 6
	Gear.have = {"steady": 1, "coat": 2}
	await _screen("title_new", main._title)
	Keep.write(Game.SAVE, {"chapter": 2, "step": 3})
	Keep.write(Land.FILE, {"mode": "land", "clock": 81.0, "states": {"harbour": {"own": "free"}, "west": {"own": "free"}}, "front": {"season": 1}, "camp": {"at": Vector3.ZERO}})
	await _screen("title", main._title)
	await _more()
	await _screen("gear", main._gear.bind(main._title))
	await _screen("sure", main._sure.bind(main._title))
	await _screen("fallen", main._beds.bind({"dead": true, "camp": {"at": Vector3.ZERO}, "states": {"harbour": {"own": "free"}, "west": {"own": "free"}}, "stats": {"killer": "Slimane", "thief": "Slimane"}}))
	if want(["loading"]):
		var cover: Control = main._cover("mountain") if main.has_method("_story") else main._cover()
		await _wait(0.6)
		await _snap("loading")
		cover.queue_free()
	Keep.drop(Game.SAVE)
	Keep.drop(Land.FILE)
	if want(["hud", "fight", "talk", "letter", "pause", "map", "map_side", "won", "lost", "buttons", "film"]):
		await _story()
	if want(["land", "banner", "place", "wheel", "bag", "chest", "loot", "loot_full", "lock", "map_house", "worn", "bench", "trade", "camp", "warmap", "map_new", "map_place", "map_men", "map_spot", "map_tasks", "map_signs", "map_draw", "map_whole", "way", "ride", "season", "guise", "glass", "map_trap", "ruse_bag"]):
		await _open_land()
	Keep.drop(Game.SAVE)
	Keep.drop(Land.FILE)
	get_tree().quit()


## Screens that are there only since the glass was made new.
func _more() -> void:
	for n: String in ["story", "land_menu", "options"]:
		if main.has_method("_" + n):
			await _screen(n, Callable(main, "_" + n).bind(main._title))


func _story() -> void:
	main.play({"step": 1, "at": Vector3(-15, 0, 80), "guns": {"rifle": {"mag": 5, "spare": 18}, "smg": {"mag": 32, "spare": 32}}, "gun": "rifle", "grenades": 2, "bandages": 1, "hp": 70.0})
	await _wait(2.6)
	var g: Game = main.game
	var h := g.hero
	h.armour = 0.0
	g.hud.touch = true
	g.hud.set_meta("bot", true)
	await _screen("hud", func() -> void: g.hint("h_aim"), 1.0)
	if want(["fight"]):
		var s := g._soldier(h.global_position * Vector3(1, 0, 1) + Vector3(6, 0, -3), [] as Array[Vector3], 0.0)
		var b := g._soldier(h.global_position * Vector3(1, 0, 1) + Vector3(-7, 0, -2.4), [] as Array[Vector3], 0.0)
		s.alert(h.global_position, h)
		b.notice = 0.55
		var c := g._soldier(h.global_position * Vector3(1, 0, 1) + Vector3(-24, 0, 4), [] as Array[Vector3], 0.0)
		c.alert(h.global_position, h)
		h.aim_stick = Vector2(0.9, -0.4)
		await _wait(1.3)
		g.hud.toast(Tr.t("got_gear") % 1)
		g.hud.hurt(h.global_position + Vector3(4, 0, -4))
		await _wait(0.3)
		await _snap("fight")
		h.aim_stick = Vector2.ZERO
		for p: Soldier in [s, b, c]:
			g.people.erase(p)
			p.queue_free()
		await _wait(0.4)
	await _screen("letter", func() -> void: g.hud.letter("letter_1"), 0.8)
	g.hud._letter = ""
	await _screen("pause", main._pause)
	if want(["map", "map_side"]):
		g.chart.set_pin(h.global_position + Vector3(22, 0, -18))
	await _screen("map", main._map)
	if want(["map_side"]):
		if main._screen != "pause" or not main.menu.get_child(0) is MapScreen:
			main._map()
			await _wait(0.4)
		var m: MapScreen = main.menu.get_child(0)
		m._tapped(m.view.signs.filter(func(s: Dictionary) -> bool: return s.kind == "side")[0])
		await _screen("map_side", func() -> void: pass, 1.0)
	if want(["buttons"]):
		main._pause()
		main._arrange(main._pause)
		await _wait(0.4)
		await _snap("buttons")
		main._arranged()
	if main.menu:
		main._resume()
	if want(["talk"]):
		g.say([["lakhdar", "t_l_3"]])
		await _wait(4.0)
		await _snap("talk")
		await _wait(6.0)
	if want(["film"]):
		g.film.ambush()
		await _wait(3.6)
		await _snap("film")
		g.film.skip() if g.film.has_method("skip") else null
	g.stats = {"time": 754.0, "kills": 17, "seen": 0, "shots": 23, "letters": ["letter_1", "letter_2"]}
	g.over = true
	g.why = "dead"
	await _screen("lost", main._end.bind(false, g.stats))
	await _screen("won", main._end.bind(true, g.stats))


## A map somebody has used for some days.
func _used(g: Land) -> void:
	var c := g.chart
	for z: String in ["harbour", "west", "cross", "post0", "post2", "post3", "farm0", "farm2", "farm4", "farm6", "ruin0", "ruin6", "ruin1"]:
		c.find(z, true)
	for r: String in ["main", "west", "middle"]:
		var line: PackedVector2Array = g.ground.roads[r]
		for i in range(0, line.size() * 2 / 3, 3):
			c.draw_in(Vector3(line[i].x, 0, line[i].y), 40.0)
	c.report("cross")
	c.report("post0")
	c.report("post3")
	for k: String in c.notes:
		c.notes[k].t = g.clock - (1.0 if k.begins_with("cross") else (9.0 if k.begins_with("post0") else 26.0))
	c.happened("fell", g.data.on_ground(Vector3(-150, 0, 40)))
	c.happened("convoy", g.data.on_ground(Vector3(-120, 0, -10)))
	c.patrols = {"until": g.clock + 20.0, "names": ["middle"]}
	for i in 60:
		c.warm(Vector3(-44 + randf_range(-40, 40), 0, -44 + randf_range(-40, 40)), 0.3, i % 2)
	for i in 8:
		var q: Vector2 = g.ground.roads["main"][60 + i * 4]
		c.warm(Vector3(q.x, 0, q.y), 0.4, 0)
	c.set_route(PackedVector2Array([Vector2(-62, 58), Vector2(-74, 40), Vector2(-92, 22), Vector2(-104, 0), Vector2(-100, -22), Vector2(-84, -40)]))
	Quality.map_off = []
	var q := g._newcomer(2, Vector3.ZERO)
	q.bond = "ally"
	q.called = "Rabah"
	q.at = g.hero.global_position + Vector3(3, 0, 2)
	g.crowd[2] = q
	q["man"] = g._stranger(q)
	var a := g._newcomer(5, Vector3.ZERO)
	a.bond = "ally"
	a.called = "Tahar"
	a.at = g.data.on_ground(Vector3(-20, 0, 85))
	a["errand"] = {"what": "watch", "to": g.data.on_ground(Vector3(60, 0, 150))}
	a["man"] = null
	g.crowd[5] = a


func _open_land() -> void:
	Keep.drop(Land.FILE)
	await main.play({"mode": "land", "at": Vector3(-60, 0, 60), "clock": 10.0, "pack": [12, [["bread", 2], ["flask", 1], ["rags", 3], ["rounds", 22], ["grenade", 2], ["fuel", 1], ["can", 2], ["dates", 1], ["coat", 1]]],
		"food": 72.0, "water": 41.0, "warm": 20.0, "hp": 86.0, "guns": {"rifle": 5, "smg": 20}, "gun": "rifle"})
	var g: Land = main.game
	g.hud.touch = true
	g.hud.set_meta("bot", true)
	g.weather.forced = 0
	var glass: LandHud = g.hud
	await _wait(1.6)
	if want(["land"]):
		var q := g._newcomer(3, Vector3.ZERO)
		q.at = g.hero.global_position + Vector3(3.5, 0, -4.0)
		q.temper = 1
		g.crowd[3] = q
		q["man"] = g._stranger(q)
		await _wait(1.6)
		g.say_phrase(g.hero, "p_calm")
		await _wait(0.5)
		await _snap("land")
	await _screen("place", func() -> void: glass.place_name(Tr.t("z_west"), Tr.t("own_army")), 1.0)
	await _screen("banner", func() -> void: glass.banner(Tr.t("t_mast_down"), Tr.t("t_mast_sub")), 1.0)
	glass._title_t = 0.0
	glass._where_t = 0.0
	await _screen("wheel", glass._do.bind("phrase"))
	glass._wheel = false
	if want(["bag", "chest"]):
		await _screen("bag", glass.open_bag)
		if glass.bag_open():
			glass.view.do("close")
		await _wait(0.2)
		g.leave_pile(g.hero.global_position + Vector3(0.6, 0, 0.6), Bag.make(8, [["rifle", 1], ["rounds", 9], ["bread", 1], ["rags", 2]]))
		glass.open_bag()
		await _wait(0.4)
		glass.view._chosen = ["pack", 0]
		await _screen("chest", func() -> void: pass)
		glass.view.do("close")
	if want(["loot", "loot_full", "lock", "map_house", "worn", "bench"]):
		var was: Vector3 = g.hero.global_position
		for q: Array in g.ground.houses:
			if q[0] != "barracks":
				continue
			var f: Array = g.ground.buildings.barracks.stuff.filter(func(x: Array) -> bool: return x[0] == "locker")[0]
			var turn := Basis(Vector3.UP, deg_to_rad(float(q[4])))
			g.hero.global_position = Vector3(q[1], q[2], q[3]) + turn * (Vector3(f[1], 0.1, f[2]) + Basis(Vector3.UP, deg_to_rad(float(f[3]))) * Vector3(0, 0, 0.85))
			break
		g.land.settle(g.hero.global_position)
		await _wait(1.0)
		for p in g.people.duplicate():
			if p != g.hero and p.alive:
				g._put_away(p)
		var b := g.search.near(g.hero.global_position)
		g.search.store(b).bag = Bag.make(6, [["rounds_smg", 32], ["grenade", 2], ["smg", 1], ["medkit", 1]])
		g.search.open(b)
		await _wait(1.9)
		await _screen("loot", func() -> void: pass, 0.1)
		g.search.stores[b.id].seen = 4
		var kept := g.pack.keep()
		g.pack = Bag.make(12, [["can", 1], ["rounds", 9], ["bread", 1], ["rags", 2], ["wood", 1], ["scrap", 1], ["coat", 1], ["medkit", 1], ["flask", 1], ["dates", 1], ["fuel", 1], ["tent", 1]])
		await _screen("loot_full", func() -> void: g.search.take_all(), 0.3)
		g.search.shut()
		g.pack = Bag.back(kept)
		g.hero.global_position = was
		g.land.settle(was)
		await _wait(0.5)
	if want(["guise", "glass", "map_trap", "ruse_bag"]):
		var kept := g.pack.keep()
		g.pack = Bag.make(20, [["uniform", 1], ["binoculars", 1], ["tripwire", 2], ["road_mine", 1], ["scoped", 1], ["silent", 1], ["rounds", 12], ["rounds_smg", 20]])
		await _screen("ruse_bag", glass.open_bag)
		if glass.bag_open():
			glass.view._chosen = ["pack", 0]
			await _wait(0.3)
			await _snap("ruse_bag2")
			glass.view.do("close")
		for p in g.people.duplicate():
			if p != g.hero and p.alive:
				g._put_away(p)
		g.hunt = {}
		await _wait(0.3)
		g.use("tripwire")
		await _wait(2.4)
		g.ruse.dress(true)
		var s := g._soldier(g.open_spot(g.hero.global_position + Vector3(4, 0, -6)), [] as Array[Vector3], 0.0)
		s._yaw = 0.0
		await _screen("guise", func() -> void: pass, 0.6)
		var t := g._soldier(g.data.on_ground(g.hero.global_position + Vector3(2, 0, -30)), [] as Array[Vector3], 0.0, "smg", "officer")
		t._yaw = 0.0
		glass._do("glass")
		g.scout.at = t.global_position
		await _screen("glass", func() -> void: pass, 1.6)
		g.scout.put_away()
		g._put_away(s)
		g._put_away(t)
		await _wait(0.4)
		if want(["map_trap"]):
			main._map()
			await _wait(0.6)
			for c in main.find_children("*", "Control", true, false):
				if c is MapScreen:
					c.view.closer(1.7)
					await _wait(0.8)
					for x: Dictionary in c.view.signs:
						if x.kind == "trap":
							c._tapped(x)
			await _wait(0.3)
			await _snap("map_trap")
			main._map_shut()
			await _wait(0.4)
		g.ruse.dress(false)
		g.traps._gone(g.traps.all[0]) if g.traps.all.size() else null
		g.pack = Bag.back(kept)
	if want(["lock", "map_house"]):
		var was: Vector3 = g.hero.global_position
		var q: Array = g.ground.houses.filter(func(d: Array) -> bool: return d[0] == "barracks")[0]
		g.hero.global_position = Vector3(q[1], q[2], q[3]) + Basis(Vector3.UP, deg_to_rad(float(q[4]))) * Vector3(0.0, 0.1, -1.72)
		g.land.settle(g.hero.global_position)
		await _wait(1.0)
		for p in g.people.duplicate():
			if p != g.hero and p.alive:
				g._put_away(p)
		var b := g.search.near(g.hero.global_position)
		var kept := g.pack.keep()
		g.pack = Bag.make(12, [["keys", 1], ["crowbar", 1], ["can", 1]])
		g.search.open(b)
		await _wait(0.5)
		g.search.try_way("crowbar")
		await _screen("lock", func() -> void: pass, 1.4)
		g.search.shut()
		g.pack = Bag.back(kept)
		for x: Dictionary in g.land.home.boxes.slice(0, 4):
			g.search.store(x).bag = Bag.make(6, [["smg", 1], ["grenade", 2]] if x == g.land.home.boxes[0] else [])
		g.search.seen_locks[b.id] = true
		if want(["map_house"]):
			for h: Array in g.ground.houses:
				if h[5] == "base" and h != q and randf() < 0.5:
					var n := 0
					for f: Array in g.ground.buildings[h[0]].stuff:
						if f.size() > 5 and randf() < 0.8:
							g.search.stores["%d_%d_b%d" % [h[1], h[3], n]] = {"bag": Bag.make(6), "t": g.clock, "seen": 0, "again": false, "mine": false}
						n += 1
			for i in 40:
				g.chart.draw_in(g.hero.global_position + Vector3(randf_range(-90, 90), 0, randf_range(-40, 60)), 24.0)
			await _wait(0.5)
			main._map()
			await _wait(0.5)
			var mv: MapScreen = null
			for c in main.find_children("*", "Control", true, false):
				if c is MapScreen:
					mv = c
			mv.view.closer(1.7)
			await _wait(0.8)
			for x in mv.view.signs:
				if x.kind == "house" and x.house == q:
					mv._tapped(x)
			await _screen("map_house", func() -> void: pass, 1.0)
			main._map_shut()
			await _wait(0.3)
		g.hero.global_position = was
		g.land.settle(was)
		await _wait(0.5)
	if want(["worn"]):
		var kept := g.pack.keep()
		g.pack = Bag.make(12, [["keys", 2], ["crowbar", 1], ["gun_parts", 2], ["cigarettes", 7], ["gold", 3], ["letter", 1], ["can", 1], ["rounds", 20]])
		g.worn = {"coat_thick": true, "boots": true, "knife": true}
		glass.open_bag()
		await _wait(0.3)
		glass.view._chosen = ["pack", 5]
		await _screen("worn", func() -> void: pass)
		glass.view.do("close")
		g.pack = Bag.back(kept)
	if want(["bench"]):
		g.camp = {"at": g.open_spot(g.hero.global_position + Vector3(-1, 0, -5)), "yaw": 0.3, "chest": Bag.make(48, [["wood", 14], ["scrap", 7], ["rags", 5], ["gun_parts", 1]]), "built": ["store", "bench", "post"], "guards": []}
		g._raise_camp()
		await _wait(0.6)
		glass.open_camp()
		await _screen("bench", func() -> void: pass)
		glass.view.do("close")
	if want(["camp"]):
		g.camp = {"at": g.open_spot(g.hero.global_position + Vector3(-1, 0, -5)), "yaw": 0.3, "chest": Bag.make(48, [["wood", 14], ["scrap", 7], ["rags", 5], ["can", 3], ["fuel", 2]]), "built": ["store", "bench", "post"],
			"guards": [{"called": "Rabah", "who": "drifter_a", "gun": "rifle", "hungry": 0}]}
		g._raise_camp()
		await _wait(0.6)
		glass.open_camp()
		await _screen("camp", func() -> void: pass)
		glass.view.do("close")
	if want(["trade"]):
		var q: Dictionary = g.market.all[0]
		g.hero.global_position = g.market.place(q) + Vector3(0.6, 0.1, 2.2)
		g.land.settle(g.hero.global_position)
		await _wait(2.5)
		g.pack = Bag.make(20, [["can", 3], ["rags", 4], ["rounds", 40], ["medkit", 1], ["fuel", 1], ["smg", 1]])
		glass.open_trade(q)
		await _wait(0.4)
		var v: TradeView = glass.view
		v.give = {0: 2, 5: 1}
		v.want = {0: q.stock.slots[0][1], 2: 1}
		v.told = {"stash": true}
		await _screen("trade", func() -> void: pass)
		v.do("close")
	await _screen("map_new", main._map, 0.8)
	if main.menu:
		main._resume()
	if want(["warmap", "map_place", "map_men", "map_spot", "map_tasks", "map_signs", "map_draw", "map_whole", "way"]):
		g.states.harbour.own = "free"
		g.states.west.own = "free"
		g.front.broken = {"mast": g.clock - 20.0}
		g.front.learnt.night = 11.0
		g.front.jobs["west"] = {"what": "hunt", "day": 0, "state": "on", "got": 2}
		g.camp = {"at": Vector3(-396, 4, 296), "yaw": 0.0, "chest": Bag.make(28)}
		_used(g)
		main._map()
		await _wait(0.8)
		await _screen("warmap", func() -> void: pass)
		var m: MapScreen = main.menu.get_child(0)
		var of := func(kind: String, id := "") -> Dictionary:
			for s in m.view.signs:
				if s.kind == kind and (id == "" or s.get("id", "") == id):
					return s
			return {}
		await _screen("map_place", func() -> void: m._tapped(of.call("place", "cross")), 1.2)
		await _screen("map_men", func() -> void: m._tapped(of.call("men")), 1.2)
		await _screen("map_spot", func() -> void: m._tapped({"kind": "spot", "at": g.data.on_ground(Vector3(-70, 0, 20))}), 1.2)
		await _screen("map_tasks", func() -> void: m._turn("tasks"), 1.0)
		await _screen("map_signs", func() -> void: m._turn("signs"), 1.0)
		m._shut_strip()
		await _screen("map_whole", func() -> void: m._closer(0.2), 1.6)
		m._take_pencil()
		m.view._line = PackedVector2Array([Vector2(-60, 60), Vector2(-90, 40), Vector2(-120, 10), Vector2(-150, 0)])
		await _screen("map_draw", m._to_him, 1.6)
		m.view._line = PackedVector2Array()
		main._resume()
		await _screen("way", func() -> void: pass, 1.2)
	if want(["ride"]):
		g._parked.append({"kind": "jeep", "at": g.data.on_ground(g.hero.global_position + Vector3(2.2, 0, 0)) + Vector3(0, 0.2, 0), "yaw": 0.6, "fuel": 9.0, "id": g._parked.size()})
		g._wheels(true)
		await _wait(0.4)
		g._get_on(g.rides[-1])
		g.hero.stick = Vector2(0.75, -0.6)
		await _screen("ride", func() -> void: pass, 1.6)
	g.over = true
	await _screen("season", main._end.bind(true, {"season": 1, "days": 9, "kills": 87, "spared": 4, "convoys": 3, "jobs": 6, "blown": 5, "falls": 2}))

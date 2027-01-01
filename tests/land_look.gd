extends Node
## Plays the open land without a hand and takes pictures.  land_look.tscn -- out=/tmp/g at=60,336 hour=10 every=2 n=3 [do=bag|phrase|ride:jeep|house] [lang=ar]
func _ready() -> void:
	var o := {"out": "/tmp/g", "at": "60,340", "hour": "10", "every": "1.5", "n": "3", "do": "", "lang": "en"}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	Tr.lang = o.lang
	seed(4)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	var p: PackedStringArray = o.at.split(",")
	Keep.drop(Land.FILE)
	var saved := {"mode": "land", "at": Vector3(float(p[0]), 0, float(p[1])), "clock": float(o.hour), "pack": [12, [["bread", 2], ["flask", 1], ["rags", 3], ["rounds", 22], ["grenade", 2], ["fuel", 1], ["can", 2], ["dates", 1], ["coat", 1]]],
		"food": 72.0, "water": 41.0, "warm": 90.0, "hp": 86.0, "guns": {"rifle": 5}, "gun": "rifle"}
	if o.has("camp"):
		saved["camp"] = {"at": Vector3(float(p[0]), 0, float(p[1]) - 3.0), "yaw": 0.2, "chest": [28, [["can", 3], ["rounds", 40], ["medkit", 1]]]}
	await main.play(saved)
	var g: Land = main.game
	g.hud.touch = true
	g.hud.set_meta("bot", true)
	await get_tree().create_timer(1.2).timeout
	if o.has("tour"):
		await _tour(g, o)
		get_tree().quit()
		return
	var todo: String = o.do
	if o.has("sky"):
		g.weather.forced = int(o.sky)
		g.weather.kind = int(o.sky)
		g.weather.k = 1.0
	if todo.begins_with("ride"):
		var k := todo.get_slice(":", 1)
		var at := g.hero.global_position
		g._parked.append({"kind": k, "at": g.data.on_ground(at + Vector3(2.2, 0, 0)) + Vector3(0, 0.2, 0), "yaw": 0.6, "fuel": 9.0, "id": g._parked.size()})
		g._wheels(true)
		await get_tree().create_timer(0.4).timeout
		g._get_on(g.rides[-1])
		if o.has("near"):
			g.riding.global_basis = Basis()
			var c := Camera3D.new()
			c.fov = 32.0
			add_child(c)
			await get_tree().create_timer(0.8).timeout
			var a := g.riding.global_position + Vector3(0, 0.9, 0)
			for bone: String in ["pelvis", "foot_l", "hand_l", "head"]:
				print("LOG ", k, " ", bone, " ", (g.riding.body.global_transform.affine_inverse() * g.hero.figure.bone_position(bone)).snapped(Vector3.ONE * 0.01))
			c.global_position = a + Basis(Vector3.UP, g.riding.yaw) * Vector3(-3.6, 2.2, -3.2) * (1.5 if k == "truck" else 1.0)
			c.look_at(a)
			g.hud.visible = false
			c.make_current()
		else:
			g.hero.stick = Vector2(0.75, -0.6)
	elif todo.begins_with("meet"):
		var q := g._newcomer(3, Vector3.ZERO)
		q.at = g.hero.global_position + Vector3(3.5, 0, -4.0)
		q.temper = int(todo.get_slice(":", 1))
		g.crowd[3] = q
		q["man"] = g._stranger(q)
	elif todo.begins_with("search"):
		# do=search:<furniture>[:<nth house>]: he stands before it and opens it.
		var what := todo.get_slice(":", 1)
		var nth := int(todo.get_slice(":", 2)) if todo.get_slice_count(":") > 2 else 0
		for q: Array in g.ground.houses:
			var turn := Basis(Vector3.UP, deg_to_rad(float(q[4])))
			for f: Array in g.ground.buildings[q[0]].stuff:
				if f.size() < 6 or f[0] != what or o.has("in") and q[0] != o.get("in"):
					continue
				nth -= 1
				if nth >= 0:
					continue
				g.hero.global_position = Vector3(q[1], q[2], q[3]) + turn * (Vector3(f[1], 0.1, f[2]) + Basis(Vector3.UP, deg_to_rad(float(f[3]))) * Vector3(0, 0, Boxes.ALL[what].front + 0.55))
				break
			if nth < 0:
				break
		g.land.settle(g.hero.global_position)
		g._starting = true
		await get_tree().create_timer(1.4).timeout
		g._starting = false
		g.glass._where_t = 0.0
		print("LOG box ", g.search.near(g.hero.global_position).get("id"), " action ", g.action.get("text"))
		if not o.has("shut"):
			var b := g.search.near(g.hero.global_position)
			g.search.store(b).bag = Bag.make(6, [["can", 2], ["rounds", 12], ["medkit", 1]])
			if o.has("things"):
				var list := []
				for w: String in o.things.split("+"):
					list.append([w.get_slice("*", 0), maxi(int(w.get_slice("*", 1)), 1) if w.contains("*") else 1])
				g.search.stores[b.id].bag = Bag.make(6, list)
			g.search.open(b)
	elif todo == "mound":
		# A buried box beside him, and one dug out.
		for q: Array in [[1.6, true], [-1.6, false]]:
			var d := {"at": g.data.on_ground(g.hero.global_position + Vector3(q[0], 0, -0.6)), "bag": Bag.make(6, [["gold", 2]]), "t": 0.0, "mine": false, "stash": true, "buried": q[1]}
			g.piles.append(d)
			g._show_pile(d)
	elif todo.begins_with("guise") or todo.begins_with("trap") or todo.begins_with("glass") or todo.begins_with("scope") or todo.begins_with("silent"):
		# guise:0|1|2 (theirs, odd, known), trap, glass, scope, silent; somebody stands about.
		var h := g.hero
		g.pack = Bag.make(20, [["uniform", 1], ["tripwire", 2], ["road_mine", 1], ["binoculars", 1], ["rounds", 20], ["rounds_smg", 20]])
		h._yaw = 0.0
		var spots := [[Vector3(3.5, 0, -7.0), "soldier", "rifle"], [Vector3(-4.5, 0, -6.0), "soldier", "rifle"], [Vector3(0.5, 0, -9.5), "officer", "smg"]]
		if todo.begins_with("glass") or todo.begins_with("scope"):
			spots = [[Vector3(-2, 0, -29.0), "soldier", "rifle"], [Vector3(3, 0, -31.0), "officer", "smg"], [Vector3(5, 0, -27.0), "grenadier", "rifle"]]
		for q: Array in spots:
			var s := g._soldier(g.data.on_ground(h.global_position + q[0]), [] as Array[Vector3], 0.6, q[2], q[1])
			s.beat_look = 0.6
			s._yaw = 0.6
		if todo.begins_with("guise") or todo == "trap":
			g.ruse.dress(true)
		if todo == "guise:1":
			h.aim_stick = Vector2(0, -1)
		if todo == "guise:2":
			g.ruse.blown = 50.0
		if todo == "trap":
			g.use("tripwire")
			await get_tree().create_timer(2.3).timeout
			h.global_position += Vector3(2.8, 0, 0)
			g.use("road_mine")
		if todo.begins_with("glass"):
			(g.hud as LandHud)._do("glass")
			g.scout.at = h.global_position + Vector3(1, 0, -29)
		if todo.begins_with("scope") or todo == "silent":
			var w := "scoped" if todo.begins_with("scope") else "silent"
			g.pack.add(w, 1)
			g.use(w)
			h.in_mag = 5
			h.aim_stick = Vector2(0.06, -1)
	elif todo == "things2":
		var i := 0
		for w: String in ["uniform", "binoculars", "tripwire", "road_mine", "scoped", "silent", "pistol", "rifle"]:
			g._drop(w, 1, g.data.on_ground(g.hero.global_position + Vector3((i % 4) * 1.05 - 1.6, 0, -1.7 + (i / 4) * 1.0)) + Vector3(0, 0.03, 0), "", 0.4)
			i += 1
	elif todo == "things":
		var i := 0
		for w: String in ["keys", "crowbar", "gun_parts", "coat_thick", "boots", "knife", "cigarettes", "gold", "letter", "smg", "pistol", "lmg"]:
			g._drop(w, 1, g.data.on_ground(g.hero.global_position + Vector3((i % 6) * 0.75 - 1.9, 0, -1.5 + (i / 6) * 0.9)) + Vector3(0, 0.03, 0), "", 0.4)
			i += 1
	elif todo == "guns":
		g.hero.give("smg", 40)
		g.hero.give("lmg", 60)
		g._even(true)
		g.hide_away("rags")
		(g.hud as LandHud).open_bag()
		await get_tree().create_timer(0.4).timeout
		(g.hud as LandHud).view._chosen = ["pocket", 0]
	elif todo.begins_with("camp"):
		g.camp = {"at": g.open_spot(g.hero.global_position + Vector3(-1, 0, -5)), "yaw": 0.3, "chest": Bag.make(48, [["wood", 14], ["scrap", 7], ["rags", 5], ["can", 3], ["bread", 4], ["rounds", 60], ["grenade", 2], ["medkit", 2], ["fuel", 2]]), "built": ["store", "bench", "stable", "post", "net"] if todo != "campview" else ["store", "bench", "post"],
			"guards": [{"called": "Rabah", "who": "drifter_a", "gun": "rifle", "hungry": 0}]}
		g._raise_camp()
		g.camping._mule()
		g.camping.tick()
		await get_tree().create_timer(1.0).timeout
		if todo == "campview":
			(g.hud as LandHud).open_camp()
		elif todo == "campbag":
			g.hero.global_position = g._chest_at() + Vector3(0.6, 0.1, 0.8)
			(g.hud as LandHud).open_bag()
	elif todo.begins_with("ruin"):
		# mast, fuel_base, fuel_town, plane_a, plane_b, as they look when they have been blown up.
		var k := todo.get_slice(":", 1)
		g.hero.armour = 0.0
		g.hero.global_position = g.open_spot(g.front.at(k) + Vector3(float(o.get("dx", "8")), 0, float(o.get("dz", "7")))) + Vector3(0, 0.1, 0)
		g.land.settle(g.hero.global_position)
		await get_tree().create_timer(1.0).timeout
		if not o.has("whole"):
			g.front.fall(k)
			await get_tree().create_timer(4.0).timeout
		if o.has("near"):
			var c := Camera3D.new()
			c.fov = 50.0
			add_child(c)
			c.global_position = g.front.at(k) + Vector3(12, 14, 18)
			c.look_at(g.front.at(k) + Vector3(0, 1, 0))
			c.make_current()
			g.hud.visible = false
	elif todo.begins_with("village"):
		g.states.west = {"own": "free", "dead": {}, "gift": 999, "arms": 3}
		g._banner("west")
		g.hero.global_position = g._flags.west + Vector3(5, 0.1, 3)
		g.land.settle(g.hero.global_position)
		await get_tree().create_timer(2.0).timeout
		g.hero.global_position = g._folk.west[0].global_position + Vector3(1.4, 0.1, 0.6)
		if todo == "village:job":
			await get_tree().create_timer(0.5).timeout
			g.front.jobs["west"] = {"what": "food", "day": 0, "state": "open", "got": 0}
			g.front.take("west")
	elif todo == "last":
		for z: String in ["harbour", "west", "cross", "east", "base"]:
			g.states[z] = {"own": "free", "dead": {}, "gift": 999, "arms": 2}
		g._banner("base")
		g.hero.armour = 0.0
		g.hero.global_position = g._flags.base + Vector3(2, 0.1, 3)
		g.land.settle(g.hero.global_position)
		g.front.call_last()
		g.war.left = 2.0
		await get_tree().create_timer(6.0).timeout
	elif todo == "won":
		g.stats.merge({"kills": 87, "spared": 4, "convoys": 3, "jobs": 6, "blown": 5, "falls": 2}, true)
		g.front.win()
		await get_tree().create_timer(5.5).timeout
	elif todo == "warmap":
		g.states.harbour.own = "free"
		g.states.west.own = "free"
		g.front.broken = {"mast": g.clock - 20.0, "plane_a": g.clock - 50.0}
		g.front.learnt.night = 11.0
		g.front.learnt.road = 2.0
		g.front.jobs["west"] = {"what": "hunt", "day": 0, "state": "on", "got": 2}
		main._map()
	elif todo == "drag":
		var s := g._soldier((g.hero.global_position + Vector3(1.6, 0, 0.3)) * Vector3(1, 0, 1), [], 0.0)
		await get_tree().create_timer(0.3).timeout
		s.take_hit(999.0, g.hero.global_position + Vector3(0, 0, 3.0 if not o.has("face") else -3.0), g.hero)
		await get_tree().create_timer(2.6).timeout
		g._pull_body()
		g.haul()
		g.hero.stick = Vector2(-1, 0.3)
		if o.has("near"):
			var c := Camera3D.new()
			c.fov = 34.0
			g.hero.add_child(c)
			c.top_level = true
			await get_tree().create_timer(2.2).timeout
			c.global_position = g.hero.global_position + Vector3(1.0, 2.6, 5.0)
			c.look_at(g.hero.global_position + Vector3(0.6, 0.5, 0))
			c.make_current()
	elif todo == "yield":
		var s := g._soldier((g.hero.global_position + Vector3(3.0, 0, -2.0)) * Vector3(1, 0, 1), [], 0.0)
		await get_tree().create_timer(0.5).timeout
		s.surrender()
		await get_tree().create_timer(1.0).timeout
		print("LOG captive ", s.global_position, " hero ", g.hero.global_position, " seen ", s.visible, s.figure.visible, " tree ", s.is_inside_tree(), " stay ", s.figure._stay)
		if o.has("near"):
			var c := Camera3D.new()
			c.fov = 40.0
			add_child(c)
			c.global_position = s.global_position + Vector3(2.0, 2.0, 3.0)
			c.look_at(s.global_position + Vector3(0, 0.6, 0))
			c.make_current()
		g.seek(g.hero.global_position + Vector3(20, 0, -10), 16.0)
	elif todo == "aim":
		# A close look at how a gun is held.
		g.hero.give(o.get("gun", "pistol"), 0)
		g.hero.in_mag = 6
		g.hero.aim_stick = Vector2(0.75, 0.65)
		var c := Camera3D.new()
		c.fov = 30.0
		add_child(c)
		await get_tree().create_timer(0.8).timeout
		c.global_position = g.hero.global_position + Vector3(2.6, 1.7, 2.6)
		c.look_at(g.hero.global_position + Vector3(0, 1.15, 0))
		g.hud.visible = false
		c.make_current()
	elif todo == "bag":
		g.leave_pile(g.hero.global_position + Vector3(0.6, 0, 0.6), Bag.make(8, [["rifle", 1], ["rounds", 9], ["bread", 1], ["rags", 2]]))
		(g.hud as LandHud).open_bag()
		await get_tree().create_timer(0.4).timeout
		(g.hud as LandHud).view._chosen = ["pack", 0]
	elif todo == "convoy":
		# The jeep and the truck, passing in front of him.
		var c := g.convoy
		c.plan()
		c.left = 0.0
		c.at = float(o.get("s", "200"))
		g.hero.armour = 0.0
		var here := c.spot(c.at + 52.0) + Basis(Vector3.UP, c.way(c.at + 52.0)) * Vector3(float(o.get("side", "8")), 0, 0)
		g.hero.global_position = g.open_spot(here) + Vector3(0, 0.1, 0)
		g.land.settle(g.hero.global_position)
		g.hero.low = true
		g.hud.set_meta("bot", true)
		await get_tree().create_timer(float(o.get("wait", "7"))).timeout
	elif todo == "trade" or todo == "smuggler":
		var q := g.market.all[int(o.get("who", "0"))]
		g.hero.global_position = g.market.place(q) + Vector3(0.6, 0.1, 2.2)
		g.land.settle(g.hero.global_position)
		await get_tree().create_timer(2.5).timeout
		if todo == "trade":
			g.pack = Bag.make(20, [["can", 3], ["rags", 4], ["rounds", 40], ["medkit", 1], ["fuel", 1], ["smg", 1]])
			(g.hud as LandHud).open_trade(q)
			await get_tree().create_timer(0.4).timeout
			var v: TradeView = g.hud.view
			v.give = {0: 2, 5: 1}
			v.want = {0: q.stock.slots[0][1], 2: 1}
			v.told = {"stash": true}
	elif todo == "map" and o.has("full"):
		g.convoy.plan()
		g.convoy.at = 180.0
		g.convoy.known = true
		g.market.all[1].known = true
		g.hide_stash()
		g.spy()
		main._map()
	elif todo == "map":
		g.states.harbour.own = "free"
		g.states.east.own = "other"
		g.camp = {"at": Vector3(-396, 4, 296), "yaw": 0.0, "chest": Bag.make(28)}
		main._map()
	elif todo.begins_with("bossmap"):
		for w: String in Officers.ORDER:
			g.officers.all[w].known = true
			g.chart.find(Officers.HOME[w], true)
		g.officers.all.hound.state = "away"
		g.officers.all.wall.level = 1
		g.officers.all.wall.times = 1
		main._map()
		await get_tree().create_timer(0.6).timeout
		var m: MapScreen = main.menu.find_children("*", "MapScreen", true, false)[0]
		if o.has("tasks"):
			m._turn("tasks")
		else:
			m.view._find_signs()
			for q: Dictionary in m.view.signs:
				if q.kind == "boss" and q.id == "wall":
					m._tapped(q)
	elif todo.begins_with("boss"):
		# boss:hound|eye|wall
		var w := todo.get_slice(":", 1)
		var at := g.hero.global_position * Vector3(1, 0, 1) + Vector3(3.0, 0, -8.5 if w != "eye" else -11.0)
		var b := g.officers.make(w, at, [], PI)
		if w == "hound":
			g._dog(b)
		for i in 2:
			g._soldier(at + Vector3(i * 6 - 3, 0, 2), [] as Array[Vector3], PI, "rifle", "soldier")
		b.alert(g.hero.global_position, g.hero)
		g.hero.max_hp = 900.0
		g.hero.hp = 900.0
		await get_tree().create_timer(float(o.get("for", "2.4"))).timeout
		if w == "eye":
			for i in 90:
				if b.glint > 0.55:
					break
				await get_tree().create_timer(0.1).timeout
	elif todo.begins_with("beasts"):
		var i := 0
		for k: String in ["hare", "boar", "partridge", "partridge", "hare"]:
			var b := Beast.new()
			b.kind = k
			g._add(b, k, g.hero.global_position * Vector3(1, 0, 1) + Vector3(i * 1.5 - 3.2, 0, 1.3), 0.9)
			await get_tree().physics_frame
			b.process_mode = Node.PROCESS_MODE_DISABLED
			if i == 3:
				(b.figure as BeastFigure).fly()
				b.position.y += 1.1
			i += 1
		var c := Camera3D.new()
		c.fov = 30.0
		add_child(c)
		await get_tree().create_timer(1.5).timeout
		c.global_position = g.hero.global_position + Vector3(0, 3.6, 7.5)
		c.look_at(g.hero.global_position + Vector3(0, 0.4, 0.8))
		g.hud.visible = false
		c.make_current()
	elif todo.begins_with("hunt"):
		g.wild.set_down(todo.get_slice(":", 1), g.hero.global_position + Vector3(3, 0, -7))
		g.hero.low = true
		await get_tree().create_timer(2.0).timeout
		for b: Beast in g.wild.herd:
			b.fear = 0.22
	elif todo.begins_with("fish"):
		var i := int(todo.get_slice(":", 1))
		g.hero.global_position = g.fishing.spots[i].at + Vector3(0, 0.1, 0)
		g.land.settle(g.hero.global_position)
		await get_tree().create_timer(2.0).timeout
		for q in g.people.duplicate():
			if q != g.hero:
				g._put_away(q)
		g.fishing.start(i)
		await get_tree().create_timer(0.8).timeout
		if todo.ends_with("bite"):
			g.fishing.phase = Fishing.BITE
			g.fishing._t = 9.0
		elif not todo.ends_with("wait"):
			g.fishing._hook()
			g.fishing.out = 0.5
			g.fishing.pull = true
	elif todo == "cook":
		g.camp = {"at": g.data.on_ground(g.hero.global_position + Vector3(0, 0, -3)), "yaw": 0.0, "chest": Bag.make(28, [["wood", 5]]), "built": [], "guards": []}
		g._raise_camp()
		g.pack.add("meat_raw", 2)
		g.pack.add("fish_raw", 1)
		g.kitchen.meal = {"mend": g.clock + 6.0}
		await get_tree().create_timer(0.6).timeout
		g.glass.open_cook()
	elif todo.begins_with("poses"):
		var i := 0
		for c: String in ["sit", "tired", "sit_loop", "lie"]:
			if not i < 2:
				break
			var q := g._stranger({"id": 970 + i, "called": c, "who": ["drifter_b", "farmer"][i], "temper": 0, "bond": "calm", "trust": 0, "bag": [12, []], "gun": "", "hp": 100.0, "met": true, "at": g.hero.global_position + Vector3(i * 1.8 - 1.0, 0, -1.8), "trail": PackedVector2Array(), "trail_i": 0, "stay": Vector3.INF})
			q.set_meta("lying", true)
			q.figure.stay(c)
			i += 1
		for w: String in Officers.ORDER:
			var b := g.officers.make(w, g.hero.global_position * Vector3(1, 0, 1) + Vector3(i * 1.7 - 5.4, 0, 1.6), [], 0.4)
			b.fixed = true
			b.foe = null
			b.set_physics_process(false)
			i += 1
		var c := Camera3D.new()
		c.fov = 30.0
		add_child(c)
		await get_tree().create_timer(1.5).timeout
		c.global_position = g.hero.global_position + Vector3(0, 6.5, 9.5)
		c.look_at(g.hero.global_position + Vector3(0, 0.6, 0))
		g.hud.visible = false
		c.make_current()
	elif todo.begins_with("road"):
		# road:hurt|trap|truck
		for q in g.crowd:
			q["gone"] = 999.0
		var k := todo.get_slice(":", 1)
		var c := g.hero.global_position + Vector3(2.5, 0, -7.5)
		g.roadside.count = {"truck": 1, "hurt": 0, "trap": 2}[k]
		g.roadside.set_down(k, g.data.on_ground(c), 0.4)
		await get_tree().create_timer(2.6).timeout
		if o.has("open"):
			g.roadside.spring()
			await get_tree().create_timer(1.0).timeout
	elif todo.begins_with("men"):
		# men, men:orders (the words open), men:attack, men:down
		g.front.fame = 9
		for q: Array in [["Said", "medic", "rifle", "farmer"], ["Arezki", "scout", "rifle", "drifter_a"], ["Kaci", "gunner", "lmg", "drifter_b"], ["Lounes", "", "smg", "drifter_c"], ["Farid", "", "", "yanis"]]:
			g.men.enlist({"called": q[0], "who": q[3], "trade": q[1]}, g.hero.global_position + Vector3(randf_range(-3, 3), 0, randf_range(1, 4)), true, q[2])
		await get_tree().create_timer(2.5).timeout
		if todo == "men:orders":
			(g.hud as LandHud)._do("phrase")
		elif todo == "men:down":
			g.team()[3]._go_down()
		elif todo == "men:attack":
			for i in 3:
				var s := g._soldier(g.hero.global_position * Vector3(1, 0, 1) + Vector3(i * 5 - 5, 0, -14), [] as Array[Vector3], PI, "rifle", "soldier")
				s.beat_look = PI
				s._yaw = PI
			g.men.order("o_attack")
			await get_tree().create_timer(3.0).timeout
	elif todo == "title":
		main._title()
	elif todo == "fell":
		g.hero.take_hit(999.0, g.hero.global_position + Vector3.FORWARD, null)
	elif todo == "walk":
		g.hero.stick = Vector2(float(o.get("sx", "0")), float(o.get("sy", "-1")))
	elif todo == "phrase":
		(g.hud as LandHud)._do("phrase")
	for i in int(o.n):
		await get_tree().create_timer(float(o.every)).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%d.jpg" % [o.out, i], 0.92)
	if o.has("table"):
		# table=bread+smg: these lie where the house has room for something to be seen.
		for l: Array in g.ground.buildings[g.land.home.name].loot:
			for w: String in o.table.split("+"):
				if w != "":
					var turn := Basis(Vector3.UP, deg_to_rad(g.land.home.deg))
					g._drop(w, 1, g.land.home.at + turn * Vector3(l[0], l[3] if l.size() > 3 else 0.8, l[1]), "look_" + w, 0.0)
					o.table = o.table.trim_prefix(w).trim_prefix("+")
					break
	print("LOG at ", g.hero.global_position.round(), " people ", g.people.size(), " drops ", g.drops.size(), " homes ", g.land.homes.size(), " rides ", g.rides.size(), " calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, "k")
	get_tree().quit()


## tour=name:x,z[:cx,cy,cz[:lx,ly,lz]]/...  One picture of each place without starting again, from where the game looks, or from a camera of our own. men: soldiers stay; glass: buttons stay.
func _tour(g: Land, o: Dictionary) -> void:
	var cam := Camera3D.new()
	cam.fov = float(o.get("fov", "42"))
	cam.far = 400.0
	add_child(cam)
	g.hud.visible = o.has("glass")
	if not o.has("men"):
		for s in g._spots:
			g.states[s.zone].dead[s.i] = 9999.0
		for m in g.people.duplicate():
			if m is Soldier:
				g._put_away(m)
		g._queue.clear()
	g._starting = true
	g.hero.armour = 0.0
	for q: String in o.tour.split("/"):
		var w := q.split(":")
		var p := w[1].split(",")
		g.hero.global_position = g.data.on_ground(Vector3(float(p[0]), 0, float(p[1]))) + Vector3(0, 0.1, 0)
		g.hero.reset_physics_interpolation()
		g.land.settle(g.hero.global_position)
		g.camera.global_position = g.hero.global_position + Vector3(0, 14, 10)
		if w.size() > 2:
			var c := w[2].split(",")
			var l := w[3].split(",") if w.size() > 3 else PackedStringArray(["0", "0", "0"])
			cam.global_position = g.hero.global_position + Vector3(float(c[0]), float(c[1]), float(c[2]))
			cam.look_at(g.hero.global_position + Vector3(float(l[0]), float(l[1]), float(l[2])))
			cam.make_current()
		else:
			g.camera.make_current()
		# Nobody sees these: only the last pictures are drawn. Needs --fixed-fps.
		RenderingServer.render_loop_enabled = false
		await get_tree().create_timer(float(o.every)).timeout
		RenderingServer.render_loop_enabled = true
		for i in 5:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [o.out, w[0]], 0.92)
		print("LOG ", w[0], " home ", g.land.home.get("name", ""), " action ", g.action.get("key", ""), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, "k")

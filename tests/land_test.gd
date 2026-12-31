extends Node
## Every rule of the open land, one after another, through the same calls a thumb makes.
##   godot --headless --fixed-fps 60 res://tests/land_test.tscn [-- only=ride,flag]
var main: Node
var g: Land
var h: Hero
var bad := 0
var only := []


func ok(what: String, yes: bool, more: Variant = "") -> void:
	print("LOG %s  %s  %s" % ["ok  " if yes else "FAIL", what, more])
	if not yes:
		bad += 1


func wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func begin(saved: Dictionary) -> void:
	await main.play(saved)
	g = main.game
	h = g.hero
	g.hud.set_meta("bot", true)
	g.hud.touch = true


## Puts the hero somewhere as a load would.
func put(at: Vector3) -> void:
	# As after a load: men may stand up in the picture too.
	g._starting = true
	h.global_position = g.data.on_ground(at) + Vector3(0, 0.1, 0)
	g.land.settle(at)
	await wait(0.6)
	g._starting = false


func calm_down() -> void:
	for p in g.people.duplicate():
		if p != h and p.alive:
			g._put_away(p)
	for s in g._spots:
		s.man = null
	for q in g.crowd:
		q["man"] = null


func want(n: String) -> bool:
	return only.is_empty() or n in only


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.trim_prefix("only=").split(","))
	seed(34)
	get_window().size = Vector2i(1600, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Keep.drop(Land.FILE)
	await begin({"mode": "land"})
	await wait(1.0)
	ok("starts with a rifle and a tent", h.gun == "rifle" and h.in_mag == 5 and g.pack.count("tent") == 1 and h.spare == 12, [h.gun, h.in_mag, h.spare, g.pack.slots])
	if want("things"):
		await _things()
	if want("finger"):
		await _finger()
	if want("body"):
		await _body()
	if want("camp"):
		await _camp()
	if want("ride"):
		await _ride()
	if want("people"):
		await _strangers()
	if want("flag"):
		await _flag()
	if want("war"):
		await _war()
	if want("keep"):
		await _keep()
	if want("fall"):
		await _fall()
	if want("band"):
		await _band()
	if want("siege"):
		await _siege()
	if want("convoy"):
		await _convoy()
	if want("market"):
		await _market()
	if want("build"):
		await _build()
	if want("give"):
		await _give()
	if want("hands"):
		await _hands()
	if want("targets"):
		await _targets()
	if want("village"):
		await _village()
	if want("learn"):
		await _learn()
	if want("sky"):
		await _sky()
	if want("last"):
		await _last()
	if want("disk"):
		await _disk()
	print("LOG END ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(1 if bad else 0)


func _things() -> void:
	await put(Vector3(-330, 0, 372))
	calm_down()
	h.armour = 0.0
	ok("a house holds furniture to look through", g.land.homes.all(func(o: Dictionary) -> bool: return o.boxes.size() > 0), g.land.homes.size())
	# Into the house and out again on his own feet.
	var home: Dictionary = g.land.homes.filter(func(o: Dictionary) -> bool: return g.ground.buildings[o.name].loot.size() > 0)[0]
	var info: Dictionary = g.ground.buildings[home.name]
	var turn := Basis(Vector3.UP, deg_to_rad(home.deg))
	var l: Array = info.loot[0]
	var door: Array = info.doors[0]
	h.global_position = home.at + turn * Vector3(door[0], 0.1, door[1] + 2.5)
	await wait(0.4)
	var goal: Vector3 = home.at + turn * Vector3(l[0], 0, l[1])
	var t := 0.0
	while t < 14.0 and h.global_position.distance_to(goal) > 0.9:
		var w := g.data.path(h.global_position, goal)
		var to := (w[0] if w.size() and w[0].distance_to(h.global_position) > 0.5 else (w[1] if w.size() > 1 else goal)) - h.global_position
		h.stick = Vector2(to.x, to.z).normalized() * 0.7
		await get_tree().physics_frame
		t += 1.0 / 60.0
	h.stick = Vector2.ZERO
	ok("walks through the door", h.global_position.distance_to(goal) < 1.0, "%.1f s, %.1f m off" % [t, h.global_position.distance_to(goal)])
	await wait(0.4)
	ok("the roof is lifted", g.land.home.get("id", "") == home.id)
	g._drop("bread", 1, h.global_position + Vector3(0.4, 0, 0), "test_1", 0.0)
	await wait(0.1)
	var n := g.pack.count("bread")
	ok("something can be taken", g.action.get("key", "") == "do_take", g.action)
	while g.action.get("key", "") == "do_take" and g.pack.count("bread") == n and t < 40.0:
		g.act()
		t += 1.0
		await wait(0.1)
	ok("bread in the pack", g.pack.count("bread") > n, g.pack.slots)
	g.pack = Bag.make(12)
	for i in 12:
		g.pack.add("flask", 1)
	g.lay("bread", 1, h.global_position)
	await wait(0.1)
	g.act()
	ok("a full pack takes nothing", g.pack.count("bread") == 0)
	g.pack = Bag.make(12, [["rounds", 30]])
	await wait(0.1)
	ok("rounds in the pack feed the rifle", h.spare == 30, h.spare)
	h.in_mag = 1
	h.reload()
	await wait(3.2)
	ok("reloading takes them out", g.pack.count("rounds") == 26 and h.in_mag == 5, [g.pack.count("rounds"), h.in_mag])
	ok("the gun can be laid down", g.put_down_gun("rifle") and h.gun == "" and h.guns.is_empty())
	await wait(0.2)
	while g.action.get("text", "") != Items.label("rifle") and t < 60.0:
		g.act()
		t += 1.0
		await wait(0.1)
	g.act()
	await wait(0.3)
	ok("and taken up again", h.gun == "rifle" and h.spare == 26, [h.gun, h.spare])
	(g.hud as LandHud).open_bag()
	await wait(0.3)
	ok("the pack opens", (g.hud as LandHud).bag_open())
	(g.hud as LandHud).open_bag()


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = at
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.12)


## The same with a finger on the glass.
func _finger() -> void:
	await put(Vector3(-392, 0, 300))
	calm_down()
	g.hud.remove_meta("bot")
	g.pack = Bag.make(12, [["bread", 2], ["rags", 2]])
	g.food = 40.0
	var gl := g.hud as LandHud
	var b := gl._buttons()
	await _tap(b.bag[0])
	ok("a finger opens the pack", gl.bag_open())
	await wait(0.4)
	var v := gl.view
	for k in v._keys:
		if k.do is Array and k.do == ["pack", 0]:
			await _tap(k.r.get_center())
			break
	ok("chooses a thing", v._chosen == ["pack", 0], v._chosen)
	await wait(0.6)
	for k in v._keys:
		if k.do is String and k.do == "use":
			await _tap(k.r.get_center())
			break
	ok("and eats it", g.food > 70.0 and g.pack.count("bread") == 1, g.food)
	for k in v._keys:
		if k.do is String and k.do == "close":
			await _tap(k.r.get_center())
			break
	await wait(0.2)
	ok("and closes the pack", not gl.bag_open())
	await _tap(b.phrase[0])
	await wait(0.3)
	ok("the phrases open", gl._wheel and gl._chips.size() == 10)
	await _tap(gl._chips[0].r.get_center())
	await wait(0.2)
	ok("and one is said", not gl._wheel and g.words == Tr.t("p_calm") and g.words_t > 0.0, g.words)
	# Walking with the left thumb still works.
	var at := h.global_position
	var e := InputEventScreenTouch.new()
	e.index = 1
	e.position = gl._rest_l()
	e.pressed = true
	Input.parse_input_event(e)
	var d := InputEventScreenDrag.new()
	d.index = 1
	d.position = gl._rest_l() + Vector2(0, -70)
	Input.parse_input_event(d)
	await wait(1.2)
	ok("the thumb walks", h.global_position.distance_to(at) > 1.5, h.global_position.distance_to(at))
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await wait(0.1)
	g.hud.set_meta("bot", true)


func _body() -> void:
	await put(Vector3(-392, 0, 300))
	calm_down()
	g.pack = Bag.make(12, [["bread", 1], ["flask", 1], ["rags", 1], ["medkit", 1]])
	g.food = 40.0
	g.water = 20.0
	await wait(0.2)
	ok("eats", g.use("bread") and g.food > 70.0, g.food)
	await wait(1.1)
	ok("drinks", g.use("flask") and g.water > 80.0 and g.pack.count("flask_empty") == 1, g.water)
	await wait(1.1)
	g.bleeding = true
	h.hp = 90.0
	await wait(3.0)
	ok("bleeds", h.hp < 88.5, h.hp)
	h.bandage()
	await wait(2.6)
	ok("a bandage stops it", not g.bleeding and g.pack.count("rags") == 0, [g.bleeding, g.pack.count("rags")])
	g.water = 0.0
	var was := h.hp
	await wait(6.0)
	ok("thirst eats health", h.hp < was - 1.5, h.hp - was)
	g.water = 60.0
	g.clock = 24.0 + 0.0
	g.warm = 50.0
	await wait(4.0)
	ok("the night is cold", g.warm < 49.0 and g.land.gloom > 0.9, [g.warm, g.land.gloom])
	g.clock = 32.0
	await put(Vector3(-330, 0, 381.9))
	g.pack.add("flask_empty", 1)
	g.water = 50.0
	await wait(0.5)
	calm_down()
	ok("a well gives water", g._water_near(), h.global_position)
	g._drink()
	await wait(1.8)
	ok("and fills the flasks", g.pack.count("flask") == 2, g.pack.slots)


func _camp() -> void:
	await put(Vector3(-326, 0, 376))
	calm_down()
	g.pack = Bag.make(12, [["tent", 1], ["can", 3]])
	await wait(0.2)
	ok("no camp in a village", not g.use("tent"))
	var done := false
	for q: Vector2 in [Vector2(-392, 300), Vector2(-400, 310), Vector2(-380, 285), Vector2(-405, 290), Vector2(-415, 330), Vector2(-390, 330)]:
		if done:
			break
		await put(Vector3(q.x, 0, q.y))
		for i in 6:
			h._yaw = i * PI / 3.0
			if g.use("tent"):
				done = true
				break
	ok("a camp in the woods", done and g.camp.size() > 0, h.global_position)
	await put(g._chest_at() + Vector3(0.9, 0, 0.4))
	await wait(0.3)
	ok("its chest is at hand", g.near_box().size() > 0 and g.near_box()[1] == g.camp.chest, g.near_box())
	var v := BagView.new()
	v.game = g
	g.hud.add_child(v)
	await wait(0.2)
	v._chosen = ["pack", 0]
	v.do("over")
	ok("things go into it", g.camp.chest.count("can") == 3, g.camp.chest.slots)
	v.queue_free()
	g.clock = 24.0 * 2 + 23.0
	await wait(0.6)
	h.global_position = g.camp.at + Basis(Vector3.UP, g.camp.yaw) * Vector3(0, 0.1, 2.0)
	await wait(0.3)
	ok("sleep is offered", g.action.get("key", "") == "do_sleep", g.action.get("key", ""))
	g.act()
	await wait(3.0)
	ok("and it is morning", g.land.gloom < 0.2 and not g.talking, fposmod(g.clock, 24.0))


func _ride() -> void:
	for k: String in ["jeep", "motorbike", "truck", "mule"]:
		await put(Vector3(8, 0, 104))
		calm_down()
		var n := g._parked.size()
		g._parked.append({"kind": k, "at": g.data.on_ground(h.global_position + Vector3(1.9, 0, 0)) + Vector3(0, 0.2, 0), "yaw": 0.0, "fuel": 8.0, "id": n})
		g._wheels(true)
		await wait(0.5)
		var r: Ride
		for q in g.rides:
			if q.id == n:
				r = q
		ok(k + " can be mounted", g.action.get("key", "") == "do_ride", g.action.get("text", ""))
		g._get_on(r)
		var from := r.global_position
		var top := 0.0
		var t := 0.0
		# Along the main road, both ways.
		var road: PackedVector2Array = g.ground.roads.main
		var i := 0
		var best := INF
		for j in road.size():
			if road[j].distance_to(Vector2(from.x, from.z)) < best:
				best = road[j].distance_to(Vector2(from.x, from.z))
				i = j
		i += 2
		while t < 16.0 and i < road.size():
			var to := road[i] - Vector2(r.global_position.x, r.global_position.z)
			if to.length() < 6.0:
				i += 1
				continue
			h.stick = to.normalized()
			top = maxf(top, r.speed)
			await get_tree().physics_frame
			t += 1.0 / 60.0
		calm_down()
		ok(k + " follows the road", r.global_position.distance_to(from) > float(Ride.KINDS[k].fast) * 7.0, "%.0f m in %.0f s, top %.1f, %.2f above the ground, fuel %.1f" % [r.global_position.distance_to(from), t, top, r.global_position.y - g.data.height(r.global_position.x, r.global_position.z), r.fuel])
		ok(k + " carries him", h.global_position.distance_to(r.global_position) < 1.9 and h.hp > 0.0, h.global_position.distance_to(r.global_position))
		h.stick = Vector2.ZERO
		await wait(3.0)
		g._get_off()
		await wait(0.5)
		ok(k + " lets him down", g.riding == null and h.is_physics_processing() and h.is_on_floor(), h.global_position - r.global_position)
	# An empty tank, and a can of fuel.
	await put(Vector3(8, 0, 104))
	calm_down()
	var j := Ride.make(g, "jeep", 0, {"at": g.data.on_ground(h.global_position + Vector3(1.9, 0, 0)) + Vector3(0, 0.2, 0)})
	g.add_child(j)
	g.rides.append(j)
	j.fuel = 0.0
	g.pack = Bag.make(12, [["fuel", 1]])
	await wait(0.2)
	ok("a can fills the tank", g.use("fuel") and j.fuel == 12.0)


func _strangers() -> void:
	await put(Vector3(-60, 0, 60))
	calm_down()
	var make := func(temper: int, o: Vector3) -> Stranger:
		var q := g._newcomer(1, Vector3.ZERO)
		q.temper = temper
		q.gun = "rifle"
		q.at = g.data.on_ground(h.global_position + o)
		g.crowd[1] = q
		var s := g._stranger(q)
		q["man"] = s
		return s
	h.hp = 100.0
	var s: Stranger = make.call(Stranger.Temper.KIND, Vector3(4, 0, -4))
	await wait(1.5)
	g.say_phrase(h, "p_ally")
	await wait(1.6)
	ok("a kind man joins", s.bond == "ally" and s.side == h.side and g.team().size() == 1, s.bond)
	h.global_position = g.data.on_ground(h.global_position + Vector3(12, 0, 4)) + Vector3.UP * 0.1
	await wait(4.5)
	ok("and follows", s.global_position.distance_to(h.global_position) < 5.0, s.global_position.distance_to(h.global_position))
	s.take_hit(400.0, s.global_position + Vector3.FORWARD, null)
	await wait(0.4)
	ok("he goes down, not dead", s.alive and s.bleed > 20.0, s.bleed)
	h.global_position = s.global_position + Vector3(1.2, 0.1, 0)
	await wait(0.3)
	g.act()
	await wait(2.5)
	ok("and is helped up", s.bleed < 0.0 and s.hp > 40.0, s.hp)
	s.take_hit(400.0, s.global_position + Vector3.FORWARD, null)
	s.bleed = 0.2
	await wait(1.0)
	ok("left alone he dies and leaves his pack", not s.alive and g.piles.size() > 0, g.piles.size())
	calm_down()
	s = make.call(Stranger.Temper.WARY, Vector3(5, 0, -5))
	await wait(1.0)
	g.say_phrase(h, "p_ally")
	await wait(1.5)
	ok("a wary man does not join yet", s.bond == "calm", s.bond)
	h.aim_stick = Vector2(5, -5).normalized()
	h.steer = true
	await wait(1.0)
	ok("he can be aimed at", s.aimed_at(), h.target)
	g.say_phrase(h, "p_hands")
	await wait(1.4)
	ok("he gives up", s.bond == "beaten" and s.gun == "", s.bond)
	var n := g.piles.size()
	g.say_phrase(h, "p_drop")
	await wait(1.4)
	ok("and drops everything", g.piles.size() == n + 1 and s.bag.empty())
	h.aim_stick = Vector2.ZERO
	calm_down()
	s = make.call(Stranger.Temper.KILLER, Vector3(7, 0, -7))
	h.armour = 0.03
	s.turn_on(h)
	var fired := s.in_mag
	for i in 25:
		await wait(1.0)
		if h.hp < 100.0:
			break
	print("LOG killer: ", s.global_position.distance_to(h.global_position), " m, rounds ", fired, " -> ", s.in_mag, " shown ", s.shown, " foe ", s.foe != null, " saw ", s._saw, " low ", s.low, " flee ", s._flee)
	ok("a killer shoots", h.hp < 100.0, h.hp)
	calm_down()
	h.hp = 100.0
	# An unmet killer who says yes shows his face later.
	s = make.call(Stranger.Temper.KILLER, Vector3(6, 0, -5))
	s.met = true
	s.hear_words("p_calm")
	ok("he lies", s.bond == "calm" and s.mask > 0.0, s.mask)
	await wait(15.0)
	ok("then he turns", s.bond == "foe", s.bond)
	calm_down()
	h.hp = 100.0
	# Army and strangers are no friends.
	s = make.call(Stranger.Temper.KIND, Vector3(10, 0, 0))
	s.met = true
	s.bond = "calm"
	var a := g._soldier(h.global_position + Vector3(22, 0, 2), [], PI * 0.5)
	var t := 0
	while t < 40 and a.hp >= 100.0 and s.hp >= 100.0:
		t += 1
		await wait(1.0)
	print("LOG after ", t, " s, ", s.global_position.distance_to(a.global_position), " m, foe ", s.foe != null, " mood ", a.mood, " seen ", g.seen(s.eye(), a), " his rounds ", s.in_mag, " theirs ", a.in_mag, "/", a.spare, " low ", s.low, " way ", s._path.size(), " saw ", s._saw, " cover ", s._cover.distance_to(s.global_position), " soldier awake ", a.is_physics_processing())
	ok("strangers fight the army", a.hp < 100.0 or s.hp < 100.0 or not a.alive, [a.hp, s.hp])
	calm_down()


func _flag() -> void:
	h.armour = 0.0
	g.states.harbour = {"own": "army", "dead": {}, "gift": -9}
	await put(Vector3(-330, 0, 372))
	await wait(1.5)
	var men := 0
	for p in g.people:
		if p is Soldier and p.id.begins_with("harbour"):
			men += 1
	ok("the village has its soldiers", men == 3, men)
	for p in g.people.duplicate():
		if p is Soldier:
			p.take_hit(999.0, h.global_position, h)
	await wait(0.6)
	ok("they are dead and stay dead", g._left_in("harbour") == 0, g.states.harbour)
	ok("they leave packs", g.piles.size() >= 3, g.piles.size())
	h.global_position = g._flags.harbour + Vector3(1.3, 0.1, 0.8)
	await wait(0.5)
	for p in g.piles:
		p.bag = Bag.make(2)
	g.drops.clear()
	await wait(0.2)
	ok("the flag can be raised", g.action.get("key", "") == "do_flag", g.action.get("key", ""))
	g.act()
	await wait(4.0)
	ok("the village is free", g.states.harbour.own == "free")
	await wait(1.0)
	ok("its people come out", g._folk.get("harbour", []).size() == 2, g._folk)
	ok("and share", g.action.get("key", "") == "do_supply", g.action.get("key", ""))
	g.act()
	await wait(0.4)
	ok("once a day", int(g.states.harbour.gift) == int(g.clock / 24.0))
	# The army comes back for a place nobody frees.
	g.states.west.dead = {0: g.clock - 40.0, 1: g.clock - 2.0}
	g._refill()
	ok("ranks fill again elsewhere", g.states.west.dead.size() == 1, g.states.west.dead)


func _war() -> void:
	g.states.harbour = {"own": "free", "dead": {}, "gift": 0}
	h.hp = 100.0
	h.armour = 0.02
	await put(Vector3(-330, 0, 378))
	calm_down()
	g.war = {"zone": "harbour", "by": "army", "left": 1.0, "on": false}
	await wait(4.0)
	ok("they come", g.war.get("on", false) and g.war.men.size() == 5, g.war.get("men", []).size())
	await wait(12.0)
	var near := 0
	for m: Soldier in g.war.get("men", []):
		if is_instance_valid(m) and m.global_position.distance_to(g._flags.harbour) < 30.0:
			near += 1
	ok("towards the flag", near >= 2, near)
	for m: Variant in g.war.men.duplicate():
		if is_instance_valid(m) and m.alive:
			m.take_hit(9999.0, h.global_position, h)
	await wait(1.5)
	ok("held", g.war.is_empty() and g.states.harbour.own == "free")
	await put(Vector3(60, 0, 100))
	calm_down()
	g._rng.seed = 1
	var fell := false
	for i in 12:
		g.states.harbour.own = "free"
		g.war = {"zone": "harbour", "by": "other", "left": 0.1, "on": false}
		await wait(0.3)
		if g.states.harbour.own == "other":
			fell = true
			break
	ok("a place left alone can fall", fell)
	await put(Vector3(-330, 0, 372))
	await wait(1.5)
	var them := 0
	for p in g.people:
		if p is Stranger and p.bond == "foe":
			them += 1
	ok("the other band holds it", them == 3, them)
	calm_down()


func _keep() -> void:
	h.hp = 77.0
	h.armour = 0.4
	g.food = 33.0
	g.clock = 40.25
	g.pack = Bag.make(20, [["can", 2], ["rounds", 17]])
	g.worn = {"coat": true}
	await put(Vector3(-200, 0, 200))
	calm_down()
	var at := h.global_position
	g._save()
	var mag := h.in_mag
	await begin(Land.read())
	await wait(0.5)
	ok("a saved land comes back", h.global_position.distance_to(at) < 1.5 and absf(h.hp - 77.0) < 2.0 and absf(g.food - 33.0) < 1.0 and g.pack.count("rounds") == 17 and g.pack.room == 20 and g.worn.has("coat") and h.in_mag == mag and h.gun == "rifle", [h.global_position.distance_to(at), h.hp, g.food, g.pack.slots])
	ok("the flags too", g.states.has("harbour") and g._parked.size() >= 18, [g.states.harbour.own, g._parked.size()])
	# A save of the older land: what lay where rock stands now moves aside, onto the ground.
	var old := Land.read()
	old.erase("shape")
	var rock := Vector3.ZERO
	for q in g.ground.blocked.size():
		if g.ground.blocked[q] and q % 1025 > 200 and q % 1025 < 300 and q / 1025 > 350:
			rock = Vector3(q % 1025 - 512, 30.0, q / 1025 - 512)
			break
	old["at"] = rock
	old["camp"] = {"at": rock + Vector3(6, 0, 0), "yaw": 0.3, "chest": [28, [["can", 3]]]}
	await begin(old)
	await wait(0.5)
	ok("an older save finds its place on the new land", g.data.is_free(h.global_position) and g.data.is_free(g.camp.at) and absf(g.camp.at.y - g.data.height(g.camp.at.x, g.camp.at.z)) < 0.3 and h.hp > 74.0 and g.camp.at.distance_to(rock) < 60.0, [rock, h.global_position, g.camp.at, h.hp])


func _fall() -> void:
	h.armour = 0.4
	await put(Vector3(-200, 0, 200))
	calm_down()
	g.pack = Bag.make(12, [["can", 2], ["medkit", 1]])
	var at := h.global_position
	var ended := [false]
	g.finished.connect(func(_w: bool, _s: Dictionary) -> void: ended[0] = true)
	h.take_hit(900.0, at + Vector3.FORWARD, null)
	await wait(3.2)
	ok("he falls", ended[0] and Land.read().get("dead", false))
	var beds := Land.beds(Land.read())
	ok("he can choose where to wake", beds.has("shore"), beds)
	var k := Land.read()
	k["wake"] = beds[0]
	await begin(k)
	await wait(0.5)
	ok("he wakes with an old revolver and next to nothing", h.gun == "pistol" and h.in_mag == 6 and h.spare == 12 and g.pack.count("medkit") == 0 and h.hp >= 99.0, g.pack.slots)
	var mine := false
	for q in g.piles:
		if q.mine and q.bag.count("medkit") == 1 and q.bag.count("rifle") == 1 and q.at.distance_to(at) < 3.0:
			mine = true
	ok("his things lie where he fell", mine)
	# And when a stranger did it, he has them.
	await put(Vector3(-60, 0, 60))
	calm_down()
	g.pack = Bag.make(12, [["medkit", 1]])
	var q := g._newcomer(1, Vector3.ZERO)
	q.temper = Stranger.Temper.KILLER
	q.gun = "rifle"
	q.at = g.data.on_ground(h.global_position + Vector3(5, 0, -5))
	g.crowd[1] = q
	var s := g._stranger(q)
	q["man"] = s
	s.turn_on(h)
	h.take_hit(900.0, s.global_position, s)
	await wait(3.0)
	var kept := Land.read()
	ok("the killer takes everything", kept.crowd[1].get("thief", false) and Bag.back(kept.crowd[1].bag).count("medkit") >= 1 and kept.stats.thief == s.called, kept.stats.get("thief", ""))


# ---------------------------------------------------------------- what the audit of 0.13 found (30 Dec 2026)

func _alone() -> void:
	g._patrol_t = 9999.0
	g._meet_t = 9999.0
	for q in g.crowd:
		q["gone"] = 99999.0
	calm_down()


func _off(z: String, d: float) -> Vector3:
	for k in 36:
		var p: Vector3 = g._flags[z] + Vector3(cos(k * TAU / 36.0), 0, sin(k * TAU / 36.0)) * d
		if g.data.is_free(p):
			return p
	return g._flags[z] + Vector3(d, 0, 0)


func _theirs() -> Array:
	return g.people.filter(func(p: Person) -> bool: return p is Stranger and p.alive and p.has_meta("spot"))


## A place another band has taken: it can be won back, and they do not forget who their enemy is.
func _band() -> void:
	Keep.drop(Land.FILE)
	await begin({"mode": "land"})
	await wait(1.0)
	for z: String in ["west", "town"]:
		h.armour = 0.0
		h.hp = 100.0
		var first: Dictionary = g._spots.filter(func(q: Dictionary) -> bool: return q.zone == z)[0]
		await put(first.at + Vector3(0, 0, 40.0))
		_alone()
		g.states[z] = {"own": "other", "dead": {}, "gift": -9}
		h.low = true
		await wait(20.0)
		h.low = false
		var them := _theirs()
		ok("a band holds " + z, them.size() in [1, 2, 3] and g._left_in(z) == 3, [them.size(), g._left_in(z)])
		var s: Stranger = them[0]
		s.foe = null
		ok("and stays where it stands", s.global_position.distance_to(s.post) < 6.0, s.global_position.distance_to(s.post))
		h.global_position = g.data.on_ground(s.global_position + s.forward() * 6.0) + Vector3(0, 0.1, 0)
		await wait(2.0)
		ok("they know the hero again", s.foe == h or g._heat > 0.0, s.foe)
		h.global_position = g.data.on_ground(g._flags[z] + Vector3(1.4, 0, 0)) + Vector3(0, 0.1, 0)
		await wait(4.0)
		for s2 in g._spots:
			# A town is wide: he goes round to each of them.
			if s2.zone == z and int(s2.i) < Land.BAND and not g.states[z].dead.has(s2.i):
				h.global_position = g.data.on_ground(s2.at + Vector3(0, 0, 36)) + Vector3(0, 0.1, 0)
				await wait(2.5)
				for p in _theirs():
					p.take_hit(9999.0, h.global_position, h)
				await wait(0.5)
		h.global_position = g.data.on_ground(g._flags[z] + Vector3(1.4, 0, 0)) + Vector3(0, 0.1, 0)
		for q in g.piles:
			q.bag = Bag.make(2)
		g.drops.clear()
		await wait(0.6)
		ok("all three dead: the flag can be raised", g._left_in(z) == 0 and g.action.get("key", "") == "do_flag", [g._left_in(z), g.action.get("key", "")])
	# He walks away while they stand there: they are put away without a word.
	g.states.west = {"own": "other", "dead": {}, "gift": -9}
	await put(_off("west", 40.0))
	calm_down()
	await wait(3.0)
	for p in _theirs():
		p.foe = null
	h.global_position = g.data.on_ground(g._flags.harbour) + Vector3(0, 0.1, 0)
	g.land.settle(h.global_position)
	await wait(2.0)
	ok("far away they are put away", _theirs().is_empty(), _theirs().size())


## An attack that nobody stops takes the place; it goes on after a pause; a hero at the flag stops it.
func _siege() -> void:
	Keep.drop(Land.FILE)
	await begin({"mode": "land"})
	await wait(1.0)
	for by: String in ["army", "other"]:
		h.armour = 0.0
		h.hp = 100.0
		g.bleeding = false
		await put(_off("west", 68.0))
		_alone()
		h.low = true
		g.states.west = {"own": "free", "dead": {}, "gift": 0}
		g.war = {"zone": "west", "by": by, "left": 0.05, "on": false}
		await wait(3.0)
		ok("%s: they come though the hero is 68 m off" % by, g.war.get("on", false) and g.war.men.size() >= 3, g.war)
		var t := 3.0
		while g.war.size() and t < 150.0:
			await wait(1.0)
			g.bleeding = false
			g.food = 80.0
			g.water = 80.0
			h.hp = 100.0
			t += 1.0
		ok("%s: they stay at the flag and take it" % by, g.states.west.own == by and t > 40.0 and t < 150.0, [t, g.states.west.own])
		if by == "other":
			ok("and hold it", _theirs().size() == 3, _theirs().size())
	h.low = false
	calm_down()
	g.states.west = {"own": "free", "dead": {}, "gift": 0}
	g.war = {"zone": "west", "by": "army", "left": 100.0, "on": false}
	g._save()
	await begin(Land.read())
	await wait(0.5)
	ok("an attack on its way is still coming after a pause", g.war.get("zone", "") == "west" and g.war.left > 90.0, g.war)
	g.war = {}
	# Sleep is no meal.
	h = g.hero
	_alone()
	g.clock = 22.0
	g.food = 0.0
	g.water = 0.0
	h.hp = 20.0
	await g._sleep()
	ok("nobody sleeps his hunger away", g.food <= 0.0 and g.water <= 0.0 and h.hp <= 20.0, [g.food, g.water, h.hp])
	g.food = 60.0
	g.water = 60.0
	g.clock = 46.0
	calm_down()
	await g._sleep()
	ok("a fed man heals", h.hp > 60.0 and g.food < 60.0, [g.food, h.hp])


## Saves that were cut short, and the story that asks before it is thrown away.
## 0.15: the camp that grows.
func _targets() -> void:
	g.states.base = {"own": "army", "dead": {}, "gift": -9}
	var f := g.front
	ok("five things to blow up", Front.TARGETS.keys().all(func(k: String) -> bool: return f.at(k) != Vector3.INF), f._at)
	ok("whole: help comes and convoys roll", f.wired() and f.rolling())
	var many := g._left_in("base")
	await put(f.at("mast") + Vector3(1.6, 0, 1.2))
	calm_down()
	_alone()
	h.armour = 0.0
	h.low = false
	h.grenades = 0
	g.pack = Bag.make(12)
	await wait(0.5)
	ok("with empty hands nothing", g.action.get("key", "") != "do_blow", g.action.get("key", ""))
	g.pack.add("charge", 1)
	await wait(0.3)
	ok("a charge will do", g.action.get("key", "") == "do_blow", g.action.get("key", ""))
	g.act()
	await wait(3.0)
	calm_down()
	ok("the fuse burns", g.nades.size() == 1 and g.pack.count("charge") == 0, g.nades)
	h.global_position += Vector3(14, 0.3, 12)
	await wait(6.5)
	ok("the mast is down", f.broken.has("mast") and not f.wired() and h.alive, f.broken)
	var seen := 0
	for m: MeshInstance3D in g.land.get_node("Valley").find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("target") and m.get_meta("what") == "mast" and m.material_override != null:
			seen += 1
	ok("and lies there black", seen == 1, seen)
	calm_down()
	_alone()
	g._queue.clear()
	var s := g._soldier(g.open_spot(h.global_position + Vector3(12, 0, 0)) * Vector3(1, 0, 1), [], 0.0, "smg", "officer")
	g.alarm(s)
	await wait(1.0)
	var help := g.people.filter(func(p: Person) -> bool: return p is Soldier and p.squad == "help").size()
	ok("the whistle brings nobody", help == 0, help)
	calm_down()
	f.fall("plane_a")
	f.fall("plane_b")
	ok("each plane takes three men away", g._left_in("base") == many - 6, [many, g._left_in("base")])
	g.states.west.own = "free"
	g.states.east.own = "free"
	ok("each free village two", g._left_in("base") == many - 10, g._left_in("base"))
	g.states.west.own = "army"
	g.states.east.own = "army"
	g.convoy._end()
	f.fall("fuel_base")
	ok("they still come from the town", g.convoy.plan() and g.convoy.from == "town", g.convoy.from)
	g.convoy._end()
	f.fall("fuel_town")
	ok("and then no more", not g.convoy.plan() and not f.rolling() and not "convoy" in g.market.news(), g.market.news())
	await put(Vector3(-392, 0, 300))
	calm_down()
	g._store(false)
	await begin(Land.read())
	await wait(0.4)
	ok("after a load it is still broken", g.front.broken.size() == 5, g.front.broken.keys())
	g.clock += 80.0
	g._hourly()
	ok("three days later they have mended it", g.front.broken.is_empty() and g.front.wired(), g.front.broken.keys())
	g.war = {}


func _village() -> void:
	calm_down()
	g.war = {}
	g.states.west = {"own": "free", "dead": {}, "gift": 999}
	g.states.east = {"own": "free", "dead": {}, "gift": 999}
	g._banner("west")
	h.armour = 0.0
	h.low = false
	g.pack = Bag.make(20, [["rifle", 1], ["medkit", 1], ["can", 6], ["wood", 8]])
	await put(g._flags.west + Vector3(6, 0, 4))
	await wait(2.0)
	var men: Array = g._folk.get("west", [])
	ok("two people come out", men.size() == 2 and is_instance_valid(men[0]), men.size())
	h.global_position = men[0].global_position + Vector3(1.2, 0.1, 0.6)
	await wait(0.5)
	ok("he can give them a gun", g.action.get("key", "") == "do_arm", g.action.get("key", ""))
	g.act()
	await wait(0.6)
	ok("one of them is armed", g.front.arms("west") == 1 and men[0].fighting and men[0].gun == "rifle" and g.pack.count("rifle") == 0, [g.front.arms("west"), men[0].gun])
	ok("the village falls less easily", g.front.falls("west") < 0.5, g.front.falls("west"))
	g.pack.add("rifle", 1)
	g.front.arm("west")
	g.pack.add("rifle", 1)
	g.front.arm("west")
	await wait(0.4)
	ok("three guns, three men", g._folk.west.size() == 3 and g._folk.west[2].fighting, g._folk.west.size())
	var s := g._soldier(g.open_spot(men[0].global_position + Vector3(10, 0, 1)) * Vector3(1, 0, 1), [], 0.0)
	s.alert(men[0].global_position, men[0])
	var t := 0.0
	while s.alive and not s.yielded and t < 40.0:
		await wait(0.5)
		t += 0.5
	ok("they defend themselves", not s.alive or s.hp < 100.0, [t, s.hp])
	calm_down()
	g._folk.clear()
	await wait(2.0)
	men = g._folk.west
	ok("armed when they come out again", men.size() == 3 and men[2].gun != "")
	h.global_position = men[0].global_position + Vector3(1.2, 0.1, 0.6)
	for what: String in ["medicine", "food", "wood"]:
		g.front.jobs["west"] = {"what": what, "day": int(g.clock / 24.0), "state": "open", "got": 0}
		await wait(0.4)
		ok("they ask for " + what, g.action.get("key", "") == "do_help", g.action.get("key", ""))
		g.act()
		await wait(0.3)
		ok("he can hand it over", g.action.get("key", "") == "do_give" and g.side_line() != "", [g.action.get("key", ""), g.side_line()])
		var before := g.piles.size()
		g.act()
		await wait(0.3)
		ok("and is paid", g.piles.size() == before + 1 and g.front.jobs.west.state == "done", g.piles.size() - before)
		g.piles.clear()
	g.front.jobs["west"] = {"what": "letter", "day": int(g.clock / 24.0), "state": "on", "got": 0, "to": "east"}
	await wait(0.3)
	ok("the letter is not for them", g.action.get("key", "") != "do_letter", g.action.get("key", ""))
	await put(g._flags.east + Vector3(6, 0, 4))
	await wait(2.0)
	men = g._folk.east
	h.global_position = men[0].global_position + Vector3(1.2, 0.1, 0.6)
	await wait(0.4)
	ok("but for these", g.action.get("key", "") == "do_letter", g.action.get("key", ""))
	g.act()
	ok("delivered", g.front.jobs.west.state == "done")
	g.front.jobs["west"] = {"what": "hunt", "day": int(g.clock / 24.0), "state": "on", "got": 4}
	calm_down()
	s = g._soldier(g.open_spot(h.global_position + Vector3(7, 0, 1)) * Vector3(1, 0, 1), [], 0.0)
	await wait(0.2)
	s.take_hit(999.0, h.global_position, h)
	await wait(0.2)
	ok("five soldiers", g.front.ready("west"), g.front.jobs.west)
	ok("and he is spoken of", g.front.fame >= Front.FAME_JOIN, g.front.fame)
	g._fall_of("west", "army")
	ok("lost: the guns are lost too", g.front.arms("west") == 0)
	calm_down()
	g._folk.clear()


func _learn() -> void:
	await put(Vector3(-392, 0, 300))
	calm_down()
	_alone()
	h.armour = 0.0
	var f := g.front
	for w: String in f.learnt:
		f.learnt[w] = 0.0
	f.told.clear()
	for i in 10:
		var s := g._soldier(g.open_spot(h.global_position + Vector3(27, 0, i - 5)) * Vector3(1, 0, 1), [], 0.0)
		s.take_hit(999.0, h.global_position, h)
	ok("ten from afar and they know", f.level("far") == 1 and f.level("knife") == 0 and f.told.get("far", 0) == 1, f.learnt)
	ok("they see farther", is_equal_approx(f.eyes(0.0), 1.1), f.eyes(0.0))
	for i in 16:
		f.note("knife")
	var wary := 0
	for i in 20:
		var s := g._soldier(Vector3(-380, 0, 290 + i), [], 0.0)
		wary += 1 if s.wary else 0
	ok("they watch their backs", f.level("knife") == 2 and wary > 11, wary)
	calm_down()
	f.fall("mast")
	ok("without a radio it is mostly forgotten", f.level("far") == 0 and f.level("knife") == 0, f.learnt)
	f.broken.clear()
	ok("the map says so", f.lines().size() >= 2, f.lines())


func _sky() -> void:
	await put(Vector3(-392, 0, 300))
	calm_down()
	_alone()
	var w := g.weather
	w.forced = Weather.CLEAR
	w.k = 0.0
	await wait(1.2)
	var end: float = g.land.env.fog_depth_end
	w.forced = Weather.MIST
	await wait(16.0)
	ok("mist", w.k > 0.95 and g.land.env.fog_depth_end < end * 0.6 and w.dim() < 0.65, [end, g.land.env.fog_depth_end])
	w.forced = Weather.RAIN
	await wait(31.0)
	ok("then rain", w.raining() > 0.9 and w.hush(false) < 0.6 and w._drops.emitting, [w.kind, w.k])
	g.warm = 80.0
	await wait(3.0)
	ok("it is cold", g.warm < 80.0 or land_night(), g.warm)
	w.forced = Weather.CLEAR
	await wait(16.0)
	ok("and it passes", w.k == 0.0 and is_equal_approx(g.land.env.fog_density, w._thick), w.k)
	var kinds := {}
	for i in 60:
		w.forced = -1
		kinds[w.sky(20.0 + i * 5.0)] = 1
	ok("every kind comes", kinds.size() == 3, kinds.keys())
	w.forced = Weather.CLEAR


func land_night() -> bool:
	return g.land.gloom > 0.5


func _last() -> void:
	calm_down()
	_alone()
	g.war = {}
	h.armour = 0.0
	g.front.broken.clear()
	for z: String in ["harbour", "west", "cross"]:
		g.states[z] = {"own": "free", "dead": {}, "gift": 999, "arms": 1}
	g.states.east = {"own": "army", "dead": {}, "gift": -9}
	g.states.high = {"own": "army", "dead": {}, "gift": -9}
	g.states.town = {"own": "army", "dead": {}, "gift": -9}
	g.states.base = {"own": "free", "dead": {}, "gift": 999}
	ok("three villages are not enough", not g.front.ripe())
	g.states.east = {"own": "free", "dead": {}, "gift": 999}
	ok("four are", g.front.ripe())
	await put(g._flags.base + Vector3(3, 0, 3))
	calm_down()
	g.front.call_last()
	ok("the last battle is called", g.war.get("last", false) and g.war.left > 60.0, g.war)
	g._store(false)
	await begin(Land.read())
	g.weather.forced = Weather.CLEAR
	h.armour = 0.0
	ok("kept over a load", g.war.get("last", false), g.war)
	for n in 3:
		g.war.left = 0.1
		await wait(3.5)
		ok("wave %d comes" % (n + 1), g.war.on and int(g.war.wave) == n and g.war.men.size() == Front.WAVES[n].size(), [g.war.wave, g.war.men.size()])
		if n == 0:
			await wait(1.0)
			ok("the villages have sent men", g.front.allies.size() == 4, g.front.allies.size())
		for m: Soldier in g.war.men.duplicate():
			if is_instance_valid(m) and m.alive:
				m.take_hit(999.0, h.global_position, h)
			await wait(0.1)
		await wait(0.6)
	var end := {}
	g.finished.connect(func(won: bool, st: Dictionary) -> void: end.merge({"won": won, "st": st}))
	await wait(7.0)
	ok("the land is free", end.get("won", false) and Land.read().get("won", false), end)
	ok("the screen says so", main._screen == "end")
	var chest := g.camp.size()
	await begin(Land.read())
	await wait(0.5)
	ok("a new season", g.front.season == 2 and g.states.base.own == "army" and g._flags.keys().all(func(z: String) -> bool: return g.states[z].own == "army"), g.front.season)
	ok("with his pack and his camp", g.camp.size() == chest and not g.over and h.alive and g.stats.kills == 0, [g.pack.slots.size(), g.stats])
	ok("and an army that remembers", g.front.level("far") == 1 and g.front.level("night") == 1)
	g._save()
	await begin(Land.read())
	ok("only once", g.front.season == 2, g.front.season)


func _build() -> void:
	await put(Vector3(-392, 0, 300))
	_alone()
	calm_down()
	h.armour = 0.0
	g.camp = {"at": g.open_spot(Vector3(-392, 0, 292)), "yaw": 0.0, "chest": Bag.make(Camp.STORE, [["wood", 20], ["scrap", 14], ["rags", 6]]), "built": [], "guards": []}
	g._raise_camp()
	g.pack = Bag.make(20, [["wood", 10], ["grenade", 1]])
	await put(g._hearth() + Vector3(1.2, 0, 0.6))
	await wait(0.5)
	ok("the camp opens at the fire", g.action.get("key", "") == "do_camp", g.action.get("key", ""))
	g.act()
	await wait(0.4)
	var v := (g.hud as LandHud).view as CampView
	ok("what can be built is shown", v != null and v._keys.any(func(k: Dictionary) -> bool: return k.do == "build:store"), v._keys.map(func(k: Dictionary) -> String: return k.do) if v else [])
	v.do("build:store")
	ok("a bigger store", g.camping.built("store") and g.camp.chest.room == Camp.BIG_STORE and g.pack.count("wood") == 4, [g.camp.chest.room, g.pack.count("wood")])
	v.do("build:bench")
	v.do("make:0")
	ok("the bench makes rounds", g.pack.count("rounds") >= 10, g.pack.slots)
	v.do("make:4")
	ok("and a charge out of a grenade", g.pack.count("charge") == 1 and g.pack.count("grenade") == 0, g.pack.slots)
	v.do("build:post")
	v.do("build:stable")
	ok("post and stable", g.camping.built("post") and g.camping.built("stable"), g.camp.built)
	var mules := 0
	for q in g._parked:
		if q.kind == "mule" and not q.has("gone") and q.at.distance_to(g.camp.at) < 25.0:
			mules += 1
	ok("a mule stands there", mules == 1, mules)
	g.camping.morning()
	ok("one, not two", g._parked.filter(func(q: Dictionary) -> bool: return q.kind == "mule" and not q.has("gone") and q.at.distance_to(g.camp.at) < 25.0).size() == 1)
	v.do("close")
	await wait(0.2)
	# A friend stays.
	var q := g._newcomer(2, h.global_position)
	q.at = g.open_spot(h.global_position + Vector3(1.5, 0, 1))
	q.temper = Stranger.Temper.KIND
	g.crowd[2] = q
	var s := g._stranger(q)
	q["man"] = s
	s.join_hero()
	await wait(0.4)
	ok("he would stay", g.camping.willing() == s)
	g.camping.post_man(s)
	await wait(0.6)
	ok("and stands guard, armed", g.camping.guards().size() == 1 and g.camping._men.size() == 1 and g.camping._men[0].gun != "" and g.team().is_empty(), [g.camping.guards(), g.team().size()])
	var r := g._soldier(g.open_spot(g.camping._men[0].global_position + Vector3(9, 0, 2)) * Vector3(1, 0, 1), [], 0.0)
	r.hp = 60.0
	r.alert(g.camping._men[0].global_position, g.camping._men[0])
	var t := 0.0
	while r.alive and not r.yielded and t < 40.0:
		await wait(0.5)
		t += 0.5
	ok("he shoots at soldiers who come", not r.alive or r.hp < 60.0, [t, r.hp])
	for w: String in ["bread", "can", "dates"]:
		g.camp.chest.take(w, 99)
	g.camp.chest.add("bread", 1)
	g.camping.morning()
	ok("he eats", g.camp.chest.count("bread") == 0 and g.camping.guards()[0].hungry == 0)
	g._save()
	await begin(Land.read())
	await wait(0.8)
	ok("all of it is kept", g.camp.built.size() == 4 and g.camp.chest.room == Camp.BIG_STORE and g.camping.guards().size() == 1 and g.camping._men.size() == 1, [g.camp.built, g.camping.guards()])
	g.camping.morning()
	g.camping.morning()
	ok("two hungry days and he is gone", g.camping.guards().is_empty() and g.camping._men.is_empty())
	ok("thieves: with a net half as often", is_equal_approx(g.camping.risk(), 1.0) and g.camping.build("net") and is_equal_approx(g.camping.risk(), 0.5), g.camping.risk())
	g.camp.chest.slots.clear()
	g.pack = Bag.make(12)
	g._strike_camp()
	ok("half of the wood comes back", g.camp.is_empty() and g.piles.any(func(p: Dictionary) -> bool: return p.bag.count("wood") >= 12), g.piles.map(func(p: Dictionary) -> Array: return p.bag.slots))
	# A woodpile.
	var w: Dictionary = g._woods[0]
	g.emptied.erase(w.id)
	await put(w.at + Vector3(1.6, 0, 0.6))
	calm_down()
	g.drops.clear()
	await wait(0.6)
	h.global_position = g.data.on_ground(w.at + Vector3(1.6, 0, 0.6)) + Vector3(0, 0.1, 0)
	await wait(0.6)
	ok("a woodpile gives wood", g.action.get("key", "") == "do_wood", g.action.get("key", ""))
	g.act()
	await wait(2.3)
	ok("once", g.pack.count("wood") == int(w.n) and g._wood.is_empty(), g.pack.slots)


## 0.15: a soldier who gives up in a village counts as gone from it, leaves his pack and tells what he knows.
func _give() -> void:
	g.states.harbour = {"own": "army", "dead": {}, "gift": -9}
	await put(Vector3(-330, 0, 372))
	_alone()
	h.armour = 0.0
	await wait(1.2)
	var men := g.people.filter(func(p: Person) -> bool: return p is Soldier and p.id.begins_with("harbour"))
	var n := g._left_in("harbour")
	var piles := g.piles.size()
	g.spies = {}
	(men[0] as Soldier).surrender()
	await wait(0.3)
	ok("one fewer holds the village", g._left_in("harbour") == n - 1 and g.piles.size() == piles + 1, [n, g._left_in("harbour")])
	for p in g.people.duplicate():
		if p is Soldier:
			g._put_away(p)
	h.global_position = men[0].global_position + Vector3(1.0, 0.1, 0)
	await wait(0.4)
	ok("he can be asked", g.action.get("key", "") == "do_ask", g.action.get("key", ""))
	for w: String in Officers.ORDER:
		g.officers.all[w].known = true
	g.act()
	await wait(2.0)
	ok("and tells how many hold the nearest place", g.told_t > 50.0 and g.spies.size() == 1, g.spies)


## 0.14.2: strangers mind a shot, the deep pouch counts here too, a killer can be struck down.
func _hands() -> void:
	await put(Vector3(-250, 0, 230))
	_alone()
	calm_down()
	h.armour = 0.0
	var did := []
	for t: int in [Stranger.Temper.KIND, Stranger.Temper.WARY, Stranger.Temper.KILLER]:
		var q := g._newcomer(700 + t, h.global_position)
		q.at = g.open_spot(h.global_position + Vector3(0, 0, -17 if t != Stranger.Temper.KILLER else -26))
		q.temper = t
		q.gun = "rifle"
		q.met = true
		q.bond = "calm"
		var s := g._stranger(q)
		await wait(0.5)
		var from := s.global_position
		g.noise(h.global_position, 36.0, h, true)
		await wait(2.5)
		did.append([s.low, s.global_position.distance_to(from), s.global_position.distance_to(h.global_position) - from.distance_to(h.global_position)])
		g._put_away(s)
	ok("a gentle man runs from a shot", did[0][2] > 4.0, did[0])
	ok("a wary one gets down", did[1][0] and did[1][1] < 2.0, did[1])
	ok("a killer comes to see", did[2][2] < -2.0, did[2])
	var q := g._newcomer(710, h.global_position)
	q.at = g.open_spot(h.global_position + Vector3(1.4, 0, 0))
	q.temper = Stranger.Temper.KILLER
	var s := g._stranger(q)
	s.global_position = g.data.on_ground(h.global_position + Vector3(1.3, 0, 0)) + Vector3(0, 0.05, 0)
	s.turn_on(h)
	h._yaw = Person.yaw_of(Vector3(1, 0, 0))
	h.guns = {}
	h.gun = ""
	h.arm("")
	await wait(0.3)
	var n := 0
	while s.alive and n < 8:
		h._yaw = Person.yaw_of(s.global_position - h.global_position)
		h.global_position = s.global_position - (s.global_position - h.global_position).normalized() * 1.3
		await get_tree().physics_frame
		await get_tree().physics_frame
		if g.action.get("key", "") == "do_butt":
			g.act()
			n += 1
		await wait(0.85)
	ok("bare hands are enough for a killer", not s.alive and n <= 4, [n, s.hp, g.action.get("key", "")])
	Gear.set_block_signals(true)
	var had: Dictionary = Gear.have
	Gear.have = {"pouch": 2}
	g._save()
	var k := Land.read()
	k["wake"] = "shore"
	await begin(k)
	await wait(0.3)
	Gear.have = had
	ok("the deep pouch counts here too", h.grenades == 2 and h.bandages == 3, [h.grenades, h.bandages])


func _disk() -> void:
	var f := "user://keep_test.dat"
	Keep.drop(f)
	ok("nothing saved, nothing read", Keep.read(f).is_empty())
	Keep.write(f, {"n": 1})
	Keep.write(f, {"n": 2})
	ok("the last one is read", Keep.read(f).get("n") == 2)
	var raw := FileAccess.get_file_as_bytes(f)
	for part in [raw.size() / 2, 2, 0]:
		var w := FileAccess.open(f, FileAccess.WRITE)
		w.store_buffer(raw.slice(0, part))
		w.close()
		ok("cut short at %d of %d: the one before" % [part, raw.size()], Keep.read(f).get("n") == 1, Keep.read(f))
	Keep.write(f, {"n": 3})
	ok("and it goes on from there", Keep.read(f).get("n") == 3 and not FileAccess.file_exists(f + ".new"))
	DirAccess.rename_absolute(f, f + ".new")
	ok("stopped between two names", Keep.read(f).get("n") == 3)
	Keep.drop(f)
	ok("thrown away", Keep.read(f).is_empty())
	Keep.write(Game.SAVE, {"step": 7, "chapter": 1})
	main._title()
	await get_tree().process_frame
	main._from_start(2, main._title)
	await get_tree().process_frame
	ok("a story kept is not replaced without asking", main.game == null and main._screen == "gear" and main._saved().step == 7, main._screen)
	Keep.drop(Game.SAVE)
	await main.play({"chapter": 1})
	main.game.over = true
	main._end(true, {"time": 1.0, "kills": 0, "shots": 0, "seen": 1, "letters": []})
	ok("after chapter one comes chapter two", main._saved().get("chapter", 0) == 2, main._saved())
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await get_tree().process_frame
	ok("back leads from the end to the title", main._screen == "title", main._screen)
	Keep.drop(Game.SAVE)


# ---------------------------------------------------------------- 0.14: the convoy, the smugglers, the pocket

func _crew() -> Array:
	return g.convoy.men.values().filter(func(m: Variant) -> bool: return is_instance_valid(m) and m.alive)


## Sets the hero down beside its road, s metres along, and waits until it is near.
func _lie_in_wait(ahead: float, side: float) -> void:
	var c := g.convoy
	c.left = 0.0
	c.at = 60.0
	var s := 60.0 + ahead
	while g.ground.zone_at(c.spot(s), 40.0) != "" and s < c.total() - 60.0:
		s += 10.0
		c.at += 10.0
	var out := Basis(Vector3.UP, c.way(s)) * Vector3(side, 0, 0)
	await put(g.open_spot(c.spot(s) + out))
	_alone()


func _convoy() -> void:
	Keep.drop(Land.FILE)
	await begin({"mode": "land"})
	await wait(1.0)
	h.armour = 0.0
	var c := g.convoy
	_alone()
	ok("none at once", not c.active() and c.next > g.clock + 1.0, c.next)
	# The net of roads joins every place with every other.
	var short := []
	for a: String in g._flags:
		for b: String in g._flags:
			if a != b:
				var w := c.route(a, b)
				if w.size() < 20 or w[-1].distance_to(Vector2(g._flags[b].x, g._flags[b].z)) > 60.0:
					short.append([a, b, w.size()])
	ok("a road from every place to every other", short.is_empty(), short)
	c.next = g.clock
	await wait(0.3)
	ok("the news comes first", c.phase == Convoy.WAITING and c.left > 100.0 and g.side_line() != "", [c.from, c.to, c.line.size()])
	# It drives past a man who hides.
	await _lie_in_wait(120.0, 26.0)
	h.low = true
	var top := 0
	var far := 0.0
	var fast := 0.0
	var t := 0.0
	var gap := [999.0, 0.0]
	while c.active() and t < 60.0:
		await wait(0.25)
		t += 0.25
		top = maxi(top, _crew().size())
		if c.truck and c._due == 0:
			if c.phase == Convoy.GO:
				var p := c.truck.global_position
				far = maxf(far, p.distance_to(c.spot(c._s[c.truck])))
				fast = maxf(fast, c.truck.speed)
				gap = [minf(gap[0], p.distance_to(c.jeep.global_position)), maxf(gap[1], p.distance_to(c.jeep.global_position))]
		elif top > 0 and c.truck == null:
			break
	ok("it comes by with six men", top == 6, top)
	ok("on its road, one behind the other", far < 5.0 and fast > 4.0 and gap[0] > 5.0 and gap[1] < 34.0, [far, fast, gap])
	ok("and is gone again, men and all", c.active() and c.truck == null and _crew().is_empty() and c.crew.size() == 6, [c.phase, c.at, t])
	# An ambush: a shot at the driver.
	await _lie_in_wait(120.0, 9.0)
	t = 0.0
	while t < 40.0 and (c.truck == null or c._due > 0 or c.truck.global_position.distance_to(h.global_position) > 22.0):
		await wait(0.1)
		t += 0.1
	var driver: Soldier = c.men[2]
	driver.take_hit(999.0, h.global_position, h)
	await wait(0.3)
	ok("the driver drops beside his truck", not driver.alive and driver.ride == null and driver.global_position.distance_to(c.truck.global_position) < 5.0 and driver.global_position.y - g.data.height(driver.global_position.x, driver.global_position.z) < 0.4)
	await wait(4.0)
	var seated := _crew().filter(func(m: Soldier) -> bool: return m.seated).size()
	ok("the others get down and look for him", c.phase == Convoy.FIGHT and seated == 0 and _crew().size() == 5, [c.phase, seated, _crew().size()])
	for m in _crew():
		m.take_hit(9999.0, h.global_position, h)
	await wait(0.6)
	ok("it is his", not c.active() and c.next > g.clock + 10.0)
	var truck: Ride = null
	for r in g.rides:
		if r.kind == "truck" and r.global_position.distance_to(h.global_position) < 40.0:
			truck = r
	ok("the truck stays, with what it carried", truck != null and truck.trunk.count("medkit") == 2 and truck.trunk.count("rounds") >= 40, truck.trunk.slots if truck else [])
	h.global_position = truck.global_position + Basis(Vector3.UP, truck.yaw) * Vector3(2.0, 0, 0)
	await wait(0.4)
	ok("he can open it", g.near_box().size() == 2 and g.near_box()[1] == truck.trunk)
	g.pack = Bag.make(20)
	truck.trunk.add("lmg", 1)
	(g.hud as LandHud).open_bag()
	await get_tree().process_frame
	g.hud.view.do("all")
	g.hud.view.do("close")
	await wait(0.3)
	ok("and take the machine gun", h.guns.has("lmg") and h.spare == g.pack.count("rounds"), [h.guns.keys(), h.gun, h.spare])
	h.equip("lmg")
	g._even(true)
	h.reload()
	await wait(5.2)
	ok("which loads from the rifle rounds", h.in_mag > 20, h.in_mag)
	g._get_on(truck)
	await wait(0.3)
	ok("he drives it away", g.riding == truck and truck.fuel > 5.0, truck.fuel)
	g._save()
	var id := truck.id
	await begin(Land.read())
	await wait(0.6)
	h.armour = 0.0
	c = g.convoy
	ok("it is still his after a pause", g.riding != null and g.riding.id == id and g.riding.kind == "truck" and h.guns.has("lmg"), g.riding)
	g._get_off()
	# A car across the road, and nobody to be found.
	c.plan()
	await _lie_in_wait(120.0, 40.0)
	h.low = true
	t = 0.0
	while t < 40.0 and (c.truck == null or c._due > 0):
		await wait(0.1)
		t += 0.1
	var bar := Ride.make(g, "truck", g.free_slot(), {"at": c.spot(c._s[c.jeep] + 26.0) + Vector3(0, 0.3, 0), "yaw": c.way(c._s[c.jeep] + 26.0) + PI * 0.5, "fuel": 9.0})
	g._parked[bar.id] = {"id": bar.id, "kind": "truck", "at": bar.position, "yaw": bar.yaw, "fuel": 9.0, "node": bar, "seen": true}
	g.add_child(bar)
	g.rides.append(bar)
	t = 0.0
	while t < 20.0 and c.phase == Convoy.GO:
		await wait(0.1)
		t += 0.1
	ok("a car across the road stops it", c.phase == Convoy.HALT, [c.phase, t])
	await wait(4.0)
	ok("they get down to look", c.phase == Convoy.FIGHT, c.phase)
	h.global_position = g.open_spot(h.global_position + Basis(Vector3.UP, c.way(c.at)) * Vector3(14, 0, 0)) + Vector3(0, 0.1, 0)
	t = 0.0
	while t < 150.0 and c.phase != Convoy.GO:
		await wait(0.5)
		t += 0.5
	ok("they find nobody, and drive on", c.phase == Convoy.GO and c.crew.size() == 6, [c.phase, t, c.crew.size()])
	var was := c.at
	await wait(8.0)
	ok("past the car", c.active() and c.at > was + 14.0, [was, c.at])
	# Kept in the middle of it.
	g._save()
	await begin(Land.read())
	await wait(0.5)
	h.armour = 0.0
	c = g.convoy
	ok("on its way after a pause too", c.phase == Convoy.GO and c.crew.size() == 6 and c.line.size() > 20, [c.phase, c.at])
	var to := c.to
	var before := g._left_in(to)
	g.states[to].dead = {0: g.clock}
	await put(Vector3(-400, 0, 330) if to != "harbour" else Vector3(400, 0, -200))
	c.vanish() if c.truck else null
	c.at = c.total() - 10.0
	await wait(1.5)
	ok("where it arrives there are more soldiers", not c.active() and g._left_in(to) == before + Convoy.MORE, [to, before, g._left_in(to)])
	var gone := g._parked.filter(func(q: Dictionary) -> bool: return q.has("convoy")).size()
	ok("nothing of it is left over", gone == 0, gone)


func _market() -> void:
	Keep.drop(Land.FILE)
	await begin({"mode": "land"})
	await wait(1.0)
	h.armour = 0.0
	_alone()
	g.convoy.next = 9999.0
	var m := g.market
	ok("two smugglers, one known", m.all.size() == 2 and m.all[0].known and not m.all[1].known and m.all[0].spot != m.all[1].spot, m.all.map(func(q: Dictionary) -> String: return q.spot))
	var q := m.all[1]
	await put(m.place(q) + Vector3(0, 0, 14))
	await wait(2.0)
	ok("he is at his fire", q.man != null and q.man.alive and q.known)
	h.global_position = q.man.global_position + Vector3(0, 0, 1.6)
	await wait(0.4)
	ok("he will trade", g.action.get("key", "") == "do_trade", g.action.get("key", ""))
	g.act()
	await get_tree().process_frame
	await get_tree().process_frame
	var v: TradeView = g.hud.view
	ok("the goods are shown", v != null and v._keys.size() > 5)
	q.stock = Bag.make(15, [["medkit", 1], ["rounds", 40]])
	g.pack = Bag.make(12, [["can", 3], ["rags", 2], ["bread", 1]])
	g._even(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var press := func(what: Array) -> void:
		for k in v._keys:
			if k.do is Array and k.do == what:
				v.tap(k.r.get_center())
				return
	press.call(["want", 0])
	press.call(["give", 0])
	ok("one tin is not enough for a medical box", v.offered() == 5 and v.asked() == 19, [v.offered(), v.asked()])
	v.do("swap")
	ok("so he keeps it", g.pack.count("medkit") == 0 and g.pack.count("can") == 3)
	press.call(["give", 0])
	press.call(["give", 0])
	press.call(["give", 1])
	press.call(["give", 1])
	v.do("swap")
	ok("three tins and two bandages are", g.pack.count("medkit") == 1 and g.pack.count("can") == 0 and g.pack.count("rags") == 0 and q.stock.count("can") == 3 and h.bandages == 0, [g.pack.slots, q.stock.slots])
	await get_tree().process_frame
	press.call(["want", 0])
	press.call(["want", 0])
	ok("rounds go by tens", v.want.get(0, 0) == 20, v.want)
	press.call(["want", 0])
	press.call(["want", 0])
	press.call(["want", 0])
	ok("and back to none", v.want.get(0, 0) == 0, v.want)
	# A full pack loses nothing.
	g.pack = Bag.make(2, [["rounds", 40], ["rounds", 40]])
	q.stock = Bag.make(15, [["coat", 1], ["rags", 1]])
	ok("no room: nothing changes hands", m.swap(q, [["rounds", 30]], [["coat", 1]], []) == "full" and g.pack.count("rounds") == 80 and q.stock.count("coat") == 1, g.pack.slots)
	# News.
	g.pack = Bag.make(12, [["smg", 1], ["lmg", 1]])
	ok("he sells what he knows", m.news() == ["convoy", "stash", "men"] and m.swap(q, [["lmg", 1]], [], ["convoy", "stash", "men"]) == "", m.news())
	ok("the convoy", g.convoy.phase == Convoy.WAITING and g.convoy.known and g.convoy.left > 200.0)
	ok("the chest", g.stash.size() > 0 and not g.stash.bag.empty() and g.data.is_free(g.stash.at) and g.stash.at.distance_to(h.global_position) > 60.0, g.stash.get("at", ""))
	ok("the soldiers", g.spies.size() == 1, g.spies)
	ok("and has no more to tell", m.news() == ["men"], m.news())
	v.do("close")
	# The pocket.
	g.pack = Bag.make(12, [["medkit", 2], ["rounds", 30], ["fuel", 1]])
	g._even(true)
	ok("big things do not fit in the pocket", not g.hide_away("fuel") and g.pocket.is_empty())
	ok("a medical box does", g.hide_away("medkit") and g.pocket == ["medkit", 1] and g.pack.count("medkit") == 1, g.pocket)
	ok("one thing at a time", g.hide_away("rounds") and g.pocket == ["rounds", 10] and g.pack.count("medkit") == 2 and g.pack.count("rounds") == 20, [g.pocket, g.pack.slots])
	g.hide_away("medkit")
	var told := m.keep()
	g._save()
	await begin(Land.read())
	await wait(0.5)
	ok("smugglers, chest and pocket are kept", g.market.keep().size() == 2 and g.market.all[1].spot == told[1].spot and g.stash.size() > 0 and g.pocket == ["medkit", 1] and g.spies.size() == 1, [g.pocket, g.spies])
	h.armour = 0.4
	h.take_hit(9999.0, h.global_position + Vector3.FORWARD, null)
	await wait(2.6)
	var k := Land.read()
	k["wake"] = "shore"
	await begin(k)
	await wait(0.5)
	ok("he wakes with what was in the pocket", g.pocket == ["medkit", 1] and g.pack.count("medkit") == 0, g.pocket)
	# They move on.
	g.market.all[0].until = 0.0
	var was: String = g.market.all[0].spot
	await put(Vector3(-330, 0, 372))
	await wait(1.5)
	ok("after some days they are elsewhere", g.market.all[0].spot != was and not g.market.all[0].known, [was, g.market.all[0].spot])
	# An old save knows nothing of all this.
	k = Land.read()
	for n: String in ["convoy", "market", "pocket", "spies"]:
		k.erase(n)
	k["wake"] = "shore"
	await begin(k)
	await wait(0.5)
	ok("an older save goes on", g.market.all.size() == 2 and not g.convoy.active() and g.convoy.next > g.clock)

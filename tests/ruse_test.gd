extends Node
## More ways to win a fight (0.21): the uniform, the traps, the binoculars, the two rare guns.
##   godot --headless --fixed-fps 60 res://tests/ruse_test.tscn [-- only=uniform,traps,glass,guns,keep]
var main: Node
var g: Land
var h: Hero
var bad := 0
var only := []
const FIELD := Vector3(-51, 0, 249)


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
	h.armour = 0.0
	g.hud.set_meta("bot", true)
	g.hud.touch = true


func put(at: Vector3) -> void:
	g._starting = true
	h.global_position = g.data.on_ground(at) + Vector3(0, 0.1, 0)
	g.land.settle(at)
	await wait(0.6)
	g._starting = false


func alone() -> void:
	for p in g.people.duplicate():
		if p != h and p.alive:
			g._put_away(p)
	for s in g._spots:
		s.man = false
	for q in g.crowd:
		q["man"] = null
		q["gone"] = g.clock + 500.0
	g.hunt = {}
	g.ruse.blown = 0.0
	g.ruse._deed = 0.0


## A soldier d metres north of the hero, looking at him.
func man(d: float, who := "soldier", gun := "rifle", side := 0.0) -> Soldier:
	var at := h.global_position + Vector3(side, 0, -d)
	var s := g._soldier(at * Vector3(1, 0, 1), [] as Array[Vector3], Person.yaw_of(h.global_position - at), gun, who)
	return s


func want(n: String) -> bool:
	return only.is_empty() or n in only


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.trim_prefix("only=").split(","))
	seed(21)
	get_window().size = Vector2i(1600, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Keep.drop(Land.FILE)
	await begin({"mode": "land"})
	await wait(1.0)
	await put(FIELD)
	alone()
	h._yaw = 0.0
	await _run()
	print("LOG ", name, " ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(bad)


func _run() -> void:
	if want("uniform"):
		await _uniform()
	if want("traps"):
		await _traps()
	if want("road"):
		await _road()
	if want("glass"):
		await _glass()
	if want("guns"):
		await _guns()
	if want("keep"):
		await _keep()


func dress_up() -> void:
	if g.pack.count("uniform") == 0:
		g.pack.add("uniform", 1)
	if not g.ruse.on:
		g.use("uniform")
		await wait(2.6)


func _uniform() -> void:
	# Where it comes from.
	var s := man(2.0)
	s._yaw = h._yaw
	s.beat_look = h._yaw
	h.knife(s)
	await wait(1.4)
	alone()
	h.busy = 0.0
	g._find_action()
	ok("from a man who fell to the knife", g.action.get("key", "") == "do_strip", g.action)
	if g.action.has("do"):
		g.action.do.call()
	await wait(2.4)
	ok("he has it in his pack", g.pack.count("uniform") == 1)
	g._find_action()
	ok("nobody has two", g.action.get("key", "") != "do_strip")
	g.bodies.clear()
	s = man(2.4)
	s._yaw = h._yaw
	s.yielded = true
	s.surrender()
	await wait(0.4)
	g.pack.take("uniform", 1)
	g.bodies[-1]["asked"] = true
	h.global_position = g.data.on_ground(g.bodies[-1].at + Vector3(0.9, 0, 0.9)) + Vector3(0, 0.05, 0)
	await wait(0.1)
	g._find_action()
	ok("or from one who gave up", g.action.get("key", "") == "do_strip", g.action)
	g.bodies.clear()
	g.piles.clear()
	await put(FIELD)
	h._yaw = 0.0
	# In his own clothes.
	s = man(12.0)
	await wait(3.0)
	ok("without it a soldier sees him at 12 m", s.mood == Soldier.Mood.FIGHT, s.notice)
	ok("not to be changed while they fight", not g.use("uniform"))
	alone()
	var before := h.figure.mesh.mesh
	await dress_up()
	ok("he puts it on", g.ruse.on and h.figure.mesh.mesh != before and h.figure.mesh.skin != null, g.guise_sign())
	s = man(12.0)
	await wait(6.0)
	ok("a soldier 12 m off sees one of his own", s.mood == Soldier.Mood.POST and s.notice < 0.05, s.notice)
	h.stick = Vector2(0, -0.5)
	await wait(1.6)
	h.stick = Vector2.ZERO
	ok("walking past is nothing", s.notice < 0.1 and s.mood == Soldier.Mood.POST, [s.notice, s.global_position.distance_to(h.global_position)])
	alone()
	s = man(2.2)
	var t := 0.0
	while t < 12.0 and s.mood != Soldier.Mood.FIGHT:
		await wait(0.1)
		t += 0.1
	ok("face to face he is found out, but not at once", t > 1.5 and t < 9.0, t)
	ok("and they know it now", g.ruse.blown > 0.0 and g.guise_sign()[1] == 2, g.guise_sign())
	alone()
	g.ruse.blown = 20.0
	s = man(12.0)
	await wait(3.0)
	ok("then the clothes are no help", s.mood == Soldier.Mood.FIGHT, s.notice)
	alone()
	g.ruse.blown = 0.3
	await wait(0.6)
	ok("after a while they have forgotten", g.ruse.blown == 0.0 and g.guise_sign()[1] == 0)
	s = man(10.0, "officer", "smg")
	t = 0.0
	while t < 20.0 and s.mood == Soldier.Mood.POST:
		await wait(0.1)
		t += 0.1
	ok("an officer wonders from 10 m", t > 1.0 and t < 14.0, t)
	alone()
	s = man(9.0, "sergeant", "smg")
	await wait(4.0)
	ok("a sergeant not from 9", s.notice < 0.05, s.notice)
	alone()
	# What gives him away.
	for q: Array in [["low", func() -> void: h.low = true, func() -> void: h.low = false], ["gun", func() -> void: h.aim_stick = Vector2(1, 0), func() -> void: h.aim_stick = Vector2.ZERO]]:
		s = man(9.0)
		q[1].call()
		await wait(0.4)
		var odd := g.ruse.odd
		t = 0.0
		while t < 14.0 and s.notice < 0.4:
			await wait(0.1)
			t += 0.1
		ok("strange at 9 m: " + q[0], odd == q[0] and t < 13.0, [odd, t, s.notice])
		q[2].call()
		alone()
		await wait(0.2)
	s = man(16.0, "soldier", "rifle", 6.0)
	h.stick = Vector2(0, 1)
	h.sprint = true
	await wait(0.8)
	ok("strange: run", g.ruse.odd == "run", [g.ruse.odd, h.speed_flat()])
	h.stick = Vector2.ZERO
	h.sprint = false
	alone()
	await wait(0.5)
	# A knife in front of another one.
	s = man(1.6)
	s._yaw = h._yaw
	var w := man(9.0)
	h.knife(s)
	await wait(2.6)
	ok("whoever sees the knife knows", w.mood != Soldier.Mood.POST or w.notice > 0.4, [w.mood, w.notice])
	alone()
	await wait(3.2)
	var dog: Dog = g._add(Dog.new(), "dog", g.data.on_ground(h.global_position + Vector3(0, 0, -5.0)), PI)
	t = 0.0
	while t < 12.0 and dog.mood != Soldier.Mood.FIGHT:
		await wait(0.1)
		t += 0.1
	ok("a dog smells him all the same", dog.mood == Soldier.Mood.FIGHT, t)
	alone()
	await wait(0.2)
	g.use("uniform")
	await wait(2.6)
	ok("and off again", not g.ruse.on and h.figure.mesh.mesh == before and g.guise_sign().is_empty())
	await dress_up()
	g.pack.take("uniform", 1)
	await wait(0.1)
	ok("laid down, it is off his back", not g.ruse.on)
	# People take him for a soldier.
	g.pack.add("uniform", 1)
	await dress_up()
	var q := g._newcomer(1, Vector3.ZERO)
	q.temper = Stranger.Temper.WARY
	q.gun = "rifle"
	q.at = g.data.on_ground(h.global_position + Vector3(0, 0, -9))
	g.crowd[1] = q
	var o := g._stranger(q)
	o._yaw = PI
	q["man"] = o
	t = 0.0
	while t < 5.0 and o.bond != "foe":
		await wait(0.1)
		t += 0.1
	ok("a stranger takes him for a soldier", o.bond == "foe", o.bond)
	alone()
	g.pack.take("uniform", 1)
	await wait(0.2)


func _traps() -> void:
	await put(FIELD)
	alone()
	h._yaw = 0.0
	g.pack = Bag.make(20, [["tripwire", 2], ["road_mine", 1], ["rounds", 10]])
	ok("a wire is laid in front of him", g.use("tripwire") and g.traps.all.size() == 1 and g.pack.count("tripwire") == 1)
	await wait(2.4)
	var q: Dictionary = g.traps.all[0]
	ok("across his way", absf(q.half - Traps.HALF) < 0.05 and q.at.distance_to(h.global_position) < 1.3, q)
	h.stick = Vector2(0, -1)
	await wait(1.0)
	h.stick = Vector2.ZERO
	ok("he steps over it", g.traps.all.size() == 1 and h.global_position.distance_to(q.at) > 0.8, h.global_position.distance_to(q.at))
	h.global_position = g.data.on_ground(FIELD + Vector3(0, 0, 14)) + Vector3(0, 0.1, 0)
	var s := man(20.0)
	s.global_position = g.data.on_ground(q.at + Vector3(0.2, 0, -4.0))
	s.beat = [q.at + Vector3(0.2, 0, 5.0)] as Array[Vector3]
	s.notice = 0.0
	var other := man(40.0)
	other.global_position = g.data.on_ground(q.at + Vector3(1.0, 0, -5.4))
	other.beat = [q.at + Vector3(0.6, 0, 4.0)] as Array[Vector3]
	h.hidden = true
	var kills: int = g.stats.kills
	var t := 0.0
	while t < 10.0 and g.traps.all.size():
		s.mood = Soldier.Mood.POST
		s.notice = 0.0
		other.mood = Soldier.Mood.POST
		other.notice = 0.0
		await wait(0.05)
		t += 0.05
	ok("a soldier walks into it", g.traps.all.is_empty() and q.node == null, t)
	await wait(1.2)
	ok("and does not get up", not is_instance_valid(s) or not s.alive, g.stats.kills - kills)
	alone()
	g.use("tripwire")
	await wait(2.4)
	g._find_action()
	ok("it can be taken up again", g.action.get("key", "") == "do_trap", g.action)
	if g.action.has("do"):
		g.action.do.call()
	await wait(1.6)
	ok("and is back in the pack", g.pack.count("tripwire") == 1 and g.traps.all.is_empty())
	# In a doorway: only as long as the door is wide.
	var house := []
	for b: Array in g.ground.houses:
		if b[0] == "house_a" or b[0].begins_with("house"):
			house = b
			break
	if house.size():
		var info: Dictionary = g.ground.buildings[house[0]]
		print("LOG house ", house[0], " ", info.keys())
	s = man(9.0)
	await wait(3.0)
	ok("not while they are after him", not g.use("tripwire"))
	alone()


func _road() -> void:
	Keep.drop(Land.FILE)
	await begin({"mode": "land"})
	await wait(1.0)
	alone()
	var c := g.convoy
	c.next = g.clock
	await wait(0.3)
	c.left = 0.0
	c.at = 60.0
	var s := 180.0
	while g.ground.zone_at(c.spot(s), 40.0) != "" and s < c.total() - 60.0:
		s += 10.0
		c.at += 10.0
	await put(c.spot(s))
	alone()
	g.pack = Bag.make(20, [["road_mine", 1]])
	h._yaw = c.way(s)
	ok("a charge goes into the road", g.use("road_mine"), g.traps.all)
	await wait(3.2)
	var q: Dictionary = g.traps.all[0] if g.traps.all.size() else {}
	h.global_position = g.open_spot(c.spot(s) + Basis(Vector3.UP, c.way(s)) * Vector3(24, 0, 0)) + Vector3(0, 0.1, 0)
	h.low = true
	var t := 0.0
	while t < 60.0 and g.traps.all.size():
		await wait(0.1)
		t += 0.1
	ok("the first car sets it off", g.traps.all.is_empty() and c.jeep != null and c.jeep.global_position.distance_to(q.at) < 4.0, [t, c.phase])
	await wait(0.3)
	var up := c.men.values().filter(func(m: Variant) -> bool: return is_instance_valid(m) and m.alive).size()
	ok("the two in front are dead, the truck is whole", up >= 2 and up <= 4 and c.truck != null, up)
	await wait(5.0)
	ok("the others get down", c.phase == Convoy.FIGHT, c.phase)
	for m: Variant in c.men.values():
		if is_instance_valid(m) and m.alive:
			m.take_hit(9999.0, h.global_position, h)
	await wait(0.8)
	ok("and it is his", not c.active() and g.rides.any(func(r: Ride) -> bool: return r.kind == "truck" and r.trunk.count("medkit") == 2))
	h.low = false


func _glass() -> void:
	await put(FIELD)
	alone()
	h._yaw = 0.0
	ok("no button without them", not (g.hud as LandHud)._buttons().has("glass"))
	g.pack = Bag.make(20, [["binoculars", 1]])
	ok("a button with them", (g.hud as LandHud)._buttons().has("glass"))
	(g.hud as LandHud)._do("glass")
	await wait(1.2)
	ok("he looks through them", g.scout.on and (g.hud as LandHud)._buttons().size() == 2, [g.scout.at.distance_to(h.global_position), g.scout.reach])
	var s := man(37.0, "officer", "smg")
	s._yaw = 0.0
	s.beat_look = 0.0
	var t := 0.0
	g.hud.remove_meta("bot")
	g.hud._right = 5
	g.hud._right_at = Vector2(1300, 500)
	while t < 8.0 and not g.marked(s):
		var o := s.global_position - g.scout.at
		g.hud._right_now = g.hud._right_at + Vector2(o.x, o.z).limit_length(1.0) * 74.0
		await wait(0.05)
		t += 0.05
	ok("a man 37 m off is marked", g.marked(s), [t, g.scout.at.distance_to(h.global_position)])
	var cam := g.camera.global_position
	ok("the eye is with him", Vector2(cam.x - s.global_position.x, cam.z - s.global_position.z).length() < 26.0)
	ok("he is on the chart", g.chart.notes.has(Chart.key_of(s)))
	g.hud._right = -1
	g.hud._left = 6
	g.hud._left_at = Vector2(200, 500)
	g.hud._left_now = Vector2(200, 580)
	await wait(0.4)
	ok("a step, and they are down", not g.scout.on)
	g.hud._left = -1
	g.hud.set_meta("bot", true)
	h.stick = Vector2.ZERO
	await wait(1.6)
	ok("he stays marked", g.marked(s) and not g.in_view(s.chest()))
	h.low = false
	alone()
	await wait(0.3)
	ok("the dead and the gone are not", g.scout.marks.is_empty(), g.scout.marks)
	# From the top of a hill he sees further.
	var best := 0.0
	var top := FIELD
	for i in 900:
		var p := Vector3(-460 + (i % 30) * 31.0, 0, -460 + (i / 30) * 31.0)
		var y := g.data.height(p.x, p.z)
		if y > best:
			best = y
			top = p
	g.scout.reach = 0.0
	var flat := g.scout._how_far()
	h.global_position = g.data.on_ground(top)
	ok("further from a hill", g.scout._how_far() > flat + 6.0, [flat, g.scout._how_far(), best])
	await put(FIELD)


func _guns() -> void:
	alone()
	h._yaw = 0.0
	g.pack = Bag.make(20, [["rounds", 30], ["rounds_smg", 30], ["scoped", 1], ["silent", 1]])
	h.guns = {}
	h.arm("")
	g.use("silent")
	g.use("silent")
	h.in_mag = 6
	await wait(0.4)
	ok("the quiet one in his hands", h.gun == "silent" and h.spare == 30, [h.gun, h.spare])
	var s := man(13.0)
	s._yaw = 0.0
	s.beat_look = 0.0
	var w := man(24.0, "soldier", "rifle", 7.0)
	w._yaw = 0.0
	w.beat_look = 0.0
	g.hud.touch = false
	h.set_physics_process(true)
	var t := 0.0
	print("LOG at ", h.global_position, " man ", s.global_position, " free ", g.seen(h.global_position + Vector3(0, 1.5, 0), s))
	while t < 6.0 and s.alive and is_instance_valid(s):
		h.aim_stick = Vector2(0, -1)
		h.trigger = t > 1.0
		await get_tree().physics_frame
		t += 1.0 / 60.0
	h.trigger = false
	h.aim_stick = Vector2.ZERO
	ok("one round for a man who knows nothing", not s.alive and h.shots <= 2, [h.shots, t])
	await wait(1.0)
	ok("eleven metres further nobody has heard", w.mood == Soldier.Mood.POST, [w.mood, w.notice])
	alone()
	g.use("scoped")
	h.equip("scoped")
	h.in_mag = 5
	await wait(0.5)
	for q: String in ["rifle", "scoped"]:
		h.arm(q, 5, 5)
		var see := []
		for v: Vector2 in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)]:
			h.aim_stick = v
			await wait(2.2)
			var far := 0
			for d in range(5, 70):
				if g.in_view(g.data.on_ground(h.global_position + Vector3(v.x, 0, v.y) * d) + Vector3.UP, 0.97):
					far = d
			see.append(far)
		print("LOG how far one sees with ", q, " up, aside, down: ", see)
	h.aim_stick = Vector2.ZERO
	await wait(0.5)
	var way := Vector3.ZERO
	for i in 16:
		var v := Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0))
		if absf(v.z) < 0.5 and g.ray(h.global_position + Vector3(0, 1.5, 0), g.data.on_ground(h.global_position + v * 35.0) + Vector3(0, 1.1, 0), 1).is_empty():
			way = v
			break
	s = man(35.0)
	s.global_position = g.data.on_ground(h.global_position + way * 35.0)
	s._yaw = Person.yaw_of(way)
	s.beat_look = s._yaw
	s.beat = [s.global_position] as Array[Vector3]
	s.hp = 100.0
	var shots := h.shots
	t = 0.0
	var seen := false
	while t < 9.0 and s.alive:
		h.aim_stick = Vector2(way.x, way.z)
		h.trigger = h.target != null and h.focus > 0.95
		seen = seen or h.target != null
		await get_tree().physics_frame
		t += 1.0 / 60.0
	h.trigger = false
	h.aim_stick = Vector2.ZERO
	ok("35 m is not too far for the glass", seen and not s.alive and h.shots - shots <= 2, [h.shots - shots, t, seen, way])
	alone()
	h.equip("silent")
	g.hud.touch = true


func _keep() -> void:
	alone()
	g.pack = Bag.make(20, [["uniform", 1], ["tripwire", 2]])
	await put(FIELD)
	alone()
	h._yaw = 0.0
	await dress_up()
	g.use("tripwire")
	await wait(2.4)
	var guns := h.guns.keys()
	g._save()
	await begin(Land.read())
	await wait(1.6)
	ok("the uniform is still on", g.ruse.on)
	ok("the trap still lies there", g.traps.all.size() == 1 and g.traps.all[0].node != null, g.traps.all)
	ok("the guns are his", h.guns.keys() == guns, [h.guns.keys(), guns])

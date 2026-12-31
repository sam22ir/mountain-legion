extends "res://tests/audit.gd"
## The rules both the story and the open land share, each tried once or a few times. Says ok or FAIL.
##   godot --headless --fixed-fps 60 res://tests/rules.tscn [-- only=jump,butt]
var bad := 0


func ok(what: String, yes: bool, more: Variant = "") -> void:
	print("LOG %s  %s  %s" % ["ok  " if yes else "FAIL", what, more])
	if not yes:
		bad += 1


func _ready() -> void:
	seed(11)
	Gear.set_block_signals(true)
	Gear.points = 0
	Gear.have = {}
	Gear.claimed = {}
	Quality.aim = "lock"
	get_window().size = Vector2i(1600, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
	for n: String in ["jump", "butt", "body", "hunt", "yield"]:
		if only.is_empty() or n in only:
			await call("_" + n)
	print("LOG END ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(1 if bad else 0)


## Three men beyond the sandbags at the gate, and he runs to them to hide.
func _run_to_wall(men: int, roll := false) -> bool:
	await start(5, Vector3(30.5, 0, -49.0))
	await clear()
	h.armour = 0.0
	for i in men:
		man(Vector3(27 + i * 3.5, 0, -66.0)).alert(h.global_position, h)
	h.global_position = g.data.on_ground(Vector3(30.3, 0, -48.0)) + Vector3(0, 0.1, 0)
	await ticks(5)
	for i in 150:
		await get_tree().physics_frame
		h.stick = Vector2(0, -1)
		if roll and h.over_wall(Vector3(0, 0, -1), 1.2) != Vector3.INF:
			h.roll()
		if h._vault >= 0.0:
			return true
	return false


func _jump() -> void:
	ok("under fire he stops behind the wall", not await _run_to_wall(3))
	ok("the roll button still takes him over", await _run_to_wall(3, true))
	ok("in peace he goes over by himself", await _run_to_wall(0))


func _butt() -> void:
	await start(5, Vector3(31, 0, -46), {"guns": {"rifle": {"mag": 0, "spare": 0}}, "grenades": 0})
	await clear()
	h.armour = 0.0
	var a := man(Vector3(31, 0, -47.4))
	a.alert(h.global_position, h)
	await ticks(20)
	ok("a fighting man within reach can be struck", g.action.get("key", "") == "do_butt", g.action)
	var n := 0
	while a.alive and n < 9:
		h.global_position = a.global_position + (h.global_position - a.global_position).normalized() * 1.4
		h._yaw = Person.yaw_of(a.global_position - h.global_position)
		h.aim_stick = Vector2(a.global_position.x - h.global_position.x, a.global_position.z - h.global_position.z).normalized()
		h.trigger = true
		await ticks(12)
		h.trigger = false
		await ticks(42)
		n += 1
	h.aim_stick = Vector2.ZERO
	ok("the empty gun strikes when the trigger is pulled", not a.alive and n <= 5, [n, a.hp])
	var d := g._dog(man(Vector3(31, 0, -70)))
	d.global_position = h.global_position + Vector3(1.2, 0.05, 0)
	d.alert(h.global_position, h)
	await ticks(10)
	for i in 4:
		if d.alive:
			h.busy = 0.0
			h.butt(d)
			await ticks(40)
	ok("and a dog", not d.alive, d.hp)


## The nearest bush to a spot.
func _bush(at: Vector3) -> Vector3:
	var best := Vector3.INF
	for v: Vector3 in g.data.hides:
		var p := g.data.on_ground(Vector3(v.x, 0, v.y))
		if best == Vector3.INF or p.distance_to(at) < best.distance_to(at):
			if g.data.is_free(p):
				best = p
	return best


func _body() -> void:
	await start(5, Vector3(-60, 0, 48))
	await clear()
	h.armour = 0.0
	var bush := _bush(Vector3(-60, 0, 48))
	h.global_position = g.data.on_ground(bush + Vector3(5, 0, 3)) + Vector3(0, 0.1, 0)
	var a := man(h.global_position + Vector3(1.2, 0, 0))
	await ticks(20)
	a.take_hit(999.0, h.global_position, h)
	await ticks(120)
	ok("the dead man can be taken hold of", g.body_at_hand.size() > 0 and g.hud._buttons().has("body"), g.bodies.size())
	g.haul()
	var from := h.global_position
	var t := 0
	while t < 1200 and not g.data.hidden_at(g.hauling.get("at", Vector3.ZERO)):
		await get_tree().physics_frame
		var way := g.data.path(h.global_position, bush + (bush - from).normalized() * 1.2)
		var to := (way[1] if way.size() > 1 else bush) - h.global_position
		h.stick = Vector2(to.x, to.z).normalized()
		t += 1
	h.stick = Vector2.ZERO
	ok("he pulls him along", t < 1200 and g.hauling.size() > 0 and h.gun_node.visible == false, "%.1f s, %.1f m" % [t / 60.0, from.distance_to(h.global_position)])
	g.haul()
	ok("in the bush he is out of sight", g.bodies[-1].has("hid") and h.gun_node.visible)
	await ticks(5)
	var b := man(bush + Vector3(0, 0, 8))
	b.look_yaw_now(Person.yaw_of(bush - b.global_position))
	h.global_position = g.data.on_ground(bush + Vector3(0, 0, 30)) + Vector3(0, 0.1, 0)
	await ticks(240)
	ok("nobody finds him there", not g.bodies[-1].has("found") and b.mood == Soldier.Mood.POST, Soldier.Mood.keys()[b.mood])
	g.bodies[-1].erase("hid")
	g.bodies[-1].at = g.data.on_ground(b.global_position + b.forward() * 3.0)
	await ticks(120)
	ok("in the open he is found, and they search there", g.bodies[-1].has("found") and g.hunt.size() > 0 and b.mood == Soldier.Mood.SEARCH, [g.hunt, Soldier.Mood.keys()[b.mood]])


func _hunt() -> void:
	# A shot: who hears it from far off only goes to look; who is near searches, and not on the spot itself.
	await start(5, Vector3(31, 0, -46))
	await clear()
	h.armour = 0.0
	var near := man(Vector3(31, 0, -62))
	var far := man(Vector3(31, 0, -76))
	near.look_yaw_now(0.0)
	far.look_yaw_now(0.0)
	h.low = true
	await ticks(10)
	g.noise(h.global_position, 36.0, h, true)
	ok("the near one searches", near.mood == Soldier.Mood.SEARCH and g.hunt.size() > 0, [Soldier.Mood.keys()[near.mood], g.hunt])
	ok("the far one only wonders", far.mood == Soldier.Mood.WONDER, Soldier.Mood.keys()[far.mood])
	var off := 0.0
	for i in 40:
		near.mood = Soldier.Mood.POST
		near.hear(h.global_position, true, h)
		off += near.last_seen.distance_to(h.global_position) / 40.0
	ok("an ear is not an eye", off > 1.5 and off < 6.0, off)
	g.noise(h.global_position, 45.0, h, true)
	ok("a second shot and he knows", far.mood == Soldier.Mood.SEARCH, Soldier.Mood.keys()[far.mood])
	h.global_position = g.data.on_ground(Vector3(-60, 0, 20)) + Vector3(0, 0.1, 0)
	var t := 0
	while g.hunt.size() and t < 60 * 60:
		await get_tree().physics_frame
		for s in [near, far]:
			s.set_physics_process(true)
		t += 1
	ok("away from the circle they give up", t < 60 * 30 and near.mood == Soldier.Mood.POST, "%.0f s" % (t / 60.0))


func _yield() -> void:
	var gave := 0
	for t in 8:
		await start(5, Vector3(31, 0, -46))
		await clear()
		h.armour = 0.0
		var men := []
		for i in 4:
			var s := man(Vector3(26 + i * 2.6, 0, -58))
			s.alert(h.global_position, h)
			men.append(s)
		await ticks(60)
		for i in 3:
			men[i].take_hit(999.0, h.global_position, h)
		men[3].hp = 40.0
		for i in 60 * 12:
			await get_tree().physics_frame
			if i % 60 == 30 and men[3].alive:
				men[3].near_miss(h)
			if men[3].yielded:
				break
		await ticks(5)
		if men[3].yielded:
			gave += 1
	ok("the last man mostly gives up", gave >= 5, "%d of 8" % gave)
	var b: Dictionary = {}
	for q in g.bodies:
		if q.has("tied"):
			b = q
	if b.size():
		h.global_position = b.at + Vector3(1.0, 0.1, 0)
		await ticks(200)
		ok("he can be questioned", g.action.get("key", "") == "do_ask", g.action.get("key", ""))
		g.act()
		await ticks(120)
		ok("and tells", g.told_t > 80.0 and b.has("asked"), g.told_t)
	# Not while friends are still fighting.
	await start(5, Vector3(31, 0, -46))
	await clear()
	h.armour = 0.0
	var a := man(Vector3(28, 0, -58))
	var c := man(Vector3(34, 0, -58))
	for s in [a, c]:
		s.alert(h.global_position, h)
	a.hp = 10.0
	for i in 30:
		a.doubt(1.0)
	await ticks(3)
	ok("not while his friends fight on", a.alive and not a.yielded)
	# A gun in the back.
	await start(5, Vector3(31, 0, -46))
	await clear()
	var d := man(Vector3(31, 0, -60))
	d.look_yaw_now(0.0)
	h.global_position = d.global_position + Vector3(0, 0.05, 3.6)
	h.low = true
	await ticks(15)
	h.aim_stick = Vector2(0, -1)
	var t := 0
	while not d.yielded and t < 240:
		await get_tree().physics_frame
		t += 1
	ok("a gun in the back is enough", d.yielded and h.shots == 0, "%.1f s" % (t / 60.0))
	h.aim_stick = Vector2.ZERO
	await ticks(5)

extends Node
## Walks and drives through the open land by itself, looks for mistakes, and says what the place feels like.
##   godot --headless --fixed-fps 60 res://tests/land_bot.tscn -- until=900 seed=3 [god]
##   ... -- last=2 seed=3 plays only the last battle; last = how many guns each village has
var main: Node
var g: Land
var h: Hero
var o := {"until": "600", "seed": "3"}
var t := 0.0
var path := PackedVector3Array()
var goal := Vector3.INF
var stuck := 0.0
var prev := Vector3.ZERO
var tally := {"met": 0, "fights": 0, "falls": 0, "took": 0, "searched": 0, "found": 0, "walked": 0.0, "rode": 0.0, "stuck": 0, "most": 0, "places": {}, "shots_unseen": 0}
var road := ""
var next := 0
var _was_fight := false
var _hps := {}
var stage := []
var _ride_t := 0.0
var _look_t := 0.0
var _goal_t := 0.0
var _goal_was := Vector3.INF
## A goal with this height is a spot before a cupboard: he goes right up to it.
const INSIDE := -99.0
var _ms := PackedFloat32Array()
var _last := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	seed(int(o.seed))
	get_window().size = Vector2i(1600, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Keep.drop(Land.FILE)
	await _go({"mode": "land"})
	if o.has("last"):
		# The last battle alone: how far does he get without any cover, with and without the villages behind him?  last=0..3 guns each
		var n := int(o.last)
		for z: String in ["harbour", "west", "cross", "east", "base"]:
			g.states[z] = {"own": "free", "dead": {}, "gift": 999, "arms": 0 if z == "base" else n}
		h.give("smg", 0)
		g.pack = Bag.make(20, [["rounds_smg", 190], ["rounds", 60], ["rags", 8], ["medkit", 2]])
		h.global_position = g._flags.base + Vector3(2, 0.1, 3)
		g.land.settle(h.global_position)
		g._even(true)
		g.finished.disconnect(_down)
		g.finished.connect(func(won: bool, _st: Dictionary) -> void:
			print("LOG LAST won=%s wave=%s t=%.0f kills=%d hp=%.0f" % [won, g.war.get("wave", "-"), t, g.stats.kills, h.hp])
			get_tree().quit())
		g.front.call_last()
		g.war.left = 3.0
		stage = [g._flags.base + Vector3(1.5, 0, 2.5), g._flags.base + Vector3(-6, 0, 4)]
		return
	# A round through every place, by way of the roads.
	for z: String in ["harbour", "farm6", "west", "post3", "cross", "farm5", "farm1", "post0", "town", "post1", "farm7", "east", "post4", "base", "ruin3", "high", "ruin4"]:
		var c: Array = g.ground.zones[z].spots[0]
		stage.append(Vector3(c[0], 0, c[1]))
		if o.has("god"):
			for q: Array in g.ground.houses:
				if q[5] == z and stage.size() < 60 and randf() < 0.35:
					# Before a piece of furniture, which he then looks through (_search).
					var l: Array = g.ground.buildings[q[0]].stuff.filter(func(x: Array) -> bool: return x.size() > 5).pick_random()
					stage.append(Vector3(q[1], INSIDE, q[3]) + Basis(Vector3.UP, deg_to_rad(q[4])) * (Vector3(l[1], 0, l[2]) + Basis(Vector3.UP, deg_to_rad(l[3])) * Vector3(0, 0, Boxes.ALL[l[0]].front + 0.5)))
			if g._flags.has(z):
				stage.append(g._flags[z] + Vector3(1.4, 0, 0.8))


func _go(k: Dictionary) -> void:
	await main.play(k)
	g = main.game
	h = g.hero
	g._rng.seed = int(o.seed)
	g.hud.set_meta("bot", true)
	g.hud.touch = true
	if o.has("god"):
		h.armour = 0.02
	path = PackedVector3Array()
	g.finished.connect(_down)


func _down(_w: bool, st: Dictionary) -> void:
	tally.falls += 1
	print("LOG fell t=%.0f at %s, by %s, thief %s" % [t, h.global_position.round(), st.get("killer", ""), st.get("thief", "")])
	await get_tree().create_timer(1.0).timeout
	var k := Land.read()
	k["wake"] = Land.beds(k)[0]
	_go(k)


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if _last and stage.size() and main._screen == "" and g.stats.time > 2.0:
		_ms.append((now - _last) / 1000.0)
		if _ms[-1] > 14.0:
			print("LOG slow %.1f ms at t=%.0f people %d hand %d queue %d" % [_ms[-1], t, g.people.size(), g.land._jobs.size(), g._queue.size()])
	_last = now


func _physics_process(delta: float) -> void:
	if g == null or not is_instance_valid(g) or not is_instance_valid(h) or g.over or main._screen != "" or stage.is_empty():
		return
	t += delta
	if t > float(o.until):
		print("LOG END ", tally, " hp %.0f food %.0f water %.0f warm %.0f clock %.1f people %d chunks %d nodes %d" % [h.hp, g.food, g.water, g.warm, g.clock, g.people.size(), g.land._chunks.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		_ms.sort()
		print("LOG frame ms: middle %.2f  95%% %.2f  99%% %.2f  worst %.1f" % [_ms[_ms.size() / 2], _ms[int(_ms.size() * 0.95)], _ms[int(_ms.size() * 0.99)], _ms[-1]])
		set_physics_process(false)
		get_tree().quit()
		return
	var p := h.global_position
	tally["rode" if g.riding else "walked"] += Vector2(p.x - prev.x, p.z - prev.z).length() if prev.distance_to(p) < 4.0 else 0.0
	tally.most = maxi(tally.most, g.people.size())
	var z := g.ground.zone_at(p)
	if z != "":
		tally.places[z] = true
	var fight := g._heat > 0.5
	if fight and not _was_fight:
		tally.fights += 1
	_was_fight = fight
	h.trigger = false
	h.aim_stick = Vector2.ZERO
	if g.food < 40.0:
		for w: String in ["bread", "can", "dates"]:
			if g.pack.count(w):
				g.use(w)
				break
	if g.water < 40.0 and g.pack.count("flask"):
		g.use("flask")
	if (g.bleeding or h.hp < 60.0) and h.bandages > 0:
		h.bandage()
	var foe: Person = h.mark if h._good(h.mark) and not (h.mark is Stranger and h.mark.bond != "foe") else null
	if foe and h.gun != "" and g.riding == null and (h.in_mag > 0 or h.spare > 0):
		var d := foe.global_position - p
		h.aim_stick = Vector2(d.x, d.z).normalized()
		h.trigger = h.locked != null and h.focus > 0.6
		h.stick = Vector2.ZERO
		return
	var a: String = g.action.get("key", "")
	if a in ["do_take", "do_flag", "do_supply", "do_raise"] and h.busy <= 0.0 and not fight and int(t * 60.0) % 20 == 0:
		if a != "do_take" or g.pack.slots.size() < g.pack.room:
			g.act()
			tally.took += 1
	if g.search.opened():
		# He looks it through, takes what he has room for, and goes on.
		h.stick = Vector2.ZERO
		_look_t += delta
		if not g.search.looking() or _look_t > 8.0 or fight:
			var had: int = g.search.store(g.search.now).bag.slots.size()
			g.search.take_all()
			tally.found += had - g.search.store(g.search.now).bag.slots.size()
			g.search.shut()
		return
	if a == "do_search" and h.busy <= 0.0 and not fight and g.riding == null and g.pack.slots.size() < g.pack.room and g.search.near(p).size() and not g.search.locked(g.search.near(p)) and g.search.fresh(g.search.near(p).id):
		_look_t = 0.0
		tally.searched += 1
		g.act()
		return
	if a == "do_drink" and g.water < 70.0:
		g.act()
	if a == "do_ride" and g.riding == null and int(o.seed) % 2 == 1 and _ride_t <= 0.0 and g._near_ride() and g._near_ride().fuel > 2.0:
		g.act()
		_ride_t = 60.0
	_ride_t = maxf(_ride_t - delta, 0.0)
	if g.riding and (_ride_t < 5.0 or g.riding.fuel <= 0.0):
		h.stick = Vector2.ZERO
		g._get_off()
		return
	for q in g.people:
		if q is Stranger and q.bond == "new" and q.met and not q.has_meta("told"):
			q.set_meta("told", true)
			tally.met += 1
			g.say_phrase(h, ["p_ally", "p_calm", "p_food"].pick_random())
	if goal == Vector3.INF or Vector2(goal.x - p.x, goal.z - p.z).length() < (0.5 if goal.y == INSIDE else 4.0):
		if stage.is_empty():
			return
		goal = stage.pop_front()
		stage.append(goal)
		path = PackedVector3Array()
	_goal_t = 0.0 if goal != _goal_was else _goal_t + delta
	_goal_was = goal
	if goal.y == INSIDE and _goal_t > 20.0:
		# The net of ways sometimes ends at the other side of the wall: his fault, a player walks round.
		print("LOG never got to %s, he is at %s, home %s, box %s, action %s" % [goal, p, g.land.home.get("name", ""), g.search.near(p).get("what", ""), a])
		goal = Vector3.INF
		return
	# Steps of at most seventy metres: further than that nobody knows a way.
	if path.is_empty() or int(t * 60.0) % 90 == 0:
		var to := goal - p
		to.y = 0
		var aim := p + to.limit_length(62.0)
		path = g.data.path(p, aim)
		while path.size() > 1 and path[0].distance_to(p) < 1.0:
			path.remove_at(0)
	while path.size() > 0 and Vector2(path[0].x - p.x, path[0].z - p.z).length() < (0.7 if g.riding == null else 3.0):
		path.remove_at(0)
	if path.size():
		var d := path[0] - p
		h.stick = Vector2(d.x, d.z).normalized()
	if h.busy <= 0.0 and prev.distance_to(p) < 0.01:
		stuck += delta
		if stuck > 4.0:
			stuck = 0.0
			tally.stuck += 1
			print("LOG stuck t=%.0f at %s to %s path %d free %s ride %s" % [t, p.snapped(Vector3.ONE * 0.1), goal, path.size(), g.data.is_free(p), g.riding])
			if g.riding:
				g.riding.speed = 0.0
				g._get_off()
				_ride_t = 30.0
			else:
				var c := g.ground.nearest_free(g.ground.cell(p + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))))
				h.global_position = g.data.on_ground(Vector3(c.x - 512, 0, c.y - 512)) + Vector3.UP * 0.2
	else:
		stuck = 0.0
	prev = p
	if int(t * 60.0) % 3600 == 0:
		print("LOG t=%.0f at %s zone %s hp %.0f food %.0f water %.0f hour %.1f pack %d guns %s people %d" % [t, p.round(), z, h.hp, g.food, g.water, fposmod(g.clock, 24.0), g.pack.slots.size(), h.guns.keys(), g.people.size()])

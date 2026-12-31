class_name Roadside
extends Node
## What waits beside a road: a wounded man, a false one with friends behind the stones, a truck that has broken down.
## The false one is told from the true one by one thing: where a wounded man lies there is blood.

## Hours between two of them.
const REST := [3.5, 6.5]
const AHEAD := 74.0
const FAR := 125.0
const SPRUNG := 5.4
const PARTS := 3
## The first is honest: that is how the sign is learnt.
const DECK := ["hurt", "truck", "trap", "hurt", "trap", "truck"]
const BAND := ["rifle", "smg", "rifle"]
const NAMES := ["Sadek", "Mebrouk", "Yahia", "Ramdane", "Lounes", "Bachir"]

var g: Land
var next := 0.0
var count := 0
## {kind, at, yaw, state: "", "sprung", "done"; who, band: Array, ride}
var now := {}
## He has been in a trap once and has been told what to look for.
var wiser := false
var _call := 0.0
var _busy := false
var _blood: Array[Node3D] = []


func back(d: Dictionary) -> void:
	next = d.get("next", g.clock + 1.2)
	count = d.get("count", 0)
	wiser = d.get("wiser", false)


func keep() -> Dictionary:
	return {"next": next, "count": count, "wiser": wiser}


func near() -> bool:
	return now.size() > 0 and now.state != "done" and now.at.distance_to(g.hero.global_position) < 75.0


# ---------------------------------------------------------------- where

func tick(dt: float) -> void:
	var h := g.hero.global_position
	if now.size():
		if now.at.distance_to(h) > FAR:
			_clear()
			return
		_go_on(dt, h)
		return
	if g.clock < next or not _may():
		return
	var p := _place()
	if p.is_empty():
		next = g.clock + 0.15
		return
	set_down(DECK[count % DECK.size()], p[0], p[1])


func _may() -> bool:
	return g._heat < 0.05 and g.war.is_empty() and not g.talking and g.officers.hunt.is_empty() and not g.convoy.phase in [Convoy.GO, Convoy.HALT, Convoy.FIGHT] and fposmod(g.clock, 24.0) > 5.5 and fposmod(g.clock, 24.0) < 20.5


## A spot beside a road, out of the picture, rather where he is going than where he comes from.
func _place() -> Array:
	var h := g.hero.global_position
	var v := g.hero.velocity if g.riding == null else g.riding.velocity
	var to := Vector2(v.x, v.z).normalized()
	var best := []
	var score := -INF
	for r: String in g.ground.roads:
		var line: PackedVector2Array = g.ground.roads[r]
		for i in range(3, line.size() - 3):
			var o := line[i] - Vector2(h.x, h.z)
			var d := o.length()
			if d < AHEAD - 14.0 or d > AHEAD + 12.0:
				continue
			var p := Vector3(line[i].x, 0, line[i].y)
			if not _lonely(p) or g.camp.size() and g.camp.at.distance_to(p) < 60.0:
				continue
			var along := (line[i + 2] - line[i - 2]).normalized()
			for s: float in [3.4, -3.4]:
				var c := p + Vector3(-along.y, 0, along.x) * s
				var k := o.normalized().dot(to) * 2.0 + g._rng.randf()
				if k > score and _open(c) and _open(p):
					score = k
					best = [g.data.on_ground(c), Person.yaw_of(p - c)]
	return best


## Away from the places of the army and the villages; a farm or a ruin only must not stand right there.
func _lonely(p: Vector3) -> bool:
	for z: String in g.ground.zones:
		var q: Dictionary = g.ground.zones[z]
		var room := 22.0 if q.kind in Land.HELD else -4.0
		if Vector2(q.at[0] - p.x, q.at[1] - p.z).length() < float(q.r) + room:
			return false
	return true


func _open(p: Vector3) -> bool:
	for x in range(-1, 2):
		for y in range(-1, 2):
			var c := g.ground.cell(p + Vector3(x, 0, y))
			if not g.ground.inside(c) or g.ground.blocked[c.y * g.ground.size.x + c.x] == 1:
				return false
	return not g.data.wet_at(p) and absf(g.data.height(p.x, p.z) - g.data.ground(p.x, p.z)) < 0.2 and absf(g.data.height(p.x + 2, p.z) - g.data.height(p.x - 2, p.z)) < 1.6


func set_down(kind: String, at: Vector3, yaw: float) -> void:
	now = {"kind": kind, "at": at, "yaw": yaw, "state": "", "who": null, "band": [], "ride": null}
	count += 1
	if kind == "truck":
		_truck()
		return
	g._queue.append(func() -> void:
		if now.is_empty() or now.at != at:
			return
		now.who = _lying(at, yaw, kind == "trap"))
	if kind == "hurt":
		_bleed(at, yaw)
	else:
		var spots := _hides(at, yaw)
		for i in spots.size():
			g._queue.append(func() -> void:
				if now.is_empty() or now.at != at or now.state != "":
					return
				now.band.append(_hidden(spots[i], i)))


func _person(at: Vector3, face: String, gun: String, killer: bool, things: Array) -> Stranger:
	var s := g._stranger({"id": 960 + now.band.size(), "called": NAMES[(count * 2 + now.band.size() * 3) % NAMES.size()], "who": face, "temper": Stranger.Temper.KILLER if killer else Stranger.Temper.KIND, "bond": "calm", "trust": 0,
		"bag": [12, things], "gun": gun, "hp": 100.0, "met": true, "at": at, "trail": PackedVector2Array(), "trail_i": 0, "stay": Vector3.INF})
	s.set_meta("roadside", true)
	# On this very spot: the blood is there already.
	s.global_position = g.data.on_ground(at) + Vector3(0, 0.03, 0)
	s.reset_physics_interpolation()
	return s


func _lying(at: Vector3, yaw: float, false_: bool) -> Stranger:
	var s := _person(at, Land.FACES[count % Land.FACES.size()], "pistol" if false_ else "", false_, [["rounds_smg", 24], ["cigarettes", 4], ["gold", 1]] if false_ else [["bread", 1]])
	s.set_meta("lying", true)
	s.bond = "calm"
	s._yaw = yaw
	s.figure.rotation.y = yaw
	s.figure.stay("sit")
	if s.gun_node:
		s.gun_node.visible = false
	s.figure.hold.influence = 0.0
	return s


func _hidden(at: Vector3, i: int) -> Stranger:
	var s := _person(at, Land.FACES[(count + i + 1) % Land.FACES.size()], BAND[i % BAND.size()], true, [["rounds", 10 + 4 * i], ["rags", 1], [["can", "grenade", "scrap"][i % 3], 1]])
	s.set_meta("hidden", true)
	s.low = true
	s.figure.crouch = 1.0
	s._yaw = Person.yaw_of(now.at - at)
	s.figure.rotation.y = s._yaw
	return s


## Behind stones and in bushes round the place; where there are none, farther off and flat on the ground.
func _hides(at: Vector3, yaw: float) -> Array:
	var out := []
	for c: PackedFloat32Array in g._covers(at):
		var p := Vector3(c[0], 0, c[2])
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d > 6.5 and d < 15.0 and g.data.is_free(p) and not out.any(func(o: Vector3) -> bool: return o.distance_to(p) < 3.5):
			out.append(p)
	out.shuffle()
	out = out.slice(0, 3)
	var a := yaw
	var n := 0
	while out.size() < 3 and n < 20:
		n += 1
		a += 2.1
		var p := g.open_spot(at + Vector3(cos(a), 0, sin(a)) * (10.0 + n * 0.3)) * Vector3(1, 0, 1)
		if not out.any(func(o: Vector3) -> bool: return o.distance_to(p) < 3.0):
			out.append(p)
	return out


## Under him, and the way he dragged himself to the road.
func _bleed(at: Vector3, yaw: float) -> void:
	var back_ := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	for i in 7:
		var p := g.data.on_ground(at + back_ * (0.2 + i * 1.15) + back_.cross(Vector3.UP) * sin(i * 1.7) * 0.5)
		var m := g.fx._lay(p, Vector2(1.9, 1.7) * (0.62 if i == 0 else 0.26 + 0.05 * (i % 3)), g.fx._stains[i % g.fx._stains.size()])
		_blood.append(m)


func _truck() -> void:
	var army: bool = (count / 4) % 2 == 0
	var id := g.free_slot()
	var r := g._rng
	var b := Bag.make(Ride.KINDS.truck.room, [["rags", r.randi_range(1, 3)], ["can", r.randi_range(1, 3)], ["scrap", 1]])
	if army:
		b.add("rounds", r.randi_range(15, 30))
		b.add("grenade", 1)
		b.add("fuel", 1)
	# On the road itself, along it.
	var at: Vector3 = g.data.on_ground(now.at + Vector3(-sin(now.yaw), 0, -cos(now.yaw)) * 2.0)
	var q := {"kind": "truck", "at": at + Vector3(0, 0.3, 0), "yaw": float(now.yaw) + PI * 0.5 + r.randf_range(-0.2, 0.2), "fuel": r.randf_range(14.0, 30.0), "id": id, "broken": true, "loan": g.clock, "trunk": b.keep()}
	g._parked[id] = q
	now["slot"] = id
	now.at = at
	if not army:
		return
	for i in 3:
		g._queue.append(func() -> void:
			if now.is_empty() or now.at != at:
				return
			var o := Basis(Vector3.UP, q.yaw) * ([Vector3(0.3, 0, -4.2), Vector3(2.6, 0, 0.5), Vector3(-2.7, 0, 1.8)][i] as Vector3)
			var c := g.ground.nearest_free(g.ground.cell(at + o))
			var p := Vector3(g.data.origin.x + c.x, 0, g.data.origin.y + c.y)
			var s := g._soldier(p, [], Person.yaw_of(at - p) if i == 0 else Person.yaw_of(p - at), "smg" if i == 1 else "rifle", "sergeant" if i == 1 else "soldier")
			s.squad = "road"
			now.band.append(s))


# ---------------------------------------------------------------- as he comes near

func _alive(s: Variant) -> bool:
	return is_instance_valid(s) and s.alive and g.people.has(s)


func _go_on(dt: float, h: Vector3) -> void:
	if now.kind == "truck":
		if g._parked[now.slot].has("gone") or not g._parked[now.slot].has("broken"):
			now.state = "done"
			_done()
		elif now.at.distance_to(h) < 26.0:
			g.hint("h_broken")
			if now.state == "":
				now.state = "seen"
				next = g.clock + g._rng.randf_range(REST[0], REST[1])
		return
	var s: Variant = now.who
	if now.state != "" or s == null:
		return
	if not _alive(s):
		if now.kind == "trap":
			spring()
		now.state = "done"
		_done()
		return
	var d: float = s.global_position.distance_to(h)
	_call -= dt
	if d < 24.0 and _call <= 0.0 and g.hero.alive:
		_call = 7.5
		s.say("r_hurt" if g._rng.randf() < 0.6 else "r_hurt2")
		g.hint("h_hurt")
	if now.kind != "trap":
		return
	if d < SPRUNG or now.band.any(func(o: Variant) -> bool: return is_instance_valid(o) and (not o.alive or o.hp < 100.0)) or s.hp < 100.0:
		spring()
		return
	if d < 21.0 and not now.has("warned"):
		# A scout looks at the ground before he looks at the man.
		for c in g.team():
			if (c as Stranger).trade == "scout" and c.bleed < 0.0 and c.global_position.distance_to(h) < 14.0:
				now["warned"] = true
				(c as Stranger).say("r_trap")
				_show()


## The others are seen: a sign over each.
func _show() -> void:
	for o: Variant in now.band:
		if _alive(o):
			o.set_meta("found", true)


## Up they come. late: seconds longer, when the surprise was his.
func spring(late := 0.0) -> void:
	if now.is_empty() or now.kind != "trap" or now.state != "":
		return
	now.state = "sprung"
	_show()
	var i := 0
	for o: Variant in [now.who] + now.band:
		if not _alive(o):
			continue
		var s: Stranger = o
		for k: String in ["lying", "found", "hidden"]:
			s.remove_meta(k)
		if s.bond == "beaten":
			continue
		s.figure.stay("")
		s.figure.hold.influence = 1.0
		if s.gun_node:
			s.gun_node.visible = true
		s.low = false
		s.bond = "calm"
		s.turn_on(g.hero)
		s._react = 1.2 + 0.45 * i + late
		i += 1
	Sfx.ui("spotted")
	g.shake(0.1)
	g.glass.call_out(Tr.t("trap_sprung"), Tr.t("trap_sprung_sub"))
	if not wiser:
		wiser = true
		get_tree().create_timer(9.0, false).timeout.connect(func() -> void: g.hint("h_blood"))
	_done()


## A shot nearby: whoever lies in wait takes it for his.
func shot(at: Vector3) -> void:
	if now.size() and now.kind == "trap" and now.state == "" and now.at.distance_to(at) < 46.0 and now.at.distance_to(g.hero.global_position) < 40.0:
		spring(0.9)


## He speaks to the one on the ground.
func asked(s: Stranger, key: String) -> void:
	if now.is_empty() or now.state != "":
		return
	if now.kind == "trap" and key in ["p_hands", "p_drop"] and s.aimed_at():
		# He looked twice.
		_show()
		s.remove_meta("lying")
		s.figure.hold.influence = 1.0
		if s.gun_node:
			s.gun_node.visible = true
		s._give_up()
		s.say("r_caught")
		get_tree().create_timer(1.4, false).timeout.connect(func() -> void: spring(1.2))
		return
	s.say("r_hurt2")


# ---------------------------------------------------------------- what he can do

func at_hand(h: Vector3) -> Dictionary:
	if _busy or now.is_empty() or now.kind == "truck" or now.state != "" or not _alive(now.who) or now.who.global_position.distance_to(h) > 2.6:
		return {}
	if g.pack.count("rags") > 0:
		return {"key": "do_bind", "icon": "bandage", "do": bind}
	g.hint("h_no_cloth")
	return {}


func bind() -> void:
	if now.kind == "trap":
		spring()
		return
	var hero := g.hero
	var s: Stranger = now.who
	_busy = true
	hero.low = true
	hero.busy = 2.4
	hero._yaw = Person.yaw_of(s.global_position - hero.global_position)
	hero.figure.play_full("kneel_work", 0.9)
	Sfx.at("bandage", s.global_position, -2.0)
	await g._wait(2.2)
	_busy = false
	if not hero.alive or g.over or not _alive(s) or now.is_empty():
		return
	hero.figure.stop_actions()
	g.pack.take("rags", 1)
	g._even(true)
	now.state = "done"
	g.stats["helped"] = int(g.stats.get("helped", 0)) + 1
	g.front.fame += 1
	_thanks(s)
	_done()


## He joins, he pays, or he knows something: each time another.
func _thanks(s: Stranger) -> void:
	var n := (count / 2 + int(g.weather.seed_)) % 3
	if n == 0 and not g.men.room():
		n = 1
	s.remove_meta("lying")
	if n == 0:
		var at := s.global_position
		var who := {"called": s.called, "who": s.who, "trade": ["scout", "medic", "gunner"][count % 3]}
		g._put_away(s)
		var m := g.men.enlist(who, at, true, "rifle")
		m.hp = 70.0
		m.say("r_join")
		g.hud.toast(Tr.t("joined") % m.called)
		g.hint("h_trade_" + str(who.trade))
		return
	s.figure.stay("")
	s.figure.hold.influence = 1.0
	s.trust = 4
	s._rest = 7.0
	if n == 1:
		s.say("r_pay")
		var r := g._rng
		var b := Bag.make(6, [["gold", r.randi_range(1, 2)], ["cigarettes", 5]])
		match r.randi() % 3:
			0: b.add("rounds", 24)
			1: b.add("medkit", 1)
			2: b.add("gun_parts", 1)
		g.leave_pile(g.data.on_ground(s.global_position + s.forward() * 0.9), b)
		Sfx.ui("take")
		return
	s.say("r_secret")
	get_tree().create_timer(2.6, false).timeout.connect(func() -> void:
		if g.over:
			return
		if g.officers.tell():
			return
		if g.stash.is_empty():
			g.hide_stash()
		elif not g.market.tell():
			g.spy())


func can_repair() -> bool:
	return g.pack.count("scrap") >= PARTS


func repair(r: Ride) -> void:
	if not can_repair():
		g.hud.toast(Tr.t("needs_parts") % PARTS)
		Sfx.ui("dry")
		return
	var hero := g.hero
	hero.busy = 4.2
	hero._yaw = Person.yaw_of(r.global_position - hero.global_position)
	hero.figure.play_full("interact", 0.45)
	for i in 3:
		Sfx.at("pry", r.global_position + Vector3.UP, -6.0)
		g.noise(r.global_position, 11.0, hero, false)
		await g._wait(1.3)
		if not hero.alive or g.over or not is_instance_valid(r):
			return
	hero.figure.stop_actions()
	g.pack.take("scrap", PARTS)
	g._parked[r.id].erase("broken")
	g._parked[r.id].erase("loan")
	g._parked[r.id]["seen"] = true
	r.mend()
	Sfx.at("motor_start", r.global_position, 0.0)
	g.hud.toast(Tr.t("repaired"))
	g.stats["repaired"] = int(g.stats.get("repaired", 0)) + 1


func _done() -> void:
	next = maxf(next, g.clock + g._rng.randf_range(REST[0], REST[1]))


func _clear() -> void:
	for o: Variant in [now.who] + now.band:
		if _alive(o):
			g._put_away(o)
	for m in _blood:
		if is_instance_valid(m):
			m.queue_free()
	_blood.clear()
	if now.kind == "truck" and g._parked[now.slot].has("broken"):
		# Somebody has towed it away.
		var q: Dictionary = g._parked[now.slot]
		var r: Variant = q.get("node")
		if r is Object and is_instance_valid(r):
			g.rides.erase(r)
			r.queue_free()
		q.clear()
		q.merge({"id": now.slot, "gone": true, "at": Vector3.ZERO, "kind": "jeep"})
	_done()
	now = {}

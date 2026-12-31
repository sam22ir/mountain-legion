class_name Convoy
extends Node
## The army's supply run: a jeep and a truck go by road from one of its places to another. Far from the hero they are only a number on a
## line; near him they are real. Whoever stops them has what they carry; where they arrive there are more soldiers than before.

const PACE := 6.0
## Metres between the two.
const GAP := 13.0
## Seconds from the news to the start, and when a smuggler sold the news.
const WAIT := 140.0
const EARLY := 260.0
const NEAR := 78.0
const FAR := 114.0
## The first two sit in the jeep, the others in the truck.
const CREW := [["soldier", "rifle"], ["sergeant", "smg"], ["soldier", "rifle"], ["soldier", "smg"], ["grenadier", "rifle"], ["soldier", "rifle"]]
## Men more in the place it reaches, each time, and at most.
const MORE := 2
const MOST := 3

enum { IDLE, WAITING, GO, HALT, FIGHT, MOUNT }

var g: Land
var phase := IDLE
## The hour of the next one, on the land's clock.
var next := 0.0
var from := ""
var to := ""
var line := PackedVector2Array()
## How far along the line the jeep is.
var at := 0.0
var left := 0.0
## Who of CREW is still alive.
var crew: Array = []
var cargo: Array = []
## A smuggler told: the map shows where it is.
var known := false
var jeep: Ride = null
var truck: Ride = null
var men := {}
var _sum := PackedFloat32Array()
var _ways: AStar2D
## Points of the roads that lie in a place -> which. Made once with the net, while the land loads (Land).
var _zone_of := {}
var _due := 0
var _eyes := 0.0
var _calm := 0.0
var _mount_t := 0.0
var _last := Vector3.INF
var _off := 0.0
var _s := {}


# ---------------------------------------------------------------- where it goes

## All the roads as one net.
func _net() -> AStar2D:
	if _ways:
		return _ways
	_ways = AStar2D.new()
	var ends := []
	var n := 0
	for r: String in g.ground.roads:
		var road: PackedVector2Array = g.ground.roads[r]
		for i in road.size():
			_ways.add_point(n, road[i])
			if i > 0:
				_ways.connect_points(n - 1, n)
			if i == 0 or i == road.size() - 1:
				ends.append([n, r])
			n += 1
	# Where one road begins on another.
	var first := 0
	for r: String in g.ground.roads:
		var road: PackedVector2Array = g.ground.roads[r]
		for e: Array in ends:
			if e[1] == r:
				continue
			var p := _ways.get_point_position(e[0])
			var best := 6.0
			var who := -1
			for i in road.size():
				var d := road[i].distance_to(p)
				if d < best:
					best = d
					who = first + i
			if who >= 0:
				_ways.connect_points(e[0], who)
		first += road.size()
	for i in _ways.get_point_ids():
		var p := _ways.get_point_position(i)
		var z := g.ground.zone_at(Vector3(p.x, 0, p.y), 10.0)
		if z != "":
			_zone_of[i] = z
	return _ways


func route(a: String, b: String) -> PackedVector2Array:
	var w := _net()
	for i: int in _zone_of:
		var z: String = _zone_of[i]
		# They would rather not drive through a village that is not theirs.
		w.set_point_weight_scale(i, 4.0 if g._flags.has(z) and g.states[z].own != "army" else 1.0)
	return _round(w.get_point_path(w.get_closest_point(_flat(g._flags[a])), w.get_closest_point(_flat(g._flags[b]))))


## Round the fountain on the square, not through it.
func _round(way_: PackedVector2Array) -> PackedVector2Array:
	const ROOM := 4.6
	for t: Array in g._wells:
		var c := Vector2(t[1], t[3])
		if t[0] != "fountain":
			continue
		var was := way_.duplicate()
		for i in way_.size():
			var o := was[i] - c
			if o.length() < ROOM:
				var along := (was[mini(i + 2, was.size() - 1)] - was[maxi(i - 2, 0)]).normalized()
				var t_ := o.dot(along)
				way_[i] = c + along * t_ + along.orthogonal() * sqrt(maxf(ROOM * ROOM - t_ * t_, 0.0))
	return way_


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _measure() -> void:
	_sum = PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		_sum.append(_sum[-1] + line[i].distance_to(line[i - 1]))


func total() -> float:
	return _sum[-1] if _sum.size() else 0.0


func spot(s: float) -> Vector3:
	s = clampf(s, 0.0, total())
	var i := clampi(_sum.bsearch(s), 1, line.size() - 1)
	var k := inverse_lerp(_sum[i - 1], _sum[i], s)
	var p := line[i - 1].lerp(line[i], k)
	return g.data.on_ground(Vector3(p.x, 0, p.y))


func way(s: float) -> float:
	return Person.yaw_of(spot(s + 3.0) - spot(s - 1.0))


## Where it is now, for the map.
func here() -> Vector3:
	return truck.global_position if is_instance_valid(truck) else spot(at)


func active() -> bool:
	return phase != IDLE


## Two places the army still holds. Of a few ways the one that comes nearest to the hero: the world is his.
func plan(wait := WAIT) -> bool:
	var theirs := []
	for z: String in g._flags:
		if g.states[z].own == "army":
			theirs.append(z)
	if theirs.size() < 2:
		return false
	# They set out where there is fuel: from the airfield, or else from the town.
	var depots := ["base", "town"].filter(func(z: String) -> bool: return z in theirs)
	var ready := depots.filter(g.front.fuelled)
	if depots.size() and ready.is_empty():
		return false
	from = ready[0] if ready.size() else theirs[g._rng.randi() % theirs.size()]
	theirs.erase(from)
	var best := INF
	line = PackedVector2Array()
	var h := _flat(g.hero.global_position)
	for i in 3:
		var z: String = theirs[g._rng.randi() % theirs.size()]
		var way_ := route(from, z)
		var d := INF
		for p in way_:
			d = minf(d, p.distance_to(h))
		if way_.size() > 20 and d < best:
			best = d
			to = z
			line = way_
	if line.is_empty():
		return false
	_measure()
	phase = WAITING
	left = wait
	at = GAP + 2.0
	crew = range(CREW.size())
	cargo = _fill().keep()
	return true


func _fill() -> Bag:
	var r := g._rng
	var b := Bag.make(Ride.KINDS.truck.room, [["rounds", r.randi_range(40, 70)], ["rounds_smg", r.randi_range(96, 150)], ["grenade", r.randi_range(2, 4)], ["medkit", 2], ["fuel", 2], ["can", r.randi_range(4, 7)], ["rags", 5], ["scrap", r.randi_range(3, 6)], ["charge", 1]])
	# One thing that is found nowhere else, or nearly.
	var luck := r.randf()
	b.add("lmg" if luck < 0.42 else ("scoped" if luck < 0.68 else "smg"), 1)
	if r.randf() < 0.4:
		b.add("big_bag", 1)
	if r.randf() < 0.4:
		b.add("coat", 1)
	return b


func announce() -> void:
	g.glass.banner(Tr.t("convoy") % Tr.t("z_" + to), Tr.t("convoy_sub"))
	Sfx.ui("paper")
	g.hint("h_convoy")
	g._goal_now()


## What stands under the goal while it is on its way.
func words() -> String:
	if phase == WAITING:
		return Tr.t("convoy_in") % [Tr.t("z_" + to), int(left) / 60, int(left) % 60]
	return Tr.t("convoy_on") % Tr.t("z_" + to) if active() else ""


func _end() -> void:
	phase = IDLE
	known = false
	next = g.clock + g._rng.randf_range(18.0, 27.0)
	men.clear()
	jeep = null
	truck = null
	line = PackedVector2Array()
	_sum = PackedFloat32Array()


# ---------------------------------------------------------------- every moment

func tick(delta: float) -> void:
	match phase:
		IDLE:
			var hour := fposmod(g.clock, 24.0)
			if g.clock >= next and hour > 7.0 and hour < 16.5 and g.war.is_empty() and not g.talking:
				if plan():
					announce()
				else:
					next = g.clock + 6.0
		WAITING:
			left -= delta
			if left <= 0.0:
				phase = GO
		GO:
			_go(delta)
		HALT:
			_halt(delta)
		FIGHT:
			_fight(delta)
		MOUNT:
			_climb(delta)


func _go(delta: float) -> void:
	var h := g.hero.global_position
	if truck == null:
		at += PACE * delta
		if at >= total() - 6.0:
			arrive()
			return
		var d := spot(at).distance_to(h)
		if d < NEAR and (d > 40.0 or not g.in_view(spot(at) + Vector3.UP, 1.15)):
			appear()
		return
	if _due > 0:
		return
	if truck.global_position.distance_to(h) > FAR:
		vanish()
		return
	_steer(delta)
	at = _s[jeep] if is_instance_valid(jeep) else _s[truck]
	if at >= total() - 8.0:
		arrive()
		return
	_eyes -= delta
	if _eyes <= 0.0:
		_eyes = 0.25
		_look_out()
	if _alarm():
		phase = HALT
		_off = 0.0


## Those in front and those behind keep their eyes open.
func _look_out() -> void:
	for i: int in [1, 0, 4, 3]:
		if men.has(i) and is_instance_valid(men[i]) and men[i].alive:
			men[i]._look(0.25)


func _alarm() -> bool:
	for i: int in crew.duplicate():
		var m: Variant = men.get(i)
		if not is_instance_valid(m) or not m.alive:
			crew.erase(i)
			_last = g.hero.global_position if _last == Vector3.INF else _last
			return true
		if m.mood == Soldier.Mood.FIGHT or m.mood == Soldier.Mood.SEARCH:
			_last = m.last_seen
			return true
		if m.mood == Soldier.Mood.WONDER:
			# From a seat he can only turn his head.
			m.mood = Soldier.Mood.POST
	return false


## Both go along the line itself, so no stone and no gatepost can hold them up. stop: they brake.
func _steer(delta: float, stop := false) -> void:
	for r: Ride in [jeep, truck]:
		if not is_instance_valid(r) or not r.driven():
			continue
		var pace := 0.0 if stop else PACE
		if is_instance_valid(jeep) and jeep.driven():
			var gap: float = _s[jeep] - _s[truck]
			pace *= clampf((GAP + 12.0 - gap) / 8.0, 0.3, 1.0) if r == jeep else clampf((gap - 6.0) / (GAP - 6.0), 0.0, 1.2)
		# Slower where the road turns.
		pace *= 1.0 - 0.55 * clampf(absf(wrapf(way(_s[r] + 7.0) - way(_s[r]), -PI, PI)) / 1.2, 0.0, 1.0)
		r.led = true
		r.speed = move_toward(r.speed, pace, delta * (7.0 if stop else 3.0))
		_s[r] = minf(_s[r] + r.speed * delta, total())
		r.global_position = spot(_s[r]) + Vector3(0, 0.02, 0)
		r.yaw = lerp_angle(r.yaw, way(_s[r]), 1.0 - exp(-4.5 * delta))
	if stop:
		return
	for r: Ride in [jeep, truck]:
		if not is_instance_valid(r):
			continue
		for q in g.rides:
			if not _across(r, q):
				continue
			if g._parked[q.id].has("seen"):
				# The hero's doing: a car left across the road stops them.
				_last = q.global_position
				phase = HALT
				_off = 0.0
				return
			_shove(q)


func _across(r: Ride, q: Ride) -> bool:
	if q == jeep or q == truck or q.driven() and (q != g.riding or absf(q.speed) > 2.0):
		return false
	# Somewhere on the next metres of its line.
	var p := _flat(q.global_position)
	for k in range(4, 11, 2):
		if _flat(spot(_s[r] + k)).distance_to(p) < 2.6 and absf(q.global_position.y - spot(_s[r] + k).y) < 2.0:
			return true
	return false


## Out of the way, to the side with more room.
func _shove(q: Ride) -> void:
	var over := Basis(Vector3.UP, way(at)) * Vector3(8.5, 0, 0)
	var a := g.open_spot(q.global_position + over)
	var b := g.open_spot(q.global_position - over)
	q.global_position = (a if a.distance_to(q.global_position + over) < b.distance_to(q.global_position - over) else b) + Vector3(0, 0.3, 0)
	q._still = 0.0
	q.reset_physics_interpolation()


# ---------------------------------------------------------------- real or not

func appear() -> void:
	_s.clear()
	jeep = _make("jeep", at) if crew.has(0) or crew.has(1) else null
	truck = _make("truck", at - GAP if jeep else at)
	truck.trunk = Bag.back(cargo)
	_due = crew.size()
	_last = Vector3.INF
	for i: int in crew:
		g._queue.append(_seat.bind(i))


func _make(kind: String, s: float) -> Ride:
	var id := g.free_slot()
	var q := {"kind": kind, "at": spot(s) + Vector3(0, 0.3, 0), "yaw": way(s), "fuel": 28.0 if kind == "jeep" else 56.0, "id": id, "convoy": true}
	g._parked[id] = q
	var r := Ride.make(g, kind, id, q)
	g.add_child(r)
	r.reset_physics_interpolation()
	g.rides.append(r)
	q["node"] = r
	_s[r] = s
	return r


func _seat(i: int) -> void:
	if not is_instance_valid(truck) or not crew.has(i) or men.has(i):
		return
	_due -= 1
	var r := jeep if i < 2 and is_instance_valid(jeep) else truck
	var m := g._soldier(r.global_position * Vector3(1, 0, 1), [] as Array[Vector3], r.yaw, "smg" if g.front.level("road") and i in [0, 4] else CREW[i][1], CREW[i][0])
	m.squad = "convoy"
	# After a few ambushes better men ride along.
	var lesson := g.front.level("road")
	m.wary = m.wary or lesson > 0
	if lesson > 1:
		m.hp = 135.0
		m.max_hp = 135.0
	men[i] = m
	r.climb(m)


## Back to being a number: what is left of them drives on.
func vanish() -> void:
	cargo = truck.trunk.keep()
	for i: int in men:
		if is_instance_valid(men[i]) and men[i].alive:
			for r: Ride in [jeep, truck]:
				if is_instance_valid(r):
					r.riders.erase(men[i])
			g._put_away(men[i])
	men.clear()
	for r: Ride in [jeep, truck]:
		if is_instance_valid(r):
			_drop_slot(r)
	jeep = null
	truck = null
	_due = 0
	phase = GO


func _drop_slot(r: Ride) -> void:
	g._parked[r.id] = {"id": r.id, "gone": true, "at": r.global_position, "kind": r.kind}
	g.rides.erase(r)
	r.queue_free()


## It stays where it stands and belongs to whoever takes it.
func _hand_over(r: Ride) -> void:
	if is_instance_valid(r):
		g._parked[r.id].erase("convoy")
		g._parked[r.id]["loan"] = g.clock


# ---------------------------------------------------------------- stopped

## Whoever fell and has been cleared away since is no longer of the crew.
func _count() -> void:
	for i: int in crew.duplicate():
		if not is_instance_valid(men.get(i)):
			crew.erase(i)
			men.erase(i)


func _halt(delta: float) -> void:
	_steer(delta, true)
	var fast := 0.0
	for r: Ride in [jeep, truck]:
		if is_instance_valid(r):
			fast = maxf(fast, absf(r.speed))
	_off -= delta
	if fast > 0.6 or _off > 0.0:
		return
	_off = 0.14
	_count()
	for i: int in crew:
		var m: Soldier = men[i]
		if m.alive and m.ride:
			m.ride.leave(m)
			m.post([m.global_position] as Array[Vector3], m._yaw)
			if m.mood != Soldier.Mood.FIGHT:
				m.hear(_last, true, g.hero)
			return
	phase = FIGHT
	_calm = 0.0


func _fight(delta: float) -> void:
	var h := g.hero.global_position
	var calm := true
	for i: int in crew.duplicate():
		var m: Variant = men.get(i)
		if not is_instance_valid(m) or not m.alive:
			crew.erase(i)
		elif m.mood != Soldier.Mood.POST:
			calm = false
	if g.riding != null and g.riding == jeep:
		_hand_over(jeep)
		jeep = null
	if crew.is_empty() or g.riding != null and g.riding == truck:
		_won(truck.global_position.distance_to(h) < 75.0)
		return
	_calm = _calm + delta if calm else 0.0
	if _calm > 12.0:
		phase = MOUNT
		_mount_t = 0.0


func _won(his: bool) -> void:
	for i: int in men:
		if is_instance_valid(men[i]) and men[i].alive:
			# Without a truck they are only men on a road.
			men[i].squad = "road"
	_hand_over(jeep)
	_hand_over(truck)
	if his:
		g.glass.banner(Tr.t("convoy_won"), Tr.t("convoy_won_sub"))
		Sfx.ui("freed")
		g._worth("convoy_%d" % int(g.clock), 2)
		g.chart.happened("convoy", here())
		g.front.note("road")
		g.front.fame += 1
		g.stats["convoys"] = int(g.stats.get("convoys", 0)) + 1
	_end()
	g._goal_now()


## A charge under the road: whoever still can gets out and looks for the one who laid it.
func struck(where: Vector3) -> void:
	if phase == FIGHT:
		return
	_last = where
	phase = HALT
	_off = 0.5


## Nobody found: they go back to their seats, and push away what stood across the road.
func _climb(delta: float) -> void:
	if _alarm():
		phase = HALT
		_off = 0.0
		return
	_mount_t += delta
	var all := true
	_count()
	if crew.is_empty():
		phase = FIGHT
		return
	for i: int in crew:
		var m: Soldier = men[i]
		if m.ride:
			continue
		var r := jeep if i < 2 and is_instance_valid(jeep) else truck
		var d := m.global_position.distance_to(r.global_position)
		if (d < 4.4 or _mount_t > 22.0) and r.has_seat():
			m.beat.clear()
			r.climb(m)
		else:
			all = false
			m.beat = [r.global_position + Basis(Vector3.UP, r.yaw) * Vector3(-2.0, 0, 0)]
	if not all:
		return
	for q in g.rides:
		if is_instance_valid(jeep) and _across(jeep, q) or _across(truck, q):
			_shove(q)
	if is_instance_valid(jeep) and not jeep.driven():
		# Nobody left to drive it.
		_hand_over(jeep)
		jeep = null
	_last = Vector3.INF
	phase = GO


# ---------------------------------------------------------------- the end of the road

func arrive() -> void:
	var st: Dictionary = g.states[to]
	if st.own == "army":
		st.dead = {}
		st["extra"] = mini(int(st.get("extra", 0)) + MORE, MOST)
		g.hud.toast(Tr.t("convoy_there") % Tr.t("z_" + to))
	if is_instance_valid(truck):
		# They get down and stay; what they brought is carried away.
		truck.trunk = Bag.make(Ride.KINDS.truck.room, [["can", 1]])
		for r: Ride in [jeep, truck]:
			if is_instance_valid(r):
				for p in r.riders.duplicate():
					r.leave(p)
					(p as Soldier).post([p.global_position] as Array[Vector3], p._yaw)
					(p as Soldier).squad = "help"
				_hand_over(r)
	_end()
	g._goal_now()


# ---------------------------------------------------------------- keeping it

func keep() -> Dictionary:
	return {"next": next, "phase": phase if phase in [IDLE, WAITING] else GO, "from": from, "to": to, "line": line, "at": at, "left": left, "crew": crew,
		"cargo": truck.trunk.keep() if is_instance_valid(truck) else cargo, "known": known}


func back(d: Dictionary) -> void:
	next = d.get("next", g.clock + 3.0)
	phase = d.get("phase", IDLE)
	if phase == IDLE:
		return
	from = d.from
	to = d.to
	line = d.line
	at = d.at
	left = d.left
	crew = d.crew
	cargo = d.cargo
	known = d.known
	_measure()
	if phase == GO and spot(at).distance_to(g.hero.global_position) < 60.0:
		# Not on top of him when he opens his eyes.
		at = maxf(at - 80.0, GAP + 2.0)

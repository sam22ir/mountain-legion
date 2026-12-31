class_name Officers
extends Node
## The three officers with a name: where each of them is, what the hero has done to him, and when he comes back for it.
## At home he is one of the men of his place. Whoever got away gathers a few men and looks for the hero wherever he is.

const ORDER := ["hound", "eye", "wall"]
const HOME := {"hound": "high", "eye": "base", "wall": "town"}
const ICON := {"hound": "paw", "eye": "eye", "wall": "guard"}
## A new season brings new men with the old habits.
const NAMES := 3
const WORST := 3
## Hours until he has his men together: the first time, and after he looked in vain.
const GATHERS := [14.0, 22.0]
const AGAIN := [9.0, 15.0]
## Seconds he looks before he turns back.
const PATIENCE := 170.0
const WITH := [["soldier", "rifle"], ["sergeant", "smg"], ["grenadier", "rifle"], ["soldier", "smg"]]

var g: Land
## habit -> {state: "home", "away", "dead"; level; next; known; met; times}
var all := {}
## The one who is after him now: {who, men: Array, dogs: Array, left, look, from}
var hunt := {}
var men := {}


func back(saved: Dictionary) -> void:
	for w: String in ORDER:
		all[w] = {"state": "home", "level": 0, "next": 0.0, "known": false, "met": false, "times": 0}
		if saved.has(w):
			all[w].merge(saved[w], true)
		if all[w].state == "home" and g.states[HOME[w]].own != "army":
			# His place is gone: he has a reason to look for the one who took it.
			all[w].state = "away"
			all[w].next = g.clock + g._rng.randf_range(GATHERS[0], GATHERS[1])


func keep() -> Dictionary:
	var d := all.duplicate(true)
	if hunt.size():
		d[hunt.who].next = g.clock + 1.5
	return d


func called(w: String) -> String:
	return Tr.t("o_%s_%d" % [w, (g.front.season - 1) % NAMES])


func living() -> Array:
	return ORDER.filter(func(w: String) -> bool: return all[w].state != "dead")


## Who stands on the officer's spot of this place, or "".
func at_post(z: String, i: int) -> String:
	for w: String in ORDER:
		if HOME[w] == z and all[w].state == "home" and spot(z) == i:
			return w
	return ""


static func spot(z: String) -> int:
	return {"base": 2}.get(z, 5)


func make(w: String, at: Vector3, points: Array[Vector3], look: float) -> Officer:
	var o: Officer = g._add(Officer.new(), w, at, look)
	o.arm(Officer.HABITS[w].gun, -1, 90)
	var pts: Array[Vector3] = []
	for p in points:
		pts.append(g.data.on_ground(p))
	if pts.is_empty():
		pts.append(g.data.on_ground(at))
	o.post(pts, look, 5.0)
	o.set_up(w, called(w), int(all[w].level))
	men[w] = o
	return o


func man(w: String) -> Officer:
	var o: Variant = men.get(w)
	return o if is_instance_valid(o) and o.alive and g.people.has(o) else null


# ---------------------------------------------------------------- every moment

func tick(dt: float) -> void:
	for w: String in ORDER:
		var q: Dictionary = all[w]
		var o := man(w)
		if o and (g.in_view(o.chest(), 0.95) and o.figure.visible or g.scout.has(o)):
			_meet(w)
		if q.state == "home" and g.states[HOME[w]].own != "army" and o == null:
			q.state = "away"
			q.next = g.clock + g._rng.randf_range(GATHERS[0], GATHERS[1])
	if hunt.size():
		_track(dt)
		return
	for w: String in ORDER:
		if all[w].state == "away" and g.clock >= float(all[w].next) and _may():
			_set_out(w)
			return


func _meet(w: String) -> void:
	all[w].known = true
	if all[w].met:
		return
	all[w].met = true
	g.chart.count += 1
	g.glass.call_out(called(w), Tr.t("o_%s_sub" % w))
	Sfx.ui("spotted")
	get_tree().create_timer(5.0, false).timeout.connect(func() -> void: g.hint("h_o_" + w))


## Only where a hunt is fair: in the open, by day or dusk, and with nothing else going on.
func _may() -> bool:
	var h := g.hero.global_position
	var hour := fposmod(g.clock, 24.0)
	if hour < 6.0 or hour > 22.0 or g._heat > 0.05 or g.war.size() or g.riding or g.talking or g.land.home.size() or g.scout.on or g.hero.hp < 45.0 or g.fought():
		return false
	if g.convoy.phase in [Convoy.HALT, Convoy.FIGHT] or g.camp.size() and g.camp.at.distance_to(h) < 48.0 or g.roadside.near():
		return false
	var z := g.ground.zone_at(h, 14.0)
	return z == "" or g.states[z].own == "none" and not g.ground.zones[z].kind in Land.HELD


func _set_out(w: String) -> void:
	var h := g.hero.global_position
	for i in 16:
		var a := g._rng.randf() * TAU
		var c := g.ground.cell(h + Vector3(cos(a), 0, sin(a)) * 57.0)
		if not g.ground.inside(c) or g.ground.blocked[c.y * g.ground.size.x + c.x] == 1:
			continue
		var from := g.data.on_ground(Vector3(g.data.origin.x + c.x, 0, g.data.origin.y + c.y))
		if g.data.wet_at(from) or g.in_view(from + Vector3.UP, 1.15):
			continue
		var way := g.data.path(from, h)
		if way.size() < 2 or way.size() > 60:
			continue
		_begin(w, from)
		return
	all[w].next = g.clock + 0.4


func _begin(w: String, from: Vector3) -> void:
	hunt = {"who": w, "men": [], "dogs": [], "left": PATIENCE, "look": 0.0, "due": 0, "fought": false}
	var q: Dictionary = all[w]
	var o := from - g.hero.global_position
	var side := "n" if absf(o.z) > absf(o.x) and o.z < 0.0 else ("s" if absf(o.z) > absf(o.x) else ("e" if o.x > 0.0 else "w"))
	g.glass.banner(Tr.t("o_hunts") % called(w), Tr.t("o_from_" + side))
	Sfx.ui("spotted")
	Quality.buzz(60, 0.7)
	q.known = true
	g.hint("h_hunted")
	var many := mini(2 + int(q.level), WITH.size())
	hunt.due = many + 1
	for i in many + 1:
		g._queue.append(func() -> void:
			if hunt.is_empty() or hunt.who != w:
				return
			hunt.due -= 1
			var c := g.ground.nearest_free(g.ground.cell(from + Vector3((i % 3) * 1.7 - 1.7, 0, floorf(i / 3.0) * 1.8)))
			var at := Vector3(g.data.origin.x + c.x, 0, g.data.origin.y + c.y)
			var s: Soldier
			if i == 0:
				s = make(w, at, [], 0.0)
				if w == "hound":
					for k in 1 + int(int(q.level) > 0):
						hunt.dogs.append(g._dog(s))
			else:
				s = g._soldier(at, [], 0.0, WITH[i - 1][1], WITH[i - 1][0])
				s.wary = true
			s.squad = "hunters"
			s.pace = 2.5
			hunt.men.append(s))


## They know roughly where he is, the better the nearer they are. Whoever is not found for long enough is left alone.
func _track(dt: float) -> void:
	if hunt.due > 0:
		return
	var w: String = hunt.who
	var h := g.hero.global_position
	hunt.left -= dt
	hunt.look -= dt
	var alive: Array = hunt.men.filter(func(s: Variant) -> bool: return is_instance_valid(s) and s.alive and g.people.has(s))
	var fight := false
	var near := INF
	for s: Soldier in alive:
		near = minf(near, s.global_position.distance_to(h))
		fight = fight or s.mood in [Soldier.Mood.FIGHT, Soldier.Mood.SEARCH]
	hunt.fought = hunt.fought or fight
	if fight:
		hunt.left = maxf(hunt.left, 40.0)
	var o := man(w)
	if o == null and alive.is_empty():
		hunt = {}
		return
	if o and not o.leaving and alive.size() == 1 and w != "wall" and hunt.fought and o.mood == Soldier.Mood.FIGHT:
		# Alone he does not stay.
		o.leave_field()
	if o == null and not fight:
		# Without him they are only men on a road.
		for s: Soldier in alive:
			s.squad = "road"
		hunt = {}
		return
	if hunt.left <= 0.0 and not fight or near > 100.0:
		if near > 46.0 and not alive.any(func(s: Soldier) -> bool: return g.in_view(s.chest(), 1.05)):
			_turn_back(alive)
			return
		if hunt.left <= 0.0 and hunt.look <= 0.0:
			hunt.look = 6.0
			for s: Soldier in alive:
				var away := s.global_position + ((s.global_position - h) * Vector3(1, 0, 1)).normalized() * 24.0
				s.beat.assign([g.open_spot(away)])
		return
	if hunt.look > 0.0:
		return
	hunt.look = 4.0
	var i := 0
	for s: Soldier in alive:
		if s.mood != Soldier.Mood.POST:
			continue
		var d := s.global_position.distance_to(h)
		var off := clampf(d * 0.28, 5.0, 15.0)
		var a := g._rng.randf() * TAU
		var to := h + Vector3(cos(a), 0, sin(a)) * off
		if s is Officer and w != "wall":
			# He lets the others go first.
			to = h + ((s.global_position - h) * Vector3(1, 0, 1)).normalized() * maxf(d - 9.0, 13.0)
		s.beat.assign([g.open_spot(to)])
		s.beat_look = Person.yaw_of(h - s.global_position)
		i += 1


func _turn_back(alive: Array) -> void:
	var w: String = hunt.who
	for s: Soldier in alive + hunt.dogs.filter(func(d: Variant) -> bool: return is_instance_valid(d) and d.alive and g.people.has(d)):
		g._put_away(s)
	all[w].next = g.clock + g._rng.randf_range(AGAIN[0], AGAIN[1])
	hunt = {}
	g.hud.toast(Tr.t("o_gave_up") % called(w))


func hunting(o: Officer) -> bool:
	return hunt.size() > 0 and hunt.who == o.habit


# ---------------------------------------------------------------- what becomes of him

func leaves(o: Officer) -> void:
	_meet(o.habit)
	o.call_out("shout")
	g.glass.call_out(Tr.t("o_leaves") % o.called, Tr.t("o_leaves_sub"))
	g.hint("h_leaves")
	for p in g.people:
		if p is Soldier and p != o and p.alive and not (p is Dog) and p.global_position.distance_to(o.global_position) < 32.0:
			# They cover him.
			p.alert(g.hero.global_position, g.hero)


func escaped(o: Officer) -> void:
	var w := o.habit
	var q: Dictionary = all[w]
	q.state = "away"
	q.level = mini(int(q.level) + 1, WORST)
	q.times = int(q.times) + 1
	q.next = g.clock + g._rng.randf_range(GATHERS[0], GATHERS[1])
	if o.id.contains("|"):
		g._out_of_it(o)
	for s in g._spots:
		if s.man is Object and is_instance_valid(s.man) and s.man == o:
			s.man = null
	g.chart.strike(o)
	g._put_away(o)
	if hunt.size() and hunt.who == w:
		hunt.men.erase(o)
	g.glass.banner(Tr.t("o_gone") % called(w), Tr.t("o_gone_sub"))
	Sfx.ui("spotted")
	g._save()


func fell(o: Officer) -> void:
	var w := o.habit
	var q: Dictionary = all[w]
	q.state = "dead"
	q["day"] = int(g.clock / 24.0)
	g.front.fame += 2
	g._worth("boss_%s_%d" % [w, g.front.season], 3)
	g.chart.happened("boss", o.global_position, w)
	g.stats["bosses"] = int(g.stats.get("bosses", 0)) + 1
	get_tree().create_timer(1.2, false).timeout.connect(func() -> void:
		g.glass.banner(Tr.t("o_dead") % called(w), Tr.t("o_dead_sub_%d" % (3 - living().size())))
		Sfx.ui("freed"))


## What only he carries.
func carried(o: Officer, b: Bag) -> void:
	match o.habit:
		"hound":
			b.add("boots" if not g.worn.has("boots") else "big_bag", 1)
			b.add("rounds_smg", 40)
			b.add("medkit", 1)
		"eye":
			b.add("scoped", 1)
			b.add("rounds", 24)
			b.add("binoculars", 1)
		"wall":
			b.add("lmg", 1)
			b.add("rounds_smg", 90)
			b.add("charge", 1)
	b.add("gold", 1 + o.rank)
	b.add("cigarettes", 6)


## Somebody who gave up names him. True when that was news.
func tell() -> bool:
	for w: String in ORDER:
		if all[w].state == "home" and not all[w].known:
			all[w].known = true
			g.chart.find(HOME[w], true)
			g.chart.count += 1
			g.hud.toast(Tr.t("o_told") % [called(w), Tr.t("z_" + HOME[w])])
			return true
	return false


func steel() -> void:
	g.hint("h_steel")


# ---------------------------------------------------------------- for the map

## Where he is, as far as the hero knows; INF: he does not.
func at(w: String) -> Vector3:
	var q: Dictionary = all[w]
	if not q.known or q.state == "dead":
		return Vector3.INF
	var o := man(w)
	if o and (g.in_view(o.chest()) or g.scout.has(o) or g.told_t > 0.0):
		return o.global_position
	if q.state == "home":
		return g.chart.middle(HOME[w]) if g.chart.knows(HOME[w]) else Vector3.INF
	return Vector3.INF


func word(w: String) -> String:
	var q: Dictionary = all[w]
	if q.state == "dead":
		return Tr.t("o_w_dead")
	if q.state == "home":
		return Tr.t("o_w_home") % Tr.t("z_" + HOME[w])
	return Tr.t("o_w_now" if hunt.size() and hunt.who == w else "o_w_away")


func lines() -> Array:
	var out := []
	for w: String in ORDER:
		var q: Dictionary = all[w]
		if q.known:
			out.append(["%s: %s" % [called(w), word(w)], 1 if q.state == "dead" else (-1 if q.state == "away" else 0)])
	return out

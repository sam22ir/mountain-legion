class_name Wild
extends Node
## The game of the land: now and then something feeds not far from his way, each kind where it lives and at its hour. What he shoots he can
## take apart; the meat goes over a fire (kitchen.gd).

## Seconds of walking in the open until the next.
const REST := [70.0, 150.0]
## How likely each kind is, by LandData.REGIONS: mountain, dry, farm, river, coast.
const LIVES := [{"boar": 5, "hare": 2, "partridge": 2}, {"hare": 5, "partridge": 4}, {"partridge": 5, "hare": 4}, {"boar": 4, "hare": 4, "partridge": 1}, {"hare": 3}]
const LIES := 420.0

var g: Land
var herd: Array = []
## Boar meat he has laid out for dogs: {at, left, node}.
var baits: Array = []
## {at, kind, who: Beast, t}
var down: Array = []
var next := 45.0
var _busy := false


## Rain and a waterfall cover his steps for animals too.
func hush() -> float:
	return g.weather.hush(false)


func tick(dt: float) -> void:
	for b: Variant in herd.duplicate():
		if not is_instance_valid(b) or not b.alive:
			herd.erase(b)
		elif b.gone():
			herd.erase(b)
			g._put_away(b)
		elif b.mood == Beast.Mood.GRAZE and g.in_view(b.chest(), 0.92):
			g.hint("h_game")
	for q: Dictionary in down.duplicate():
		q.t += dt
		if not is_instance_valid(q.who):
			down.erase(q)
		elif q.t > LIES and not g.in_view(q.at, 1.1) or q.at.distance_to(g.hero.global_position) > 130.0:
			q.who.queue_free()
			down.erase(q)
	for q: Dictionary in baits.duplicate():
		if q.left <= 0.0 or q.at.distance_to(g.hero.global_position) > 120.0:
			if is_instance_valid(q.node):
				q.node.queue_free()
			baits.erase(q)
	if herd.size() or not _may():
		return
	next -= dt
	if next <= 0.0:
		next = 12.0
		_bring()


func _may() -> bool:
	return g._heat < 0.05 and g.war.is_empty() and not g.talking and g.land.home.is_empty() and g.officers.hunt.is_empty()


func _bring() -> void:
	var h := g.hero.global_position
	var to := (g.hero.velocity if g.riding == null else g.riding.velocity) * Vector3(1, 0, 1)
	for i in 14:
		var a := g._rng.randf() * TAU
		if to.length() > 1.0 and i < 9:
			a = atan2(to.z, to.x) + g._rng.randf_range(-1.1, 1.1)
		var p := h + Vector3(cos(a), 0, sin(a)) * g._rng.randf_range(25.0, 38.0)
		var c := g.ground.cell(p)
		if not g.ground.inside(c) or g.ground.blocked[c.y * g.ground.size.x + c.x] == 1 or g.data.wet_at(p) or g.in_view(g.data.on_ground(p) + Vector3.UP * 0.5, 1.08):
			continue
		if not g.roadside._lonely(p) or g.data.road_at(p):
			continue
		set_down(pick(p), p)
		next = g._rng.randf_range(REST[0], REST[1])
		return


func pick(p: Vector3) -> String:
	var all: Dictionary = LIVES[g.ground.region_at(p)]
	var hour := fposmod(g.clock, 24.0)
	var sum := 0.0
	var w := {}
	for k: String in all:
		# Boars come out when the light goes; birds sleep then.
		w[k] = float(all[k]) * ((2.0 if k == "boar" else (0.0 if k == "partridge" else 1.0)) if hour < 6.5 or hour > 18.5 else 1.0)
		sum += w[k]
	var at := g._rng.randf() * sum
	for k: String in w:
		at -= w[k]
		if at <= 0.0:
			return k
	return "hare"


func set_down(kind: String, p: Vector3) -> void:
	var n: int = {"partridge": g._rng.randi_range(3, 5), "boar": 1, "hare": 1 + int(g._rng.randf() < 0.3)}[kind]
	var flock := []
	for i in n:
		g._queue.append(func() -> void:
			var at := g.open_spot(p + Vector3(g._rng.randf_range(-1.6, 1.6), 0, g._rng.randf_range(-1.6, 1.6)) * minf(n - 1.0, 1.0))
			var b := Beast.new()
			b.kind = kind
			b.flock = flock
			g._add(b, kind, at * Vector3(1, 0, 1), g._rng.randf() * TAU)
			flock.append(b)
			herd.append(b))


## One of them is dead.
func fell(b: Beast) -> void:
	herd.erase(b)
	g.people.erase(b)
	g.fx.stain(b.global_position, 0.5 if b.kind == "boar" else 0.25)
	Sfx.at("fall", b.global_position, -9.0)
	down.append({"at": g.data.on_ground(b.global_position), "kind": b.kind, "who": b, "t": 0.0})
	g.stats["game"] = int(g.stats.get("game", 0)) + 1
	for o: Variant in herd:
		if is_instance_valid(o) and o.alive:
			o.fear = 1.0
	g.hint("h_skin")


func at_hand(h: Vector3) -> Dictionary:
	if _busy:
		return {}
	for q in down:
		if q.at.distance_to(h) < 1.9:
			return {"key": "do_skin", "icon": "meat", "do": skin.bind(q)}
	return {}


func meat(kind: String) -> int:
	return int(Beast.KINDS[kind].meat) + (1 if kind == "boar" and g.has_blade() else 0)


## His people do not eat boar. The army's dogs do.
static func gives(kind: String) -> String:
	return "bait" if kind == "boar" else "meat_raw"


func lay_bait() -> bool:
	if g.pack.take("bait", 1) == 0:
		return false
	var at := g.data.on_ground(g.hero.global_position + g.hero.forward() * 0.8)
	var m := Items.model("bait")
	g.add_child(m)
	m.global_position = at
	m.reset_physics_interpolation()
	baits.append({"at": at, "left": 40.0, "node": m})
	g.hero.busy = 0.8
	g.hero.figure.play_upper("interact", 1.4)
	Sfx.ui("take")
	return true


## Something a dog would rather have than him. hot: it is already after him and only smells what lies close.
func bait_for(d: Dog) -> Dictionary:
	for q: Dictionary in baits:
		if q.at.distance_to(d.global_position) < (9.0 if d.mood == Soldier.Mood.FIGHT else 20.0):
			return q
	return {}


func skin(q: Dictionary) -> void:
	_busy = true
	var h := g.hero
	h.low = true
	h.busy = 2.9 if q.kind == "boar" else 1.9
	h._yaw = Person.yaw_of(q.at - h.global_position)
	h.figure.play_full("kneel_work", 0.9 if q.kind == "boar" else 1.3)
	Sfx.at("cloth", q.at, 0.0)
	await g._wait(h.busy - 0.2)
	_busy = false
	if not h.alive or g.over or not is_instance_valid(q.who):
		return
	h.figure.stop_actions()
	var n := meat(q.kind)
	var what := gives(q.kind)
	var left := g.gain(what, n)
	if left < n:
		g.hud.toast("+ " + Items.label(what, n - left))
	if left > 0:
		g.leave_pile(q.at, Bag.make(4, [[what, left]]))
	Sfx.ui("take")
	q.who.queue_free()
	down.erase(q)
	g.hint("h_raw" if what != "bait" else "h_bait")

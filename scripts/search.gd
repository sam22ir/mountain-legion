class_name Search
extends Node
## Cupboards, drawers, lockers, suitcases, crates: what stands in the houses can be opened. It takes a moment, it makes a noise,
## and what is in it comes to light one thing after the other. Whatever was opened stays open and is remembered with what is left in it.

## Seconds for one thing, standing and crouched; how much quieter he is then.
const EACH := 0.75
const EACH_LOW := 1.20
const HUSH := 0.42
const REACH := 1.25

var g: Land
## What he has opened: id -> {"bag", "t" the hour, "seen" how many have come to light, "again", "mine"}.
var stores := {}
## The one he is at: the entry in the house, or nothing.
var now := {}
var view: LootView
var _t := 0.0
var _count := 0


func keep() -> Dictionary:
	var out := {}
	for id: String in stores:
		var s: Dictionary = stores[id]
		out[id] = {"bag": s.bag.keep(), "t": s.t, "seen": s.seen, "again": s.again, "mine": s.mine}
	return out


func back(saved: Dictionary) -> void:
	for id: String in saved:
		var s: Dictionary = saved[id]
		stores[id] = {"bag": Bag.back(s.bag), "t": s.t, "seen": s.seen, "again": s.again, "mine": s.mine}


## The furniture he can reach: only in the room he is in, from its front.
func near(h: Vector3, more := 0.0) -> Dictionary:
	if g.land.home.is_empty():
		return {}
	var best := REACH + more
	var out := {}
	for b: Dictionary in g.land.home.boxes:
		var d := Vector2(b.front.x - h.x, b.front.z - h.z).length()
		if d < REACH + more and not fresh(b.id):
			# Emptied already: only when there is nothing else. Looked through: after what he has not opened yet.
			d += 0.8 if stores[b.id].bag.empty() else 0.45
		if d < best and absf(b.at.y - h.y) < 1.8:
			best = d
			out = b
	return out


func fresh(id: String) -> bool:
	return not stores.has(id) or _full_again(stores[id])


func _full_again(s: Dictionary) -> bool:
	return g.clock - s.t > Loot.REFILL and not (s.mine and not s.bag.empty())


## What is in it, now that he looks.
func store(b: Dictionary) -> Dictionary:
	var old: Dictionary = stores.get(b.id, {})
	if old.size() and not _full_again(old):
		return old
	var r := RandomNumberGenerator.new()
	r.seed = hash(b.id) + int(g.clock / Loot.REFILL) * 7919 + g.weather.seed_
	var bag := Bag.make(6, Loot.roll(b.table, tier(b.at), r, old.size() > 0))
	stores[b.id] = {"bag": bag, "t": g.clock, "seen": 0, "again": old.size() > 0, "mine": false}
	return stores[b.id]


func tier(at: Vector3) -> int:
	var z := g.ground.zone_at(at, 6.0)
	return Loot.TIER.get(g.ground.zones[z].kind if z != "" else "", 0)


## Something is his now: it stays there however long he is away.
func put_in(bag: Bag) -> void:
	for id: String in stores:
		if stores[id].bag == bag:
			stores[id].mine = true
			stores[id].seen = bag.slots.size()


func open(b: Dictionary) -> void:
	shut()
	var first := fresh(b.id)
	var s := store(b)
	now = b
	_count = s.bag.slots.size()
	var low := g.hero.low
	g.hero._yaw = Person.yaw_of(b.at - g.hero.global_position)
	g.hero.figure.play_upper("interact", 0.9)
	if first or not b.get("open", false):
		var kind: Dictionary = Boxes.ALL[b.what]
		Sfx.at(kind.sound, b.at + Vector3(0, 0.7, 0), -9.0 if low else -1.0)
		if first:
			g.noise(b.at, kind.heard * (HUSH if low else 1.0), g.hero, false)
			g.stats["searched"] = int(g.stats.get("searched", 0)) + 1
			g.hint("h_search")
	g.land.open_box(b, true)
	_t = 0.55
	view = LootView.new()
	view.search = self
	g.glass.add_child(view)


func shut() -> void:
	now = {}
	if view and is_instance_valid(view):
		view.queue_free()
	view = null


func opened() -> bool:
	return view != null and is_instance_valid(view) and not view.is_queued_for_deletion()


func each() -> float:
	return EACH_LOW if g.hero.low else EACH


func looking() -> bool:
	return now.size() > 0 and int(stores[now.id].seen) < stores[now.id].bag.slots.size()


func part() -> float:
	return clampf(1.0 - _t / each(), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if now.is_empty():
		return
	var h := g.hero
	if not h.alive or h.trigger or g.riding or Vector2(now.front.x - h.global_position.x, now.front.z - h.global_position.z).length() > REACH + 0.55:
		shut()
		return
	if not looking():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = each()
	var s: Dictionary = stores[now.id]
	s.seen = int(s.seen) + 1
	Sfx.at("rummage", now.at + Vector3(0, 0.7, 0), -12.0 if h.low else -6.0)
	h.figure.play_upper("interact", 1.3)
	if view:
		view.pop(int(s.seen) - 1)


## One of the things goes into his pack. i: which one.
func take(i: int) -> bool:
	if now.is_empty():
		return false
	var s: Dictionary = stores[now.id]
	var bag: Bag = s.bag
	if i >= bag.slots.size() or i >= int(s.seen):
		return false
	var q: Array = bag.slots[i].duplicate()
	var left := g.gain(q[0], q[1])
	if left == q[1]:
		g.hud.toast(Tr.t("full"))
		Sfx.ui("dry")
		return false
	bag.slots[i][1] = left
	if left <= 0:
		bag.slots.remove_at(i)
		s.seen = int(s.seen) - 1
	s.t = g.clock
	Sfx.ui("take")
	return true


func take_all() -> void:
	var i := 0
	while now.size() and i < int(stores[now.id].seen):
		if not take(i):
			i += 1

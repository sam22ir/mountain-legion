class_name Search
extends Node
## Cupboards, drawers, lockers, suitcases, crates: what stands in the houses can be opened; wells, boats, ruins and wrecks can be looked through.
## Some of the army's things are locked: a key, a crowbar or a charge. It takes a moment, it makes a noise,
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
## Locks that are open or broken: id -> the hour.
var unlocked := {}
## Locks he has stood before: the map knows only of these.
var seen_locks := {}
## How he is getting in just now: "", "keys" or "crowbar".
var trying := ""
var _pry := 0.0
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


## How far he stands from its front; from any side of what lies outside.
static func gap(b: Dictionary, h: Vector3) -> float:
	if not b.has("half"):
		return Vector2(b.front.x - h.x, b.front.z - h.z).length()
	var o := Vector2(h.x - b.at.x, h.z - b.at.z).rotated(b.turn)
	return Vector2(maxf(absf(o.x) - b.half.x, 0.0), maxf(absf(o.y) - b.half.y, 0.0)).length()


## What he can reach: the furniture of the room he is in, or what stands under the open sky.
func near(h: Vector3, more := 0.0) -> Dictionary:
	var best := REACH + more
	var out := {}
	for b: Dictionary in (g.land.home.boxes if g.land.home.size() else g.outside_near(h)):
		var d := gap(b, h)
		if d < REACH + more and not fresh(b.id):
			# Emptied already: only when there is nothing else. Looked through: after what he has not opened yet.
			d += 0.8 if stores[b.id].bag.empty() else 0.45
		if d < best and absf(b.at.y - h.y) < (2.6 if b.has("half") else 1.8):
			best = d
			out = b
	return out


# ---------------------------------------------------------------- locks

func locked(b: Dictionary) -> bool:
	if b.has("half"):
		return false
	if unlocked.has(b.id):
		# The army has closed it again, with something new in it.
		return b.what == "strongbox" and g.clock - float(unlocked[b.id]) > Loot.REFILL and fresh(b.id)
	if stores.has(b.id):
		return false
	return b.what == "strongbox" or b.what in Boxes.MAYBE and tier(b.at) >= 2 and posmod(hash(b.id + "lock"), 100) < 34


## [how, how many he has of it], in the order of the noise it makes.
func ways() -> Array:
	return Boxes.WAYS.keys().map(func(w: String) -> Array: return [w, g.pack.count(w)])


func try_way(w: String) -> void:
	if now.is_empty() or trying != "" or g.pack.count(w) == 0:
		Sfx.ui("dry")
		return
	if w == "charge":
		var b := now
		shut()
		g.blow_box(b)
		return
	trying = w
	_t = Boxes.WAYS[w][0]
	_pry = 0.0
	if w == "keys":
		Sfx.at("lock", now.at + Vector3(0, 0.7, 0), -7.0)
		g.hero.figure.play_upper("interact", 0.8)


func _open_up(b: Dictionary) -> void:
	unlocked[b.id] = g.clock
	g.stats["locks"] = int(g.stats.get("locks", 0)) + 1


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
	if locked(b):
		# First he has to get in.
		seen_locks[b.id] = true
		now = b
		g.hero._yaw = Person.yaw_of(b.at - g.hero.global_position)
		g.hero.figure.play_upper("interact", 0.9)
		Sfx.at("lock", b.at + Vector3(0, 0.7, 0), -9.0)
		g.hint("h_lock")
		_window()
		return
	var first := fresh(b.id)
	var s := store(b)
	now = b
	_count = s.bag.slots.size()
	var low := g.hero.low
	g.hero._yaw = Person.yaw_of(b.at - g.hero.global_position)
	g.hero.figure.play_upper("interact", 0.9)
	if first or not b.get("open", false):
		var kind: Dictionary = Boxes.about(b)
		Sfx.at(kind.sound, b.at + Vector3(0, 0.7, 0), -9.0 if low else -1.0)
		if first:
			g.noise(b.at, kind.heard * (HUSH if low else 1.0), g.hero, false)
			g.stats["searched"] = int(g.stats.get("searched", 0)) + 1
			g.hint("h_search")
	if not b.has("half"):
		g.land.open_box(b, true)
	_t = 0.55
	_window()


func _window() -> void:
	view = LootView.new()
	view.search = self
	g.glass.add_child(view)


func shut() -> void:
	now = {}
	trying = ""
	if view and is_instance_valid(view):
		view.queue_free()
	view = null


func opened() -> bool:
	return view != null and is_instance_valid(view) and not view.is_queued_for_deletion()


func each() -> float:
	return EACH_LOW if g.hero.low else EACH


func looking() -> bool:
	return now.size() > 0 and stores.has(now.id) and not at_lock() and int(stores[now.id].seen) < stores[now.id].bag.slots.size()


## He stands before a lock and not before what is in there.
func at_lock() -> bool:
	return now.size() > 0 and locked(now)


func part() -> float:
	if trying != "":
		return clampf(1.0 - _t / float(Boxes.WAYS[trying][0]), 0.0, 1.0)
	return clampf(1.0 - _t / each(), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if now.is_empty():
		return
	var h := g.hero
	if not h.alive or h.trigger or g.riding or gap(now, h.global_position) > REACH + 0.55:
		shut()
		return
	if trying != "":
		_work(delta)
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


## Turning the key, or leaning on the iron: that is heard by everybody near, each time it slips.
func _work(delta: float) -> void:
	_t -= delta
	_pry -= delta
	var at: Vector3 = now.at + Vector3(0, 0.7, 0)
	if trying == "crowbar" and _pry <= 0.0:
		_pry = 1.15
		Sfx.at("pry", at, 0.0)
		g.hero.figure.play_upper("interact", 1.5)
		g.shake(0.06)
		Quality.buzz(25, 0.4)
		g.noise(now.at, Boxes.WAYS.crowbar[1], g.hero, false)
	if _t > 0.0:
		return
	var b := now
	if trying == "keys":
		g.pack.take("keys", 1)
		Sfx.at("lock", at, -3.0)
	else:
		Sfx.at("open_metal", at, 2.0)
	_open_up(b)
	open(b)


## One of the things goes into his pack. i: which one.
func take(i: int) -> bool:
	if now.is_empty() or at_lock():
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
	if at_lock():
		return
	while now.size() and i < int(stores[now.id].seen):
		if not take(i):
			i += 1

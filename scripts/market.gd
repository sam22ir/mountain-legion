class_name Market
extends Node
## The two smugglers of the open land: where they camp, what they carry, and what they know.

const MANY := 2
## Hours in one place.
const STAY := 72.0
## What he asks for a thing worth one.
const GAIN := 1.3
const NAMES := ["Moussa", "Zoubir"]
const FACES := ["drifter_c", "farmer"]
## Thing, how likely, fewest, most. The first deals in arms, the second in what one needs to live.
const STOCK := [
	[["rounds", 1.0, 20, 40], ["rounds", 0.6, 10, 30], ["rounds_smg", 0.9, 48, 96], ["grenade", 0.8, 1, 3], ["rifle", 0.7, 1, 1], ["smg", 0.55, 1, 1], ["rags", 0.8, 2, 4], ["fuel", 0.5, 1, 1], ["dates", 0.6, 1, 3], ["scrap", 0.8, 2, 4], ["charge", 0.4, 1, 1], ["big_bag", 0.35, 1, 1], ["knife", 0.5, 1, 1], ["crowbar", 0.7, 1, 1], ["gun_parts", 0.45, 1, 1], ["keys", 0.35, 1, 1], ["binoculars", 0.5, 1, 1], ["tripwire", 0.45, 1, 2], ["road_mine", 0.25, 1, 1], ["scoped", 0.14, 1, 1], ["silent", 0.18, 1, 1]],
	[["medkit", 1.0, 1, 1], ["medkit", 0.5, 1, 1], ["can", 1.0, 2, 3], ["bread", 0.9, 1, 3], ["flask", 0.8, 1, 1], ["rags", 1.0, 3, 6], ["fuel", 0.9, 1, 1], ["fuel", 0.4, 1, 1], ["coat", 0.7, 1, 1], ["tent", 0.5, 1, 1], ["big_bag", 0.6, 1, 1], ["rounds", 0.6, 10, 20], ["boots", 0.6, 1, 1], ["coat_thick", 0.35, 1, 1], ["cigarettes", 0.8, 4, 10]],
]
## What he has seen, and what he asks for it.
const NEWS := {"convoy": 14, "stash": 12, "men": 6}

var g: Land
var all: Array[Dictionary] = []
var _new := false
var _where := {}


func back(saved: Array) -> void:
	for q: Dictionary in saved:
		all.append({"id": q.id, "spot": q.spot, "until": q.until, "known": q.known, "stock": Bag.back(q.stock), "day": q.day, "man": null, "node": null})
	while all.size() < MANY:
		var id := all.size()
		# The first is an old friend: the hero knows where to find him from the beginning.
		all.append({"id": id, "spot": "", "until": 0.0, "known": false, "stock": Bag.make(15), "day": 0, "man": null, "node": null})
		_move(all[id], g.hero.global_position, id == 0)
		all[id].known = id == 0
		_new = true


func keep() -> Array:
	return all.map(func(q: Dictionary) -> Dictionary: return {"id": q.id, "spot": q.spot, "until": q.until, "known": q.known, "stock": q.stock.keep(), "day": q.day})


## To another ruin. near: the closest one that is not too close; otherwise wherever the wind blows.
func _move(q: Dictionary, h: Vector3, near := false) -> void:
	var free := []
	for z: String in g.ground.zones:
		if g.ground.zones[z].kind != "ruin" or all.any(func(o: Dictionary) -> bool: return o.spot == z):
			continue
		var c: Array = g.ground.zones[z].at
		var d := Vector2(c[0] - h.x, c[1] - h.z).length()
		if d > 90.0:
			free.append([d, z])
	free.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	q.spot = free[0 if near else g._rng.randi() % free.size()][1]
	q.until = g.clock + STAY * g._rng.randf_range(0.8, 1.2)
	q.known = false
	_restock(q)


func _restock(q: Dictionary) -> void:
	q.day = int(g.clock / 24.0)
	q.stock = Bag.make(15)
	for s: Array in STOCK[int(q.id) % STOCK.size()]:
		if g._rng.randf() < s[1]:
			q.stock.add(s[0], g._rng.randi_range(s[2], s[3]))


func place(q: Dictionary) -> Vector3:
	if not _where.has(q.spot):
		_where[q.spot] = _clearing(q.spot)
	return _where[q.spot]


## Beside the ruin, with room all round for him, his fire and a customer.
func _clearing(z: String) -> Vector3:
	var c: Array = g.ground.zones[z].at
	for r: float in [8.0, 10.0, 12.0, 14.0, 17.0]:
		for i in 16:
			var p := Vector3(c[0] + cos(i * TAU / 16.0) * r, 0, c[1] + sin(i * TAU / 16.0) * r)
			var good := true
			for x in range(-3, 4):
				for y in range(-3, 4):
					var k := g.ground.cell(p + Vector3(x, 0, y))
					good = good and g.ground.blocked[k.y * g.ground.size.x + k.x] == 0
			if good and absf(g.data.height(p.x - 3, p.z) - g.data.height(p.x + 3, p.z)) < 1.6 and absf(g.data.height(p.x, p.z - 3) - g.data.height(p.x, p.z + 3)) < 1.6:
				return g.data.on_ground(p)
	return g.open_spot(Vector3(c[0] + 8.0, 0, c[1] + 6.0))


## Once a second.
func tick() -> void:
	var h := g.hero.global_position
	for q in all:
		var d := place(q).distance_to(h)
		var here: bool = q.node != null and is_instance_valid(q.node)
		if d > 100.0:
			if here:
				_pack_up(q)
			if g.clock > q.until:
				_move(q, h)
			elif int(g.clock / 24.0) > int(q.day) + 1:
				_restock(q)
		elif d < 66.0 and not here:
			_set_up(q)
		if here and d < 20.0 and not q.known:
			q.known = true
			g.hint("h_trader")


func _set_up(q: Dictionary) -> void:
	var at := place(q)
	var n := Node3D.new()
	g.add_child(n)
	q.node = n
	for s: Array in [["fire_pit", 1.6, 1.2, 0.0], ["crate_wood", -1.5, -0.4, 0.3], ["crate_ammo", -1.4, 0.7, 1.2], ["sack_bag", -0.6, -1.3, 0.8], ["lantern", -1.4, -0.4, 0.0]]:
		var m := MeshInstance3D.new()
		m.mesh = LandStage.mesh_of(s[0])
		n.add_child(m)
		var p := g.data.on_ground(at + Vector3(s[1], 0, s[2]))
		if s[0] == "lantern":
			p.y += 0.75
		m.global_position = p
		m.rotation.y = s[3]
		m.reset_physics_interpolation()
	var hearth := g.data.on_ground(at + Vector3(1.6, 0.0, 1.2))
	g.fx.fire(hearth + Vector3(0, 0.15, 0), n)
	Sfx.place("fire", n, hearth + Vector3(0, 0.4, 0), -5.0, 22.0)
	g._queue.append(func() -> void:
		if q.node != n:
			return
		var t := g._add(Trader.new(), FACES[int(q.id) % FACES.size()], at * Vector3(1, 0, 1), PI) as Trader
		t.called = NAMES[int(q.id) % NAMES.size()]
		t.hold_at = t.global_position
		q.man = t)


func _pack_up(q: Dictionary) -> void:
	if q.man != null and is_instance_valid(q.man):
		g._put_away(q.man)
	q.node.queue_free()
	q.man = null
	q.node = null


## The one within reach, or an empty one.
func near(h: Vector3) -> Dictionary:
	for q in all:
		if q.man != null and is_instance_valid(q.man) and q.man.global_position.distance_to(h) < 2.6:
			return q
	return {}


## Someone in a village knows where one of them camps.
func tell() -> bool:
	for q in all:
		if not q.known:
			q.known = true
			g.hud.toast(Tr.t("trader_told"))
			return true
	return false


# ---------------------------------------------------------------- a thing for a thing

static func worth(slots: Array, gain := 1.0) -> float:
	var n := 0.0
	for s: Array in slots:
		n += float(Items.WORTH[s[0]]) * s[1]
	return n * gain


## What he asks for these things and this news; rounded up, as he does.
static func price(want: Array, news: Array) -> int:
	var n := worth(want, GAIN)
	for k: String in news:
		n += NEWS[k]
	return ceili(n - 0.001)


## The news he has just now.
func news() -> Array:
	var out := []
	var theirs := 0
	var unseen := false
	for z: String in g._flags:
		if g.states[z].own == "army":
			theirs += 1
			unseen = unseen or not g.spied(z)
	if not g.convoy.known and (g.convoy.active() or theirs >= 2 and g.front.rolling()):
		out.append("convoy")
	if g.stash.is_empty():
		out.append("stash")
	if unseen:
		out.append("men")
	return out


## "" when it is done, otherwise the word that says why not.
func swap(q: Dictionary, give: Array, want: Array, told: Array) -> String:
	if want.is_empty() and told.is_empty():
		return "trade_pick"
	if floori(worth(give) + 0.001) < price(want, told):
		return "trade_low"
	# Tried on a copy first: nothing may be lost for want of room.
	var trial := Bag.back(g.pack.keep())
	for s: Array in give:
		if trial.take(s[0], s[1]) < s[1]:
			return "trade_low"
	for s: Array in want:
		if q.stock.count(s[0]) < s[1]:
			return "trade_pick"
		if trial.add(s[0], s[1]) > 0:
			return "full"
	for s: Array in give:
		g.pack.take(s[0], s[1])
		q.stock.add(s[0], s[1])
	for s: Array in want:
		q.stock.take(s[0], s[1])
		g.pack.add(s[0], s[1])
	g._even(true)
	for k: String in told:
		match k:
			"convoy": g.hear_of_convoy()
			"stash": g.hide_stash()
			"men": g.spy()
	if is_instance_valid(q.man):
		q.man.say("s_deal")
	return ""

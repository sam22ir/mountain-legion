class_name Camp
extends Node
## What the hero builds round his tent: a bigger store, a workbench, a stable, a post for two men, a net of branches. The camp itself is
## Land.camp; here are its `built` and `guards`. Wood and spare parts come out of the pack and the chest alike.

const ORDER := ["store", "bench", "stable", "post", "net"]
const BUILDS := {
	"store": {"cost": {"wood": 6, "scrap": 2}, "at": Vector3(-3.4, 0, -1.0), "look": [["chest", 0.0, 0.0, 1.4], ["crate_wood", 0.2, 1.0, 0.4]]},
	"bench": {"cost": {"wood": 5, "scrap": 4}, "at": Vector3(3.0, 0, -0.4), "look": [["table", 0.0, 0.0, 1.5], ["crate_ammo", -0.3, 1.1, 0.2]]},
	"stable": {"cost": {"wood": 8, "scrap": 1}, "at": Vector3(6.4, 0, 2.6), "look": [["pen", 0.0, -1.6, 0.0], ["pen", 2.0, 0.4, 1.57], ["haystack", 0.3, 0.6, 0.0]]},
	"post": {"cost": {"wood": 6, "scrap": 2}, "at": Vector3(-4.6, 0, 4.2), "look": [["bags_a", 0.0, 0.0, 0.5], ["barrel", 1.7, 0.7, 0.0]]},
	"net": {"cost": {"wood": 3, "rags": 4}, "at": Vector3(0.0, 0, -3.0), "look": [["bush_a", -1.8, 0.2, 0.0], ["bush_b", 0.4, -0.5, 1.0], ["bush_a", 2.1, 0.4, 2.0]]},
}
## What the bench turns into what: [thing, how many, what it takes].
const MAKES := [["rounds", 10, {"scrap": 1}], ["rounds_smg", 18, {"scrap": 1}], ["medkit", 1, {"rags": 5}], ["grenade", 1, {"scrap": 2}], ["charge", 1, {"scrap": 3, "grenade": 1}],
	["tripwire", 1, {"scrap": 1, "grenade": 1}], ["road_mine", 1, {"scrap": 2, "charge": 1}]]
## A better gun, step by step: first it shoots straighter, then it loads faster.
const TUNE := [{"gun_parts": 1, "scrap": 2}, {"gun_parts": 2, "scrap": 3}]
const STORE := 28
const BIG_STORE := 48
const MOST := 3

var g: Land
var _nodes: Array[Node] = []
var _men: Array[Comrade] = []
var _day := -1


func built(what: String) -> bool:
	return g.camp.size() > 0 and g.camp.get("built", []).has(what)


func guards() -> Array:
	return g.camp.get("guards", []) if g.camp.size() else []


# ---------------------------------------------------------------- wood and parts

func have(what: String) -> int:
	return g.pack.count(what) + (g.camp.chest.count(what) if g.camp.size() else 0)


func enough(cost: Dictionary) -> bool:
	for w: String in cost:
		if have(w) < int(cost[w]):
			return false
	return true


func _pay(cost: Dictionary) -> void:
	for w: String in cost:
		var left: int = cost[w]
		left -= g.pack.take(w, left)
		if left > 0:
			g.camp.chest.take(w, left)
	g._even(true)


func build(what: String) -> bool:
	if g.camp.is_empty() or built(what) or not enough(BUILDS[what].cost):
		return false
	_pay(BUILDS[what].cost)
	if not g.camp.has("built"):
		g.camp["built"] = []
	g.camp.built.append(what)
	if what == "store":
		g.camp.chest.room = BIG_STORE
	_put_up(what)
	Sfx.at("stone", place(what), 0.0)
	Sfx.at("lock", place(what), -2.0)
	g._worth("camp_" + what, 1)
	g.glass.banner(Tr.t("c_" + what), Tr.t("c_%s_do" % what))
	if what == "stable":
		_mule()
	g._save()
	return true


## Makes one lot at the bench; into the pack, or the chest when that is full.
func make(i: int) -> bool:
	var m: Array = MAKES[i]
	if not built("bench") or not enough(m[2]):
		return false
	var trial := Bag.back(g.pack.keep())
	for w: String in m[2]:
		trial.take(w, m[2][w])
	var to: Bag = g.pack if trial.add(m[0], m[1]) == 0 else g.camp.chest
	if to == g.camp.chest and Bag.back(to.keep()).add(m[0], m[1]) > 0:
		g.hud.toast(Tr.t("full"))
		return false
	_pay(m[2])
	to.add(m[0], m[1])
	g._even(true)
	g.hud.toast("+ " + Items.label(m[0], m[1]))
	Sfx.ui("lock")
	return true


## The gun in his hands, on the bench.
func tune() -> bool:
	var gun := g.hero.gun
	var n := g.tuned(gun)
	if gun == "" or n >= TUNE.size() or not built("bench") or not enough(TUNE[n]):
		return false
	_pay(TUNE[n])
	g.fine[gun] = n + 1
	g.hud.toast(Tr.t("tuned_%d" % (n + 1)) % Items.label(gun))
	Sfx.ui("lock")
	return true


# ---------------------------------------------------------------- how it looks

func place(what: String) -> Vector3:
	var p: Vector3 = g.camp.at + Basis(Vector3.UP, g.camp.yaw) * (BUILDS[what].at as Vector3)
	return g.data.on_ground(p) if what in ["net", "store", "bench"] else g.open_spot(p)


func raise_all() -> void:
	clear()
	for w: String in g.camp.get("built", []):
		_put_up(w)


func _put_up(what: String) -> void:
	var at := place(what)
	var turn := Basis(Vector3.UP, g.camp.yaw)
	for q: Array in BUILDS[what].look:
		var m := MeshInstance3D.new()
		m.mesh = LandStage.mesh_of(q[0])
		g.add_child(m)
		m.global_position = g.data.on_ground(at + turn * Vector3(q[1], 0, q[2]))
		m.global_basis = turn * Basis(Vector3.UP, q[3])
		m.reset_physics_interpolation()
		_nodes.append(m)
		if q[0] in ["chest", "table", "bags_a", "haystack"]:
			var b := StaticBody3D.new()
			b.collision_mask = 0
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = {"chest": Vector3(0.9, 0.7, 0.5), "table": Vector3(1.2, 0.8, 0.7), "bags_a": Vector3(2.7, 1.0, 0.7), "haystack": Vector3(1.9, 1.6, 1.9)}[q[0]]
			cs.shape = box
			cs.position.y = box.size.y * 0.5
			b.add_child(cs)
			m.add_child(b)


func clear() -> void:
	for n in _nodes:
		n.queue_free()
	_nodes.clear()
	_send_off()


## The tent comes down: half of the wood and the parts can be used again. The men go home.
func strike() -> void:
	var back := Bag.make(12)
	for w: String in g.camp.get("built", []):
		for c: String in BUILDS[w].cost:
			back.add(c, int(BUILDS[w].cost[c]) / 2)
	if not back.empty():
		g.leave_pile(g.data.on_ground(g.hero.global_position + g.hero.forward() * 0.9), back)
	clear()


# ---------------------------------------------------------------- the men who stay

## Who of those with him could stay here.
func willing() -> Stranger:
	for c in g.team():
		if c.bleed < 0.0 and c.global_position.distance_to(g.camp.at) < 16.0:
			return c as Stranger
	return null


func post_man(s: Stranger) -> bool:
	if not built("post") or guards().size() >= MOST or s == null:
		return false
	if not g.camp.has("guards"):
		g.camp["guards"] = []
	g.camp.guards.append({"called": s.called, "who": s.who, "gun": s.gun if s.gun != "" else "rifle", "hungry": 0})
	# What he carried goes into the chest, as far as there is room.
	s.bag.pour(g.camp.chest)
	for q in g.crowd:
		if q.get("man") is Object and q.man == s:
			q["man"] = null
			q["gone"] = g.clock + 60.0
	g._put_away(s)
	g.companion = g.team()[0] if g.team().size() else null
	g.hud.toast(Tr.t("c_stays") % s.called)
	Sfx.ui("take")
	_show_men()
	g._save()
	return true


## They stand there when the hero is near enough to see them.
func tick() -> void:
	if g.camp.is_empty():
		_send_off()
		return
	var d: float = g.camp.at.distance_to(g.hero.global_position)
	if d < 58.0 and _men.is_empty() and guards().size():
		_show_men()
	elif d > 84.0 and _men.size():
		_send_off()


func _show_men() -> void:
	_send_off()
	var i := 0
	for q: Dictionary in guards():
		var at := g.open_spot(place("post") + Vector3(1.0 - i * 2.2, 0, 1.4))
		var c := g._add(Comrade.new(), q.who, at * Vector3(1, 0, 1), 0.0) as Comrade
		c.arm(q.gun, -1, 60)
		c.hold_at = c.global_position
		c.look_at_yaw = float(g.camp.yaw) + PI + (0.8 if i else -0.5)
		c.join(true)
		c.set_meta("called", q.called)
		_men.append(c)
		i += 1


func _send_off() -> void:
	for c in _men:
		if is_instance_valid(c):
			g._put_away(c)
	_men.clear()


## Every morning: the men eat out of the chest, and the stable has a mule again.
func morning() -> void:
	if g.camp.is_empty():
		return
	for q: Dictionary in guards().duplicate():
		var ate := false
		for w: String in ["fish_grilled", "roast", "bread", "dates", "can"]:
			if g.camp.chest.take(w, 1):
				ate = true
				break
		q.hungry = 0 if ate else int(q.hungry) + 1
		if q.hungry >= 2:
			g.camp.guards.erase(q)
			g.hud.toast(Tr.t("c_left") % q.called)
			if _men.size():
				_show_men()
		elif q.hungry == 1:
			g.hud.toast(Tr.t("c_hungry") % q.called)
	_mule()


func _mule() -> void:
	if not built("stable"):
		return
	var at := place("stable")
	for q in g._parked:
		if not q.has("gone") and q.kind == "mule":
			var r: Variant = q.get("node")
			var p: Vector3 = r.global_position if r is Object and is_instance_valid(r) else q.at
			if p.distance_to(at) < 30.0:
				return
	var id := g.free_slot()
	g._parked[id] = {"kind": "mule", "at": g.open_spot(at + Vector3(0.4, 0, 2.2)) + Vector3(0, 0.3, 0), "yaw": float(g.camp.yaw), "fuel": 0.0, "id": id, "seen": true}


## How likely a thief who found the camp goes away with something: 1 as before.
func risk() -> float:
	return (0.5 if built("net") else 1.0) * (1.0 if guards().is_empty() else 0.12)

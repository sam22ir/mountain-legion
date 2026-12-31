class_name Traps
extends Node
## What the hero leaves behind him: a grenade on a wire for whoever walks there, a charge under the road for whatever drives there.
## Both lie where they are until somebody finds them the hard way, or he takes them up again.

const THING := {"wire": "tripwire", "mine": "road_mine"}
## Half of the longest wire, and the shortest one that is worth tying.
const HALF := 1.1
const LEAST := 0.42
const MOST := 8
## Seconds between the wire and the bang: one step.
const FUSE := 0.45

var g: Land
## {kind, at, yaw, half, node}
var all: Array[Dictionary] = []
var _was := {}
var _slow := 0.0


func back(saved: Array) -> void:
	for q: Dictionary in saved:
		all.append({"kind": q.kind, "at": q.at, "yaw": q.yaw, "half": q.half, "node": null})


func keep() -> Array:
	return all.map(func(q: Dictionary) -> Dictionary: return {"kind": q.kind, "at": q.at, "yaw": q.yaw, "half": q.half})


## Right in front of him. The wire goes across his way, from wall to wall if there are walls.
func lay(what: String) -> bool:
	var h := g.hero
	if g.riding or h.busy > 0.0 or g.hunted():
		if g.hunted():
			g.hud.toast(Tr.t("trap_hunted"))
		return false
	if all.size() >= MOST:
		g.hud.toast(Tr.t("trap_many"))
		return false
	var kind := "wire" if what == "tripwire" else "mine"
	var yaw := h._yaw
	var ahead := h.forward()
	var room := g.ray(h.global_position + Vector3(0, 0.45, 0), h.global_position + Vector3(0, 0.45, 0) + ahead * 1.35, 1)
	var at := h.global_position + ahead * (0.95 if room.is_empty() else 0.35)
	at = _floor(at)
	var half := HALF
	if kind == "wire":
		var side := Basis(Vector3.UP, yaw) * Vector3.RIGHT
		var ends := []
		for s: float in [-1.0, 1.0]:
			var from := at + Vector3(0, 0.34, 0)
			var hit := g.ray(from, from + side * s * HALF, 1)
			ends.append(HALF if hit.is_empty() else maxf(from.distance_to(hit.position) - 0.05, 0.0))
		half = (ends[0] + ends[1]) * 0.5
		at = _floor(at + side * (ends[1] - ends[0]) * 0.5)
		if half < LEAST or absf(_floor(at + side * half).y - _floor(at - side * half).y) > 0.75:
			g.hud.toast(Tr.t("trap_no_room"))
			return false
	elif g.land.home.size() or room.size():
		g.hud.toast(Tr.t("trap_no_room"))
		return false
	if g.wet(at) or all.any(func(q: Dictionary) -> bool: return q.at.distance_to(at) < 1.6):
		g.hud.toast(Tr.t("trap_no_room"))
		return false
	g.pack.take(what, 1)
	h.busy = 2.0 if kind == "wire" else 3.0
	h.figure.play_upper("interact", 0.75)
	Sfx.at("dig" if kind == "mine" else "rope", at, -8.0)
	var q := {"kind": kind, "at": at, "yaw": yaw, "half": half, "node": null}
	all.append(q)
	_show(q)
	g.hint("h_trap_" + kind)
	return true


func _floor(p: Vector3) -> Vector3:
	var hit := g.ray(p + Vector3(0, 0.9, 0), p - Vector3(0, 1.6, 0), 1)
	return hit.position if hit.size() else g.data.on_ground(p)


func _show(q: Dictionary) -> void:
	var m := MeshInstance3D.new()
	m.mesh = LandStage.mesh_of("trap_" + q.kind)
	add_child(m)
	# Tilted with the ground it stands on.
	var side := Basis(Vector3.UP, q.yaw) * Vector3.RIGHT
	var a := _floor(q.at - side * q.half)
	var b := _floor(q.at + side * q.half)
	var x := (b - a).normalized() if q.kind == "wire" else side
	var z := x.cross(Vector3.UP).normalized()
	m.global_transform = Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5 if q.kind == "wire" else q.at)
	if q.kind == "wire":
		m.scale = Vector3(q.half / HALF, 1, 1)
	m.reset_physics_interpolation()
	q["node"] = m


func _gone(q: Dictionary) -> void:
	if q.node:
		q.node.queue_free()
		q["node"] = null
	all.erase(q)


func near(h: Vector3) -> Dictionary:
	for q in all:
		if q.at.distance_to(h) < 1.7:
			return q
	return {}


func lift(q: Dictionary) -> void:
	if not all.has(q) or g.hero.busy > 0.0:
		return
	var what: String = THING[q.kind]
	if g.pack.space(what) <= 0:
		g.hud.toast(Tr.t("full"))
		return
	g.hero.busy = 1.4
	g.hero._yaw = Person.yaw_of(q.at - g.hero.global_position)
	g.hero.figure.play_upper("interact", 0.9)
	Sfx.at("rope" if q.kind == "wire" else "dig", q.at, -8.0)
	_gone(q)
	g.pack.add(what, 1)
	g.hud.toast("+ " + Items.label(what))


func _physics_process(delta: float) -> void:
	if g == null or g.hero == null or all.is_empty():
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.6
		_was.clear()
		for q in all:
			var d: float = q.at.distance_to(g.hero.global_position)
			if q.node == null and d < 78.0:
				_show(q)
			elif q.node and d > 92.0:
				q.node.queue_free()
				q["node"] = null
	for q: Dictionary in all.duplicate():
		if q.node == null:
			continue
		if q.kind == "wire":
			_feet(q)
		else:
			_wheels(q)


## Only those he is at war with walk into it; people of the land and his friends step over.
func _feet(q: Dictionary) -> void:
	var turn := Basis(Vector3.UP, -q.yaw)
	for p in g.people:
		if p.seated or not (p.side == Person.Side.ARMY or p is Stranger and p.bond == "foe") or p.global_position.distance_squared_to(q.at) > 9.0:
			continue
		var o: Vector3 = turn * (p.global_position - q.at)
		var key: int = p.get_instance_id() ^ int(q.at.x * 71.0)
		var before: float = _was.get(key, o.z)
		_was[key] = o.z
		if absf(o.x) < q.half + 0.15 and absf(o.y) < 1.1 and (absf(o.z) < 0.16 or o.z * before < 0.0):
			_snap(q)
			return


func _snap(q: Dictionary) -> void:
	var at: Vector3 = q.at + Basis(Vector3.UP, q.yaw) * Vector3(q.half * 0.95, 0.35, 0)
	_gone(q)
	Sfx.at("lock", at, 2.0)
	await get_tree().create_timer(FUSE, false).timeout
	if g.over and not g.hero.alive:
		return
	g.stats["traps"] = int(g.stats.get("traps", 0)) + 1
	g.blast(at, 5.4, g.hero)
	g.noise(at, 60.0, g.hero, true)


## A car of the army, or of anybody who is after him. He knows himself where it lies.
func _wheels(q: Dictionary) -> void:
	for r in g.rides:
		if absf(r.speed) < 1.0 or r == g.riding or not r.driven() or r.kind == "mule":
			continue
		var d: Person = r.riders[0]
		if not (d.side == Person.Side.ARMY or d is Stranger and d.bond == "foe"):
			continue
		var o: Vector3 = Basis(Vector3.UP, -r.yaw) * (q.at - r.global_position)
		var size: Vector3 = Ride.KINDS[r.kind].size
		if absf(o.x) < size.x * 0.5 + 0.45 and absf(o.z) < size.z * 0.5 and absf(o.y) < 1.4:
			_boom(q, r)
			return


func _boom(q: Dictionary, r: Ride) -> void:
	var at: Vector3 = q.at + Vector3(0, 0.3, 0)
	_gone(q)
	g.stats["traps"] = int(g.stats.get("traps", 0)) + 1
	r.speed = 0.0
	r.fuel = 0.0
	var front := r.riders.duplicate()
	g.blast(at, 6.4, g.hero)
	for i in front.size():
		var p: Person = front[i]
		if is_instance_valid(p) and p.alive:
			p.take_hit(170.0 if i < 2 else 60.0, at, g.hero)
	g.noise(at, 80.0, g.hero, true)
	r.limp(60.0)
	if r == g.convoy.jeep or r == g.convoy.truck:
		g.convoy.struck(at)

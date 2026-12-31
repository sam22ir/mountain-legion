class_name Scout
extends Node
## The binoculars: the hero lies still, the right thumb turns the glass. Whoever stands in it for a moment is marked and stays marked,
## on the picture and on the small map, for a while after he has put it down. The higher he stands, the further he sees.

const NEAR := 14.0
const FAR := 40.0
const HIGH := 22.0
const PAN := 17.0
## How long a man must be in the glass, and how long he stays marked.
const DWELL := 0.35
const STAYS := 80.0
## How far round the middle of the glass men are made out.
const WIDE := 13.0

var g: Land
var on := false
## He looks from the top of the lighthouse: farther, and without binoculars.
var top := false
var _head := 0.0
var at := Vector3.ZERO
var reach := FAR
## instance id -> {who, left}
var marks := {}
var _held := {}
var _ink := 0.0
var _off := 0.0


func may() -> bool:
	return (top or g.pack.count("binoculars") > 0) and g.riding == null and g.hero.alive and not g.talking


func toggle() -> void:
	if on:
		put_away()
		return
	if not may() or g.hero.busy > 0.0 or g.land.home.size():
		if g.land.home.size():
			g.hud.toast(Tr.t("glass_inside"))
		return
	if g.fought():
		g.hud.toast(Tr.t("glass_fight"))
		return
	on = true
	_off = 0.0
	reach = _how_far()
	at = g.hero.global_position + g.hero.look_dir() * minf(28.0, reach)
	g.search.shut()
	Sfx.ui("zip")
	g.hint("h_glass")


func put_away() -> void:
	if on:
		on = false
		if top:
			top = false
			g.hero.figure.visible = true
		_held.clear()
		Sfx.ui("tap")


func from_top(at_: Vector3) -> void:
	top = true
	_head = at_.y + 12.5
	on = true
	_off = 0.0
	reach = Sites.TOP_EYE * lerpf(1.0, 0.7, g.land.gloom) * lerpf(1.0, g.weather.dim(), 0.7)
	at = g.data.on_ground(at_ + Vector3(-34, 0, -26))
	g.hero.figure.visible = false
	g.search.shut()
	g.hint("h_top")


## Forty metres on the flat, more from a hill, less in the dark and in rain.
func _how_far() -> float:
	var h := g.hero.global_position
	var low := 0.0
	for i in 12:
		var a := TAU * i / 12.0
		low += g.data.height(h.x + cos(a) * 38.0, h.z + sin(a) * 38.0) / 12.0
	var up := clampf((h.y - low - 1.0) * 2.6, 0.0, HIGH)
	return (FAR + up) * lerpf(1.0, 0.62, g.land.gloom) * lerpf(1.0, g.weather.dim(), 0.7)


func tick(dt: float) -> void:
	for k: int in marks.keys():
		var m: Dictionary = marks[k]
		m.left -= dt
		if m.left <= 0.0 or not is_instance_valid(m.who) or not m.who.alive or not g.people.has(m.who):
			marks.erase(k)
		else:
			g.chart.note(Chart.key_of(m.who), m.who.global_position, m.who.kind)
	if not on:
		return
	var h := g.hero
	if not may() or h.stick.length() > 0.5 or h.busy > 0.0 or h.trigger or g.fought():
		put_away()
		return
	_off += dt
	h.low = true
	h._yaw = lerp_angle(h._yaw, Person.yaw_of(at - h.global_position), 1.0 - exp(-8.0 * dt))
	var o := at - h.global_position
	var flat := Vector2(o.x, o.z)
	if h.look_stick.length() > 0.16:
		# Finer near the middle of the ring.
		flat += h.look_stick * h.look_stick.length() * PAN * (2.0 if top else 1.0) * dt
	flat = flat.normalized() * clampf(flat.length(), NEAR, reach)
	at = g.data.on_ground(h.global_position + Vector3(flat.x, 0, flat.y))
	if _off < 0.45:
		return
	_ink -= dt
	if _ink <= 0.0:
		_ink = 0.3
		g.chart.draw_in(at, WIDE)
		for z: String in g.ground.zones:
			var q: Array = g.ground.zones[z].at
			if Vector2(q[0] - at.x, q[1] - at.z).length() < float(g.ground.zones[z].r) * 0.6 + 8.0:
				g.chart.find(z, true)
	var from := h.global_position + Vector3(0, 1.6, 0)
	if top:
		from.y = _head
	for p in g.people:
		if not p is Soldier or p is Dog or not p.alive:
			continue
		var k: int = p.get_instance_id()
		if Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < WIDE and g.in_view(p.chest(), 0.9) and (g.seen(from, p) or g.seen(from + Vector3(0, 5.0, 0), p)):
			_held[k] = float(_held.get(k, 0.0)) + dt
			if _held[k] >= DWELL:
				mark(p)
		else:
			_held.erase(k)


func mark(p: Person) -> void:
	var k := p.get_instance_id()
	if not marks.has(k):
		Sfx.ui("tick")
		Quality.buzz(12, 0.4)
	marks[k] = {"who": p, "left": STAYS}


func has(p: Person) -> bool:
	return marks.has(p.get_instance_id())

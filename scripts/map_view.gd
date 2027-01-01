class_name MapView
extends Control
## The sheet itself, as large as the glass. A finger pushes it about, two make it larger or smaller, a tap asks what is there.
## With the pencil in the hand one finger draws a way instead.

signal tapped(sign: Dictionary)
signal drawn

const PAPER := Color(0.925, 0.906, 0.84)
const INK := Color(0.10, 0.12, 0.14)
const SAND := Color(0.93, 0.62, 0.12)
const BLOOD := Color(0.80, 0.17, 0.10)
const LEAF := Color(0.16, 0.42, 0.26)
const OTHER := Color(0.42, 0.22, 0.52)
const WATER := Color(0.20, 0.38, 0.48)
## His own pencil: only what he wrote himself is blue.
const PENCIL := Color(0.10, 0.27, 0.62)
const GREY := Color(0.36, 0.35, 0.33)
const TAP := 13.0
const FINGER := 34.0

var game: Game
var chart: Chart
## How much larger than "all of it is on the glass", and what lies in the middle (0 to 1 of the sheet).
var zoom := 1.0
var mid := Vector2(0.5, 0.5)
## The part of it no panel covers.
var hole := Rect2()
## The pencil is in his hand.
var pencil := false
## What was tapped last, to put a ring round it.
var chosen := {}
var signs: Array[Dictionary] = []
var _tags: Array[Dictionary] = []
var _ground: Control
var _pic: Texture2D
var _t := 0.0
var _signs_t := 0.0
var _groups := []
var _fingers := {}
var _from := Vector2.ZERO
var _moved := false
var _line := PackedVector2Array()
var _to_zoom := 0.0
var _to_mid := Vector2.ZERO


static func picture(g: Game) -> String:
	return "res://ui/map.jpg" if g == null or g.chapter == 1 else ("res://ui/map_mountain.jpg" if g.chapter == 2 else "res://ui/map_land.jpg")


func sees(layer: String) -> bool:
	return not Quality.map_off.has(layer)


func _ready() -> void:
	_pic = load(picture(game))
	chart = game.chart
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ground = Control.new()
	_ground.show_behind_parent = true
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if game is Land:
		_ground.material = chart.paper()
	_ground.draw.connect(func() -> void: _ground.draw_texture_rect(_pic, _rect(), false))
	add_child(_ground)
	hole = Rect2(Vector2.ZERO, size)
	layers_changed()
	_near.call_deferred()


func layers_changed() -> void:
	if _ground.material:
		_ground.material.set_shader_parameter("danger", chart.heat_picture())
		_ground.material.set_shader_parameter("hatch", 1.0 if sees("heat") else 0.0)
	_signs_t = 0.0


# ---------------------------------------------------------------- where the sheet lies

## The first look: him in the middle, the sheet from side to side.
func _near() -> void:
	if game == null or game.hero == null:
		return
	hole = Rect2(Vector2.ZERO, size) if hole.size.x < 1.0 else hole
	zoom = _most()
	_go(uv(game.hero.get_global_transform_interpolated().origin))


## Large enough to leave no dark beside it, and a little more.
func _most() -> float:
	var s := _sheet(1.0)
	return maxf(size.x / s.x, size.y / s.y) * 1.02


func largest() -> float:
	return maxf(_most() * 2.2, 2.4)


func _go(to: Vector2) -> void:
	zoom = clampf(zoom, 1.0, largest())
	var s := _sheet(zoom)
	for i in 2:
		var half := hole.size[i] * 0.5 / s[i]
		mid[i] = 0.5 if half >= 0.5 else clampf(to[i], half, 1.0 - half)


## Goes there by itself in a moment. k: how much larger; 0: as it is.
func show_place(at: Vector3, k := 0.0) -> void:
	_to_zoom = k if k > 0.0 else zoom
	_to_mid = uv(at)


func closer(by: float) -> void:
	_to_mid = _to_mid if _to_zoom > 0.0 else mid
	_to_zoom = clampf((_to_zoom if _to_zoom > 0.0 else zoom) * by, 1.0, largest())


## A panel has come or gone: what was in the middle stays in the middle of what is left.
func set_hole(r: Rect2) -> void:
	hole = r
	_go(mid)


func _sheet(k: float) -> Vector2:
	var d := Vector2(game.data.size)
	return d * minf((size.x - 24.0) / d.x, (size.y - 24.0) / d.y) * k


func _rect() -> Rect2:
	var s := _sheet(zoom)
	return Rect2(hole.get_center() - s * mid, s)


func uv(p: Vector3) -> Vector2:
	var d := game.data
	return Vector2((p.x - d.origin.x) / d.size.x, (p.z - d.origin.y) / d.size.y)


func _spot(p: Vector3) -> Vector2:
	var r := _rect()
	return r.position + uv(p) * r.size


func world(at: Vector2) -> Vector3:
	var r := _rect()
	var q := ((at - r.position) / r.size).clamp(Vector2(0.002, 0.002), Vector2(0.998, 0.998))
	return Vector3(game.data.origin.x + q.x * game.data.size.x, 0, game.data.origin.y + q.y * game.data.size.y)


## Dots of the glass to a metre.
func metre() -> float:
	return _rect().size.x / game.data.size.x


func _process(delta: float) -> void:
	_t += delta
	_signs_t -= delta
	if _signs_t <= 0.0:
		_signs_t = 0.25
		_find_signs()
	if _to_zoom > 0.0:
		var k := 1.0 - exp(-11.0 * delta)
		var was := mid
		zoom = lerpf(zoom, _to_zoom, k)
		_go(mid.lerp(_to_mid, k))
		# There, or as far as the edge of the sheet lets him.
		if absf(zoom - _to_zoom) < 0.002 * _to_zoom and mid.distance_to(was) < 0.0002:
			_to_zoom = 0.0
	queue_redraw()
	_ground.queue_redraw()


# ---------------------------------------------------------------- fingers

func _gui_input(e: InputEvent) -> void:
	accept_event()
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION:
		# The same finger comes as a touch, too.
		return
	if e is InputEventScreenTouch:
		_finger(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag:
		_drag(e.index, e.position)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_finger(0, e.position, e.pressed)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_pinch(1.12 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12, e.position)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_drag(0, e.position)


## What lies under this point stays under it.
func _pinch(by: float, at: Vector2) -> void:
	var r := _rect()
	var under := (at - r.position) / r.size
	zoom = clampf(zoom * by, 1.0, largest())
	_go(under - (at - hole.get_center()) / _sheet(zoom))


func _finger(i: int, at: Vector2, down: bool) -> void:
	if down:
		_fingers[i] = at
		_to_zoom = 0.0
		if _fingers.size() == 1:
			_from = at
			_moved = false
			_line = PackedVector2Array([_flat(at)] if pencil else [])
		else:
			# A second finger: he wants to move the sheet, not to draw.
			_moved = true
			_line = PackedVector2Array()
		return
	if not _fingers.has(i):
		return
	_fingers.erase(i)
	if _fingers.size():
		return
	if pencil:
		if _line.size() > 3:
			chart.set_route(_line)
			Sfx.ui("paper")
			drawn.emit()
		_line = PackedVector2Array()
	elif not _moved:
		tapped.emit(sign_at(at))


func _drag(i: int, at: Vector2) -> void:
	if not _fingers.has(i):
		return
	var was: Vector2 = _fingers[i]
	_fingers[i] = at
	if _fingers.size() >= 2:
		var other := at
		for j: int in _fingers:
			if j != i:
				other = _fingers[j]
		_go(mid - (at - was) * 0.5 / _sheet(zoom))
		_pinch(clampf(at.distance_to(other) / maxf(was.distance_to(other), 20.0), 0.8, 1.25), (at + other) * 0.5)
		return
	if pencil:
		if _line.size() and _line[-1].distance_to(_flat(at)) > 2.0:
			_line.append(_flat(at))
		return
	if not _moved and at.distance_to(_from) > TAP:
		_moved = true
	if _moved:
		_go(mid - (at - was) / _sheet(zoom))


func _flat(at: Vector2) -> Vector2:
	var p := world(at)
	return Vector2(p.x, p.z)


## The sign under a finger, or the bare spot.
func sign_at(at: Vector2) -> Dictionary:
	var best := FINGER
	var out := {}
	for s in signs:
		var d: float = (_spot(s.at) + s.get("off", Vector2.ZERO)).distance_to(at) - s.get("more", 0.0)
		if d < best:
			best = d
			out = s
	return out if out.size() else {"kind": "spot", "at": game.data.on_ground(world(at))}


# ---------------------------------------------------------------- what there is to see

func _add(kind: String, at: Vector3, more := {}) -> void:
	var s := {"kind": kind, "at": at}
	s.merge(more)
	signs.append(s)


## In the order they are drawn: the last lies on top.
func _find_signs() -> void:
	signs.clear()
	_groups = chart.groups()
	if sees("past"):
		for q: Dictionary in chart.past:
			_add("past", q.at, {"past": q})
	for k: String in (game.side.all if game.side and sees("task") else {}):
		_add("side", game.side.all[k].at, {"id": k})
	if sees("goods"):
		for s in game._supplies:
			if s.at.distance_to(game.hero.global_position) < 40.0 or (game.known and s.has("gear")):
				_add("supply", s.at)
	if game is Land:
		_land_signs()
	if sees("foe"):
		for q: Dictionary in _groups:
			_add("men", q.at, {"men": q})
	if game.goal_at != Vector3.INF and sees("task"):
		_add("goal", game.goal_at)
	if sees("ours"):
		for c in game.followers():
			_add("friend", c.global_position, {"who": c})
	if chart.pin != Vector3.INF:
		_add("pin", chart.pin, {"off": Vector2(0, -16)})
	_add("you", game.hero.get_global_transform_interpolated().origin)
	_spread()


## Signs that would lie on one another step aside. Those that matter most stay where they are.
const FIRM := ["you", "pin", "goal", "camp", "place", "somewhere", "side"]
const ASIDE := [Vector2.ZERO, Vector2(25, 0), Vector2(-25, 0), Vector2(0, -25), Vector2(25, -25), Vector2(-25, -25), Vector2(0, 27), Vector2(27, 25), Vector2(-27, 25)]
func _spread() -> void:
	var full: Array[Vector2] = []
	var rest: Array[Dictionary] = []
	for i in range(signs.size() - 1, -1, -1):
		var s := signs[i]
		if s.kind == "house":
			# There are many, and they stay where the houses stand.
			continue
		var small: bool = s.kind == "place" and not (game as Land)._flags.has(s.id)
		if s.kind in FIRM and not small:
			if s.kind != "somewhere":
				full.append(_spot(s.at) + s.get("off", Vector2.ZERO))
			if s.kind == "place":
				# The foot of the pole, too.
				full.append(_spot(s.at))
		else:
			rest.append(s)
	for s in rest:
		var at := _spot(s.at)
		var best := Vector2.ZERO
		for o: Vector2 in ASIDE:
			if not full.any(func(p: Vector2) -> bool: return p.distance_to(at + o) < 23.0):
				best = o
				break
		s["off"] = best
		full.append(at + best)


func _land_signs() -> void:
	var g := game as Land
	if sees("searched"):
		for q: Array in g.ground.houses:
			var at := Vector3(q[1], q[2], q[3])
			if chart.inked(at):
				_add("house", at, {"house": q, "state": g.house_state(q), "more": -12.0})
	if sees("goods"):
		for t: Array in g._wells:
			var at := Vector3(t[1], t[2], t[3])
			if chart.inked(at):
				_add("well", at)
		for i in g.fishing.spots.size():
			# One sign for both banks.
			if chart.inked(g.fishing.spots[i].at) and (i < g.ground.marks.piers.size() or i % 2 == g.ground.marks.piers.size() % 2):
				_add("fish", g.fishing.spots[i].at, {"id": i})
	for z: String in chart.places:
		if not g.ground.zones.has(z):
			continue
		var kind: String = g.ground.zones[z].kind
		if kind in ["farm", "ruin"] and sees("goods") or kind in ["post", "fort", "quarry"] and sees("foe") or kind in ["hut", "mill", "cave", "light", "fall"] and sees("goods"):
			_add("place", chart.middle(z), {"id": z})
	if sees("goods"):
		for q in g.market.all:
			if q.known:
				_add("trader", g.market.place(q), {"who": q})
		if g.stash.size():
			_add("stash", g.stash.at)
	if sees("ours"):
		for q in g.traps.all:
			_add("trap", q.at, {"trap": q})
		for q in g._parked:
			if q.has("seen") and not q.has("gone"):
				var r: Variant = q.get("node")
				_add("ride", r.global_position if r is Object and is_instance_valid(r) else q.at, {"ride": q})
		for q in g.piles:
			if q.mine and not q.bag.empty():
				_add("pack", q.at)
		for q in g.crowd:
			if q.get("thief", false):
				_add("thief", q.man.global_position if q.get("man") is Object and is_instance_valid(q.man) else q.at, {"who": q})
	if sees("foe"):
		for k: String in Front.TARGETS:
			var at := g.front.at(k)
			if at != Vector3.INF and g.states[Front.TARGETS[k].zone].own == "army" and (chart.inked(at) or g.front.broken.has(k)):
				_add("target", at, {"id": k})
		if g.convoy.active() and (g.convoy.known or g.convoy.phase == Convoy.WAITING or g.convoy.truck != null):
			_add("convoy", g.convoy.here())
		for w: String in Officers.ORDER:
			var at := g.officers.at(w)
			if at != Vector3.INF:
				_add("boss", at, {"id": w})
	for z: String in g._flags:
		if chart.knows(z):
			_add("place", g._flags[z], {"id": z, "off": Vector2(10, -18)})
	if g.aim_zone != "" and not chart.knows(g.aim_zone) and sees("task"):
		_add("somewhere", _about(g.aim_zone), {"id": g.aim_zone, "more": 20.0})
	if g.camp.size() and sees("ours"):
		_add("camp", g.camp.at)
	if sees("ours"):
		for q in g.away():
			_add("friend", q.at, {"away": q})


## Roughly there: people have told him, but he has never been.
func _about(z: String) -> Vector3:
	var h := absi(hash(z + "x"))
	return chart.middle(z) + Vector3(h % 41 - 20, 0, (h / 41) % 41 - 20)


const ROUGH := 62.0


# ---------------------------------------------------------------- drawing

## A name on the sheet. Those that matter more come first; one that would lie on another is left out.
func _tag(at: Vector2, text: String, c := INK, weight := 1, px := 19) -> void:
	_tags.append({"at": at, "text": text, "c": c, "w": weight, "px": px})


func _draw_tags() -> void:
	_tags.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.w > b.w)
	var full: Array[Rect2] = []
	var f := Look.font("strong")
	for q in _tags:
		var w := Look.wide(q.text, q.px, "strong")
		var r := Rect2(q.at.x - w * 0.5 - 3.0, q.at.y - q.px * 0.55, w + 6.0, q.px * 1.1)
		if full.any(func(o: Rect2) -> bool: return o.intersects(r)):
			continue
		full.append(r)
		var p := Vector2(q.at.x - w * 0.5, Look.base(q.at.y, q.px))
		draw_string_outline(f, p, q.text, HORIZONTAL_ALIGNMENT_LEFT, -1, q.px, 9, Color(PAPER, 0.92 * q.c.a))
		draw_string(f, p, q.text, HORIZONTAL_ALIGNMENT_LEFT, -1, q.px, q.c, TextServer.JUSTIFICATION_NONE, Look.run(q.text))


## A round sign with a picture in it.
func _mark(at: Vector2, icon: String, c: Color, r := 14.5) -> void:
	disc(self, at, icon, c, r)


static func disc(on: CanvasItem, at: Vector2, icon: String, c: Color, r := 14.5) -> void:
	on.draw_circle(at, r + 2.5, Color(PAPER, c.a), true, -1.0, true)
	on.draw_circle(at, r, c, true, -1.0, true)
	Look.icon(on, icon, at, r * 1.2, Color(PAPER, c.a))


func _dashes(line: PackedVector2Array, c: Color, wide: float, on := 11.0, off := 8.0) -> void:
	var left := on
	var pen := true
	for i in range(1, line.size()):
		var a := line[i - 1]
		var way := line[i] - a
		var d := way.length()
		if d < 0.01:
			continue
		way /= d
		var at := 0.0
		while at < d:
			var n := minf(left, d - at)
			if pen:
				draw_line(a + way * at, a + way * (at + n), c, wide, true)
			at += n
			left -= n
			if left <= 0.0:
				pen = not pen
				left = on if pen else off


func _ring_dashes(at: Vector2, r: float, c: Color, wide := 2.4) -> void:
	var n := maxi(int(r * TAU / 18.0), 8)
	for i in n:
		draw_arc(at, r, TAU * i / n, TAU * (i + 0.58) / n, 6, c, wide, true)


## A line as a hand draws it: pressed harder here and softer there.
func _scrawl(line: PackedVector2Array, a: float) -> void:
	if line.size() < 2:
		return
	draw_polyline(line, Color(PAPER, 0.8 * a), 8.0, true)
	draw_polyline(line, Color(PENCIL, 0.92 * a), 3.6, true)


func _to_glass(line: PackedVector2Array) -> PackedVector2Array:
	var r := _rect()
	var out := PackedVector2Array()
	for p in line:
		out.append(r.position + Vector2((p.x - game.data.origin.x) / game.data.size.x, (p.y - game.data.origin.y) / game.data.size.y) * r.size)
	return out


func _draw() -> void:
	if game == null or game.hero == null:
		return
	_tags.clear()
	var sheet := _rect()
	draw_rect(sheet, Color(INK, 0.8), false, 2.0)
	if game is Land and sees("foe"):
		_ways_of_the_army()
	if game.hunt.size():
		var at := _spot(game.hunt.at)
		var r: float = game.hunt.r * metre()
		draw_circle(at, r, Color(SAND, 0.28))
		draw_arc(at, r, 0, TAU, 48, BLOOD, 2.5, true)
	if chart.route.size():
		var way := _to_glass(chart.route)
		_scrawl(way.slice(0, chart.walked + 1), 0.30)
		_scrawl(way.slice(chart.walked), 1.0)
	_scrawl(_to_glass(_line), 1.0)
	for s in signs:
		_draw_sign(s, _spot(s.at) + (Vector2.ZERO if s.kind in FIRM and (s.kind != "place" or (game as Land)._flags.has(s.id)) else s.get("off", Vector2.ZERO)))
	if chosen.size():
		var at: Vector2 = _spot(chosen.at) + chosen.get("off", Vector2.ZERO)
		if chosen.kind == "spot":
			for v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(at + v * 7.0, at + v * 19.0, PAPER, 6.0, true)
				draw_line(at + v * 7.0, at + v * 19.0, INK, 2.6, true)
		else:
			draw_arc(at, 25.0, 0, TAU, 40, PAPER, 6.0, true)
			draw_arc(at, 25.0, 0, TAU, 40, INK, 2.6, true)
	if game is Land:
		_names_of_the_land()
	_draw_tags()
	_scale_bar()


## Where the name of each region is written.
const REGION_AT := {"mountain": Vector2(-330, -410), "dry": Vector2(250, -185), "farm": Vector2(20, 130), "river": Vector2(-160, 225), "coast": Vector2(270, 385)}


## The names every shepherd knows: hills with their height, and from far off the regions. They give way to every other word.
func _names_of_the_land() -> void:
	var g := game as Land
	for r: String in REGION_AT:
		var p := _to_glass(PackedVector2Array([REGION_AT[r]]))[0]
		if Rect2(Vector2.ZERO, size).grow(-60.0).has_point(p):
			_tag(p, Tr.t("r_" + r), Color(0.30, 0.34, 0.33, 0.72), -1, 23)
	for k: String in g.ground.peaks:
		var p: Array = g.ground.peaks[k]
		var at := _to_glass(PackedVector2Array([Vector2(p[0], p[2])]))[0]
		if not Rect2(Vector2.ZERO, size).grow(-10.0).has_point(at):
			continue
		draw_colored_polygon([at + Vector2(0, -6.5), at + Vector2(6, 4.5), at + Vector2(-6, 4.5)], Color(0.36, 0.23, 0.14))
		_tag(at + Vector2(0, 17), Tr.t("p_" + k) + "  %d" % roundi(p[1]), Color(0.36, 0.23, 0.14), 0, 16)


func _draw_sign(s: Dictionary, at: Vector2) -> void:
	match s.kind:
		"you":
			var v := Vector2(-sin(game.hero._yaw), -cos(game.hero._yaw))
			var n := v.orthogonal()
			draw_colored_polygon([at + v * 21.0, at - v * 13.0 + n * 14.0, at - v * 6.0, at - v * 13.0 - n * 14.0], Color.WHITE)
			draw_colored_polygon([at + v * 15.0, at - v * 9.5 + n * 9.5, at - v * 3.5, at - v * 9.5 - n * 9.5], INK)
		"pin":
			pin_sign(self, at)
			var d := Vector2(s.at.x - game.hero.global_position.x, s.at.z - game.hero.global_position.z).length()
			_tag(at + Vector2(0, 17), "%d m" % int(chart.long() if chart.route.size() else d), PENCIL, 9, 18)
		"goal":
			var r := 15.0 + 3.0 * sin(_t * 4.0)
			draw_arc(at, r, 0, TAU, 32, INK, 6.0, true)
			draw_arc(at, r, 0, TAU, 32, SAND, 3.0, true)
			draw_circle(at, 5.0, SAND)
		"somewhere":
			_ring_dashes(at, ROUGH * metre(), Color(GREY, 0.9))
			_tag(at, Tr.t("z_" + s.id) + " ?", GREY, 7, 21)
		"side":
			var st: int = game.side.all[s.id].state
			var c: Color = {Side.DONE: LEAF, Side.LOST: GREY}.get(st, BLOOD)
			_mark(at, "check" if st == Side.DONE else ("close" if st == Side.LOST else "bad"), c)
			_tag(at + Vector2(0, 28), Tr.t("s_" + s.id), c.darkened(0.3), 6)
		"supply":
			draw_colored_polygon([at + Vector2(0, -8), at + Vector2(7, 0), at + Vector2(0, 8), at + Vector2(-7, 0)], INK)
			draw_colored_polygon([at + Vector2(0, -5), at + Vector2(4, 0), at + Vector2(0, 5), at + Vector2(-4, 0)], SAND)
		"men":
			_draw_men(s.men, at)
		"past":
			var q: Dictionary = s.past
			var c := Color(LEAF if q.what in ["freed", "held", "blown", "convoy", "rescued", "boss"] else GREY, 0.85)
			_mark(at + Vector2(0, 0), PAST_ICON.get(q.what, "star"), c, 11.0)
			_tag(at + Vector2(0, 23), Tr.t("m_day_n") % chart.day_of(q.t), Color(c, 1.0).darkened(0.2), 1, 16)
		"friend":
			_draw_friend(s, at)
		"house":
			house_sign(self, at, s.state, clampf(metre() * 2.7, 4.0, 9.0))
		"well":
			_mark(at, "drink", WATER, 9.5)
		"fish":
			_mark(at, "fish", WATER, 9.5)
		"trap":
			_mark(at, "trap", LEAF.darkened(0.1), 11.0)
		"place":
			_draw_place(s.id, at)
		"trader":
			_mark(at, "swap", Color(0.24, 0.36, 0.46))
			_tag(at + Vector2(0, 28), Market.NAMES[int(s.who.id) % Market.NAMES.size()], INK, 4)
		"stash":
			_mark(at, "chest", SAND.darkened(0.12))
			_tag(at + Vector2(0, 28), Tr.t("legend_stash"), INK, 4)
		"camp":
			_mark(at, "tent", LEAF)
			_tag(at + Vector2(0, 28), Tr.t("legend_camp"), LEAF.darkened(0.25), 6)
		"ride":
			var k: String = s.ride.kind
			_mark(at, k if k in ["mule", "jeep", "truck", "motorbike"] else "jeep", GREY.darkened(0.3), 10.0)
		"pack", "thief":
			for d: Vector2 in [Vector2(8, 8), Vector2(8, -8)]:
				draw_line(at - d, at + d, PAPER, 7.0, true)
				draw_line(at - d, at + d, BLOOD, 4.0, true)
			_tag(at + Vector2(0, 24), Tr.t("legend_" + s.kind), BLOOD.darkened(0.25), 6)
		"target":
			_draw_target(s.id, at)
		"boss":
			_mark(at, Officers.ICON[s.id], BLOOD.darkened(0.15), 15.5)
			_tag(at + Vector2(0, 28), (game as Land).officers.called(s.id), BLOOD.darkened(0.25), 7)
		"convoy":
			_mark(at, "truck", BLOOD)
			_tag(at + Vector2(0, 28), Tr.t("legend_convoy"), BLOOD.darkened(0.25), 6)


## An empty square: nobody has looked. Half full: he has begun. Full: done. A dot of sand: he left something there.
static func house_sign(on: CanvasItem, at: Vector2, state: Dictionary, r: float) -> void:
	on.draw_rect(Rect2(at - Vector2(r, r) - Vector2(1.6, 1.6), Vector2(r, r) * 2.0 + Vector2(3.2, 3.2)), Color(PAPER, 0.92))
	var part := float(state.done) / maxf(state.all, 1.0)
	if part > 0.0:
		on.draw_rect(Rect2(at.x - r, at.y + r - r * 2.0 * part, r * 2.0, r * 2.0 * part), Color(GREY, 0.95))
	on.draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Color(INK, 0.85), false, 1.5)
	if state.left.size():
		on.draw_circle(at + Vector2(r, -r), 4.6, PAPER, true, -1.0, true)
		on.draw_circle(at + Vector2(r, -r), 3.2, SAND, true, -1.0, true)


const PAST_ICON := {"fell": "hard", "freed": "flag", "held": "guard", "lost": "bad", "blown": "charge", "convoy": "truck", "rescued": "men", "boss": "boss"}


static func pin_sign(on: CanvasItem, tip: Vector2, k := 1.0) -> void:
	var c := tip + Vector2(0, -20) * k
	for q: Array in [[14.0, PAPER, 3.0], [11.0, PENCIL, 0.0]]:
		var r: float = q[0] * k
		on.draw_circle(c, r, q[1], true, -1.0, true)
		on.draw_colored_polygon([c + Vector2(-r * 0.86, r * 0.5), c + Vector2(r * 0.86, r * 0.5), tip + Vector2(0, q[2] * k)], q[1])
	on.draw_circle(c, 4.4 * k, PAPER, true, -1.0, true)


## A ring in red pencil with the number of men in it, and when that was. It grows faint.
func _draw_men(q: Dictionary, at: Vector2) -> void:
	var a := lerpf(1.0, 0.36, q.old)
	var fresh: bool = q.t >= chart.now() - 0.05
	draw_circle(at, 15.0, Color(PAPER, 0.88 * a), true, -1.0, true)
	if fresh:
		draw_circle(at, 13.0, Color(BLOOD, a), true, -1.0, true)
	else:
		# Two strokes that do not quite meet.
		draw_arc(at, 13.0, 0.4, 0.4 + TAU * 0.93, 30, Color(BLOOD, a), 2.6, true)
		draw_arc(at + Vector2(0.8, -0.6), 14.2, 3.4, 3.4 + TAU * 0.45, 16, Color(BLOOD, 0.6 * a), 1.6, true)
	Look.say(self, at, str(q.n), 19, Color(PAPER if fresh else BLOOD.darkened(0.15), a), 0, "num")
	if q.officer:
		_star(at + Vector2(13, -12), 7.0, Color(BLOOD.darkened(0.2), a))
	if not fresh:
		_tag(at + Vector2(0, 24), chart.stamp(q.t), Color(BLOOD.darkened(0.35), maxf(a, 0.6)), 2, 16)


func _star(at: Vector2, r: float, c: Color) -> void:
	var p := PackedVector2Array()
	for i in 10:
		p.append(at + Vector2(0, -r if i % 2 == 0 else -r * 0.46).rotated(i * TAU / 10.0))
	draw_circle(at, r * 1.25, Color(PAPER, 0.85 * c.a))
	draw_colored_polygon(p, c)


func _draw_friend(s: Dictionary, at: Vector2) -> void:
	var to := Vector3.INF
	var text := ""
	if s.has("away"):
		var q: Dictionary = s.away
		text = q.called
		if not q.errand.get("there", false):
			to = q.errand.get("to", game.hero.global_position)
	else:
		var c: Comrade = s.who
		text = game.called(c)
		if c.errand != "":
			var q: Dictionary = (game as Land)._entry(c) if game is Land else {}
			to = q.errand.to if q.has("errand") and q.errand.has("to") else c.hold_at
	if to != Vector3.INF and to.distance_to(s.at) > 4.0:
		_dashes(PackedVector2Array([at, _spot(to)]), LEAF, 3.0, 9.0, 7.0)
		draw_circle(_spot(to), 5.0, LEAF)
	draw_circle(at, 9.5, PAPER, true, -1.0, true)
	draw_circle(at, 7.0, LEAF.lightened(0.12), true, -1.0, true)
	if at.distance_to(_spot(game.hero.global_position)) > 34.0:
		_tag(at + Vector2(0, 19), text, LEAF.darkened(0.25), 5, 18)


func _draw_place(z: String, at: Vector2) -> void:
	var g := game as Land
	var kind: String = g.ground.zones[z].kind
	var own: String = g.states[z].own
	match kind:
		"farm":
			_mark(at, "house", GREY.darkened(0.2), 9.5)
			return
		"ruin":
			_mark(at, "house", GREY.lightened(0.28), 8.5)
			return
		"hut":
			_mark(at, "house", GREY.lightened(0.10), 8.5)
			return
		"fort", "quarry", "mill", "cave", "light", "fall":
			var held: bool = own == "army" and g._left_in(z) > 0
			_mark(at, kind, BLOOD if held else (LEAF if kind == "cave" and g.sites.den.size() else INK.lightened(0.12)), 13.5)
			_tag(at + Vector2(0, 26), Tr.t("z_" + z), (BLOOD if held else INK).darkened(0.1), 7, 19)
			return
		"post":
			_mark(at, "guard", BLOOD if own == "army" else GREY, 11.0)
			return
	var c: Color = {"free": LEAF, "other": OTHER}.get(own, BLOOD)
	if g.war.get("zone", "") == z:
		draw_arc(at, 17.0 + 4.0 * sin(_t * 5.0), 0, TAU, 32, BLOOD, 4.0, true)
	draw_circle(at, 4.5, INK, true, -1.0, true)
	draw_line(at, at + Vector2(0, -34), INK, 3.0, true)
	draw_rect(Rect2(at + Vector2(1, -35), Vector2(27, 18)), c)
	draw_rect(Rect2(at + Vector2(0, -36), Vector2(29, 20)), INK, false, 1.6)
	_tag(at + Vector2(0, 19), Tr.t("z_" + z), c.darkened(0.25), 8, 21)
	if g.front.jobs.get(z, {}).get("state", "") == "on" and sees("task"):
		disc(self, at + Vector2(34, -26), "job", SAND.darkened(0.12), 9.0)


func _draw_target(k: String, at: Vector2) -> void:
	if (game as Land).front.broken.has(k):
		for d: Vector2 in [Vector2(5, 5), Vector2(5, -5)]:
			draw_line(at - d, at + d, Color(INK, 0.6), 3.0, true)
		return
	_star(at, 10.0, INK)


## The road a convoy takes, and those an officer's map showed.
func _ways_of_the_army() -> void:
	var g := game as Land
	for r: String in chart.patrols.get("names", []):
		var way := _to_glass(g.ground.roads[r])
		_dashes(way, Color(PAPER, 0.9), 7.0, 12.0, 9.0)
		_dashes(way, Color(BLOOD, 0.9), 3.4, 12.0, 9.0)
	if not g.convoy.active():
		return
	var road := _to_glass(PackedVector2Array(g.convoy.line))
	if road.size() < 7:
		return
	draw_polyline(road, Color(PAPER, 0.9), 7.0, true)
	draw_polyline(road, BLOOD, 3.4, true)
	var e := road[-1]
	var d := (e - road[-6]).normalized()
	draw_colored_polygon([e + d * 9.0, e - d * 5.0 + d.orthogonal() * 8.0, e - d * 5.0 - d.orthogonal() * 8.0], BLOOD)


## So long is so far, at the foot of the sheet.
func _scale_bar() -> void:
	var k := metre()
	var far := 20
	for n: int in [20, 50, 100, 200, 400]:
		if n * k < 190.0:
			far = n
	var w := far * k
	var x := hole.position.x + 104.0 + Hud.safe_glass(self).position.x - 26.0 if not Tr.rtl() else hole.end.x - 104.0 - (Hud.safe_glass(self).position.x - 26.0) - w
	var at := Vector2(x, size.y - 26.0)
	draw_rect(Rect2(at - Vector2(9, 31), Vector2(w + 18.0, 47)), Color(PAPER, 0.80))
	for i in 4:
		draw_rect(Rect2(at + Vector2(w * i / 4.0, 0), Vector2(w / 4.0, 6)), INK if i % 2 == 0 else Color.WHITE)
	draw_rect(Rect2(at, Vector2(w, 6)), INK, false, 1.2)
	Look.say(self, at + Vector2(w * 0.5, -13), "%d m" % far, 17, INK, 0, "num")

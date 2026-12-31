class_name MapView
extends Control
## The survey sheet of the land. North is up, as on the screen. A finger pushes it about, two make it larger or smaller,
## the key in its corner shows all of it and comes back.

const PAPER := Color(0.925, 0.906, 0.84)
const INK := Color(0.10, 0.12, 0.14)
const SAND := Color(0.93, 0.62, 0.12)
const BLOOD := Color(0.80, 0.17, 0.10)
const LEAF := Color(0.16, 0.42, 0.26)
const OTHER := Color(0.42, 0.22, 0.52)

var game: Game
## How much larger than "all of it is on the glass", and what lies in the middle (0 to 1 of the sheet).
var zoom := 1.0
var mid := Vector2(0.5, 0.5)
var _pic: Texture2D
var _t := 0.0
var _fingers := {}
var _last := Vector2.ZERO
var _key: Parts.Key


static func picture(g: Game) -> String:
	return "res://ui/map.jpg" if g == null or g.chapter == 1 else ("res://ui/map_mountain.jpg" if g.chapter == 2 else "res://ui/map_land.jpg")


func _ready() -> void:
	_pic = load(picture(game))
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_key = Parts.Key.new("", _whole, {"pic": "less"})
	_key.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_key.offset_left = -80.0
	_key.offset_right = _key.offset_left + 52.0
	_key.offset_top = -78.0
	_key.offset_bottom = -26.0
	add_child(_key)
	_near.call_deferred()


## The first look: him in the middle, the sheet from side to side.
func _near() -> void:
	if game == null or game.hero == null:
		return
	zoom = _most()
	var d := game.data
	var p := game.hero.get_global_transform_interpolated().origin
	_go(Vector2((p.x - d.origin.x) / d.size.x, (p.z - d.origin.y) / d.size.y))


## Large enough to leave no dark beside it, and a little more.
func _most() -> float:
	var s := _sheet(1.0)
	return maxf(size.x / s.x, size.y / s.y) * 1.02


func _whole() -> void:
	if zoom > 1.05:
		zoom = 1.0
		_go(Vector2(0.5, 0.5))
	else:
		_near()


func _go(to: Vector2) -> void:
	zoom = clampf(zoom, 1.0, maxf(_most() * 1.8, 2.0))
	var s := _sheet(zoom)
	for i in 2:
		var half := size[i] * 0.5 / s[i]
		mid[i] = 0.5 if half >= 0.5 else clampf(to[i], half, 1.0 - half)
	if _key:
		_key.pic = "less" if zoom > 1.05 else "more"
		_key.queue_redraw()


func _sheet(k: float) -> Vector2:
	var d := Vector2(game.data.size) if game else Vector2.ONE
	return d * minf((size.x - 24.0) / d.x, (size.y - 24.0) / d.y) * k


func _rect() -> Rect2:
	var s := _sheet(zoom)
	return Rect2(size * 0.5 - s * mid, s)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and _fingers.size() >= 2:
		_last = e.position
	elif e is InputEventScreenTouch:
		if e.pressed:
			_fingers[e.index] = e.position
		else:
			_fingers.erase(e.index)
	elif e is InputEventScreenDrag:
		if _fingers.size() >= 2 and _fingers.has(e.index):
			var other := Vector2.ZERO
			for i: int in _fingers:
				if i != e.index:
					other = _fingers[i]
			var was: float = maxf(_fingers[e.index].distance_to(other), 20.0)
			zoom *= clampf(e.position.distance_to(other) / was, 0.8, 1.25)
			_go(mid)
		_fingers[e.index] = e.position
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and _fingers.size() < 2:
		_go(mid - (e.position - _last) / _sheet(zoom))
		_last = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_last = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom *= 1.12 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12
		_go(mid)
	accept_event()


func _spot(p: Vector3) -> Vector2:
	var d := game.data
	var r := _rect()
	return r.position + Vector2((p.x - d.origin.x) / d.size.x, (p.z - d.origin.y) / d.size.y) * r.size


## A name on the sheet, with the paper showing round its letters.
func _tag(at: Vector2, text: String, c := INK) -> void:
	var f := Look.font("strong")
	var w := Look.wide(text, 19, "strong")
	var p := Vector2(at.x - w * 0.5, Look.base(at.y - 6.0, 19))
	draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 9, Color(PAPER, 0.92))
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, c)


func _draw() -> void:
	if game == null:
		return
	var sheet := _rect()
	draw_texture_rect(_pic, sheet, false)
	draw_rect(sheet, Color(INK, 0.8), false, 2.0)
	for k: String in (game.side.all if game.side else {}):
		var m: Dictionary = game.side.all[k]
		var at := _spot(m.at)
		var c: Color = {Side.DONE: LEAF, Side.LOST: Color(0.35, 0.33, 0.30)}.get(m.state, BLOOD)
		_mark(at, "check" if m.state == Side.DONE else ("close" if m.state == Side.LOST else "bad"), c)
		_tag(at + Vector2(0, 34), Tr.t("s_" + k), c.darkened(0.3))
	for s in game._supplies:
		if s.at.distance_to(game.hero.global_position) < 40.0 or (game.known and s.has("gear")):
			var q := _spot(s.at)
			draw_colored_polygon([q + Vector2(0, -8), q + Vector2(7, 0), q + Vector2(0, 8), q + Vector2(-7, 0)], INK)
			draw_colored_polygon([q + Vector2(0, -5), q + Vector2(4, 0), q + Vector2(0, 5), q + Vector2(-4, 0)], SAND)
	if game.goal_at != Vector3.INF:
		var g := _spot(game.goal_at)
		draw_arc(g, 15.0 + 3.0 * sin(_t * 4.0), 0, TAU, 32, INK, 6.0, true)
		draw_arc(g, 15.0 + 3.0 * sin(_t * 4.0), 0, TAU, 32, SAND, 3.0, true)
		draw_circle(g, 5.0, SAND)
	if game.hunt.size():
		var at := _spot(game.hunt.at)
		var r: float = game.hunt.r / game.data.size.x * _rect().size.x
		draw_circle(at, r, Color(SAND, 0.28))
		draw_arc(at, r, 0, TAU, 48, BLOOD, 2.5, true)
	if game.told_t > 0.0:
		for p in game.people:
			if p is Soldier and p.alive:
				draw_circle(_spot(p.global_position), 6.0, INK)
				draw_circle(_spot(p.global_position), 4.0, BLOOD)
	if game is Land:
		_land()
	for f in game.followers():
		draw_circle(_spot(f.global_position), 6.0, INK)
		draw_circle(_spot(f.global_position), 4.0, LEAF.lightened(0.25))
	var h := _spot(game.hero.get_global_transform_interpolated().origin)
	var v := Vector2(-sin(game.hero._yaw), -cos(game.hero._yaw))
	var n := v.orthogonal()
	draw_colored_polygon([h + v * 21.0, h - v * 13.0 + n * 14.0, h - v * 6.0, h - v * 13.0 - n * 14.0], Color.WHITE)
	draw_colored_polygon([h + v * 15.0, h - v * 9.5 + n * 9.5, h - v * 3.5, h - v * 9.5 - n * 9.5], INK)


## A round sign with a picture in it.
func _mark(at: Vector2, icon: String, c: Color) -> void:
	draw_circle(at, 17.0, PAPER, true, -1.0, true)
	draw_circle(at, 14.5, c, true, -1.0, true)
	Look.icon(self, icon, at, 17.0, PAPER)


## Who holds what, the camp, and where his things went.
func _land() -> void:
	var g := game as Land
	_convoy(g)
	for z: String in g._flags:
		var own: String = g.states[z].own
		var at := _spot(g._flags[z])
		var c: Color = {"free": LEAF, "other": OTHER}.get(own, BLOOD)
		if g.war.get("zone", "") == z:
			draw_arc(at, 17.0 + 4.0 * sin(_t * 5.0), 0, TAU, 32, BLOOD, 4.0, true)
		draw_circle(at, 4.5, INK, true, -1.0, true)
		draw_line(at, at + Vector2(0, -34), INK, 3.0, true)
		draw_rect(Rect2(at + Vector2(1, -35), Vector2(27, 18)), c)
		draw_rect(Rect2(at + Vector2(0, -36), Vector2(29, 20)), INK, false, 1.6)
		_tag(at + Vector2(0, 30), Tr.t("z_" + z) + ("  (%d)" % g._left_in(z) if own == "army" and g.spied(z) else ""), c.darkened(0.25))
	for k: String in Front.TARGETS:
		if g.states[Front.TARGETS[k].zone].own != "army":
			continue
		# A black star for what can be blown up, a cross where it was.
		var at := _spot(g.front.at(k))
		if g.front.broken.has(k):
			for d: Vector2 in [Vector2(5, 5), Vector2(5, -5)]:
				draw_line(at - d, at + d, Color(INK, 0.6), 3.0, true)
			continue
		var star := PackedVector2Array()
		for i in 10:
			star.append(at + Vector2(0, -10.0 if i % 2 == 0 else -4.6).rotated(i * TAU / 10.0))
		draw_circle(at, 12.0, Color(PAPER, 0.8))
		draw_colored_polygon(star, INK)
	for q in g.market.all:
		if q.known:
			var at := _spot(g.market.place(q))
			_mark(at, "swap", Color(0.24, 0.36, 0.46))
			_tag(at + Vector2(0, 36), Tr.t("legend_trader"))
	if g.stash.size():
		var at := _spot(g.stash.at)
		_mark(at, "chest", SAND)
		_tag(at + Vector2(0, 36), Tr.t("legend_stash"))
	if g.camp.size():
		var at := _spot(g.camp.at)
		_mark(at, "tent", LEAF)
		_tag(at + Vector2(0, 36), Tr.t("legend_camp"))
	for q in g.piles:
		if q.mine and not q.bag.empty():
			_lost(_spot(q.at), "legend_pack")
	for q in g.crowd:
		if q.get("thief", false):
			var where: Vector3 = q.man.global_position if q.get("man") is Object and is_instance_valid(q.man) else q.at
			_lost(_spot(where), "legend_thief")
	for q in g._parked:
		if q.has("seen") and not q.has("gone"):
			var r: Variant = q.get("node")
			var at := _spot(r.global_position if r is Object and is_instance_valid(r) else q.at)
			draw_rect(Rect2(at - Vector2(5, 3.5), Vector2(10, 7)), INK)


## The road it takes, and the truck itself when somebody told where it is.
func _convoy(g: Land) -> void:
	var v := g.convoy
	if not v.active():
		return
	var road := PackedVector2Array()
	for p in v.line:
		road.append(_spot(Vector3(p.x, 0, p.y)))
	for i in range(0, road.size() - 2, 4):
		draw_line(road[i], road[i + 2], Color(PAPER, 0.9), 6.0, true)
		draw_line(road[i], road[i + 2], BLOOD, 3.2, true)
	var e := road[-1]
	var d := (e - road[-6]).normalized()
	draw_colored_polygon([e + d * 9.0, e - d * 5.0 + d.orthogonal() * 8.0, e - d * 5.0 - d.orthogonal() * 8.0], BLOOD)
	if v.known or v.phase == Convoy.WAITING or v.truck != null:
		var at := _spot(v.here())
		draw_circle(at, 14.0, Color(PAPER, 0.95))
		draw_circle(at, 11.5, BLOOD)
		draw_rect(Rect2(at - Vector2(7, 4), Vector2(9, 7)), PAPER)
		draw_rect(Rect2(at + Vector2(3, -2), Vector2(4, 5)), PAPER)
		_tag(at + Vector2(0, 32), Tr.t("legend_convoy"), BLOOD.darkened(0.25))


func _lost(at: Vector2, key: String) -> void:
	for d: Vector2 in [Vector2(7, 7), Vector2(7, -7)]:
		draw_line(at - d, at + d, PAPER, 6.0, true)
		draw_line(at - d, at + d, BLOOD, 3.5, true)
	_tag(at + Vector2(0, 28), Tr.t(key), BLOOD.darkened(0.25))

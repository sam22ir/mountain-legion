class_name MapView
extends Control
## The valley on paper. North is up, as on the screen.

const PAPER := Color(0.94, 0.89, 0.78)
const INK := Color(0.10, 0.07, 0.04)
const SAND := Color(0.95, 0.72, 0.34)
const BLOOD := Color(0.80, 0.20, 0.13)

var game: Game
var _pic: Texture2D
var _font: Font = preload("res://ui/IBMPlexSansArabic-Bold.ttf")
var _t := 0.0


static func picture(g: Game) -> String:
	return "res://ui/map.jpg" if g == null or g.chapter == 1 else ("res://ui/map_mountain.jpg" if g.chapter == 2 else "res://ui/map_land.jpg")


func _ready() -> void:
	_pic = load(picture(game))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _spot(p: Vector3) -> Vector2:
	var d := game.data
	return Vector2((p.x - d.origin.x) / d.size.x, (p.z - d.origin.y) / d.size.y) * size


func _tag(at: Vector2, text: String, c := INK) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	at.x = clampf(at.x - w * 0.5, 4.0, size.x - w - 4.0)
	draw_rect(Rect2(at + Vector2(-5, -17), Vector2(w + 10, 23)), Color(PAPER, 0.82))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, c)


func _draw() -> void:
	draw_rect(Rect2(Vector2(5, 7), size), Color(0, 0, 0, 0.45))
	draw_texture_rect(_pic, Rect2(Vector2.ZERO, size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.8), false, 3.0)
	if game == null:
		return
	for k: String in (game.side.all if game.side else {}):
		var m: Dictionary = game.side.all[k]
		var at := _spot(m.at)
		var c: Color = {Side.DONE: Color(0.24, 0.42, 0.20), Side.LOST: Color(0.35, 0.33, 0.30)}.get(m.state, BLOOD)
		draw_circle(at, 13.0, Color(PAPER, 0.9))
		draw_circle(at, 10.0, c)
		draw_string(_font, at + Vector2(-5, 7), "✓" if m.state == Side.DONE else ("×" if m.state == Side.LOST else "!"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PAPER)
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
		var r: float = game.hunt.r / game.data.size.x * size.x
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
		draw_circle(_spot(f.global_position), 4.0, Color(0.55, 0.75, 0.45))
	var h := _spot(game.hero.get_global_transform_interpolated().origin)
	var v := Vector2(-sin(game.hero._yaw), -cos(game.hero._yaw))
	var n := v.orthogonal()
	draw_colored_polygon([h + v * 18.0, h - v * 11.0 + n * 12.0, h - v * 5.0, h - v * 11.0 - n * 12.0], INK)
	draw_colored_polygon([h + v * 13.0, h - v * 8.0 + n * 8.0, h - v * 3.0, h - v * 8.0 - n * 8.0], Color(1, 1, 1))


## Who holds what, the camp, and where his things went.
func _land() -> void:
	var g := game as Land
	_convoy(g)
	for z: String in g._flags:
		var own: String = g.states[z].own
		var at := _spot(g._flags[z])
		var c: Color = {"free": Color(0.24, 0.42, 0.20), "other": Color(0.38, 0.20, 0.42)}.get(own, BLOOD)
		if g.war.get("zone", "") == z:
			draw_arc(at, 17.0 + 4.0 * sin(_t * 5.0), 0, TAU, 32, BLOOD, 4.0, true)
		draw_line(at + Vector2(-5, 10), at + Vector2(-5, -14), INK, 3.0, true)
		draw_colored_polygon([at + Vector2(-5, -15), at + Vector2(14, -10), at + Vector2(-5, -4)], c)
		_tag(at + Vector2(0, 30), Tr.t("z_" + z) + ("  · %d" % g._left_in(z) if own == "army" and g.spied(z) else ""), c.darkened(0.25))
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
			draw_circle(at, 9.0, INK)
			draw_circle(at, 6.5, SAND)
			_tag(at + Vector2(0, 27), Tr.t("legend_trader"))
	if g.stash.size():
		var at := _spot(g.stash.at)
		draw_rect(Rect2(at - Vector2(9, 6), Vector2(18, 13)), INK)
		draw_rect(Rect2(at - Vector2(7, 4), Vector2(14, 9)), SAND)
		draw_line(at + Vector2(-7, 0), at + Vector2(7, 0), INK, 1.5)
		_tag(at + Vector2(0, 26), Tr.t("legend_stash"))
	if g.camp.size():
		var at := _spot(g.camp.at)
		draw_colored_polygon([at + Vector2(-11, 8), at + Vector2(0, -11), at + Vector2(11, 8)], INK)
		draw_colored_polygon([at + Vector2(-7, 6), at + Vector2(0, -6), at + Vector2(7, 6)], SAND)
		_tag(at + Vector2(0, 28), Tr.t("legend_camp"))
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

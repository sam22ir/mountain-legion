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


func _ready() -> void:
	_pic = load("res://ui/map.jpg" if game == null or game.chapter == 1 else "res://ui/map_mountain.jpg")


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
	for f in game.followers():
		draw_circle(_spot(f.global_position), 6.0, INK)
		draw_circle(_spot(f.global_position), 4.0, Color(0.55, 0.75, 0.45))
	var h := _spot(game.hero.global_position)
	var v := Vector2(-sin(game.hero._yaw), -cos(game.hero._yaw))
	var n := v.orthogonal()
	draw_colored_polygon([h + v * 18.0, h - v * 11.0 + n * 12.0, h - v * 5.0, h - v * 11.0 - n * 12.0], INK)
	draw_colored_polygon([h + v * 13.0, h - v * 8.0 + n * 8.0, h - v * 3.0, h - v * 8.0 - n * 8.0], Color(1, 1, 1))

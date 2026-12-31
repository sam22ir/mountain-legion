class_name BagView
extends Control
## The pack on the left, the nearest thing with a lid on the right. Touch a thing to choose it, touch it again to send it across.
## The world does not wait while he looks.

const CELL := 82.0
const GAP := 8.0
const ACROSS := 5

var game: Land
var _left := []
var _right := []
## [side, index] of what is chosen: "pack", "gun" or "box".
var _chosen := []
var _keys: Array[Dictionary] = []
var _font: Font = preload("res://ui/IBMPlexSansArabic-Medium.ttf")
var _bold: Font = preload("res://ui/IBMPlexSansArabic-Bold.ttf")
var _pics := {}
var _box: Bag
var _open_t := 0.0
var _tap_t := 0.0
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for w: String in Items.LIST:
		var f := "res://ui/items/%s.png" % w
		if ResourceLoader.exists(f):
			_pics[w] = load(f)


func _process(delta: float) -> void:
	_open_t = minf(_open_t + delta * 6.0, 1.0)
	_time += delta
	_tap_t = maxf(_tap_t - delta, 0.0)
	if not is_instance_valid(game) or not game.hero.alive:
		queue_free()
		return
	queue_redraw()


func _guns() -> Array:
	return game.hero.guns.keys()


func _cells(at: Vector2, n: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	# More than five rows of five do not fit: then they are smaller.
	var across := ACROSS if n <= ACROSS * ACROSS else (7 if n <= 35 else 8)
	var cell := (CELL + GAP) * ACROSS / across - GAP
	for i in n:
		out.append(Rect2(at + Vector2(i % across, i / across) * (cell + GAP), Vector2(cell, cell)))
	return out


func _draw() -> void:
	_keys.clear()
	var k := 1.0 - pow(1.0 - _open_t, 3.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.03, 0.90 * k))
	var wide := ACROSS * CELL + (ACROSS - 1) * GAP
	var gap := clampf(size.x - 2.0 * wide - 80.0, 40.0, 110.0)
	var x0 := (size.x - wide * 2.0 - gap) * 0.5
	var x1 := x0 + wide + gap
	# Smaller where the glass is low.
	var y0 := 92.0
	var box := game.near_box()
	_box = box[1] if box.size() else null
	if _chosen.size() and not _there(_chosen):
		_chosen = []
	_word(Vector2(x0, 52), Tr.t("pack"), 26, Hud.PAPER, true)
	_word(Vector2(x0 + wide, 52), "%d / %d" % [game.pack.slots.size(), game.pack.room], 19, Color(Hud.PAPER, 0.6), false, HORIZONTAL_ALIGNMENT_RIGHT)
	var rows := ceili(game.pack.room / float(ACROSS))
	var all := _cells(Vector2(x0, y0 - 22), game.pack.room)
	for i in all.size():
		_place(all[i], game.pack.slots[i] if i < game.pack.slots.size() else [], ["pack", i])
	var y := y0 - 22 + rows * (CELL + GAP) + 6
	var guns := _guns()
	var many := maxi(2, guns.size())
	for i in many:
		var r := Rect2(Vector2(x0 + i * (wide + 8.0) / many, y), Vector2((wide + 8.0) / many - 8.0, 70))
		_place(r, [guns[i], 1] if i < guns.size() else [], ["gun", i], i < guns.size() and guns[i] == game.hero.gun)
	# The pocket nobody finds.
	var hid := Rect2(Vector2(x0, y + 78), Vector2(CELL, 60))
	_place(hid, game.pocket, ["pocket", 0])
	_word(hid.position + Vector2(CELL + 12, 26), Tr.t("pocket"), 18, Hud.PAPER, true)
	_word(hid.position + Vector2(CELL + 12, 48), Tr.t("pocket_sub"), 15, Color(Hud.PAPER, 0.6), false)
	if box.size():
		_word(Vector2(x1, 52), box[0], 26, Hud.SAND, true)
		var b: Bag = box[1]
		var room := mini(maxi(b.room, b.slots.size()), 56)
		var cells := _cells(Vector2(x1, y0 - 22), room)
		for i in cells.size():
			_place(cells[i], b.slots[i] if i < b.slots.size() else [], ["box", i])
		if not b.empty():
			_key(Rect2(x1 + wide - 150, 28, 150, 34), Tr.t("take_all"), "all")
	else:
		_word(Vector2(x1, 52), Tr.t("box_none"), 22, Color(Hud.PAPER, 0.5), false)
		var need := [["food", game.food, Tr.t("n_food")], ["drink", game.water, Tr.t("n_water")], ["cold", game.warm, Tr.t("n_warm")]]
		for i in 3:
			var at := Vector2(x1, 96 + i * 58)
			_word(at + Vector2(0, 14), need[i][2], 20, Hud.PAPER, false)
			var bar := Rect2(at + Vector2(0, 24), Vector2(wide * 0.8, 8))
			draw_rect(bar, Color(1, 1, 1, 0.14))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * need[i][1] / 100.0, 8)), Hud.SAND if need[i][1] > 26.0 else Hud.BLOOD)
	_foot()
	_key(Rect2(size.x - 74, 18, 52, 52), "×", "close")


func _there(c: Array) -> bool:
	match c[0]:
		"pack": return c[1] < game.pack.slots.size()
		"gun": return c[1] < _guns().size()
		"pocket": return game.pocket.size() > 0
	return _box != null and c[1] < _box.slots.size()


func _thing(c: Array) -> Array:
	match c[0]:
		"pack": return game.pack.slots[c[1]]
		"gun": return [_guns()[c[1]], 1]
		"pocket": return game.pocket
	return _box.slots[c[1]]


func _place(r: Rect2, what: Array, id: Array, held := false) -> void:
	var on: bool = _chosen == id
	draw_rect(r, Color(1, 1, 1, 0.15 if on else (0.085 if what.size() else 0.04)))
	draw_rect(r, Color(Hud.SAND, 0.95) if on else Color(1, 1, 1, 0.22 if held else 0.10), false, 2.0 if on or held else 1.0)
	_keys.append({"r": r, "do": id if what.size() else null})
	if what.is_empty():
		return
	var pic: Texture2D = _pics.get(what[0])
	if pic:
		if Items.GUNS.has(what[0]):
			# Dark steel on dark glass is hard to see.
			draw_rect(r.grow(-2.0), Color(0.80, 0.78, 0.72, 0.26))
		var side := minf(r.size.x, r.size.y) * (0.92 if r.size.x < 100 else 1.0)
		var s := Vector2(pic.get_width(), pic.get_height()) * side / pic.get_height()
		s *= minf(1.0, (r.size.x - 6.0) / s.x)
		draw_texture_rect(pic, Rect2(r.get_center() - s * 0.5, s), false)
	if what[1] > 1:
		_word(r.end - Vector2(7, 8), str(what[1]), 17, Hud.PAPER, true, HORIZONTAL_ALIGNMENT_RIGHT)


## What can be done with the chosen thing.
func _foot() -> void:
	var y := size.y - 74.0
	if _chosen.is_empty():
		_word(Vector2(size.x * 0.5, y + 34), Tr.t("bag_how"), 19, Color(Hud.PAPER, 0.65), false, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var t := _thing(_chosen)
	draw_rect(Rect2(0, y - 10, size.x, 84), Color(0.02, 0.025, 0.03, 0.78))
	_word(Vector2(46, y + 20), Items.label(t[0], t[1]), 23, Hud.PAPER, true)
	_word(Vector2(46, y + 46), Tr.t("d_" + t[0]), 16, Color(Hud.PAPER, 0.7), false)
	var x := size.x - 40.0
	var acts := []
	if _chosen[0] == "box":
		acts = [[Tr.t("take"), "over"]]
	elif _chosen[0] == "pocket":
		acts = [[Tr.t("take_out"), "out"]]
	else:
		acts = [[Tr.t("drop"), "drop"]]
		if _box != null:
			acts.push_front([Tr.t("put_in"), "over"])
		if _chosen[0] == "pack" and Items.SMALL.has(t[0]):
			acts.push_front([Tr.t("hide"), "hide"])
		var u := _use_word(t[0])
		if u != "" and not (_chosen[0] == "gun" and t[0] == game.hero.gun):
			acts.push_front([u, "use"])
	acts.reverse()
	for a: Array in acts:
		var w := maxf(_bold.get_string_size(a[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 44.0, 120.0)
		x -= w
		_key(Rect2(x, y, w, 54), a[0], a[1], a[1] == "use" or (a[1] == "over" and _chosen[0] == "box"))
		x -= 12.0


func _use_word(w: String) -> String:
	if int(Items.of(w, "food")) > 0:
		return Tr.t("eat")
	return Tr.t({"flask": "drink", "flask_empty": "fill", "rags": "heal", "medkit": "heal", "tent": "pitch", "coat": "wear", "big_bag": "wear", "fuel": "pour", "rifle": "hold_it", "pistol": "hold_it", "smg": "hold_it", "lmg": "hold_it"}[w]) if w in ["lmg", "pistol", "flask", "flask_empty", "rags", "medkit", "tent", "coat", "big_bag", "fuel", "rifle", "smg"] else ""


func _key(r: Rect2, text: String, what: String, loud := false) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(Hud.SAND, 0.95) if loud else Color(1, 1, 1, 0.13)
	s.set_corner_radius_all(12)
	draw_style_box(s, r)
	var px := 20 if text.length() > 1 else 30
	var f := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	draw_string(_bold, Vector2(r.get_center().x - f.x * 0.5, r.get_center().y + px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Hud.INK if loud else Hud.PAPER)
	_keys.append({"r": r.grow(4.0), "do": what})


func _word(at: Vector2, text: String, px: int, c: Color, bold: bool, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := _bold if bold else _font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(f, at - Vector2(w * (0.0 if align == HORIZONTAL_ALIGNMENT_LEFT else (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)), 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tap(e.position)


## The last drawn thing under the finger is on top.
func tap(at: Vector2) -> void:
	for i in range(_keys.size() - 1, -1, -1):
		if _keys[i].r.has_point(at):
			var d: Variant = _keys[i].do
			if d is String:
				do(d)
			elif d is Array:
				if _chosen == d and _tap_t > 0.0:
					do("out" if d[0] == "pocket" else ("over" if _box != null else "use"))
				else:
					_chosen = d
					_tap_t = 0.45
					Sfx.ui("tap")
			return
	if at.y < size.y - 90.0:
		_chosen = []


func do(what: String) -> void:
	match what:
		"close":
			Sfx.ui("tap")
			queue_free()
			return
		"all":
			if _box:
				for s: Array in _box.slots.duplicate(true):
					_across(s[0], s[1], _box)
				Sfx.ui("take")
			return
	if _chosen.is_empty():
		return
	var t := _thing(_chosen).duplicate()
	if _chosen[0] == "pocket" and what != "out":
		return
	match what:
		"hide":
			if game.hide_away(t[0]):
				_chosen = []
				Sfx.ui("zip")
		"out":
			if game.take_out():
				_chosen = []
				Sfx.ui("take")
		"use":
			if game.use(t[0]):
				Sfx.ui("take")
				if t[0] == "tent":
					queue_free()
		"over":
			if _box == null:
				return
			if _chosen[0] == "box":
				_across(t[0], t[1], _box)
			elif _chosen[0] == "gun":
				if not game.put_down_gun(t[0], _box):
					game.hud.toast(Tr.t("full"))
			else:
				var left := _box.add(t[0], t[1])
				game.pack.take(t[0], t[1] - left)
				game._even(true)
				_kind(t[0])
			Sfx.ui("take")
		"drop":
			if _chosen[0] == "gun":
				game.put_down_gun(t[0])
			else:
				game.pack.take(t[0], t[1])
				game.lay(t[0], t[1], game.hero.global_position + game.hero.forward() * 0.8 + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)))
				game._even(true)
			Sfx.ui("take")


## Food given to a friend is remembered.
func _kind(what: String) -> void:
	for c in game.team():
		if (c as Stranger).bag == _box and int(Items.of(what, "food")) > 0:
			(c as Stranger).trust += 1


func _across(what: String, n: int, from: Bag) -> void:
	if Items.GUNS.has(what) and not game.hero.guns.has(what):
		from.take(what, 1)
		game.hero.give(what, 0)
		game.hero.in_mag = 0
		game._even(true)
		return
	if what == "big_bag" and game.pack.room < 20:
		from.take(what, 1)
		game.pack.room = 20
		return
	if what == "coat" and not game.worn.has("coat"):
		from.take(what, 1)
		game.worn["coat"] = true
		return
	var left := game.pack.add(what, n)
	from.take(what, n - left)
	game._even(true)
	if left == n:
		game.hud.toast(Tr.t("full"))

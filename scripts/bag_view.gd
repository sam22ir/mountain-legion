class_name BagView
extends Control
## The pack on one side, the nearest thing with a lid on the other, and between them the chosen thing with all that can be done with it. Touch a thing to choose it, touch it again to send it across.
## The world does not wait while he looks.

const CELL := 78.0
const GAP := 6.0
const ACROSS := 5

var game: Land
var _left := []
var _right := []
## [side, index] of what is chosen: "pack", "gun" or "box".
var _chosen := []
var _keys: Array[Dictionary] = []
## Laid out for Arabic: everything on its other side.
var _back := false
## Free glass at both sides.
var _side := 56.0
## The key under the finger.
var _down := ""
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
	resized.connect(_turn)
	_turn()


## In Arabic the whole sheet is turned round: everything is laid out for reading from the left and then changes sides.
func _turn() -> void:
	_back = Tr.rtl()


func _r(r: Rect2) -> Rect2:
	return Rect2(size.x - r.end.x, r.position.y, r.size.x, r.size.y) if _back else r


func _p(at: Vector2) -> Vector2:
	return Vector2(size.x - at.x, at.y) if _back else at


## The sheet, its name, and the way out at the same corner as on every other one.
func _sheet_top(title: String) -> void:
	var k := 1.0 - pow(1.0 - _open_t, 3.0)
	modulate.a = k
	Look.sheet(self, Rect2(Vector2.ZERO, size), 1.0, 0.11, Vector2(120, 380))
	_side = maxf(Hud.safe_glass(self).position.x + 10.0, 56.0)
	_key(Rect2(_side, 30, 52, 52), "", "close", false, "forth" if _back else "back")
	_word(Vector2(_side + 72, 56), title, Look.HEAD, Look.BONE, "head")
	Look.rule(self, Vector2(_side, 100), Vector2(size.x - _side, 100))
	if game.hunted():
		# The world does not wait: he has to know.
		draw_rect(Rect2(0, 0, size.x, 6), Color(Look.SIGNAL, 0.65 + 0.35 * sin(_time * 7.0)))
		var t := Tr.t("hunted")
		var r := Rect2(size.x - _side - Look.wide(t, 20, "strong") - 60.0, 36, Look.wide(t, 20, "strong") + 60.0, 40)
		draw_rect(_r(r), Look.SIGNAL)
		Look.icon(self, "bad", _p(r.position + Vector2(24, 20)), 22.0, Look.BONE)
		_word(r.position + Vector2(44, 20), t, 20, Look.BONE, "strong")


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
	var box := game.near_box()
	_box = box[1] if box.size() else null
	if _chosen.size() and not _there(_chosen):
		_chosen = []
	_sheet_top(Tr.t("pack"))
	var y0 := 156.0
	var wide := ACROSS * CELL + (ACROSS - 1) * GAP
	var x0 := _side
	var x1 := size.x - _side - wide
	# Left: what he carries.
	_word(Vector2(x0, 130), Tr.t("carried"), 21, Look.ASH, "strong")
	_word(Vector2(x0 + wide, 130), "%d / %d" % [game.pack.slots.size(), game.pack.room], 21, Look.BONE if game.pack.slots.size() < game.pack.room else Look.SIGNAL.lightened(0.2), "num", 1)
	var all := _cells(Vector2(x0, y0), game.pack.room)
	for i in all.size():
		_place(all[i], game.pack.slots[i] if i < game.pack.slots.size() else [], ["pack", i])
	var guns := _guns()
	var y := all[-1].end.y + 18.0
	var many := maxi(2, guns.size())
	var gw := (wide + 8.0) / many - 8.0
	for i in many:
		_place(Rect2(Vector2(x0 + i * (gw + 8.0), y), Vector2(gw, 74)), [guns[i], 1] if i < guns.size() else [], ["gun", i], i < guns.size() and guns[i] == game.hero.gun)
	# The pocket nobody finds.
	var hid := Rect2(Vector2(x0, y + 92), Vector2(74, 62))
	_place(hid, game.pocket, ["pocket", 0])
	_word(Vector2(hid.end.x + 14, hid.position.y + 20), Tr.t("pocket"), 19, Look.BONE, "strong")
	_word(Vector2(hid.end.x + 14, hid.position.y + 43), Tr.t("pocket_sub"), 16, Look.ASH)
	# Right: the nearest thing with a lid.
	if box.size():
		_word(Vector2(x1, 130), box[0], 21, Look.ASH, "strong")
		var b: Bag = box[1]
		var room := mini(maxi(b.room, b.slots.size()), 56)
		var cells := _cells(Vector2(x1, y0), room)
		for i in cells.size():
			_place(cells[i], b.slots[i] if i < b.slots.size() else [], ["box", i])
		if not b.empty():
			_key(Rect2(x1, size.y - 84, wide, 54), Tr.t("take_all"), "all")
	else:
		_word(Vector2(x1, 130), Tr.t("how_you_are"), 21, Look.ASH, "strong")
		var need := [["food", game.food, Tr.t("n_food")], ["drink", game.water, Tr.t("n_water")], ["cold", game.warm, Tr.t("n_warm")], ["medic", 100.0 * game.hero.hp / game.hero.max_hp, Tr.t("n_life")]]
		for i in 4:
			var r := Rect2(x1, y0 + i * 72.0, wide, 64)
			var bad: bool = need[i][1] < 26.0
			var c := Look.SIGNAL.lightened(0.12) if bad else Look.BONE
			draw_rect(_r(r), Color(Look.RAISED, 0.7))
			Look.icon(self, need[i][0], _p(r.position + Vector2(32, 32)), 28.0, c)
			_word(r.position + Vector2(64, 21), need[i][2], 20, Look.BONE, "strong")
			_word(Vector2(r.end.x - 16, r.position.y + 21), str(roundi(need[i][1])), 21, c, "num", 1)
			_level(Rect2(r.position + Vector2(64, 42), Vector2(wide - 80, 7)), need[i][1] / 100.0, c)
		# What he has on him, and is not in the pack.
		var y2 := y0 + 4 * 72.0 + 8.0
		if game.worn.size():
			_word(Vector2(x1, y2 + 12.0), Tr.t("worn"), 19, Look.ASH, "strong")
			var n := 0
			for w: String in Items.WEAR:
				if game.worn.has(w):
					var r := Rect2(x1 + n * 84.0, y2 + 32.0, 76.0, 62.0)
					draw_rect(_r(r), Color(Look.RAISED, 0.7))
					var t: Texture2D = _pics.get(w)
					var k := minf(64.0 / t.get_width(), 52.0 / t.get_height())
					var s := Vector2(t.get_width(), t.get_height()) * k
					draw_texture_rect(t, Rect2(_r(r).get_center() - s * 0.5, s), false)
					n += 1
		else:
			_word(Vector2(x1, y2 + 12.0), Tr.t("box_none"), 18, Look.ASH)
	_middle(Rect2(x0 + wide + 36.0, 118.0, x1 - x0 - wide - 72.0, size.y - 148.0))


## A gauge that fills from the side one reads from.
func _level(r: Rect2, part: float, c: Color) -> void:
	r = _r(r)
	draw_rect(r, Color(Look.BONE, 0.14))
	var w := r.size.x * clampf(part, 0.0, 1.0)
	draw_rect(Rect2(r.end.x - w if _back else r.position.x, r.position.y, w, r.size.y), c)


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
	r = _r(r)
	var on: bool = _chosen == id
	draw_rect(r, Look.BONE if on else Color(Look.RAISED, 0.95 if what.size() else 0.40))
	Look.frame(self, r, Look.BONE if held or on else Color(Look.LINE, 0.95 if what.size() else 0.45), 2.0 if held else 1.0)
	_keys.append({"r": r, "do": id if what.size() else null})
	if what.is_empty():
		return
	var pic: Texture2D = _pics.get(what[0])
	if pic:
		if Items.GUNS.has(what[0]):
			# Dark steel on dark paper is hard to see: a gun is drawn by its outline.
			var line := Look.pic("items/%s_line.png" % what[0])
			var g := Vector2(line.get_width(), line.get_height())
			g *= minf((r.size.x - 18.0) / g.x, (r.size.y - 18.0) / g.y)
			draw_texture_rect(line, Rect2(r.get_center() - g * 0.5, g), false, Look.CARBON if on else Look.BONE)
		else:
			var side := minf(r.size.x, r.size.y) * 0.90
			var s := Vector2(pic.get_width(), pic.get_height()) * side / pic.get_height()
			s *= minf(1.0, (r.size.x - 8.0) / s.x)
			draw_texture_rect(pic, Rect2(r.get_center() - s * 0.5, s), false)
	if what[1] > 1:
		var t := str(what[1])
		var px := 19 if r.size.x > 66.0 else 16
		var w := Look.wide(t, px, "num") + 10.0
		var tag := Rect2(r.end - Vector2(w + 1.0, px + 5.0), Vector2(w, px + 4.0))
		draw_rect(tag, Look.CARBON if on else Color(Look.CARBON, 0.82))
		Look.say(self, tag.get_center(), t, px, Look.BONE, 0, "num")


## The chosen thing, large, and all that can be done with it.
func _middle(r: Rect2) -> void:
	if r.size.x < 180.0:
		return
	if _chosen.is_empty():
		var l := Tr.t("bag_how").split(". ", false)
		for i in l.size():
			var t := l[i] if l[i].ends_with(".") else l[i] + "."
			Look.say(self, _r(r).get_center() + Vector2(0, (i - (l.size() - 1) * 0.5) * 30.0), t, 19, Look.ASH, 0, "body", r.size.x)
		return
	var t := _thing(_chosen)
	draw_rect(_r(r), Color(Look.RAISED, 0.80))
	Look.frame(self, _r(r))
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
	var y := r.end.y - 20.0 - acts.size() * 60.0
	# What it does, in as many lines as it needs.
	var about := Look.lines(Tr.t("d_" + t[0]), 18, r.size.x - 44.0)
	var text := y - 17.0 - about.size() * 23.0
	var pic: Texture2D = _pics.get(t[0])
	var top := Rect2(r.position + Vector2(20, 18), Vector2(r.size.x - 40.0, maxf(text - r.position.y - 78.0, 40.0)))
	if pic:
		var line := Look.pic("items/%s_line.png" % t[0]) if Items.GUNS.has(t[0]) else pic
		var s := Vector2(line.get_width(), line.get_height())
		s *= minf(minf(top.size.x / s.x, top.size.y / s.y), 1.5)
		draw_texture_rect(line, Rect2(_r(top).get_center() - s * 0.5, s), false, Look.BONE if Items.GUNS.has(t[0]) else Color.WHITE)
	_word(Vector2(r.position.x + 22, text - 24.0), Items.label(t[0], t[1]), 28, Look.BONE, "head", -1, r.size.x - 44.0)
	for i in about.size():
		_word(Vector2(r.position.x + 22, text + 11.5 + i * 23.0), about[i], 18, Look.ASH)
	for a: Array in acts:
		_key(Rect2(r.position.x + 20.0, y, r.size.x - 40.0, 52), a[0], a[1], a == acts[0] and a[1] != "drop")
		y += 60.0


func _use_word(w: String) -> String:
	if int(Items.of(w, "food")) > 0:
		return Tr.t("eat")
	if w == "uniform":
		return Tr.t("take_off" if game.ruse.on else "wear")
	var word: String = "hold_it" if Items.GUNS.has(w) else ("wear" if Items.WEAR.has(w) or w == "big_bag" else {"flask": "drink", "flask_empty": "fill", "rags": "heal", "medkit": "heal", "tent": "pitch", "letter": "read_it", "fuel": "pour",
		"tripwire": "lay_it", "road_mine": "lay_it", "binoculars": "look_it", "bait": "lay_it"}.get(w, ""))
	return Tr.t(word) if word != "" else ""


func _key(r: Rect2, text: String, what: String, loud := false, pic := "", off := false) -> void:
	r = _r(r)
	Look.key(self, r, text, loud, _down == what, pic, off)
	_keys.append({"r": r.grow(4.0), "do": what})


## at: the middle of the line in height. side: -1 begins there, 0 centred, 1 ends there, as one reads.
func _word(at: Vector2, text: String, px: int, c: Color, kind := "body", side := -1, most := -1.0) -> void:
	Look.say(self, _p(at), text, px, c, -side if _back else side, kind, most)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_down = ""
		if e.pressed:
			for q in _keys:
				if q.do is String and q.r.has_point(e.position):
					_down = q.do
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
				if t[0] in ["tent", "tripwire", "road_mine", "binoculars", "uniform"]:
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
				game.search.put_in(_box)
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
	var left := game.gain(what, n)
	from.take(what, n - left)
	if left == n:
		game.hud.toast(Tr.t("full"))

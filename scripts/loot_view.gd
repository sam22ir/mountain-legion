class_name LootView
extends Control
## The small window beside a thing he has opened: what is in it, line by line. A touch takes a line. The game goes on behind it,
## and he can walk away at any moment.

const WIDE := 392.0
const LINE := 62.0
const TOP := 58.0
const FOOT := 66.0

var search: Search
var rect := Rect2()
var _keys: Array[Dictionary] = []
var _pops := {}
var _t := 0.0
var _empty := 0.0
var _down := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func pop(i: int) -> void:
	_pops[i] = 0.0


func _process(delta: float) -> void:
	if search.now.is_empty():
		queue_free()
		return
	_t += delta
	for i: int in _pops:
		_pops[i] += delta
	if search.at_lock():
		queue_redraw()
		return
	var s: Dictionary = search.stores[search.now.id]
	if s.bag.empty():
		_empty += delta
		if _empty > 1.5:
			search.shut()
			return
	queue_redraw()


func _lines() -> int:
	if search.at_lock():
		return Boxes.WAYS.size()
	return maxi(search.stores[search.now.id].bag.slots.size(), 1)


## Beside the hero, on the side one reads towards, clear of both thumbs.
func _place() -> void:
	var high := TOP + _lines() * LINE + (12.0 if search.at_lock() else FOOT)
	var x := size.x * 0.5 + 84.0
	x = minf(x, size.x - 210.0 - WIDE)
	if Tr.rtl():
		x = size.x - x - WIDE
	# Hints and the name of the place keep quiet meanwhile (LandHud._busy_top), so it never moves under a finger.
	rect = Rect2(x, 84.0, WIDE, high)


func _r(r: Rect2) -> Rect2:
	return Rect2(rect.position.x + rect.end.x - r.end.x, r.position.y, r.size.x, r.size.y) if Tr.rtl() else r


func _p(at: Vector2) -> Vector2:
	return Vector2(rect.position.x + rect.end.x - at.x, at.y) if Tr.rtl() else at


func _word(at: Vector2, text: String, px: int, c: Color, kind := "body", side := -1, most := -1.0) -> void:
	Look.say(self, _p(at), text, px, c, -side if Tr.rtl() else side, kind, most)


func _draw() -> void:
	if search.now.is_empty():
		return
	_keys.clear()
	_place()
	var b: Dictionary = search.now
	var pack := search.g.pack
	modulate.a = clampf(_t * 7.0, 0.0, 1.0)
	Look.sheet(self, rect, 0.95, 0.10, Vector2(500, 200))
	Look.border(self, Vector2(rect.position.x, rect.position.y + 6.0), Vector2(rect.end.x, rect.position.y + 6.0), 6.0, 0.9, 24.0)
	var x := rect.position.x
	var y := rect.position.y + 32.0
	Look.icon(self, "lock" if search.at_lock() else Boxes.about(b).icon, _p(Vector2(x + 30.0, y)), 24.0, Look.ASH)
	_word(Vector2(x + 52.0, y), Tr.t("s_" + b.what) if Tr.TEXT.has("s_" + b.what) else b.what, 24, Look.BONE, "head", -1, 190.0)
	var full := pack.slots.size() >= pack.room
	_word(Vector2(rect.end.x - 62.0, y), "%d / %d" % [pack.slots.size(), pack.room], 19, Look.SIGNAL.lightened(0.2) if full else Look.ASH, "num", 1)
	_key(Rect2(rect.end.x - 50.0, y - 21.0, 42.0, 42.0), "", "close", "close")
	y = rect.position.y + TOP
	if search.at_lock():
		var ways := search.ways()
		for i in ways.size():
			_way(Rect2(x + 8.0, y + i * LINE, WIDE - 16.0, LINE - 5.0), ways[i][0], ways[i][1])
		return
	var s: Dictionary = search.stores[b.id]
	var bag: Bag = s.bag
	if bag.empty():
		_word(Vector2(x + 24.0, y + LINE * 0.5), Tr.t("s_empty"), 20, Look.ASH)
	for i in bag.slots.size():
		var r := Rect2(x + 8.0, y + i * LINE, WIDE - 16.0, LINE - 5.0)
		if i < int(s.seen):
			_line(r, bag.slots[i], i)
		else:
			draw_rect(_r(r), Color(Look.RAISED, 0.55))
			if i == int(s.seen):
				# He is still feeling about in there.
				var k := search.part()
				var w := (r.size.x - 40.0) * k
				var g := _r(Rect2(r.position.x + 20.0, r.get_center().y - 2.0, r.size.x - 40.0, 4.0))
				draw_rect(g, Color(Look.BONE, 0.16))
				draw_rect(Rect2(g.end.x - w if Tr.rtl() else g.position.x, g.position.y, w, 4.0), Look.BONE)
	var many := int(s.seen)
	var fy := rect.end.y - FOOT + 8.0
	_key(Rect2(x + 8.0, fy, 236.0, 50.0), Tr.t("take_all"), "all", "", many > 0, many == 0)
	_key(Rect2(x + 252.0, fy, WIDE - 260.0, 50.0), Tr.t("pack_short"), "pack", "")


## One way in: what it takes, and who will hear it.
func _way(r: Rect2, w: String, have: int) -> void:
	var on := _down == "way:" + w or search.trying == w
	var box := _r(r)
	var off := have == 0 or search.trying != "" and search.trying != w
	draw_rect(box, Color(Look.RAISED, 0.45 if off else 0.95))
	if on:
		draw_rect(box, Color(Look.BONE, 0.14))
	var pic := Look.pic("items/%s.png" % w)
	var s := Vector2(pic.get_width(), pic.get_height())
	s *= minf(66.0 / s.x, (r.size.y - 8.0) / s.y)
	draw_texture_rect(pic, Rect2(_p(Vector2(r.position.x + 42.0, r.get_center().y)) - s * 0.5, s), false, Color(1, 1, 1, 0.35 if off else 1.0))
	var ink := Color(Look.BONE, 0.45) if off else Look.BONE
	_word(Vector2(r.position.x + 86.0, r.get_center().y - 11.0), Tr.t("way_" + w), 20, ink, "strong", -1, r.size.x - 160.0)
	_word(Vector2(r.position.x + 86.0, r.get_center().y + 13.0), Tr.t("way_%s_sub" % w if have else "way_none"), 16, Color(Look.ASH, 0.75 if off else 1.0), "body", -1, r.size.x - 130.0)
	if have > 0:
		_word(Vector2(r.end.x - 14.0, r.position.y + 18.0), "×%d" % have if w != "crowbar" else "", 18, ink, "num", 1)
	if search.trying == w:
		var full := Rect2(r.position.x, r.end.y - 4.0, r.size.x, 4.0)
		var g := _r(full)
		var k := g.size.x * search.part()
		draw_rect(Rect2(g.end.x - k if Tr.rtl() else g.position.x, g.position.y, k, 4.0), Look.BONE)
	if not off and search.trying == "":
		_keys.append({"r": box.grow(2.0), "do": "way:" + w})


func _line(r: Rect2, q: Array, i: int) -> void:
	var on := _down == "take:%d" % i
	var k := clampf(float(_pops.get(i, 1.0)) * 5.0, 0.0, 1.0)
	var box := _r(r)
	draw_rect(box, Look.BONE if on else Color(Look.RAISED, 0.95))
	if k < 1.0:
		draw_rect(box, Color(Look.BONE, 0.45 * (1.0 - k)))
	var ink := Look.CARBON if on else Look.BONE
	var at := _p(Vector2(r.position.x + 42.0, r.get_center().y))
	var gun := Items.GUNS.has(q[0])
	var pic := Look.pic("items/%s%s.png" % [q[0], "_line" if gun else ""])
	var s := Vector2(pic.get_width(), pic.get_height())
	s *= minf(66.0 / s.x, (r.size.y - 8.0) / s.y)
	draw_texture_rect(pic, Rect2(at - s * 0.5, s), false, ink if gun else Color.WHITE)
	_word(Vector2(r.position.x + 86.0, r.get_center().y), Items.label(q[0], q[1]), 20, ink, "strong", -1, r.size.x - 140.0)
	# One, two or three strokes: how good a find it is.
	for n in Loot.level_of(q[0]) + 1:
		var d := _p(Vector2(r.end.x - 16.0 - n * 9.0, r.get_center().y))
		draw_rect(Rect2(d - Vector2(2.0, 8.0), Vector2(4.0, 16.0)), ink if Loot.level_of(q[0]) else Color(ink, 0.45))
	_keys.append({"r": box.grow(2.0), "do": "take:%d" % i})


func _key(r: Rect2, text: String, what: String, pic: String, loud := false, off := false) -> void:
	r = _r(r)
	Look.key(self, r, text, loud, _down == what, pic, off)
	if not off:
		_keys.append({"r": r.grow(4.0), "do": what})


func has(at: Vector2) -> bool:
	return rect.grow(4.0).has_point(at)


## Fingers come from the glass, which asks this window first.
func press(at: Vector2) -> void:
	_down = ""
	for i in range(_keys.size() - 1, -1, -1):
		if _keys[i].r.has_point(at):
			_down = _keys[i].do
			do(_down)
			get_tree().create_timer(0.12).timeout.connect(func() -> void: _down = "")
			return


func do(what: String) -> void:
	if what == "close":
		Sfx.ui("tap")
		search.shut()
	elif what.begins_with("way:"):
		search.try_way(what.get_slice(":", 1))
	elif what == "all":
		search.take_all()
	elif what == "pack":
		var glass := search.g.glass
		var b := search.now
		search.shut()
		search.now = {}
		search.stores[b.id].seen = search.stores[b.id].bag.slots.size() if not search.stores[b.id].bag.empty() else 0
		glass.open_bag()
	elif what.begins_with("take:"):
		_pops.clear()
		search.take(int(what.get_slice(":", 1)))

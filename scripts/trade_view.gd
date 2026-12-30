class_name TradeView
extends BagView
## The hero's pack on the left, the smuggler's goods and news on the right. Touch what you give and what you want; when he is content, swap.

## What one touch adds of a thing that comes in numbers.
const LOT := {"rounds": 10, "rounds_smg": 16}

var who: Dictionary
## Place in the pack, or in his stock, to how many.
var give := {}
var want := {}
var told := {}


func _picked(from: Bag, n: Dictionary) -> Array:
	var out := []
	for i: int in n:
		if n[i] > 0 and i < from.slots.size():
			out.append([from.slots[i][0], mini(n[i], from.slots[i][1])])
	return out


func offered() -> int:
	return floori(Market.worth(_picked(game.pack, give)) + 0.001)


func asked() -> int:
	return Market.price(_picked(who.stock, want), told.keys())


func _process(delta: float) -> void:
	super(delta)
	if is_queued_for_deletion():
		return
	if not is_instance_valid(who.man) or who.man.global_position.distance_to(game.hero.global_position) > 5.0 or game.hunted():
		queue_free()


func _draw() -> void:
	_keys.clear()
	var k := 1.0 - pow(1.0 - _open_t, 3.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.03, 0.92 * k))
	var wide := ACROSS * CELL + (ACROSS - 1) * GAP
	var gap := clampf(size.x - 2.0 * wide - 80.0, 40.0, 110.0)
	var x0 := (size.x - wide * 2.0 - gap) * 0.5
	var x1 := x0 + wide + gap
	_word(Vector2(x0, 52), Tr.t("trade_give"), 26, Hud.PAPER, true)
	_word(Vector2(x1, 52), Tr.t("trade_want") % who.man.called if is_instance_valid(who.man) else "", 26, Hud.SAND, true)
	var mine := _cells(Vector2(x0, 70), game.pack.room)
	for i in mine.size():
		_ware(mine[i], game.pack.slots[i] if i < game.pack.slots.size() else [], ["give", i], int(give.get(i, 0)))
	var his := _cells(Vector2(x1, 70), maxi(10, ceili(who.stock.slots.size() / float(ACROSS)) * ACROSS))
	for i in his.size():
		_ware(his[i], who.stock.slots[i] if i < who.stock.slots.size() else [], ["want", i], int(want.get(i, 0)))
	# What he has seen.
	var y := his[-1].end.y + 16.0
	for n: String in game.market.news():
		var r := Rect2(x1, y, wide, 46)
		var on := told.has(n)
		draw_rect(r, Color(1, 1, 1, 0.15 if on else 0.07))
		draw_rect(r, Color(Hud.SAND, 0.95) if on else Color(1, 1, 1, 0.12), false, 2.0 if on else 1.0)
		_word(r.position + Vector2(14, 30), Tr.t("news_" + n), 19, Hud.PAPER, on)
		_word(Vector2(r.end.x - 14, r.position.y + 30), str(Market.NEWS[n]), 19, Hud.SAND, true, HORIZONTAL_ALIGNMENT_RIGHT)
		_keys.append({"r": r, "do": ["told", n]})
		y += 52.0
	# The scales.
	var foot := size.y - 74.0
	draw_rect(Rect2(0, foot - 10, size.x, 84), Color(0.02, 0.025, 0.03, 0.86))
	var o := offered()
	var a := asked()
	var ready := a > 0 and o >= a
	if a == 0 and o == 0:
		_word(Vector2(x0, foot + 34), Tr.t("trade_how"), 19, Color(Hud.PAPER, 0.65), false)
	else:
		_word(Vector2(x0, foot + 20), Tr.t("trade_sum") % [o, a], 22, Hud.PAPER, true)
		var bar := Rect2(x0, foot + 32, 420, 8)
		draw_rect(bar, Color(1, 1, 1, 0.14))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(o / maxf(a, 1.0), 0.0, 1.0), 8)), Color(0.45, 0.70, 0.38) if ready else Hud.SAND)
	if ready:
		_key(Rect2(size.x - 40.0 - 190.0, foot, 190, 54), Tr.t("trade_do"), "swap", true)
	else:
		_word(Vector2(size.x - 48.0, foot + 34), Tr.t("trade_low" if a > 0 else "trade_pick"), 18, Color(Hud.PAPER, 0.55), false, HORIZONTAL_ALIGNMENT_RIGHT)
	_key(Rect2(size.x - 74, 18, 52, 52), "×", "close")


## A thing with its number, how many of it are on the scales, and what one of them is worth.
func _ware(r: Rect2, what: Array, id: Array, n: int) -> void:
	_chosen = id if n > 0 else []
	_place(r, what, id)
	_chosen = []
	if what.is_empty():
		return
	var lot: int = mini(LOT.get(what[0], 1), what[1])
	var each := Market.worth([[what[0], lot]], 1.0 if id[0] == "give" else Market.GAIN)
	_word(r.position + Vector2(6, 18), str(floori(each) if id[0] == "give" else ceili(each - 0.001)), 14, Color(Hud.SAND, 0.9), true)
	if n > 0:
		var c := r.position + Vector2(r.size.x - 15, 15)
		draw_circle(c, 14.0, Hud.SAND)
		_word(c + Vector2(0, 6), str(n), 15, Hud.INK, true, HORIZONTAL_ALIGNMENT_CENTER)


func tap(at: Vector2) -> void:
	for i in range(_keys.size() - 1, -1, -1):
		if not _keys[i].r.has_point(at):
			continue
		var d: Variant = _keys[i].do
		if d is String:
			do(d)
		elif d is Array:
			Sfx.ui("tap")
			if d[0] == "told":
				if told.has(d[1]):
					told.erase(d[1])
				else:
					told[d[1]] = true
			else:
				var s: Array = (game.pack if d[0] == "give" else who.stock).slots[d[1]]
				var on := give if d[0] == "give" else want
				var n: int = on.get(d[1], 0)
				# One lot more; from all of it back to nothing.
				on[d[1]] = 0 if n >= s[1] else mini(n + int(LOT.get(s[0], 1)), s[1])
		return


func do(what: String) -> void:
	if what == "close":
		Sfx.ui("tap")
		queue_free()
	elif what == "swap":
		var no: String = game.market.swap(who, _picked(game.pack, give), _picked(who.stock, want), told.keys())
		if no != "":
			game.hud.toast(Tr.t(no))
			Sfx.ui("dry")
			return
		Sfx.ui("take")
		give.clear()
		want.clear()
		told.clear()

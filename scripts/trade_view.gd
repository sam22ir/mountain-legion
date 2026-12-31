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
	var called: String = who.man.called if is_instance_valid(who.man) else ""
	_sheet_top(called)
	var wide := ACROSS * CELL + (ACROSS - 1) * GAP
	var x0 := _side
	var x1 := size.x - _side - wide
	var y0 := 156.0
	_word(Vector2(x0, 130), Tr.t("trade_give"), 21, Look.ASH, "strong")
	_word(Vector2(x1, 130), Tr.t("trade_want") % called, 21, Look.ASH, "strong")
	var mine := _cells(Vector2(x0, y0), game.pack.room)
	for i in mine.size():
		_ware(mine[i], game.pack.slots[i] if i < game.pack.slots.size() else [], ["give", i], int(give.get(i, 0)))
	var his := _cells(Vector2(x1, y0), maxi(10, ceili(who.stock.slots.size() / float(ACROSS)) * ACROSS))
	for i in his.size():
		_ware(his[i], who.stock.slots[i] if i < who.stock.slots.size() else [], ["want", i], int(want.get(i, 0)))
	# What he has seen.
	var y := his[-1].end.y + 24.0
	var news := game.market.news()
	if news.size():
		_word(Vector2(x1, y), Tr.t("trade_news"), 19, Look.ASH, "strong")
		y += 20.0
	for n: String in news:
		var r := Rect2(x1, y, wide, 50)
		var on := told.has(n)
		draw_rect(_r(r), Look.BONE if on else Color(Look.RAISED, 0.9))
		Look.frame(self, _r(r))
		_word(r.position + Vector2(16, 25), Tr.t("news_" + n), 18, Look.CARBON if on else Look.BONE, "strong", -1, wide - 70.0)
		_word(Vector2(r.end.x - 16, r.position.y + 25), str(Market.NEWS[n]), 21, Look.CARBON if on else Look.ASH, "num", 1)
		_keys.append({"r": _r(r), "do": ["told", n]})
		y += 56.0
	# The scales, between them.
	var m := Rect2(x0 + wide + 36.0, 156.0, x1 - x0 - wide - 72.0, 0.0)
	var o := offered()
	var a := asked()
	var ready := a > 0 and o >= a
	var c := m.position.x + m.size.x * 0.5
	if a == 0 and o == 0:
		var l := Tr.t("trade_how").split(". ", false)
		for i in l.size():
			Look.say(self, _p(Vector2(c, 330.0 + i * 30.0)), l[i] if l[i].ends_with(".") else l[i] + ".", 19, Look.ASH, 0, "body", m.size.x)
	else:
		for q: Array in [[Tr.t("trade_you"), o, 0.25], [Tr.t("trade_he"), a, 0.75]]:
			var at := Vector2(m.position.x + m.size.x * float(q[2]), 0)
			_word(at + Vector2(0, 250), q[0], 19, Look.ASH, "strong", 0, m.size.x * 0.48)
			_word(at + Vector2(0, 304), str(q[1]), 64, Look.FRIEND if ready and q[2] < 0.5 else Look.BONE, "num", 0)
		_level(Rect2(m.position.x, 356.0, m.size.x, 8.0), o / maxf(a, 1.0) if a > 0 else 0.0, Look.FRIEND if ready else Look.BONE)
		_word(Vector2(c, 392.0), Tr.t("trade_ok" if ready else ("trade_low" if a > 0 else "trade_pick")), 19, Look.FRIEND if ready else Look.ASH, "body", 0, m.size.x)
		_key(Rect2(m.position.x, 424.0, m.size.x, 58.0), Tr.t("trade_do"), "swap" if ready else "", ready, "", not ready)


## A thing with its number, how many of it are on the scales, and what one of them is worth.
func _ware(r: Rect2, what: Array, id: Array, n: int) -> void:
	_chosen = id if n > 0 else []
	_place(r, what, id)
	_chosen = []
	if what.is_empty():
		return
	r = _r(r)
	var lot: int = mini(LOT.get(what[0], 1), what[1])
	var each := Market.worth([[what[0], lot]], 1.0 if id[0] == "give" else Market.GAIN)
	Look.say(self, r.position + Vector2(7, 13), str(floori(each) if id[0] == "give" else ceili(each - 0.001)), 16, Look.CARBON if n > 0 else Look.ASH, -1, "num")
	if n > 0:
		var t := Rect2(r.end.x - 30.0, r.position.y, 30.0, 25.0)
		draw_rect(t, Look.CARBON)
		Look.say(self, t.get_center(), str(n), 17, Look.BONE, 0, "num")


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
	if what == "":
		Sfx.ui("dry")
	elif what == "close":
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

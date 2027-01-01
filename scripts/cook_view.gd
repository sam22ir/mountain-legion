class_name CookView
extends BagView
## Over the fire: what can be made of what he has, and what each dish does.

const ROW := 128.0


func _process(delta: float) -> void:
	super(delta)
	if is_queued_for_deletion():
		return
	if game.kitchen.fire() == Vector3.INF or game.fought():
		queue_free()


func _draw() -> void:
	_keys.clear()
	_sheet_top(Tr.t("cook"))
	var k := game.kitchen
	var wide := minf(size.x - _side * 2.0, 1180.0)
	var x := _side
	var y := 124.0
	for i in Kitchen.DISHES.size():
		var d: Array = Kitchen.DISHES[i]
		var r := Rect2(x, y, wide, ROW - 12.0)
		draw_rect(_r(r), Color(Look.RAISED, 0.92))
		var pic: Texture2D = _pics.get(d[0])
		if pic:
			var s := Vector2(pic.get_width(), pic.get_height())
			s *= minf(126.0 / s.x, 98.0 / s.y)
			draw_texture_rect(pic, Rect2(_p(Vector2(r.position.x + 82, r.get_center().y)) - s * 0.5, s), false)
		var tx := r.position.x + 168.0
		_word(Vector2(tx, r.position.y + 30), Items.label(d[0]), 26, Look.BONE, "head")
		_word(Vector2(tx, r.position.y + 62), Tr.t("meal_" + str(Kitchen.DOES[d[0]][0])), 18, Look.FRIEND, "body", -1, wide * 0.44)
		_word(Vector2(tx, r.position.y + 88), "%s +%d" % [Tr.t("n_food"), int(Items.of(d[0], "food"))], 18, Look.ASH)
		var can := k.enough(d[1])
		_cost(Vector2(r.end.x - 170, r.get_center().y), d[1])
		_key(Rect2(r.end.x - 150, r.get_center().y - 28, 132, 56), Tr.t("do_cook"), "cook:%d" % i if can and not k.busy else "poor", can and i == _first(), "", not can or k.busy)
		y += ROW
	# What he still has from the last meals.
	y += 20.0
	var any := false
	for w: String in ["mend", "full", "warm"]:
		if k.has(w):
			if not any:
				_word(Vector2(x, y), Tr.t("meal_now"), 20, Look.ASH, "strong")
				y += 34.0
				any = true
			Look.icon(self, Kitchen.ICON[w], _p(Vector2(x + 12, y)), 22.0, Look.FRIEND)
			_word(Vector2(x + 36, y), "%s  %s" % [Tr.t("meal_" + w), Tr.t("hours_left") % ceili(k.hours(w))], 19, Look.BONE)
			y += 32.0
	if not any:
		_word(Vector2(x, y), Tr.t("cook_how"), 18, Look.ASH, "body", -1, wide)


func _first() -> int:
	for i in Kitchen.DISHES.size():
		if game.kitchen.enough(Kitchen.DISHES[i][1]):
			return i
	return -1


func _cost(at: Vector2, cost: Dictionary) -> void:
	var x := at.x
	var list := cost.keys()
	list.reverse()
	for w: String in list:
		var got := game.kitchen.have(w)
		var text := "%d/%d" % [mini(got, 99), cost[w]]
		_word(Vector2(x, at.y), text, 20, Look.FRIEND if got >= int(cost[w]) else Look.SIGNAL.lightened(0.25), "num", 1)
		x -= Look.wide(text, 20, "num") + 8.0
		var show_ := w if w != "any" else ("fish_raw" if game.kitchen.have("fish_raw") > game.kitchen.have("meat_raw") else "meat_raw")
		var pic: Texture2D = _pics.get(show_)
		if pic:
			var s := Vector2(pic.get_width(), pic.get_height()) * 42.0 / maxf(pic.get_height(), pic.get_width() * 0.8)
			draw_texture_rect(pic, _r(Rect2(Vector2(x - s.x, at.y - s.y * 0.5), s)), false)
			x -= s.x + 18.0


func tap(at: Vector2) -> void:
	for i in range(_keys.size() - 1, -1, -1):
		if _keys[i].r.has_point(at):
			do(_keys[i].do)
			return


func do(what: String) -> void:
	match what.get_slice(":", 0):
		"close":
			Sfx.ui("tap")
			queue_free()
		"poor":
			Sfx.ui("dry")
			game.hud.toast(Tr.t("c_poor"))
		"cook":
			# He sees himself do it; afterwards the window can be opened again.
			queue_free()
			game.kitchen.cook(int(what.get_slice(":", 1)))

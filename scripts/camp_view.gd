class_name CampView
extends BagView
## The camp on the glass: what can be built on the left, on the right what the bench makes and who stands guard.

const ROW := 82.0


func _process(delta: float) -> void:
	super(delta)
	if is_queued_for_deletion():
		return
	if game.camp.is_empty() or game.camp.at.distance_to(game.hero.global_position) > 14.0 or game.fought():
		queue_free()


func _cost(at: Vector2, cost: Dictionary) -> void:
	var x := at.x
	for w: String in cost:
		var got := game.camping.have(w)
		var good: bool = got >= int(cost[w])
		var pic: Texture2D = _pics.get(w)
		if pic:
			var s := Vector2(pic.get_width(), pic.get_height()) * 28.0 / maxf(pic.get_height(), pic.get_width() * 0.8)
			draw_texture_rect(pic, Rect2(Vector2(x, at.y - 21.0), s), false)
			x += s.x + 5.0
		var text := "%d/%d" % [mini(got, 99), cost[w]]
		_word(Vector2(x, at.y), text, 17, Color(0.62, 0.86, 0.52) if good else Hud.BLOOD.lightened(0.25), true)
		x += _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 16.0


func _draw() -> void:
	_keys.clear()
	if game.camp.is_empty():
		return
	var k := 1.0 - pow(1.0 - _open_t, 3.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.03, 0.92 * k))
	var c := game.camping
	var wide := minf((size.x - 170.0) * 0.5, 640.0)
	var x0 := size.x * 0.5 - wide - 24.0
	var x1 := size.x * 0.5 + 24.0
	_word(Vector2(x0, 50), Tr.t("camp_up"), 28, Hud.PAPER, true)
	var y := 72.0
	for b: String in Camp.ORDER:
		var r := Rect2(x0, y, wide, ROW - 8.0)
		var done := c.built(b)
		draw_rect(r, Color(1, 1, 1, 0.035 if done else 0.075))
		_word(r.position + Vector2(16, 27), Tr.t("c_" + b), 20, Hud.SAND if done else Hud.PAPER, true)
		_word(r.position + Vector2(16, 51), Tr.t("c_%s_do" % b), 15, Color(Hud.PAPER, 0.68), false)
		if done:
			_word(Vector2(r.end.x - 20, r.position.y + 44), "✓", 26, Color(0.62, 0.86, 0.52), true, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			_cost(r.position + Vector2(wide - 300.0, 45), Camp.BUILDS[b].cost)
			var can := c.enough(Camp.BUILDS[b].cost)
			_key(Rect2(r.end.x - 116, r.position.y + 13, 104, 48), Tr.t("c_build"), "build:" + b if can else "poor", can)
		y += ROW
	# The bench.
	_word(Vector2(x1, 50), Tr.t("c_makes"), 24, Hud.SAND if c.built("bench") else Color(Hud.PAPER, 0.45), true)
	y = 72.0
	if c.built("bench"):
		for i in Camp.MAKES.size():
			var m: Array = Camp.MAKES[i]
			var r := Rect2(x1, y, wide, 54)
			draw_rect(r, Color(1, 1, 1, 0.075))
			_word(r.position + Vector2(16, 34), Items.label(m[0], m[1]), 19, Hud.PAPER, true)
			_cost(r.position + Vector2(wide - 300.0, 34), m[2])
			var can := c.enough(m[2])
			_key(Rect2(r.end.x - 116, r.position.y + 5, 104, 44), Tr.t("c_make"), "make:%d" % i if can else "poor", can)
			y += 60.0
	else:
		_word(Vector2(x1, y + 24), Tr.t("c_no_bench"), 17, Color(Hud.PAPER, 0.5), false)
		y += 52.0
	# The men.
	y = maxf(y + 20.0, 72.0 + ROW * 4.0 - 26.0)
	_word(Vector2(x1, y + 16), Tr.t("c_guards") % [c.guards().size(), Camp.MOST if c.built("post") else 0], 20, Hud.SAND if c.built("post") else Color(Hud.PAPER, 0.45), true)
	var who := ""
	for q: Dictionary in c.guards():
		who += ("" if who == "" else ", ") + str(q.called)
	var man := c.willing()
	if c.built("post") and man and c.guards().size() < Camp.MOST:
		_key(Rect2(x1 + wide - 250, y - 12, 250, 48), Tr.t("c_stay") % man.called, "guard", true)
	_word(Vector2(x1, y + 42), who if who != "" else Tr.t("c_guards_how"), 15, Color(Hud.PAPER, 0.68), false)
	# Below: the night, and leaving.
	var foot := size.y - 66.0
	if game.land.gloom > 0.35:
		_key(Rect2(size.x * 0.5 - 100, foot, 200, 52), Tr.t("do_sleep"), "sleep", true)
	_key(Rect2(x0, foot, 220, 52), Tr.t("do_pack"), "strike")
	_key(Rect2(size.x - 74, 18, 52, 52), "×", "close")


func tap(at: Vector2) -> void:
	for i in range(_keys.size() - 1, -1, -1):
		if _keys[i].r.has_point(at):
			do(_keys[i].do)
			return


func do(what: String) -> void:
	var c := game.camping
	match what.get_slice(":", 0):
		"close":
			Sfx.ui("tap")
			queue_free()
		"poor":
			Sfx.ui("dry")
			game.hud.toast(Tr.t("c_poor"))
		"build":
			if c.build(what.get_slice(":", 1)):
				Sfx.ui("take")
		"make":
			c.make(int(what.get_slice(":", 1)))
		"guard":
			c.post_man(c.willing())
		"sleep":
			queue_free()
			game._sleep()
		"strike":
			queue_free()
			game._strike_camp()

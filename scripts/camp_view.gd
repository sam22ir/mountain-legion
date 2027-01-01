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


## What it takes: green where there is enough. at: where the last number ends.
func _cost(at: Vector2, cost: Dictionary) -> void:
	var x := at.x
	var list := cost.keys()
	list.reverse()
	for w: String in list:
		var got := game.camping.have(w)
		var good: bool = got >= int(cost[w])
		var text := "%d/%d" % [mini(got, 99), cost[w]]
		_word(Vector2(x, at.y), text, 20, Look.FRIEND if good else Look.SIGNAL.lightened(0.25), "num", 1)
		x -= Look.wide(text, 20, "num") + 8.0
		var pic: Texture2D = _pics.get(w)
		if pic:
			var s := Vector2(pic.get_width(), pic.get_height()) * 34.0 / maxf(pic.get_height(), pic.get_width() * 0.8)
			draw_texture_rect(pic, _r(Rect2(Vector2(x - s.x, at.y - s.y * 0.5), s)), false)
			x -= s.x + 18.0


func _draw() -> void:
	_keys.clear()
	if game.camp.is_empty():
		return
	_sheet_top(Tr.t("camp_up"))
	var c := game.camping
	var wide := (size.x - _side * 2.0 - 48.0) * 0.5
	var x0 := _side
	var x1 := x0 + wide + 48.0
	_word(Vector2(x0, 128), Tr.t("c_builds"), 21, Look.ASH, "strong")
	var y := 150.0
	for b: String in Camp.ORDER:
		var r := Rect2(x0, y, wide, ROW - 8.0)
		var done := c.built(b)
		draw_rect(_r(r), Color(Look.RAISED, 0.35 if done else 0.92))
		_word(r.position + Vector2(18, 24), Tr.t("c_" + b), 22, Look.ASH if done else Look.BONE, "strong")
		_word(r.position + Vector2(18, 51), Tr.t("c_%s_do" % b), 17, Look.ASH, "body", -1, wide - 366.0 if not done else wide - 90.0)
		if done:
			Look.icon(self, "check", _p(Vector2(r.end.x - 34, r.get_center().y)), 26.0, Look.FRIEND)
		else:
			var can := c.enough(Camp.BUILDS[b].cost)
			_cost(Vector2(r.end.x - 138, r.get_center().y), Camp.BUILDS[b].cost)
			_key(Rect2(r.end.x - 122, r.position.y + 11, 110, 52), Tr.t("c_build"), "build:" + b if can else "poor", false, "", not can)
		y += ROW
	# The bench.
	_word(Vector2(x1, 128), Tr.t("c_makes"), 21, Look.ASH, "strong")
	y = 150.0
	if c.built("bench"):
		for i in Camp.MAKES.size():
			var m: Array = Camp.MAKES[i]
			var r := Rect2(x1, y, wide, 46)
			draw_rect(_r(r), Color(Look.RAISED, 0.92))
			_word(r.position + Vector2(18, 23), Items.label(m[0], m[1]), 20, Look.BONE, "strong", -1, wide * 0.46)
			var can := c.enough(m[2])
			_cost(Vector2(r.end.x - 138, r.get_center().y), m[2])
			_key(Rect2(r.end.x - 122, r.position.y + 3, 116, 40), Tr.t("c_make"), "make:%d" % i if can else "poor", false, "", not can)
			y += 50.0
		# The gun in his hands can be made better.
		var gun := game.hero.gun
		if gun != "":
			var n := game.tuned(gun)
			var r := Rect2(x1, y, wide, 58)
			draw_rect(_r(r), Color(Look.RAISED, 0.92))
			_word(r.position + Vector2(18, 20), Items.label(gun), 21, Look.BONE, "strong", -1, wide * 0.40)
			_word(r.position + Vector2(18, 43), Tr.t("tune_%d" % n), 16, Look.ASH, "body", -1, wide * 0.46)
			if n < Camp.TUNE.size():
				var can := c.enough(Camp.TUNE[n])
				_cost(Vector2(r.end.x - 138, r.get_center().y), Camp.TUNE[n])
				_key(Rect2(r.end.x - 122, r.position.y + 6, 110, 46), Tr.t("c_tune"), "tune" if can else "poor", false, "", not can)
			else:
				Look.icon(self, "check", _p(Vector2(r.end.x - 34, r.get_center().y)), 24.0, Look.FRIEND)
			y += 64.0
	else:
		_word(Vector2(x1, y + 14), Tr.t("c_no_bench"), 18, Look.ASH)
		y += 50.0
	# The men.
	y += 28.0
	_word(Vector2(x1, y), Tr.t("c_guards") % [c.guards().size(), Camp.MOST if c.built("post") else 0], 21, Look.BONE if c.built("post") else Look.ASH, "strong")
	var names := ""
	for q: Dictionary in c.guards():
		names += ("" if names == "" else ", ") + str(q.called)
	_word(Vector2(x1, y + 28), names if names != "" else Tr.t("c_guards_how"), 17, Look.ASH, "body", -1, wide - (270.0 if c.built("post") else 0.0))
	var man := c.willing()
	if c.built("post") and man and c.guards().size() < Camp.MOST:
		_key(Rect2(x1 + wide - 250, y - 12, 250, 52), Tr.t("c_stay") % man.called, "guard")
	# Below: the night, and leaving.
	var foot := size.y - 82.0
	_key(Rect2(x0, foot, 220, 52), Tr.t("do_pack"), "strike")
	_key(Rect2(x0 + 234, foot, 220, 52), Tr.t("do_cook"), "cook", game.kitchen.raw(), "cook")
	if game.land.gloom > 0.35:
		_key(Rect2(x1 + wide - 250, foot, 250, 52), Tr.t("do_sleep"), "sleep", true, "sleep")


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
		"tune":
			c.tune()
		"make":
			c.make(int(what.get_slice(":", 1)))
		"guard":
			c.post_man(c.willing())
		"cook":
			queue_free()
			game.glass.open_cook.call_deferred()
		"sleep":
			queue_free()
			game._sleep()
		"strike":
			queue_free()
			game._strike_camp()

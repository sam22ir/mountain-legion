class_name LandHud
extends Hud
## The glass of the open land: hunger, thirst and warmth, the pack, the ready phrases, the other people and what they say.

var land: Land:
	get:
		return game as Land
var view: BagView
var _wheel := false
var _wheel_t := 0.0
var _chips: Array[Dictionary] = []
var _title := ""
var _title_low := ""
var _title_t := 0.0
var _where := ""
var _where_low := ""
var _where_t := 0.0
var _dark := 0.0
var _bag_t := -9.0
var _dark_to := 0.0


func open_bag() -> void:
	if view and is_instance_valid(view):
		view.queue_free()
		view = null
		return
	_wheel = false
	_let_go()
	view = BagView.new()
	view.game = land
	add_child(view)
	Sfx.ui("zip")


func open_trade(who: Dictionary) -> void:
	if who.is_empty() or bag_open():
		return
	_wheel = false
	_let_go()
	var t := TradeView.new()
	t.game = land
	t.who = who
	view = t
	add_child(view)
	Sfx.ui("zip")


func open_camp() -> void:
	if land.camp.is_empty() or bag_open():
		return
	_wheel = false
	_let_go()
	view = CampView.new()
	view.game = land
	add_child(view)
	Sfx.ui("zip")


func bag_open() -> bool:
	return view != null and is_instance_valid(view) and not view.is_queued_for_deletion()


func _let_go() -> void:
	_left = -1
	_right = -1
	_fire = -1
	_gren = -1
	_due = 0.0
	_aim_keep = 0.0


## Something big has happened: across the middle of the glass.
func banner(text: String, low: String) -> void:
	_title = text
	_title_low = low
	_title_t = 5.5


func place_name(text: String, low: String) -> void:
	_where = text
	_where_low = low
	_where_t = 4.5


## The eyes close (1) and open (0).
func blink(to: float) -> void:
	_dark_to = to


func _buttons() -> Dictionary:
	var b := super()
	var own := Layout.all(_safe)
	b["bag"] = own.bag
	b["phrase"] = own.phrase
	if land and land.riding:
		for n: String in ["fire", "fire_l", "low", "roll", "load", "grenade", "stone", "swap"]:
			b.erase(n)
	return b


func _shown_button(n: String) -> bool:
	if n == "bag" or n == "phrase":
		return true
	return super(n)


func _do(n: String) -> void:
	if n == "bag":
		_press[n] = 1.0
		open_bag()
		return
	if n == "phrase":
		_press[n] = 1.0
		_wheel = not _wheel
		_wheel_t = 0.0
		Sfx.ui("tap")
		return
	super(n)


func _input(event: InputEvent) -> void:
	if game == null or game.hero == null or not is_visible_in_tree() or get_tree().paused:
		return
	if bag_open():
		_bag_t = _time
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_TAB, KEY_I, KEY_ESCAPE, KEY_B]:
			view.do("close")
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and event.pressed and _time - _bag_t < 0.25:
		# The same finger that closed the pack: it must not press what lay beneath.
		return
	if _wheel:
		var at := Vector2.INF
		if event is InputEventScreenTouch and event.pressed:
			at = event.position
		elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
			at = event.position
		if at != Vector2.INF:
			for c in _chips:
				if c.r.has_point(at):
					_say(c.key)
					return
			if _hit(at) == "phrase":
				_do("phrase")
				return
			# Walking goes on while he picks his words.
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k in [KEY_B, KEY_I, KEY_TAB]:
			touch = false
			_do("bag")
			return
		if k == KEY_Y:
			touch = false
			_do("phrase")
			return
		if _wheel and k >= KEY_0 and k <= KEY_9:
			_say(Land.PHRASES[(k - KEY_1 + 10) % 10])
			return
	super(event)


func _say(key: String) -> void:
	_wheel = false
	if game.hero.alive and not game.talking:
		land.say_phrase(game.hero, key)


func _controls(delta: float) -> void:
	if bag_open():
		game.hero.stick = Vector2.ZERO
		game.hero.aim_stick = Vector2.ZERO
		game.hero.trigger = false
		game.hero.mouse_point = Vector3.INF
		return
	super(delta)


func _process(delta: float) -> void:
	super(delta)
	_title_t = maxf(_title_t - delta, 0.0)
	_where_t = maxf(_where_t - delta, 0.0)
	_wheel_t += delta
	_dark = move_toward(_dark, _dark_to, delta * 1.6)


func _draw() -> void:
	super()
	if land == null or land.hero == null or not is_instance_valid(game) or size.y < 300.0:
		return
	_on = self
	if game.hero.alive and not bag_open():
		_needs()
		_people_marks()
		if land.riding:
			_dial()
		if _wheel:
			_draw_wheel()
	_big_words()
	if _dark > 0.01:
		_on.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _dark))


## Three small rings beside the health: they fill from below and turn red when it is time.
func _needs() -> void:
	var mid := Vector2(size.x * 0.5, _safe.end.y)
	var list := [["food", land.food], ["drink", land.water], ["cold", land.warm]]
	for i in 3:
		var v: float = list[i][1]
		var at := Vector2(mid.x - 139.0 - i * 40.0, mid.y - 9.0)
		var bad := v < 26.0
		var c := BLOOD.lightened(0.12) if bad else (SAND if v < 50.0 else PAPER)
		var beat := 0.75 + 0.25 * sin(_time * 6.0) if bad else 1.0
		_on.draw_circle(at, 16.0, Color(GLASS, 0.62), true, -1.0, true)
		_on.draw_arc(at, 15.0, PI * 0.5, PI * 0.5 + TAU * v / 100.0, 36, Color(c, 0.95 * beat), 2.4, true)
		_icon(list[i][0], at, 17.0, Color(c, 0.95 * beat))
	if game.bleeding:
		var at := Vector2(mid.x + 139.0 + (40.0 if game.light_sign() >= 0 else 0.0), mid.y - 9.0)
		var beat := 0.6 + 0.4 * sin(_time * 8.0)
		_on.draw_circle(at, 17.0, Color(BLOOD, 0.35 + 0.35 * beat), true, -1.0, true)
		_icon("bleed", at, 19.0)
	# The hour, under the small map.
	var h := int(fposmod(land.clock, 24.0))
	var m := int(fposmod(land.clock, 1.0) * 6.0) * 10
	var small: Array = Layout.all(_safe).mini
	if Quality.mini:
		_text(small[0] + Vector2(0, small[1] + 19.0), "%02d:%02d" % [h, m], 17, Color(PAPER, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(Vector2(_safe.end.x - 4.0, _safe.position.y + 78.0), "%02d:%02d" % [h, m], 17, Color(PAPER, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)


func _people_marks() -> void:
	var room := _safe.grow(-30.0)
	for p in game.people:
		if not p.alive or not p.figure.visible:
			continue
		if p is Trader and game.in_view(p.chest(), 0.97):
			var at := _to_screen(p.global_position + Vector3(0, p.tall() + 0.55, 0))
			_text(at, p.called, 17, SAND, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
			if p.words_t > 0.0:
				_bubble(at + Vector2(0, -24), p.words, minf(p.words_t * 2.0, 1.0), SAND)
		if p.has_meta("called") and game.in_view(p.chest(), 0.97):
			_text(_to_screen(p.global_position + Vector3(0, p.tall() + 0.55, 0)), str(p.get_meta("called")), 17, Color(0.62, 0.88, 0.50), HORIZONTAL_ALIGNMENT_CENTER, -1, true)
		if p is Stranger:
			var s: Stranger = p
			var at := _to_screen(s.global_position + Vector3(0, s.tall() + 0.55, 0))
			var c: Color = {"ally": Color(0.62, 0.88, 0.50), "foe": BLOOD.lightened(0.2), "beaten": Color(0.8, 0.8, 0.8)}.get(s.bond, SAND)
			if not game.in_view(s.chest(), 0.97):
				if s.bond == "foe" and s.foe == game.hero and s.lost < 6.0 or s.bond == "ally":
					var o := s.global_position - game.hero.global_position
					var dir := Vector2(o.x, o.z * 0.81).normalized()
					var e := (size * 0.5 + dir * 900.0).clamp(room.position + Vector2(110, 70), room.end - Vector2(170, 120))
					var n := dir.orthogonal()
					_on.draw_colored_polygon([e + dir * 18.0, e - dir * 10.0 + n * 14.0, e - dir * 4.0, e - dir * 10.0 - n * 14.0], c)
				continue
			if s.bond != "new" or s.met:
				_text(at, s.called, 17, c, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
			else:
				_text(at, "?", 20, SAND, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
			if s.words_t > 0.0:
				_bubble(at + Vector2(0, -24), s.words, minf(s.words_t * 2.0, 1.0), c)
	if land.words_t > 0.0:
		_bubble(_to_screen(game.hero.global_position + Vector3(0, 2.3, 0)), land.words, minf(land.words_t * 2.0, 1.0), PAPER)


func _bubble(at: Vector2, text: String, a: float, c: Color) -> void:
	var w := _medium.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	at.x = clampf(at.x, _safe.position.x + w * 0.5 + 16.0, _safe.end.x - w * 0.5 - 16.0)
	at.y = maxf(at.y, 96.0)
	_bar(Rect2(at.x - w * 0.5 - 14.0, at.y - 23.0, w + 28.0, 33.0), Color(GLASS, 0.80 * a), 11.0)
	_on.draw_colored_polygon([at + Vector2(-7, 9), at + Vector2(7, 9), at + Vector2(0, 17)], Color(GLASS, 0.80 * a))
	_on.draw_string(_medium, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(c.lerp(PAPER, 0.5), a))


func _mini_more(at: Vector2, r: float, k: float) -> void:
	for z: String in land._flags:
		var c: Color = {"free": Color(0.35, 0.62, 0.30), "other": Color(0.55, 0.32, 0.60)}.get(land.states[z].own, BLOOD)
		var p := _mini_spot(land._flags[z], at, k)
		if p.distance_to(at) < r - 5.0:
			_on.draw_rect(Rect2(p - Vector2(1, 9), Vector2(2, 11)), INK)
			_on.draw_rect(Rect2(p + Vector2(1, -9), Vector2(8, 5)), c)
	if land.camp.size():
		var p := at + (_mini_spot(land.camp.at, at, k) - at).limit_length(r - 7.0)
		_on.draw_colored_polygon([p + Vector2(-6, 4), p + Vector2(0, -7), p + Vector2(6, 4)], INK)
		_on.draw_colored_polygon([p + Vector2(-3.5, 2.6), p + Vector2(0, -4), p + Vector2(3.5, 2.6)], SAND)
	for t: String in Front.TARGETS:
		if land.front.works(t):
			var p := _mini_spot(land.front.at(t), at, k)
			if p.distance_to(at) < r - 6.0:
				_gem(p, 5.5, INK)
				_gem(p, 3.6, BLOOD.lightened(0.2))
	for q in land.rides:
		var p := _mini_spot(q.global_position, at, k)
		if q != land.riding and p.distance_to(at) < r - 5.0 and (land._parked[q.id].has("seen") or game.in_view(q.global_position + Vector3.UP)):
			_on.draw_rect(Rect2(p - Vector2(3.5, 2.5), Vector2(7, 5)), INK)
	if land.stash.size():
		_gem(at + (_mini_spot(land.stash.at, at, k) - at).limit_length(r - 7.0), 5.0, SAND)
	for q in land.market.all:
		var p := _mini_spot(land.market.place(q), at, k)
		if q.known and p.distance_to(at) < r - 5.0:
			_on.draw_circle(p, 5.0, INK, true, -1.0, true)
			_on.draw_circle(p, 3.4, SAND, true, -1.0, true)
	if land.convoy.active() and (land.convoy.known or land.convoy.truck != null and game.in_view(land.convoy.here())):
		var p := at + (_mini_spot(land.convoy.here(), at, k) - at).limit_length(r - 7.0)
		_on.draw_rect(Rect2(p - Vector2(6, 4), Vector2(12, 8)), INK)
		_on.draw_rect(Rect2(p - Vector2(4.5, 2.5), Vector2(9, 5)), BLOOD.lightened(0.15))
	for q in land.piles:
		if q.mine:
			var p := at + (_mini_spot(q.at, at, k) - at).limit_length(r - 7.0)
			for d: Vector2 in [Vector2(4, 4), Vector2(4, -4)]:
				_on.draw_line(p - d, p + d, BLOOD, 2.6, true)


func _mini_far() -> float:
	return 120.0 if land.riding else 80.0


## Speed and fuel.
func _dial() -> void:
	var r := land.riding
	var at := Vector2(size.x * 0.5, _safe.end.y - 34.0)
	_text(at, "%d" % roundi(absf(r.speed) * 4.2), 34, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, -1, true)
	_text(at + Vector2(6, 0), "km/h", 16, Color(PAPER, 0.7))
	var tank: float = Ride.KINDS[r.kind].tank
	if tank > 0.0:
		var k := r.fuel / tank
		var c := BLOOD.lightened(0.15) if k < 0.15 else SAND
		_icon("fuel", at + Vector2(66, -10), 20.0, c)
		_bar(Rect2(at.x + 82.0, at.y - 13.0, 70.0, 6.0), Color(1, 1, 1, 0.18))
		_bar(Rect2(at.x + 82.0, at.y - 13.0, maxf(70.0 * k, 4.0), 6.0), c)


## The ready phrases, two rows of five over the lower half.
func _draw_wheel() -> void:
	_chips.clear()
	var k := 1.0 - pow(1.0 - clampf(_wheel_t * 5.0, 0.0, 1.0), 3.0)
	var w := minf(300.0, (size.x - 460.0) * 0.5)
	var x := size.x * 0.5 - w - 5.0
	var y := 118.0
	for i in Land.PHRASES.size():
		var key: String = Land.PHRASES[i]
		var r := Rect2(x + (i % 2) * (w + 10.0), y + (i / 2) * 52.0 + (1.0 - k) * 14.0, w, 46.0)
		_bar(r, Color(GLASS, 0.82 * k), 13.0)
		_on.draw_rect(Rect2(r.position + Vector2(0, 9), Vector2(3, 28)), Color(SAND if i < 2 else (BLOOD.lightened(0.1) if i < 4 else PAPER), 0.9 * k))
		_text(r.get_center() + Vector2(0, 7), Tr.t(key), 20, Color(PAPER, k), HORIZONTAL_ALIGNMENT_CENTER, -1, true)
		_chips.append({"r": r, "key": key})


func _big_words() -> void:
	if _title_t > 0.0:
		var a := clampf(_title_t * 1.5, 0.0, 1.0) * clampf((5.5 - _title_t) * 3.0, 0.0, 1.0)
		var y := size.y * 0.30
		var w := maxf(_bold.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x, _medium.get_string_size(_title_low, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x) + 90.0
		_bar(Rect2(size.x * 0.5 - w * 0.5, y - 46.0, w, 100.0 if _title_low != "" else 66.0), Color(GLASS, 0.66 * a), 16.0)
		_text(Vector2(size.x * 0.5, y), _title, 38, Color(PAPER, a), HORIZONTAL_ALIGNMENT_CENTER, -1, true)
		if _title_low != "":
			_text(Vector2(size.x * 0.5, y + 34.0), _title_low, 21, Color(SAND, a), HORIZONTAL_ALIGNMENT_CENTER)
	elif _where_t > 0.0:
		var a := clampf(_where_t * 1.5, 0.0, 1.0) * clampf((4.5 - _where_t) * 2.0, 0.0, 1.0)
		_text(Vector2(size.x * 0.5, size.y * 0.27), _where, 36, Color(PAPER, a), HORIZONTAL_ALIGNMENT_CENTER, -1, true)
		_text(Vector2(size.x * 0.5, size.y * 0.27 + 30.0), _where_low, 19, Color(SAND, a), HORIZONTAL_ALIGNMENT_CENTER)

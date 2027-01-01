class_name LandHud
extends Hud
## The glass of the open land: hunger, thirst and warmth, the pack, the ready phrases, the other people and what they say.

var land: Land:
	get:
		return game as Land
var view: BagView
var _wheel := false
## The map is in his hands while the land goes on.
var reading := false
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
var _glass: ColorRect
var _glass_k := 0.0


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


func open_cook() -> void:
	if bag_open() or land.kitchen.fire() == Vector3.INF and not _by_camp():
		return
	_wheel = false
	_let_go()
	view = CookView.new()
	view.game = land
	add_child(view)
	Sfx.ui("zip")


func _by_camp() -> bool:
	return land.camp.size() > 0 and land.camp.at.distance_to(land.hero.global_position) < 6.0


var _fish: FishView
func fish(on: bool) -> void:
	_wheel = false
	_let_go()
	if is_instance_valid(_fish):
		_fish.queue_free()
		_fish = null
	_bag_t = _time
	if on:
		_fish = FishView.new()
		_fish.game = land
		add_child(_fish)


func fish_say(key: String) -> void:
	if is_instance_valid(_fish):
		_fish.say(key)


func fishing() -> bool:
	return is_instance_valid(_fish)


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


## The same while bullets fly: one line at the top, so that nothing lies over the fight.
func call_out(text: String, low: String) -> void:
	if land.fought() or land.pressed():
		toast("%s  %s" % [text if text.ends_with("!") else text + ".", low])
	else:
		banner(text, low)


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
	if land and land.scout.on:
		# Both hands are on the glass.
		return {"pause": b.pause, "glass": own.glass if touch else [Vector2(size.x * 0.5, _safe.end.y - 60.0), 34.0, 1.0]}
	if land and land.scout.may():
		b["glass"] = own.glass if touch else [Vector2(_safe.position.x + 60.0, _safe.end.y - 170.0), 30.0, 1.0]
	if land and land.riding:
		for n: String in ["aim", "fire", "fire_l", "low", "roll", "load", "grenade", "stone", "swap"]:
			b.erase(n)
	return b


func _shown_button(n: String) -> bool:
	if n in ["bag", "phrase", "glass"]:
		return true
	return super(n)


func _do(n: String) -> void:
	if n == "bag":
		_press[n] = 1.0
		open_bag()
		return
	if n == "glass":
		_press[n] = 1.0
		_let_go()
		land.scout.toggle()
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
	if fishing():
		if _fish.hear(event):
			get_viewport().set_input_as_handled()
		return
	if land.search.opened():
		var v := land.search.view
		if event is InputEventScreenTouch and event.pressed and v.has(event.position):
			v.press(event.position)
			return
		if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and v.has(event.position):
			v.press(event.position)
			return
		if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION and v.has(event.position):
			return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_E, KEY_ESCAPE]:
			v.do("all" if event.physical_keycode == KEY_E else "close")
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
		if k == KEY_N and (land.scout.on or land.scout.may()):
			touch = false
			_do("glass")
			return
		if k == KEY_Y:
			touch = false
			_do("phrase")
			return
		if _wheel and k >= KEY_0 and k <= KEY_9:
			_say(Land.PHRASES[(k - KEY_1 + 10) % 10])
			return
	super(event)


func hands_full() -> bool:
	return super() or bag_open() or reading or fishing() or _wheel or land.search.opened()


func _busy_top() -> bool:
	return _wheel or _title_t > 0.0 or game.search.opened()


## Beside the window of what he is looking through, not under it.
func _toast_x(w: float) -> float:
	if not game.search.opened() or game.search.view.rect.size.x <= 0.0:
		return super(w)
	var r: Rect2 = game.search.view.rect
	return r.end.x + 14.0 + w * 0.5 if Tr.rtl() else r.position.x - 14.0 - w * 0.5


func _say(key: String) -> void:
	_wheel = false
	if key in Men.ORDERS:
		if game.hero.alive and not game.talking:
			land.men.order(key)
		return
	if game.hero.alive and not game.talking:
		land.say_phrase(game.hero, key)


func _controls(delta: float) -> void:
	if bag_open() or reading or fishing():
		game.hero.stick = Vector2.ZERO
		game.hero.aim_stick = Vector2.ZERO
		game.hero.trigger = false
		game.hero.mouse_point = Vector3.INF
		return
	super(delta)
	var h := game.hero
	h.look_stick = Vector2.ZERO
	if land.scout.on:
		if touch:
			var d := (_right_now - _right_at) / RING if _right >= 0 else Vector2.ZERO
			h.look_stick = d.limit_length(1.0)
		elif h.mouse_point != Vector3.INF:
			var to := h.mouse_point - land.scout.at
			h.look_stick = Vector2(to.x, to.z).limit_length(8.0) / 8.0
			h.trigger = false
		_aim_keep = 0.0
		h.aim_stick = Vector2.ZERO
		h.mouse_point = Vector3.INF


func _process(delta: float) -> void:
	super(delta)
	_glass_k = move_toward(_glass_k, 1.0 if land and land.scout.on else 0.0, delta * 4.0)
	if _glass_k > 0.0 or _glass and _glass.visible:
		_through_glass()
	for n: String in _parts:
		_parts[n].node.visible = not bag_open() and not fishing()
	_title_t = maxf(_title_t - delta, 0.0)
	_where_t = maxf(_where_t - delta, 0.0)
	_wheel_t += delta
	_dark = move_toward(_dark, _dark_to, delta * 1.6)


func _draw() -> void:
	super()
	if land == null or land.hero == null or not is_instance_valid(game) or size.y < 300.0:
		return
	_on = self
	if game.hero.alive and not bag_open() and not fishing():
		_marked()
		if land.scout.on:
			_glass_words()
		else:
			_needs()
			_men()
			_box_marks()
			_trap_marks()
			_fish_marks()
		_people_marks()
		if land.riding:
			_dial()
		if _wheel:
			_draw_wheel()
	_big_words()
	if _dark > 0.01:
		_on.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _dark))


## The dark round the two openings lies under everything else that is drawn.
func _through_glass() -> void:
	if _glass == null:
		_glass = ColorRect.new()
		_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glass.show_behind_parent = true
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/glass.gdshader")
		_glass.material = m
		add_child(_glass)
		move_child(_glass, 0)
	_glass.visible = _glass_k > 0.0
	_glass.position = Vector2.ZERO
	_glass.size = size
	_glass.material.set_shader_parameter("size", size)
	_glass.material.set_shader_parameter("open", _glass_k)


## How far he looks, how far he could, and how many he has found.
func _glass_words() -> void:
	var s := land.scout
	var c := size * 0.5
	for v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_on.draw_line(c + v * 10.0, c + v * 30.0, Color(Look.BONE, 0.55), 2.0, true)
	var d := Vector2(s.at.x - game.hero.global_position.x, s.at.z - game.hero.global_position.z).length()
	var r := Rect2(c.x - 90.0, _safe.end.y - 152.0, 180.0, 30.0)
	if not touch:
		r.position.y -= 10.0
	_plate(r, 0.7)
	_text(Vector2(r.position.x + 48.0, r.get_center().y + 6.0), "%d m" % roundi(d), 19, Look.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	Look.gauge(_on, Rect2(r.position + Vector2(92, 13), Vector2(74, 4)), inverse_lerp(Scout.NEAR, s.reach, d), Look.BONE)


## A small sign over whoever he has marked, seen through walls.
func _marked() -> void:
	var s := land.scout
	for k: int in s.marks:
		var p: Person = s.marks[k].who
		if not is_instance_valid(p) or not p.alive:
			continue
		var at := _to_screen(p.global_position + Vector3(0, p.tall() + 0.42, 0))
		if not game.in_view(p.chest(), 0.99):
			continue
		var a := clampf(s.marks[k].left / 6.0, 0.25, 1.0)
		var what: String = {"officer": "star", "grenadier": "grenade", "gunner": "load"}.get(p.kind if p is Soldier else "", "")
		if p is Soldier and (p.notice >= 0.06 or p.mood == Soldier.Mood.FIGHT or p.mood == Soldier.Mood.SEARCH):
			# His own sign stands there already.
			at.y -= 30.0
		_on.draw_colored_polygon([at + Vector2(-9, -8), at + Vector2(9, -8), at + Vector2(0, 5)], Color(INK, 0.8 * a))
		_on.draw_colored_polygon([at + Vector2(-6, -6), at + Vector2(6, -6), at + Vector2(0, 2.5)], Color(Look.SIGNAL.lightened(0.12), a))
		if what != "":
			_icon(what, at + Vector2(0, -20), 17.0, Color(Look.BONE, a))


## Where fish bite.
func _fish_marks() -> void:
	if land.fought():
		return
	for q in land.fishing.spots:
		var d: float = q.at.distance_to(game.hero.global_position)
		if d > 17.0 or d < Fishing.NEAR or not game.in_view(q.at, 0.97):
			continue
		var at := _to_screen(q.at + Vector3(0, 0.6, 0))
		_on.draw_circle(at, 14.0, Color(INK, 0.66), true, -1.0, true)
		_icon("fish", at, 20.0, PAPER)


## His own traps, so that he finds them again.
func _trap_marks() -> void:
	for q in land.traps.all:
		var d: float = q.at.distance_to(game.hero.global_position)
		if d > 26.0 or d < 1.6 or not game.in_view(q.at, 0.97):
			continue
		var at := _to_screen(q.at + Vector3(0, 0.75, 0))
		_on.draw_circle(at, 13.0, Color(INK, 0.62), true, -1.0, true)
		_icon("trap", at, 17.0, Look.FRIEND)


## Three small places beside the panel: hunger, thirst and cold, red when it is time.
func _needs() -> void:
	var p := _panel()
	var list := [["cold", land.warm], ["drink", land.water], ["food", land.food]]
	for i in 3:
		var v: float = list[i][1]
		var r := Rect2(p.position.x - 50.0 - i * 47.0, p.position.y, 44.0, p.size.y)
		var bad := v < 26.0
		var beat := 0.7 + 0.3 * sin(_time * 6.0) if bad else 1.0
		var c := Color(Look.SIGNAL.lightened(0.1), beat) if bad else Look.BONE
		# Green while a good meal still helps.
		if not bad and land.kitchen.has({"food": "full", "cold": "warm", "drink": ""}[list[i][0]]):
			c = Look.FRIEND
		_plate(r, DEEP)
		_icon(list[i][0], Vector2(r.get_center().x, r.position.y + 25.0), 23.0, c)
		Look.gauge(_on, Rect2(r.position.x + 7.0, r.end.y - 16.0, r.size.x - 14.0, 6.0), v / 100.0, c, 0, 0.0)
	if game.bleeding:
		var r := Rect2(p.position.x - 50.0 - 3 * 47.0, p.position.y, 44.0, p.size.y)
		var beat := 0.6 + 0.4 * sin(_time * 8.0)
		_plate(r, DEEP)
		_on.draw_rect(r, Color(Look.SIGNAL, 0.35 + 0.45 * beat))
		_icon("bleed", r.get_center(), 26.0)
	# The hour, under the small map.
	var h := int(fposmod(land.clock, 24.0))
	var m := int(fposmod(land.clock, 1.0) * 6.0) * 10
	var small: Array = Layout.all(_safe).mini
	var at: Vector2 = small[0] + Vector2(0, small[1] + 25.0) if Quality.mini else Vector2(_safe.end.x - 30.0, _safe.position.y + 72.0)
	_plate(Rect2(at - Vector2(31, 12), Vector2(62, 24)), 0.66)
	Look.say(_on, at, "%02d:%02d" % [h, m], 18, Look.BONE, 0, "num")


## Something here can still be opened: an empty diamond; a full one is a thing that lies in the open.
func _box_marks() -> void:
	for q: Array in land.boxes_near():
		if not game.in_view(q[0], 1.0):
			continue
		var p := _to_screen(q[0])
		if q[1]:
			_on.draw_circle(p, 12.5, Color(INK, 0.72))
			_icon("lock", p, 15.0, PAPER)
			continue
		var line := PackedVector2Array([p + Vector2(0, -8), p + Vector2(6, 0), p + Vector2(0, 8), p + Vector2(-6, 0), p + Vector2(0, -8)])
		_on.draw_polyline(line, Color(INK, 0.65), 5.0, true)
		_on.draw_polyline(line, PAPER, 1.9, true)


## What it has heard of him: the ring fills, and it is gone.
func _ears(b: Beast) -> void:
	if not game.in_view(b.chest(), 0.99) or b.mood == Beast.Mood.FLEE:
		return
	var at := _to_screen(b.global_position + Vector3(0, b.tall() + 0.45, 0))
	if b.mood == Beast.Mood.CHARGE:
		_alarm(at, 0.9)
		return
	if b.fear < 0.04:
		return
	_on.draw_circle(at, 12.0, Color(INK, 0.7), true, -1.0, true)
	_on.draw_arc(at, 9.5, -PI * 0.5, -PI * 0.5 + TAU * b.fear, 24, PAPER.lerp(Look.GOAL, b.fear), 3.2, true)


## His name, what is left of him, and the light in the marksman's glass.
func _officer(o: Officer) -> void:
	var at := _to_screen(o.global_position + Vector3(0, o.tall() + 1.05, 0))
	at.y = maxf(at.y, _safe.position.y + 16.0)
	_text(at, o.called, 19, Look.SIGNAL.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER, -1, true)
	var r := Rect2(at + Vector2(-34, 7), Vector2(68, 5))
	_on.draw_rect(r.grow(1.6), Color(INK, 0.72))
	_on.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(o.hp / o.max_hp, 0.0, 1.0), r.size.y)), Look.SIGNAL)
	if o.leaving:
		_icon("go", at + Vector2(0, -27), 24.0, Look.GOAL)
	if o.glint <= 0.0:
		return
	var e := _to_screen(o.figure.hold.muzzle_position())
	var k := o.glint
	var beam := (12.0 + 30.0 * k) * (0.8 + 0.2 * sin(_time * 40.0))
	for v: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		_on.draw_line(e - v * beam, e + v * beam, Color(1, 1, 1, 0.35 + 0.6 * k), 2.0 + 2.5 * k, true)
	_on.draw_circle(e, 3.0 + 5.0 * k, Color(1.0, 1.0, 0.92, 0.95), true, -1.0, true)
	# Whom he means, and how long there is.
	if o.foe == game.hero:
		var h := _to_screen(game.hero.chest())
		_on.draw_arc(h, lerpf(64.0, 20.0, k), 0, TAU, 40, Color(INK, 0.5 * k), 6.0, true)
		_on.draw_arc(h, lerpf(64.0, 20.0, k), 0, TAU, 40, Color(Look.SIGNAL.lightened(0.1), 0.35 + 0.6 * k), 3.0, true)


func _people_marks() -> void:
	var room := _safe.grow(-30.0)
	for p in game.people:
		if not p.alive or not p.figure.visible:
			continue
		if p is Trader and game.in_view(p.chest(), 0.97):
			var at := _to_screen(p.global_position + Vector3(0, p.tall() + 0.55, 0))
			_text(at, p.called, 18, PAPER, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
			if p.words_t > 0.0:
				_bubble(at + Vector2(0, -24), p.words, minf(p.words_t * 2.0, 1.0), PAPER)
		if p.has_meta("called") and game.in_view(p.chest(), 0.97):
			_text(_to_screen(p.global_position + Vector3(0, p.tall() + 0.55, 0)), str(p.get_meta("called")), 17, Look.FRIEND, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
		if p is Beast:
			_ears(p)
			continue
		if p is Officer and game.in_view(p.chest(), 0.99):
			_officer(p)
		if p is Stranger:
			var s: Stranger = p
			if s.has_meta("hidden") and not s.has_meta("found"):
				continue
			var at := _to_screen(s.global_position + Vector3(0, s.tall() + 0.55, 0))
			if s.has_meta("found"):
				_on.draw_colored_polygon([at + Vector2(-9, -8), at + Vector2(9, -8), at + Vector2(0, 5)], Color(INK, 0.8))
				_on.draw_colored_polygon([at + Vector2(-6, -6), at + Vector2(6, -6), at + Vector2(0, 2.5)], Look.SIGNAL.lightened(0.12))
				continue
			if s.has_meta("lying"):
				if s.words_t > 0.0 and game.in_view(s.chest(), 0.97):
					_bubble(at + Vector2(0, 6), s.words, minf(s.words_t * 2.0, 1.0), PAPER)
				continue
			var c: Color = {"ally": Look.FRIEND, "foe": BLOOD.lightened(0.2), "beaten": Look.ASH}.get(s.bond, PAPER)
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
				_text(at, "?", 22, PAPER, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
			if s.words_t > 0.0:
				_bubble(at + Vector2(0, -24), s.words, minf(s.words_t * 2.0, 1.0), c)
	if land.words_t > 0.0:
		_bubble(_to_screen(game.hero.global_position + Vector3(0, 2.3, 0)), land.words, minf(land.words_t * 2.0, 1.0), PAPER)


## What somebody says: bone, so that it is not taken for a word of the game's.
func _bubble(at: Vector2, text: String, a: float, c: Color) -> void:
	var w := Look.wide(text, 19, "strong")
	at.x = clampf(at.x, _safe.position.x + w * 0.5 + 16.0, _safe.end.x - w * 0.5 - 16.0)
	at.y = maxf(at.y, 96.0)
	var r := Rect2(at.x - w * 0.5 - 13.0, at.y - 23.0, w + 26.0, 32.0)
	_on.draw_rect(r, Color(Look.BONE, 0.95 * a))
	_on.draw_colored_polygon([at + Vector2(-8, 9), at + Vector2(8, 9), at + Vector2(0, 18)], Color(Look.BONE, 0.95 * a))
	if c != Look.BONE:
		_on.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(c, a))
	Look.say(_on, r.get_center(), text, 19, Color(Look.CARBON, a), 0, "strong")


func _mini_more(at: Vector2, r: float, k: float) -> void:
	for z: String in land._flags:
		if not land.chart.knows(z):
			continue
		var c: Color = {"free": MapView.LEAF, "other": MapView.OTHER}.get(land.states[z].own, BLOOD)
		var p := _mini_spot(land._flags[z], at, k)
		if p.distance_to(at) < r - 5.0:
			_on.draw_rect(Rect2(p - Vector2(1, 9), Vector2(2, 11)), INK)
			_on.draw_rect(Rect2(p + Vector2(1, -9), Vector2(8, 5)), c)
	if land.camp.size():
		var p := at + (_mini_spot(land.camp.at, at, k) - at).limit_length(r - 7.0)
		_on.draw_colored_polygon([p + Vector2(-6, 4), p + Vector2(0, -7), p + Vector2(6, 4)], INK)
		_on.draw_colored_polygon([p + Vector2(-3.5, 2.6), p + Vector2(0, -4), p + Vector2(3.5, 2.6)], SAND)
	for t: String in Front.TARGETS:
		if land.front.works(t) and land.chart.inked(land.front.at(t)):
			var p := _mini_spot(land.front.at(t), at, k)
			if p.distance_to(at) < r - 6.0:
				_gem(p, 5.5, INK)
				_gem(p, 3.6, BLOOD.lightened(0.2))
	for q in land.rides:
		var p := _mini_spot(q.global_position, at, k)
		if q != land.riding and p.distance_to(at) < r - 5.0 and (land._parked[q.id].has("seen") or game.in_view(q.global_position + Vector3.UP)):
			_on.draw_rect(Rect2(p - Vector2(3.5, 2.5), Vector2(7, 5)), INK)
	for q in land.traps.all:
		var p := _mini_spot(q.at, at, k)
		if p.distance_to(at) < r - 6.0:
			_gem(p, 4.6, INK)
			_gem(p, 2.9, Look.FRIEND)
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


## Speed and fuel, where the gun is when he walks.
func _dial() -> void:
	var r := land.riding
	var p := _panel()
	var y := p.position.y + 25.0
	_plate(p, DEEP)
	var w := Look.say(_on, Vector2(p.position.x + 16.0, y), "%d" % roundi(absf(r.speed) * 4.2), 42, Look.BONE, -1, "num")
	Look.say(_on, Vector2(p.position.x + 24.0 + w, y + 6.0), "km/h", 18, Look.ASH, -1, "strong")
	var tank: float = Ride.KINDS[r.kind].tank
	if tank > 0.0:
		var k := r.fuel / tank
		var c := Look.SIGNAL.lightened(0.1) if k < 0.15 else Look.BONE
		_icon("fuel", Vector2(p.end.x - 116.0, y), 24.0, c)
		Look.gauge(_on, Rect2(p.end.x - 96.0, y - 3.0, 82.0, 6.0), k, c, 4, 0.0)


## The ready phrases, two rows of five over the upper half. Green ones make friends, red ones threaten.
func _draw_wheel() -> void:
	_chips.clear()
	var k := 1.0 - pow(1.0 - clampf(_wheel_t * 6.0, 0.0, 1.0), 3.0)
	var w := minf(300.0, (size.x - 460.0) * 0.5)
	var x := size.x * 0.5 - w - 4.0
	var y := 112.0
	for i in Land.PHRASES.size():
		var key: String = Land.PHRASES[i]
		var r := Rect2(x + (i % 2) * (w + 8.0), y + (i / 2) * 54.0 + (1.0 - k) * 10.0, w, 48.0)
		_plate(r, 0.88 * k)
		_on.draw_rect(Rect2(r.position if not Tr.rtl() else Vector2(r.end.x - 5.0, r.position.y), Vector2(5, r.size.y)), Color(Look.FRIEND if i < 2 else (Look.SIGNAL if i < 4 else Look.ASH), k))
		Look.say(_on, Vector2(r.position.x + 22.0 if not Tr.rtl() else r.end.x - 22.0, r.get_center().y), Tr.t(key), 21, Color(Look.BONE, k), -1 if not Tr.rtl() else 1, "strong", w - 36.0)
		_chips.append({"r": r, "key": key})
	if land.men.count() == 0:
		return
	# What his men are to do: one row under the words.
	var all := Men.ORDERS
	var wide := minf((size.x - 330.0 - 4 * 8.0) / 5.0, 190.0)
	var x0 := size.x * 0.5 - (wide * 5.0 + 32.0) * 0.5
	var top := y + 5 * 54.0 + 6.0
	for i in all.size():
		var key: String = all[i]
		var j := i if not Tr.rtl() else all.size() - 1 - i
		var r := Rect2(x0 + j * (wide + 8.0), top + (1.0 - k) * 10.0, wide, 74.0)
		var on := key == "o_quiet" and land.men.calm or key == "o_attack" and land.men.plan == "attack" or key == "o_cover" and land.men.plan == "cover"
		_plate(r, 0.90 * k)
		if on:
			_on.draw_rect(r, Color(Look.BONE, k))
		_on.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(Look.FRIEND, k))
		_icon({"o_attack": "hit", "o_cover": "cover", "o_quiet": "unseen", "o_follow": "go", "o_stay": "stay"}[key], Vector2(r.get_center().x, r.position.y + 27.0), 30.0, Color(Look.CARBON if on else Look.BONE, k))
		Look.say(_on, Vector2(r.get_center().x, r.end.y - 15.0), Tr.t(key if not (on and key == "o_quiet") else "o_free"), 18, Color(Look.CARBON if on else Look.BONE, k), 0, "strong", wide - 10.0)
		_chips.append({"r": r, "key": key})


## Those who are with him: what each can do, how he is, and whether he waits somewhere.
func _men() -> void:
	var all := land.men.list()
	if all.is_empty():
		return
	# Small plates in a row: their names hang over their heads already.
	var x := _safe.position.x
	var y := _safe.position.y + 80.0
	for q: Array in all:
		var r := Rect2(x, y, 45.0, 45.0)
		var down: bool = q[3] >= 0
		var c := Look.SIGNAL.lightened(0.2) if down else (Color(Look.ASH, 0.75) if q[5] else Look.BONE)
		_plate(r, DEEP)
		if down:
			_on.draw_rect(r, Color(Look.SIGNAL, 0.30 + 0.25 * sin(_time * 7.0)))
			Look.say(_on, Vector2(r.get_center().x, r.position.y + 20.0), str(q[3]), 23, Look.BONE, 0, "num")
		else:
			_icon(q[1], Vector2(r.get_center().x, r.position.y + 20.0), 25.0, c)
		if not down and (q[6] or q[4]):
			var at := Vector2(r.end.x - 8.0, r.position.y + 8.0)
			_on.draw_circle(at, 9.0, Look.GOAL if q[6] else Look.CARBON, true, -1.0, true)
			_icon("fire" if q[6] else "stay", at, 12.0, Look.CARBON if q[6] else Look.BONE)
		Look.gauge(_on, Rect2(r.position.x + 5.0, r.end.y - 8.0, r.size.x - 10.0, 4.0), float(q[3]) / Comrade.BLEEDS if down else q[2], Look.SIGNAL if down or q[2] < 0.4 else Look.FRIEND, 0, 0.0)
		x += 48.0


func _big_words() -> void:
	if _title_t > 0.0:
		var a := clampf(_title_t * 1.5, 0.0, 1.0) * clampf((5.5 - _title_t) * 3.0, 0.0, 1.0)
		_words_band(_title, _title_low, 46, a)
	elif _where_t > 0.0 and not game.search.opened():
		var a := clampf(_where_t * 1.5, 0.0, 1.0) * clampf((4.5 - _where_t) * 2.0, 0.0, 1.0)
		_words_band(_where, _where_low, 40, a)


func _words_band(text: String, low: String, px: int, a: float) -> void:
	var mid := Vector2(size.x * 0.5, size.y * 0.30)
	var w := maxf(Look.wide(text, px, "head"), Look.wide(low, 21)) + 620.0
	var high := 112.0 if low != "" else 78.0
	_band(mid, w, high, a)
	Look.say(_on, mid - Vector2(0, 17 if low != "" else 0), text, px, Color(Look.BONE, a), 0, "head")
	if low != "":
		Look.say(_on, mid + Vector2(0, 29), low, 21, Color(Look.ASH.lightened(0.3), a), 0)

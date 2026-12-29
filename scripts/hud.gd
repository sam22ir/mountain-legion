class_name Hud
extends Control
## Everything on the glass: the two thumb sticks, the buttons, goals, warnings and the story lines.
## The right thumb only aims. Shooting has its own buttons: a big one by the right thumb, and a
## second one on the left for a finger that is free while both thumbs are busy.

signal pause_pressed
signal map_pressed

const INK := Color(0.06, 0.05, 0.04)
const PAPER := Color(0.94, 0.89, 0.78)
const SAND := Color(0.86, 0.66, 0.36)
const BLOOD := Color(0.80, 0.20, 0.13)
const GOLD := Color(1.0, 0.80, 0.36)
const RING := 78.0
## The gun stays up this long after the aiming thumb lifts, so the same thumb can go and fire.
const AIM_STAYS := 1.6

var game: Game
var touch := true
var countdown := -1.0
var quiet := false

var _medium: Font = preload("res://ui/IBMPlexSansArabic-Medium.ttf")
var _bold: Font = preload("res://ui/IBMPlexSansArabic-Bold.ttf")
var _left := -1
var _right := -1
var _left_at := Vector2.ZERO
var _right_at := Vector2.ZERO
var _left_now := Vector2.ZERO
var _right_now := Vector2.ZERO
var _press := {}
var _fire := -1
var _fire_name := "fire"
var _fire_at := Vector2.ZERO
var _fire_now := Vector2.ZERO
## A tap is one shot, even if the gun is still on its way up.
var _due := 0.0
var _gren := -1
var _gren_at := Vector2.ZERO
var _gren_now := Vector2.ZERO
var _gren_out := false
var _due_shots := 0
var _aim_dir := Vector2.ZERO
var _aim_keep := 0.0
var _lock_t := 9.0
var _on: CanvasItem
## Parts that seldom change are drawn once and left alone.
var _parts := {}
var _goal := ""
var _goal_t := 0.0
var _hint := ""
var _hint_t := 0.0
var _toasts: Array[Dictionary] = []
var _hurts: Array[Dictionary] = []
var _hp_shown := 1.0
var _letter := ""
var _speaker := ""
var _words := ""
var _line_t := 0.0
var _talk_k := 0.0
var _time := 0.0
var _label: Label
var _letter_label: Label
var _safe := Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_label = _text_box(24)
	_letter_label = _text_box(26)
	_letter_label.add_theme_color_override("font_color", Color(0.20, 0.15, 0.10))
	for n: String in ["state", "pad", "stick_r", "stick_l", "arc", "ring"]:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		move_child(c, 0)
		_parts[n] = {"node": c, "key": null}
		c.draw.connect(_draw_part.bind(n, c))
	get_viewport().size_changed.connect(_fit)
	_fit()


func _text_box(size_px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", _medium)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", PAPER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false
	add_child(l)
	return l


## Keeps clear of round corners and the camera hole.
func _fit() -> void:
	var view := get_viewport_rect().size
	_safe = Rect2(Vector2.ZERO, view).grow_individual(-26, -18, -26, -18)
	if OS.has_feature("mobile"):
		var win := Vector2(DisplayServer.window_get_size())
		var s := DisplayServer.get_display_safe_area()
		var k := view.x / maxf(win.x, 1.0)
		var l := maxf(s.position.x * k, 26.0)
		var r := maxf((win.x - s.end.x) * k, 26.0)
		var side := maxf(l, r)
		_safe = Rect2(side, 18, view.x - side * 2.0, view.y - 36)


# ---------------------------------------------------------------- buttons

func _buttons() -> Dictionary:
	var e := _safe.end
	var b := {"pause": [Vector2(e.x - 28, _safe.position.y + 28), 27.0], "map": [Vector2(e.x - 94, _safe.position.y + 28), 27.0]}
	if touch:
		b["fire"] = [Vector2(e.x - 292, e.y - 150), 54.0]
		b["fire_l"] = [Vector2(_safe.position.x + 168, e.y - 318), 42.0]
		b["low"] = [Vector2(e.x - 374, e.y - 50), 40.0]
		b["roll"] = [Vector2(e.x - 408, e.y - 158), 36.0]
		b["load"] = [Vector2(e.x - 48, e.y - 300), 38.0]
		b["grenade"] = [Vector2(e.x - 146, e.y - 322), 36.0]
		b["bandage"] = [Vector2(_safe.position.x + 52, e.y - 330), 38.0]
	if game and game.hero and touch and game.followers().size():
		b["ord_go"] = [Vector2(_safe.position.x + 34, _safe.position.y + 128), 32.0]
		if game.companion:
			b["ord_hit"] = [Vector2(_safe.position.x + 112, _safe.position.y + 128), 32.0]
	if game and game.hero and game.hero.guns.size() > 1:
		b["swap"] = [Vector2(e.x - 48, e.y - 392), 36.0] if touch else [Vector2(e.x - 60, e.y - 40), 34.0]
	if game and not game.action.is_empty():
		b["act"] = [Vector2(e.x - 290, e.y - 278), 50.0] if touch else [Vector2(size.x * 0.5, e.y - 170), 44.0]
	return b


func _icon_walk(at: Vector2, c: Color) -> void:
	for i in 2:
		var o := at + Vector2(-7 + i * 13, 6 - i * 12)
		_on.draw_circle(o, 5.5, c)
		_on.draw_circle(o + Vector2(0, -8), 4.2, c)


func _shown_button(n: String) -> bool:
	var h := game.hero
	match n:
		"fire", "fire_l":
			return h.gun != ""
		"roll", "load":
			return h.gun != "" and (n == "roll" or h.can_reload() or h.reloading > 0.0)
		"grenade":
			return h.grenades > 0
		"bandage":
			return h.bandages > 0 and h.hp < h.max_hp - 5.0
	return true


func _hit(at: Vector2) -> String:
	var b := _buttons()
	for n: String in b:
		if at.distance_to(b[n][0]) < b[n][1] + 12.0 and _shown_button(n):
			return n
	return ""


func _do(n: String) -> void:
	_press[n] = 1.0
	var h := game.hero
	if n == "pause":
		pause_pressed.emit()
		return
	if n == "map":
		map_pressed.emit()
		return
	if not h.alive or game.talking:
		return
	match n:
		"low": h.toggle_low()
		"roll": h.roll()
		"load": h.reload()
		"grenade": h.throw_grenade()
		"bandage": h.bandage()
		"swap": h.swap()
		"act": game.act()
		"ord_go": game.order("go")
		"ord_hit": game.order("hit")


func _input(event: InputEvent) -> void:
	if game == null or game.hero == null or not is_visible_in_tree() or get_tree().paused:
		return
	if event is InputEventScreenTouch:
		touch = true
		if event.pressed:
			if _letter != "":
				_letter = ""
				return
			var b := _hit(event.position)
			if b.begins_with("fire") and not game.talking:
				_fire = event.index
				_fire_name = b
				_fire_at = event.position
				_fire_now = event.position
				_pull()
				return
			if b == "grenade" and game.hero.alive and not game.talking:
				_gren = event.index
				_gren_at = event.position
				_gren_now = event.position
				_gren_out = false
				_press[b] = 1.0
				return
			if b != "" and not b.begins_with("fire"):
				_do(b)
				return
			if game.talking:
				game.skip_line()
				return
			if event.position.x < size.x * 0.45:
				if _left < 0:
					_left = event.index
					_left_at = event.position
					_left_now = event.position
			elif _right < 0:
				_right = event.index
				_right_at = event.position
				_right_now = event.position
		else:
			if event.index == _left:
				_left = -1
			if event.index == _right:
				_right = -1
			if event.index == _fire:
				_fire = -1
			if event.index == _gren:
				_gren = -1
				# Let go: it flies. Dragged out and back again: he thinks better of it.
				if not _gren_out:
					game.hero.throw_grenade()
				elif _gren_to() != Vector3.INF:
					game.hero.throw_grenade(_gren_to())
	elif event is InputEventScreenDrag:
		if event.index == _fire:
			_fire_now = event.position
		if event.index == _gren:
			_gren_now = event.position
			_gren_out = _gren_out or _gren_now.distance_to(_gren_at) > 26.0
		if event.index == _left:
			_left_now = event.position
			# The ring follows a thumb that wanders off.
			var d := _left_now - _left_at
			if d.length() > RING * 1.5:
				_left_at = _left_now - d.limit_length(RING * 1.5)
		if event.index == _right:
			_right_now = event.position
			var d2 := _right_now - _right_at
			if d2.length() > RING * 1.25:
				_right_at = _right_now - d2.limit_length(RING * 1.25)
	elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		touch = false
		if _letter != "":
			_letter = ""
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if game.talking:
				game.skip_line()
			else:
				var b := _hit(event.position)
				if b == "pause" or b == "swap" or b == "map":
					_do(b)
	elif event is InputEventKey and event.pressed and not event.echo:
		touch = false
		if _letter != "":
			_letter = ""
			return
		if game.talking and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
			game.skip_line()
			return
		match event.physical_keycode:
			KEY_C, KEY_CTRL: _do("low")
			KEY_SPACE: _do("roll")
			KEY_R: _do("load")
			KEY_G: _do("grenade")
			KEY_H: _do("bandage")
			KEY_Q: _do("swap")
			KEY_E, KEY_F:
				if not game.action.is_empty():
					_do("act")
			KEY_M, KEY_TAB: _do("map")
			KEY_X: game.order("go")
			KEY_V: game.order("hit")
			KEY_ESCAPE: _do("pause")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_left = -1
		_right = -1
		_fire = -1
		_gren = -1


## Where the grenade in the hand would land; INF when it would stay there.
func _gren_to() -> Vector3:
	var d := _gren_now - _gren_at
	if d.length() < 26.0:
		return Vector3.INF
	var far := remap(clampf(d.length(), 26.0, 170.0), 26.0, 170.0, 3.0, 17.0)
	return game.data.on_ground(game.hero.global_position + Vector3(d.x, 0, d.y).normalized() * far)


## A finger lands on a fire button. If nothing is aimed at, the gun goes to whoever is in front.
func _pull() -> void:
	_due = 0.6
	_due_shots = game.hero.shots
	_press[_fire_name] = 1.0
	if _aim_keep <= 0.0:
		_aim_dir = game.hero.guess_dir()
	_aim_keep = maxf(_aim_keep, 0.9)


func _controls(delta: float) -> void:
	var h := game.hero
	if touch:
		var l := (_left_now - _left_at) / RING if _left >= 0 else Vector2.ZERO
		h.stick = l.limit_length(1.0) if l.length() > 0.14 else Vector2.ZERO
		h.sprint = l.length() > 1.28
		var r := (_right_now - _right_at) / RING if _right >= 0 else Vector2.ZERO
		if r.length() > 0.22:
			_aim_dir = r.normalized()
			_aim_keep = AIM_STAYS
		elif _right >= 0:
			_aim_keep = maxf(_aim_keep, 0.1) if _aim_keep > 0.0 else 0.0
		var f := (_fire_now - _fire_at) / RING if _fire >= 0 else Vector2.ZERO
		h.steer = r.length() > 0.22 or _right < 0 and f.length() > 0.5
		if not h.steer and h.locked:
			var to := h.locked.global_position - h.global_position
			_aim_dir = Vector2(to.x, to.z).normalized()
		if _fire >= 0:
			_aim_keep = maxf(_aim_keep, 0.9)
			# The finger that fires can steer too, when no thumb is aiming.
			if _right < 0 and f.length() > 0.5:
				_aim_dir = f.normalized()
		if _right < 0 and _fire < 0:
			_aim_keep = maxf(_aim_keep - delta, 0.0)
			if h.sprint and _due <= 0.0:
				_aim_keep = 0.0
		if h.shots > _due_shots:
			_due = 0.0
		_due = maxf(_due - delta, 0.0)
		h.aim_stick = _aim_dir if _aim_keep > 0.0 else Vector2.ZERO
		h.trigger = _fire >= 0 or _due > 0.0
		h.mouse_point = Vector3.INF
	else:
		h.stick = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length(1.0)
		h.sprint = Input.is_physical_key_pressed(KEY_SHIFT)
		h.steer = true
		h.trigger = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not game.talking
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or h.trigger:
			var m := get_viewport().get_mouse_position()
			var o := game.camera.project_ray_origin(m)
			var d := game.camera.project_ray_normal(m)
			var y := h.global_position.y + 0.9
			h.mouse_point = o + d * ((y - o.y) / d.y)
		else:
			h.mouse_point = Vector3.INF
		h.aim_stick = Vector2.ZERO


# ---------------------------------------------------------------- what the game says

func set_goal(key: String) -> void:
	if key != _goal:
		_goal = key
		_goal_t = 0.0


func hint(text: String) -> void:
	_hint = text
	_hint_t = 7.5


func toast(text: String) -> void:
	for q in _toasts:
		if q.text == text and q.t < 1.0:
			return
	_toasts.append({"text": text, "t": 0.0})
	if _toasts.size() > 3:
		_toasts.pop_front()


func hurt(from: Vector3) -> void:
	_hurts.append({"from": from, "t": 1.0})
	if touch:
		Input.vibrate_handheld(45)


func line(who: String, key: String) -> void:
	_speaker = Tr.t(who) if who != "" else ""
	_words = Tr.t(key) if key != "" else ""
	_line_t = 0.0


func letter(key: String) -> void:
	_letter = Tr.t(key)


func _process(delta: float) -> void:
	if game == null or game.hero == null or not is_instance_valid(game):
		return
	_time += delta
	_goal_t += delta
	_hint_t = maxf(_hint_t - delta, 0.0)
	_line_t += delta
	_lock_t += delta
	_talk_k = move_toward(_talk_k, 1.0 if game.talking else 0.0, delta * 3.5)
	for q in _toasts:
		q.t += delta
	_toasts = _toasts.filter(func(q: Dictionary) -> bool: return q.t < 3.0)
	for q in _hurts:
		q.t -= delta * 0.8
	_hurts = _hurts.filter(func(q: Dictionary) -> bool: return q.t > 0.0)
	for n: String in _press:
		_press[n] = maxf(_press[n] - delta * 4.0, 0.0)
	_hp_shown = lerpf(_hp_shown, maxf(game.hero.hp, 0.0) / game.hero.max_hp, 1.0 - exp(-8.0 * delta))
	if not has_meta("bot"):
		_controls(delta)
	_boxes()
	_refresh()
	queue_redraw()


func _boxes() -> void:
	var s := size
	_label.visible = _words != ""
	if _label.visible:
		_label.text = _words
		_label.size = Vector2(minf(820.0, s.x - 80.0), 84)
		_label.position = Vector2((s.x - _label.size.x) * 0.5, s.y - 100)
		_label.visible_ratio = clampf(_line_t * 34.0 / maxf(_words.length(), 1.0), 0.0, 1.0)
	_letter_label.visible = _letter != ""
	if _letter_label.visible:
		_letter_label.text = _letter
		_letter_label.size = Vector2(500, 230)
		_letter_label.position = s * 0.5 - _letter_label.size * 0.5


# ---------------------------------------------------------------- drawing

func _text(at: Vector2, text: String, px: int, colour: Color, align := HORIZONTAL_ALIGNMENT_LEFT, wide := -1.0, bold := false) -> void:
	var f := _bold if bold else _medium
	var x := at.x
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	var shade := Color(0, 0, 0, colour.a * 0.55)
	_on.draw_string(f, Vector2(x + 1.5, at.y + 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, wide, px, shade)
	_on.draw_string(f, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, wide, px, colour)


## Redraws a part only when something in it is different from last time.
func _refresh() -> void:
	var h := game.hero
	var show := _talk_k <= 0.01 and size.y >= 300.0 and _letter == ""
	var btn := []
	if show:
		var b := _buttons()
		for n: String in b:
			if _shown_button(n):
				btn.append([n, b[n][0], snappedf(float(_press.get(n, 0.0)), 0.05)])
	var bot: bool = has_meta("bot")
	var ll := Vector2.ZERO
	var rr := Vector2.ZERO
	if bot:
		ll = h.stick * RING * (1.3 if h.sprint else 1.0)
		rr = h.aim_stick * RING * 0.8
	else:
		ll = _left_now - _left_at if _left >= 0 else Vector2.ZERO
		rr = _right_now - _right_at if _right >= 0 else Vector2.ZERO
	var keys := {
		"arc": [show and touch and h.gun != "" and rr.length() > RING * 0.22, h.locked != null],
		"pad": [show, btn, ceili(clampf(h.cool / _cycle(), 0.0, 1.0) * 14.0), h.locked != null and h.focus > 0.9, h.low, h.grenades, h.bandages, game.holding(), _fire, h.trigger, touch, game.action.get("key", ""), Tr.lang],
		"state": [show, roundi(_hp_shown * 230.0), h.gun, h.in_mag, h.spare, roundi(h.reloading * 40.0), h.hidden, _goal, game.side.line() if game.side else "", _goal_t < 0.6, minf(_goal_t, 0.6), size, _safe, Tr.lang,
			Quality.report() if Quality.show_fps and Engine.get_process_frames() % 15 == 0 else (_parts["state"].key[-1] if Quality.show_fps and _parts["state"].key else "")],
		"ring": [show and touch, _left_at if _left >= 0 else Vector2.INF, _right_at if _right >= 0 else Vector2.INF, ll != Vector2.ZERO, rr != Vector2.ZERO, ll.length() > RING * 1.28, h.gun != "", size, _safe],
		"stick_l": [show and touch, _left >= 0 or ll != Vector2.ZERO],
		"stick_r": [show and touch and h.gun != "", _right >= 0 or rr != Vector2.ZERO],
	}
	for n: String in _parts:
		var p: Dictionary = _parts[n]
		if p.key != keys[n]:
			p.key = keys[n]
			p.node.queue_redraw()
	# The two knobs only move.
	_parts["stick_l"].node.position = (_left_at if _left >= 0 and not bot else _rest_l()) + ll.limit_length(RING)
	_parts["arc"].node.position = _right_at if _right >= 0 and not bot else _rest_r()
	_parts["arc"].node.rotation = rr.angle()
	_parts["stick_r"].node.position = (_right_at if _right >= 0 and not bot else _rest_r()) + rr.limit_length(RING)


func _draw_part(n: String, node: Control) -> void:
	var p: Dictionary = _parts[n]
	if game == null or not is_instance_valid(game) or game.hero == null or p.key == null or not p.key[0]:
		return
	_on = node
	match n:
		"pad": _draw_buttons()
		"state":
			_status()
			_goal_text()
			if Quality.show_fps:
				_text(Vector2(_safe.end.x - 132, _safe.position.y + 35), str(p.key[-1]), 18, PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
		"ring":
			_ring(p.key[1] if p.key[1] != Vector2.INF else _rest_l(), p.key[3], p.key[5])
			if game.hero.gun != "":
				_ring(p.key[2] if p.key[2] != Vector2.INF else _rest_r(), p.key[4], false)
		"arc":
			var ac := BLOOD.lightened(0.15) if p.key[1] else PAPER
			_on.draw_arc(Vector2.ZERO, RING, -0.42, 0.42, 16, Color(ac, 0.95), 6.0, true)
			_on.draw_colored_polygon([Vector2(RING + 16, 0), Vector2(RING + 5, -8), Vector2(RING + 5, 8)], Color(ac, 0.95))
		"stick_l": _knob(p.key[1], false)
		"stick_r": _knob(p.key[1], true)
	_on = self


func _draw() -> void:
	_on = self
	if game == null or game.hero == null or not is_instance_valid(game) or size.y < 300.0:
		return
	_vignette()
	if not game.talking and game.hero.alive:
		_grenades()
		_aim_marks()
		_marks()
		_warnings()
		_goal_arrow()
	if _talk_k > 0.01:
		var hh := 138.0 * smoothstep(0.0, 1.0, _talk_k)
		_on.draw_rect(Rect2(0, 0, size.x, hh * 0.44), Color(INK, 0.92))
		_on.draw_rect(Rect2(0, size.y - hh, size.x, hh), Color(INK, 0.92))
		if _speaker != "":
			_text(Vector2(size.x * 0.5, size.y - hh + 34.0), _speaker, 24, SAND, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
	else:
		_toast_lines()
	_draw_hint()
	if countdown >= 0.0:
		_text(Vector2(size.x * 0.5, 150), "%.1f" % countdown, 60, BLOOD if fmod(countdown, 1.0) > 0.5 else PAPER, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
	if _letter != "":
		var r := Rect2(size * 0.5 - Vector2(300, 150), Vector2(600, 300))
		_on.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
		_on.draw_set_transform(size * 0.5, -0.012)
		_on.draw_rect(Rect2(-r.size * 0.5 + Vector2(6, 8), r.size), Color(0, 0, 0, 0.35))
		_on.draw_rect(Rect2(-r.size * 0.5, r.size), Color(0.90, 0.84, 0.70))
		_on.draw_rect(Rect2(-r.size * 0.5, r.size).grow(-12), Color(0.55, 0.42, 0.26, 0.35), false, 1.5)
		_on.draw_set_transform(Vector2.ZERO)


func _vignette() -> void:
	var low := 1.0 - clampf(_hp_shown / 0.45, 0.0, 1.0)
	var pulse := low * (0.75 + 0.25 * sin(_time * 5.0))
	for q in _hurts:
		pulse = maxf(pulse, q.t * 0.6)
	if game.hero.hidden:
		_edge(Color(0.02, 0.05, 0.02, 0.34), 90.0)
	if pulse > 0.01:
		_edge(Color(0.45, 0.03, 0.0, 0.50 * pulse), 110.0)
	var mid := size * 0.5
	for q in _hurts:
		var d: Vector3 = q.from - game.hero.global_position
		var a := Vector2(d.x, d.z).angle()
		_on.draw_arc(mid, 150.0, a - 0.28, a + 0.28, 14, Color(BLOOD, q.t * 0.85), 9.0, true)


func _edge(c: Color, w: float) -> void:
	var clear := Color(c, 0.0)
	var s := size
	_on.draw_polygon([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x - w, w), Vector2(w, w)], [c, c, clear, clear])
	_on.draw_polygon([Vector2(0, s.y), Vector2(s.x, s.y), Vector2(s.x - w, s.y - w), Vector2(w, s.y - w)], [c, c, clear, clear])
	_on.draw_polygon([Vector2.ZERO, Vector2(w, w), Vector2(w, s.y - w), Vector2(0, s.y)], [c, clear, clear, c])
	_on.draw_polygon([Vector2(s.x, 0), Vector2(s.x - w, w), Vector2(s.x - w, s.y - w), Vector2(s.x, s.y)], [c, clear, clear, c])


func _to_screen(p: Vector3) -> Vector2:
	return game.camera.unproject_position(p)


func _circle(at: Vector3, r: float, c: Color, thick: float, part := 1.0) -> void:
	var line := PackedVector2Array()
	for i in 33:
		var a := -PI * 0.5 + TAU * part * i / 32.0
		line.append(_to_screen(game.data.on_ground(at + Vector3(cos(a), 0, sin(a)) * r) + Vector3(0, 0.1, 0)))
	_on.draw_polyline(line, c, thick, true)


## The throw in the hand, and those that are already in the air.
func _grenades() -> void:
	if _gren >= 0 and _gren_out and _gren_to() != Vector3.INF:
		var h := game.hero
		var from := h.global_position + Vector3(0, 1.5, 0)
		var to := _gren_to()
		var line := PackedVector2Array()
		for i in 19:
			line.append(_to_screen(Game.arc(from, to, i / 18.0)))
		_on.draw_polyline(line, Color(INK, 0.45), 6.0, true)
		_on.draw_polyline(line, GOLD, 3.0, true)
		_circle(to, 5.2, Color(GOLD, 0.8), 2.5)
		_on.draw_circle(_to_screen(to), 5.0, GOLD)
	for n in game.nades:
		if n.foe:
			var pulse := 0.65 + 0.35 * sin(_time * 14.0)
			_circle(n.at, n.reach, Color(BLOOD.lightened(0.15), pulse), 3.5)
			_text(_to_screen(n.at) + Vector2(0, 11), "!", 32, BLOOD.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER, -1, true)


func _cycle() -> float:
	var h := game.hero
	return maxf(Person.GUNS[h.gun].cycle * h.pace_of("bolt"), 0.3) if h.gun != "" else 1.0


## The gun has just taken hold of someone.
func locked_on() -> void:
	_lock_t = 0.0
	if touch and not has_meta("bot"):
		Input.vibrate_handheld(14)


## Four corners around a man, wide or tight.
func _corners(p: Person, wide: float, c: Color, thick: float) -> Rect2:
	var foot := _to_screen(p.global_position)
	var head := _to_screen(p.global_position + Vector3(0, p.tall() + 0.12, 0))
	var mid := (foot + head) * 0.5
	var hh := maxf(foot.distance_to(head) * 0.5 + 9.0, 24.0) * wide
	var hw := maxf(hh * 0.78, 22.0 * wide)
	var arm := minf(hh, hw) * 0.42
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var q := mid + Vector2(hw * x, hh * y)
			var line := PackedVector2Array([q - Vector2(arm * x, 0), q, q - Vector2(0, arm * y)])
			_on.draw_polyline(line, Color(INK, c.a * 0.55), thick + 2.5, true)
			_on.draw_polyline(line, c, thick, true)
	return Rect2(mid - Vector2(hw, hh), Vector2(hw, hh) * 2.0)


## A beam from the barrel to what the round would hit, and corners that close on the man as the gun steadies.
func _aim_marks() -> void:
	var h := game.hero
	if h.gun == "":
		return
	if not h.aiming or h.figure.hold._aim < 0.4:
		if Quality.aim == "lock" and touch and h._good(h.mark) and h.mark.figure.visible:
			_corners(h.mark, 1.12, Color(PAPER, 0.65), 2.0)
		return
	var from := h.figure.hold.muzzle_position()
	var to := h.aim_point
	var man := h.target
	var wall := game.ray(from, to, 1)
	var shut: bool = not wall.is_empty() and (man == null or wall.position.distance_to(to) > 0.7)
	if not wall.is_empty() and shut:
		to = wall.position
	if h.over:
		# He will rise over it to shoot.
		shut = false
		to = h.aim_point
	var ready := h.cool <= 0.0 and h.reloading <= 0.0 and h.in_mag > 0
	var steady := h.focus > 0.9 and ready
	var c := PAPER
	if man:
		c = GOLD if steady else Color(1.0, 0.27, 0.17)
	if shut or h.in_mag <= 0 or h.reloading > 0.0:
		c = Color(0.72, 0.70, 0.66)
	var a := _to_screen(from)
	var e := _to_screen(to)
	var near := a.lerp(e, 0.16)
	_on.draw_polyline_colors([a, near, e], [Color(c, 0.0), Color(c, 0.16), Color(c, 0.28)], 10.0, true)
	_on.draw_polyline_colors([a, near, e], [Color(c, 0.0), Color(c, 0.70), Color(c, 1.0)], 2.6, true)
	if shut:
		for k: float in [-1.0, 1.0]:
			_on.draw_line(e + Vector2(-7, -7 * k), e + Vector2(7, 7 * k), Color(c, 0.95), 3.0, true)
		if man == null:
			return
	if man and man.alive:
		var land := 1.0 - pow(1.0 - clampf(_lock_t / 0.22, 0.0, 1.0), 3.0)
		var r := _corners(man, lerpf(2.2, lerpf(1.4, 1.0, h.focus), land), Color(c, land), 3.2 if steady else 2.4)
		_on.draw_circle(_to_screen(man.chest()), 3.4, Color(c, 0.95))
		_text(Vector2(r.end.x + 8.0, r.position.y + 14.0), "%d m" % roundi(man.global_position.distance_to(h.global_position)), 16, Color(c, 0.95))
	elif not shut:
		_on.draw_circle(e, 3.6, c)
		_on.draw_arc(e, lerpf(26.0, 11.0, h.focus), 0, TAU, 32, Color(c, 0.75), 2.0, true)


func _marks() -> void:
	for m in game.marks_near():
		var p := _to_screen(m) + Vector2(0, sin(_time * 3.0) * 3.0)
		_on.draw_colored_polygon([p + Vector2(0, -9), p + Vector2(7, 0), p + Vector2(0, 9), p + Vector2(-7, 0)], Color(INK, 0.6))
		_on.draw_colored_polygon([p + Vector2(0, -6), p + Vector2(4.5, 0), p + Vector2(0, 6), p + Vector2(-4.5, 0)], SAND)


func _warnings() -> void:
	var view := Rect2(Vector2.ZERO, size).grow(-46)
	for p in game.people:
		if not (p is Soldier) or not p.alive or not p.figure.visible:
			continue
		var s := p as Soldier
		var fight := s.mood == Soldier.Mood.FIGHT
		if s.notice < 0.06 and not fight and s.mood != Soldier.Mood.SEARCH:
			continue
		var at := _to_screen(s.global_position + Vector3(0, 2.15, 0))
		if not view.has_point(at):
			if not fight:
				continue
			var mid := size * 0.5
			var dir := (at - mid).normalized()
			var e := mid + dir * minf((mid.x - 46.0) / maxf(absf(dir.x), 0.01), (mid.y - 46.0) / maxf(absf(dir.y), 0.01))
			var n := dir.orthogonal()
			_on.draw_colored_polygon([e + dir * 13.0, e - dir * 5.0 + n * 10.0, e - dir * 5.0 - n * 10.0], Color(BLOOD, 0.9))
			continue
		if s.whistle > 0.0:
			# The officer has the whistle in his mouth: this is the time left to stop him.
			_on.draw_arc(at, 15.0, 0, TAU, 28, Color(INK, 0.6), 7.0, true)
			_on.draw_arc(at, 15.0, -PI * 0.5, -PI * 0.5 + TAU * (s.whistle / 3.4), 28, GOLD, 5.0, true)
			_text(at + Vector2(0, 7), "!", 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
		elif fight:
			_text(at + Vector2(0, 6), "!", 30, BLOOD.lightened(0.12), HORIZONTAL_ALIGNMENT_CENTER, -1, true)
		else:
			var k := 1.0 if s.mood == Soldier.Mood.SEARCH else s.notice
			_on.draw_arc(at, 12.0, 0, TAU, 24, Color(INK, 0.55), 5.0, true)
			_on.draw_arc(at, 12.0, -PI * 0.5, -PI * 0.5 + TAU * k, 24, SAND.lerp(BLOOD, clampf(k * 1.3 - 0.3, 0, 1)), 3.5, true)
			_text(at + Vector2(0, 6), "?", 17, PAPER, HORIZONTAL_ALIGNMENT_CENTER, -1, true)


func _goal_arrow() -> void:
	if game.goal_at == Vector3.INF:
		return
	var g := game.goal_at + Vector3(0, 1.6, 0)
	var d := Vector2(g.x - game.hero.global_position.x, g.z - game.hero.global_position.z).length()
	if d < 3.0:
		return
	var at := _to_screen(g)
	var mid := size * 0.5
	var view := Rect2(Vector2(70, 100), size - Vector2(140, 210))
	var inside := view.has_point(at) and not game.camera.is_position_behind(g)
	if inside:
		at.y += sin(_time * 3.0) * 4.0
		_on.draw_colored_polygon([at + Vector2(-10, -16), at + Vector2(10, -16), at], Color(INK, 0.6))
		_on.draw_colored_polygon([at + Vector2(-7, -14), at + Vector2(7, -14), at + Vector2(0, -3)], SAND)
		_text(at + Vector2(0, -24), "%d m" % int(d), 17, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var dir := Vector2(g.x - game.hero.global_position.x, (g.z - game.hero.global_position.z) * 0.85).normalized()
		var c := view.get_center()
		var e := c + dir * minf(view.size.x * 0.5 / maxf(absf(dir.x), 0.01), view.size.y * 0.5 / maxf(absf(dir.y), 0.01))
		var n := dir.orthogonal()
		_on.draw_circle(e, 21.0, Color(INK, 0.45))
		_on.draw_colored_polygon([e + dir * 13.0, e - dir * 7.0 + n * 9.0, e - dir * 3.0, e - dir * 7.0 - n * 9.0], SAND)
		_text(e - dir * 40.0 + Vector2(0, 6), "%d m" % int(d), 17, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	if mid.x < 0:
		return


func _goal_text() -> void:
	if _goal == "":
		return
	var k := clampf(_goal_t * 2.0, 0.0, 1.0)
	var px := 23
	var t := Tr.t(_goal)
	var w := _medium.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := _safe.position + Vector2(0, 4)
	var x := p.x + 16.0
	_on.draw_rect(Rect2(p.x, p.y, w + 38.0, px + 22.0), Color(INK, 0.50 * k))
	_on.draw_rect(Rect2(p.x, p.y, 4.0, px + 22.0), Color(SAND, k))
	_text(Vector2(x, p.y + px + 5.0), t, px, Color(PAPER, k))
	var more := game.side.line() if game.side else ""
	if more != "":
		var w2 := _medium.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_on.draw_rect(Rect2(p.x, p.y + px + 26.0, w2 + 32.0, 30.0), Color(INK, 0.42))
		_on.draw_rect(Rect2(p.x, p.y + px + 26.0, 4.0, 30.0), BLOOD)
		_text(Vector2(x, p.y + px + 47.0), more, 18, PAPER)


func _status() -> void:
	var h := game.hero
	var mid := Vector2(size.x * 0.5, _safe.end.y)
	# Health: a plain strip that empties, only loud when it matters.
	var w := 230.0
	var r := Rect2(mid.x - w * 0.5, mid.y - 12.0, w, 7.0)
	_on.draw_rect(r.grow(2.5), Color(INK, 0.6))
	_on.draw_rect(Rect2(r.position, Vector2(w * _hp_shown, r.size.y)), PAPER.lerp(BLOOD, clampf(1.5 - _hp_shown * 2.4, 0.0, 1.0)))
	if h.gun != "":
		var mag: int = Person.GUNS[h.gun].mag
		var y := mid.y - 34.0
		if h.gun == "rifle":
			for i in mag:
				var x := mid.x - 58.0 + i * 13.0
				var c := Color(0.90, 0.72, 0.38) if i < h.in_mag else Color(PAPER, 0.20)
				_on.draw_rect(Rect2(x - 1.5, y - 11.5, 8.0, 17.0), Color(INK, 0.45))
				_on.draw_rect(Rect2(x, y - 4.0, 5.0, 8.0), c)
				_on.draw_colored_polygon([Vector2(x, y - 4.5), Vector2(x + 2.5, y - 10.5), Vector2(x + 5.0, y - 4.5)], c.darkened(0.12))
		else:
			_text(Vector2(mid.x - 4.0, y + 5.0), str(h.in_mag), 28, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, -1, true)
		_text(Vector2(mid.x + 16.0, y + 4.0), "/ %d" % h.spare, 21, Color(PAPER, 0.8))
		if h.reloading > 0.0:
			var k: float = 1.0 - h.reloading / (Person.GUNS[h.gun].reload * h.pace_of("load"))
			_on.draw_rect(Rect2(mid.x - 60, y + 10.0, 120.0 * k, 3.0), SAND)
	if h.hidden:
		_text(Vector2(mid.x, mid.y - 62.0), Tr.t("quiet"), 19, Color(0.70, 0.86, 0.58), HORIZONTAL_ALIGNMENT_CENTER)


func _toast_lines() -> void:
	var ty := 150.0
	for q in _toasts:
		var a := clampf(q.t * 5.0, 0.0, 1.0) * clampf((3.0 - q.t) * 2.0, 0.0, 1.0)
		_text(Vector2(size.x * 0.5, ty), q.text, 24, Color(PAPER, a), HORIZONTAL_ALIGNMENT_CENTER, -1, true)
		ty += 32.0


func _draw_hint() -> void:
	if _hint_t <= 0.0 or game.talking:
		return
	var a := clampf(_hint_t, 0.0, 1.0) * clampf((7.5 - _hint_t) * 3.0, 0.0, 1.0)
	var w := _medium.get_string_size(_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var y := _safe.position.y + 76.0
	_on.draw_rect(Rect2(size.x * 0.5 - w * 0.5 - 18, y - 27, w + 36, 40), Color(INK, 0.62 * a))
	_text(Vector2(size.x * 0.5, y), _hint, 21, Color(PAPER, a), HORIZONTAL_ALIGNMENT_CENTER)


func _rest_l() -> Vector2:
	return Vector2(_safe.position.x + 132, _safe.end.y - 132)


func _rest_r() -> Vector2:
	return Vector2(_safe.end.x - 128, _safe.end.y - 134)


func _ring(at: Vector2, held: bool, run: bool) -> void:
	var a := 0.75 if held else 0.34
	_on.draw_circle(at, RING, Color(INK, 0.20 * a + 0.08))
	_on.draw_arc(at, RING, 0, TAU, 48, Color(SAND if run else PAPER, a), 3.0 if run else 2.0, true)


func _knob(held: bool, aim: bool) -> void:
	var a := 0.75 if held else 0.34
	_on.draw_circle(Vector2.ZERO, 31.0, Color(PAPER, 0.20 + 0.30 * a))
	_on.draw_arc(Vector2.ZERO, 31.0, 0, TAU, 32, Color(PAPER, a), 2.0, true)
	if aim:
		for i in 4:
			var v := Vector2.from_angle(PI * 0.5 * i)
			_on.draw_line(v * 7.0, v * 15.0, Color(PAPER, a), 2.5, true)


func _draw_buttons() -> void:
	var b := _buttons()
	var h := game.hero
	for n: String in b:
		if not _shown_button(n):
			continue
		var at: Vector2 = b[n][0]
		var r: float = b[n][1] * (1.0 - 0.10 * float(_press.get(n, 0.0)))
		var lit: bool = n == "act" or (n == "low" and h.low)
		var shot := n.begins_with("fire")
		var hot := shot and h.trigger and (n == _fire_name or _fire < 0 and n == "fire")
		_on.draw_circle(at, r, Color(BLOOD, 0.75 if hot else 0.42) if shot else (Color(SAND.darkened(0.35), 0.80) if lit else Color(INK, 0.46)))
		_on.draw_arc(at, r, 0, TAU, 40, Color(PAPER, 0.85 if lit or hot else 0.45), 2.0, true)
		if shot and h.gun != "":
			# The rim fills again while the bolt is worked, and is gold when the gun is steady on a man.
			var wait := clampf(h.cool / _cycle(), 0.0, 1.0)
			if wait > 0.02:
				_on.draw_arc(at, r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - wait), 40, Color(PAPER, 0.9), 4.0, true)
			elif h.locked and h.focus > 0.9:
				_on.draw_arc(at, r + 5.0, 0, TAU, 40, GOLD, 4.0, true)
		var c := Color(PAPER, 0.95)
		match n:
			"fire", "fire_l":
				# One round, standing on its base.
				var k: float = b[n][1] / 54.0
				_on.draw_colored_polygon([at + Vector2(-8, -6) * k, at + Vector2(-6, -18) * k, at + Vector2(0, -28) * k, at + Vector2(6, -18) * k, at + Vector2(8, -6) * k], c)
				_on.draw_rect(Rect2(at + Vector2(-9, -2) * k, Vector2(18, 24) * k), c)
				_on.draw_rect(Rect2(at + Vector2(-11, 24) * k, Vector2(22, 4) * k), c)
			"map":
				_on.draw_polyline([at + Vector2(-13, -8), at + Vector2(-4, -12), at + Vector2(5, -8), at + Vector2(14, -12), at + Vector2(14, 8), at + Vector2(5, 12), at + Vector2(-4, 8), at + Vector2(-13, 12), at + Vector2(-13, -8)], c, 2.5, true)
				_on.draw_line(at + Vector2(-4, -12), at + Vector2(-4, 8), c, 2.0, true)
				_on.draw_line(at + Vector2(5, -8), at + Vector2(5, 12), c, 2.0, true)
			"ord_go":
				if game.holding():
					_icon_walk(at, c)
				else:
					# Stay: an open hand.
					_act_icon(at + Vector2(1, 3), c, true)
			"ord_hit":
				_on.draw_arc(at, 12.0, 0, TAU, 28, BLOOD.lightened(0.2), 3.0, true)
				for v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					_on.draw_line(at + v * 6.0, at + v * 19.0, c, 3.0, true)
			"pause":
				_on.draw_rect(Rect2(at + Vector2(-8, -9), Vector2(5, 18)), c)
				_on.draw_rect(Rect2(at + Vector2(3, -9), Vector2(5, 18)), c)
			"low":
				# A man on one knee.
				_on.draw_circle(at + Vector2(4, -17), 5.5, c)
				_on.draw_polyline([at + Vector2(3, -10), at + Vector2(-4, 4), at + Vector2(9, 5), at + Vector2(9, 18)], c, 5.0, true)
				_on.draw_polyline([at + Vector2(-4, 4), at + Vector2(-4, 17), at + Vector2(-15, 17)], c, 5.0, true)
				_on.draw_line(at + Vector2(2, -7), at + Vector2(15, -3), c, 4.0, true)
			"roll":
				_on.draw_arc(at, 13.0, -0.4, 4.4, 24, c, 4.0, true)
				var tip := at + Vector2.from_angle(-0.4) * 13.0
				_on.draw_colored_polygon([tip + Vector2(-8, 1), tip + Vector2(8, 1), tip + Vector2(1, 11)], c)
			"load":
				for i in 3:
					var x := at + Vector2(-11 + i * 9, 0)
					_on.draw_rect(Rect2(x + Vector2(-2.5, -4), Vector2(6, 15)), c)
					_on.draw_colored_polygon([x + Vector2(-2.5, -5), x + Vector2(0.5, -14), x + Vector2(3.5, -5)], c)
			"grenade":
				_on.draw_circle(at + Vector2(-3, 5), 10.0, c)
				_on.draw_rect(Rect2(at + Vector2(-6, -10), Vector2(7, 7)), c)
				_on.draw_polyline([at + Vector2(1, -9), at + Vector2(10, -6), at + Vector2(11, 4)], c, 2.5, true)
				_count(at, r, h.grenades)
			"bandage":
				_on.draw_rect(Rect2(at + Vector2(-4.5, -14), Vector2(9, 28)), BLOOD.lightened(0.1))
				_on.draw_rect(Rect2(at + Vector2(-14, -4.5), Vector2(28, 9)), BLOOD.lightened(0.1))
				_count(at, r, h.bandages)
			"swap":
				for s: float in [-1.0, 1.0]:
					_on.draw_line(at + Vector2(-13, 6 * s), at + Vector2(13, 6 * s), c, 3.5, true)
					var e := at + Vector2(14 * s, 6 * s)
					_on.draw_colored_polygon([e + Vector2(4 * s, 0), e + Vector2(-6 * s, -7), e + Vector2(-6 * s, 7)], c)
			"act":
				_act_icon(at, c)
				_text(at + Vector2(0, r + 24.0), Tr.t(game.action.key) + ("" if touch else "  [E]"), 21, PAPER, HORIZONTAL_ALIGNMENT_CENTER, -1, true)


func _act_icon(at: Vector2, c: Color, hand := false) -> void:
	match "" if hand else game.action.key:
		"do_knife":
			_on.draw_colored_polygon([at + Vector2(-4, 4), at + Vector2(16, -20), at + Vector2(4, 11)], c)
			_on.draw_line(at + Vector2(-3, 7), at + Vector2(-15, 19), c, 7.0, true)
			_on.draw_line(at + Vector2(-8, 0), at + Vector2(6, 13), c, 4.0, true)
		"do_talk", "do_read":
			_on.draw_rect(Rect2(at + Vector2(-17, -15), Vector2(34, 23)), c)
			_on.draw_colored_polygon([at + Vector2(-9, 7), at + Vector2(3, 7), at + Vector2(-9, 18)], c)
			for i in 2:
				_on.draw_line(at + Vector2(-11, -8 + i * 8), at + Vector2(11, -8 + i * 8), INK, 2.5)
		"do_charge":
			for i in 3:
				_on.draw_rect(Rect2(at + Vector2(-16 + i * 11, -6), Vector2(9, 22)), c)
			_on.draw_polyline([at + Vector2(0, -6), at + Vector2(3, -15), at + Vector2(12, -18)], c, 2.5, true)
		"do_free":
			_on.draw_rect(Rect2(at + Vector2(-13, -3), Vector2(26, 19)), c)
			_on.draw_arc(at + Vector2(0, -4), 9.0, PI, TAU, 16, c, 4.5, true)
		_:
			# An open hand.
			_on.draw_rect(Rect2(at + Vector2(-10, -1), Vector2(20, 16)), c)
			for i in 4:
				_on.draw_line(at + Vector2(-8 + i * 5.4, 0), at + Vector2(-8 + i * 5.4, -14 + absf(i - 1.5) * 2.5), c, 4.2, true)
			_on.draw_line(at + Vector2(-9, 9), at + Vector2(-17, 0), c, 4.6, true)


func _count(at: Vector2, r: float, n: int) -> void:
	var p := at + Vector2(r * 0.72, -r * 0.72)
	_on.draw_circle(p, 11.0, SAND)
	_on.draw_string(_bold, p + Vector2(-5, 6), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)

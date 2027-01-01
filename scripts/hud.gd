class_name Hud
extends Control
## Everything on the glass: the two thumb sticks, the buttons, goals, warnings and the story lines.
## The right thumb only aims. Shooting has its own buttons: a big one by the right thumb, and a
## second one on the left for a finger that is free while both thumbs are busy.

signal pause_pressed
signal map_pressed

const INK := Look.CARBON
const PAPER := Look.BONE
const SAND := Look.GOAL
const BLOOD := Look.SIGNAL
const GLASS := Look.CARBON
const GOLD := Look.GOAL
const RING := 78.0
## How dark the places behind words and numbers are.
const DEEP := 0.72
## The gun stays up this long after the aiming thumb lifts, so the same thumb can go and fire.
const AIM_STAYS := 1.6

var game: Game
var touch := true
var countdown := -1.0
var quiet := false

var _tongue := ""
## Where the task at the top ends, and how far down the hints begin so as not to touch it.
var _task_end := 0.0
var _hint_y := 54.0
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
## What is in the hand: "grenade" or "stone".
var _gren_what := "grenade"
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
## What his rounds have done: {at, t, dead, head}.
var _strikes: Array[Dictionary] = []
var _letter := ""
var _speaker := ""
var _words := ""
var _far_t := {}
var _spots: Array[Vector3] = []
var _spots_at := -1
var _line_t := 0.0
var _talk_k := 0.0
var _time := 0.0
var _label: Label
var _letter_label: Label
var _safe := Rect2()
var _fade: GradientTexture2D
var _shade: GradientTexture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_label = _text_box(24)
	_letter_label = _text_box(28, "hand")
	_letter_label.add_theme_color_override("font_color", Color(0.17, 0.19, 0.24))
	for f in ResourceLoader.list_directory("res://ui/icons/"):
		if f.ends_with(".svg"):
			Look.pic("icons/" + f)
	for g: String in Person.GUNS:
		Look.pic("items/%s_line.png" % g)
	_fade = GradientTexture2D.new()
	_fade.gradient = Gradient.new()
	_fade.gradient.offsets = PackedFloat32Array([0.0, 0.28, 0.72, 1.0])
	_fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	_fade.width = 128
	_fade.height = 4
	_shade = GradientTexture2D.new()
	_shade.fill = GradientTexture2D.FILL_RADIAL
	_shade.fill_from = Vector2(0.5, 0.5)
	_shade.fill_to = Vector2(1.06, 1.06)
	_shade.width = 128
	_shade.height = 128
	_shade.gradient = Gradient.new()
	_shade.gradient.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	_shade.gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.01, 0.015, 0.03, 0.62)])
	# The corners of the picture are a little darker, as through a lens.
	var lens := TextureRect.new()
	lens.texture = _shade
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.stretch_mode = TextureRect.STRETCH_SCALE
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.show_behind_parent = true
	lens.visible = Quality.STEPS[Quality.step].fine
	add_child(lens)
	move_child(lens, 0)
	for n: String in ["state", "pad", "stick_r", "stick_l", "arc", "ring"]:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		move_child(c, 0)
		_parts[n] = {"node": c, "key": null}
		c.draw.connect(_draw_part.bind(n, c))
	get_viewport().size_changed.connect(_fit)
	_fit()


func _text_box(size_px: int, kind := "body") -> Label:
	var l := Look.label("", size_px, Look.BONE, kind)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.visible = false
	add_child(l)
	return l


## Keeps clear of round corners and the camera hole.
func _fit() -> void:
	_safe = safe_glass(self)


static func safe_glass(c: Control) -> Rect2:
	var view := c.get_viewport_rect().size
	var r := Rect2(Vector2.ZERO, view).grow_individual(-26, -18, -26, -18)
	if OS.has_feature("mobile"):
		var win := Vector2(DisplayServer.window_get_size())
		var s := DisplayServer.get_display_safe_area()
		var k := view.x / maxf(win.x, 1.0)
		var side := maxf(maxf(s.position.x * k, (win.x - s.end.x) * k), 26.0)
		r = Rect2(side, 18, view.x - side * 2.0, view.y - 36)
	return r


# ---------------------------------------------------------------- buttons

## What can be pressed now: name -> [place, half width, how solid]. A finger gets the player's own arrangement.
func _buttons() -> Dictionary:
	var own := Layout.all(_safe)
	var b := {"pause": own.pause, "map": own.map}
	if Quality.mini:
		b["mini"] = own.mini
	if touch:
		for n: String in ["fire", "fire_l", "low", "roll", "load", "grenade", "stone", "bandage"]:
			b[n] = own[n]
	if touch:
		b["view"] = own.view
		if Quality.view == "behind":
			b["aim"] = own.aim
	if game and game.hero and touch and game.followers().size():
		b["ord_go"] = own.ord_go
		if game.companion:
			b["ord_hit"] = own.ord_hit
	if game and game.hero and game.hero.guns.size() > 1:
		b["swap"] = own.swap if touch else [_safe.end - Vector2(60, 40), 34.0, 1.0]
	if game and (game.hauling.size() or game.body_at_hand.size()):
		b["body"] = own.body if touch else [Vector2(size.x * 0.5 - 96.0, _safe.end.y - 170), 31.0, 1.0]
	if game and not game.action.is_empty():
		b["act"] = own.act if touch else [Vector2(size.x * 0.5, _safe.end.y - 170), 44.0, 1.0]
	return b


func _shown_button(n: String) -> bool:
	var h := game.hero
	match n:
		"fire", "fire_l", "aim":
			return h.gun != ""
		"roll", "load":
			return h.gun != "" and (n == "roll" or h.can_reload() or h.reloading > 0.0)
		"grenade":
			return h.grenades > 0
		"bandage":
			return h.bandages > 0 and (h.hp < h.max_hp - 5.0 or game.bleeding)
	return true


func _hit(at: Vector2) -> String:
	var b := _buttons()
	for n: String in b.keys():
		if not _shown_button(n):
			b.erase(n)
	return nearest(b, at)


## The button under a finger. Where two reach the same spot, the one whose middle is closer.
static func nearest(b: Dictionary, at: Vector2) -> String:
	var best := 1.0
	var who := ""
	for n: String in b:
		var k: float = at.distance_to(b[n][0]) / (b[n][1] + 16.0)
		if k < best:
			best = k
			who = n
	return who


func _do(n: String) -> void:
	_press[n] = 1.0
	var h := game.hero
	if n == "pause":
		pause_pressed.emit()
		return
	if n == "map" or n == "mini":
		map_pressed.emit()
		return
	if not h.alive or game.talking:
		return
	match n:
		"view": change_view()
		"aim":
			game.behind.aim = not game.behind.aim
			if game.behind.aim:
				game.behind.grab()
		"low": h.toggle_low()
		"roll": h.roll()
		"load": h.reload()
		"grenade": h.throw_grenade()
		"stone": h.throw_stone()
		"bandage": h.bandage()
		"swap": h.swap()
		"act": game.act()
		"body": game.haul()
		"ord_go": game.order("go")
		"ord_hit": game.order("hit")


## From above to over his shoulder and back: a test, so that both can be held against each other at the same spot.
func change_view() -> void:
	Quality.set_view("above" if Quality.view == "behind" else "behind")
	Sfx.ui("tap")
	_right = -1
	_aim_keep = 0.0
	game.behind.change()
	toast(Tr.t("view_" + Quality.view))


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
			if (b == "grenade" or b == "stone") and game.hero.alive and not game.talking:
				_gren = event.index
				_gren_at = event.position
				_gren_now = event.position
				_gren_out = false
				_gren_what = b
				_press[b] = 1.0
				return
			if b == "aim" and not game.talking:
				_do(b)
				# The same thumb goes on turning the eye.
				if _right < 0:
					_right = event.index
					_right_at = event.position
					_right_now = event.position
				return
			if b != "" and not b.begins_with("fire"):
				_do(b)
				return
			if game.talking:
				game.skip_line()
				return
			var walks: bool = event.position.x > size.x * 0.55 if Layout.mirror else event.position.x < size.x * 0.45
			if walks:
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
				var to := _gren_to() if _gren_out else Vector3.INF
				if not _gren_out or to != Vector3.INF:
					if _gren_what == "stone":
						game.hero.throw_stone(to)
					else:
						game.hero.throw_grenade(to)
	elif event is InputEventScreenDrag:
		if game.behind.active() and (event.index == _fire or event.index == _right):
			game.behind.turn(event.position - (_fire_now if event.index == _fire else _right_now))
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
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and not touch and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		game.behind.turn(event.relative * 0.55)
	elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		touch = false
		if _letter != "":
			_letter = ""
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if game.talking:
				game.skip_line()
			elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				var b := _hit(event.position)
				if b in ["pause", "swap", "map", "mini", "body"]:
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
			KEY_T: _do("stone")
			KEY_H: _do("bandage")
			KEY_Q: _do("swap")
			KEY_E, KEY_F:
				if not game.action.is_empty():
					_do("act")
			KEY_Z: game.haul()
			KEY_P: _do("view")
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
	if game.behind.active():
		d = game.behind.to_land(d)
	return game.data.on_ground(game.hero.global_position + Vector3(d.x, 0, d.y).normalized() * far)


## A finger lands on a fire button. If nothing is aimed at, the gun goes to whoever is in front.
func _pull() -> void:
	_due = 0.6
	_due_shots = game.hero.shots
	_press[_fire_name] = 1.0
	if _aim_keep <= 0.0:
		_aim_dir = game.hero.guess_dir()
		if not game.behind.aim:
			game.behind.grab()
	_aim_keep = maxf(_aim_keep, 0.9)


## Something else has the whole glass: the mouse belongs to it.
func hands_full() -> bool:
	return _letter != ""


## Over the shoulder: the left thumb walks as the eye looks, the right one only turns the eye, and the gun points at the cross.
func _controls_behind(delta: float) -> void:
	var h := game.hero
	var v := game.behind
	var go := Vector2.ZERO
	var fire := false
	if touch:
		var l := (_left_now - _left_at) / RING if _left >= 0 else Vector2.ZERO
		go = l.limit_length(1.0) if l.length() > 0.14 else Vector2.ZERO
		h.sprint = l.length() > 1.28
		if h.shots > _due_shots:
			_due = 0.0
		_due = maxf(_due - delta, 0.0)
		fire = _fire >= 0 or _due > 0.0
	else:
		go = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length(1.0)
		h.sprint = Input.is_physical_key_pressed(KEY_SHIFT)
		fire = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		var was := v.aim
		v.aim = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if v.aim and not was:
			v.grab()
	fire = fire and not game.talking
	if h.gun == "" or h.seated:
		v.aim = false
	_aim_keep = 1.1 if fire else maxf(_aim_keep - delta, 0.0)
	if h.sprint and go.y < -0.3 and not fire:
		# Running ahead: the gun comes down.
		_aim_keep = 0.0
		v.aim = false
	h.stick = v.to_land(go)
	h.steer = true
	h.aim_stick = Vector2(-sin(v.yaw), -cos(v.yaw)) if v.aim or _aim_keep > 0.0 else Vector2.ZERO
	h.trigger = fire
	h.mouse_point = Vector3.INF


func _controls(delta: float) -> void:
	if game.behind.active():
		_controls_behind(delta)
		return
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
		Quality.buzz(45, 1.0)


## A round of his has gone home. Told after the damage is done.
func strike(who: Person, at: Vector3, head: bool) -> void:
	if not is_instance_valid(who):
		return
	var dead := not who.alive
	for q in _strikes:
		# Pellets of one blast, or a burst: one mark for one man.
		if q.who == who and q.t < 0.10 and q.dead == dead:
			return
	_strikes.append({"who": who, "at": at, "t": 0.0, "dead": dead, "head": head})
	Sfx.mark("kill_mark" if dead else "hit_mark")
	if touch and dead:
		Quality.buzz(34, 0.8)


## The gun has gone off in his hands.
func recoil(gun: String) -> void:
	if touch:
		match gun:
			"rifle", "scoped": Quality.buzz(26, 0.9)
			"silent": Quality.buzz(10, 0.4)
			"lmg": Quality.buzz(14, 0.55)
			_: Quality.buzz(11, 0.4)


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
	if not _busy_top():
		_hint_t = maxf(_hint_t - delta, 0.0)
	_line_t += delta
	_lock_t += delta
	_talk_k = move_toward(_talk_k, 1.0 if game.talking and not game.filming else 0.0, delta * 3.5)
	for q in _toasts:
		q.t += delta
	_toasts = _toasts.filter(func(q: Dictionary) -> bool: return q.t < 3.0)
	for q in _hurts:
		q.t -= delta * 0.8
	_hurts = _hurts.filter(func(q: Dictionary) -> bool: return q.t > 0.0)
	for q in _strikes:
		q.t += delta
	_strikes = _strikes.filter(func(q: Dictionary) -> bool: return q.t < (0.42 if q.dead else 0.22))
	for n: String in _press:
		_press[n] = maxf(_press[n] - delta * 4.0, 0.0)
	_hp_shown = lerpf(_hp_shown, maxf(game.hero.hp, 0.0) / game.hero.max_hp, 1.0 - exp(-8.0 * delta))
	if not has_meta("bot"):
		_controls(delta)
	_boxes()
	_refresh()
	_lay_paper(Quality.mini and _letter == "" and game.hero.alive and _talk_k <= 0.01 and size.y >= 300.0)
	queue_redraw()


func _boxes() -> void:
	var s := size
	if _tongue != Tr.lang:
		_tongue = Tr.lang
		_label.add_theme_font_override("font", Look.font("body"))
		_letter_label.add_theme_font_override("font", Look.font("hand"))
	_label.visible = _words != ""
	if _label.visible:
		_label.text = _words
		_label.size = Vector2(minf(860.0, s.x - 80.0), 78)
		_label.position = Vector2((s.x - _label.size.x) * 0.5, s.y - 88)
		_label.visible_ratio = clampf(_line_t * 34.0 / maxf(_words.length(), 1.0), 0.0, 1.0)
	_letter_label.visible = _letter != ""
	if _letter_label.visible:
		_letter_label.text = _letter
		_letter_label.size = Vector2(560, 300)
		_letter_label.position = s * 0.5 - _letter_label.size * 0.5


# ---------------------------------------------------------------- drawing

## at: where the letters stand, not their middle.
func _text(at: Vector2, text: String, px: int, colour: Color, align := HORIZONTAL_ALIGNMENT_LEFT, _wide := -1.0, bold := false) -> void:
	var f := Look.font("strong" if bold else "body")
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := at.x - w * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (1.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	_on.draw_string_outline(f, Vector2(x, at.y + 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(Look.CARBON, colour.a * 0.55))
	_on.draw_string(f, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)


## A flat dark place behind words, so that they can be read on grass and on stone.
func _plate(r: Rect2, a := 0.62) -> void:
	_on.draw_rect(r, Color(Look.CARBON, a))


## A dark band across the picture that fades at both ends, with a thin line above and below.
func _band(at: Vector2, wide: float, high: float, a: float) -> void:
	var r := Rect2(at.x - wide * 0.5, at.y - high * 0.5, wide, high)
	_on.draw_texture_rect(_fade, r, false, Color(Look.CARBON, 0.86 * a))
	for y: float in [r.position.y, r.end.y - 1.5]:
		_on.draw_texture_rect(_fade, Rect2(r.position.x, y, wide, 1.5), false, Color(Look.BONE, 0.8 * a))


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
		"arc": [show and touch and not game.behind.active() and h.gun != "" and rr.length() > RING * 0.22, h.locked != null],
		"pad": [show, btn, Layout.count, ceili(clampf(h.cool / _cycle(), 0.0, 1.0) * 14.0), h.locked != null and h.focus > 0.9, h.low, h.grenades, h.bandages, h._stone > 0.0, game.holding(), _fire, h.trigger, touch, game.behind.aim, game.action.get("key", ""), game.action.get("text", ""), Tr.lang],
		"state": [show, roundi(_hp_shown * 230.0), h.gun, h.in_mag, h.spare, h.seated, roundi(h.reloading * 40.0), h.hidden, game.light_sign(), game.ward_sign(), game.guise_sign(), _goal, game.side_line(), _goal_t < 0.6, minf(_goal_t, 0.6), size, _safe, Tr.lang,
			Quality.report() if Quality.show_fps and Engine.get_process_frames() % 15 == 0 else (_parts["state"].key[-1] if Quality.show_fps and _parts["state"].key else "")],
		"ring": [show and touch, _left_at if _left >= 0 else Vector2.INF, _right_at if _right >= 0 else Vector2.INF, ll != Vector2.ZERO, rr != Vector2.ZERO, ll.length() > RING * 1.28, h.gun != "" and not game.behind.active(), size, _safe, Layout.count],
		"stick_l": [show and touch, _left >= 0 or ll != Vector2.ZERO],
		"stick_r": [show and touch and not game.behind.active() and h.gun != "", _right >= 0 or rr != Vector2.ZERO],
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
			if p.key[6]:
				_ring(p.key[2] if p.key[2] != Vector2.INF else _rest_r(), p.key[4], false)
		"arc":
			var ac := BLOOD.lightened(0.15) if p.key[1] else PAPER
			_on.draw_arc(Vector2.ZERO, RING, -0.36, 0.36, 20, Color(ac, 0.95), 4.0, true)
			_on.draw_colored_polygon([Vector2(RING + 14, 0), Vector2(RING + 6, -6), Vector2(RING + 6, 6)], Color(ac, 0.95))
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
		_strike_marks()
		_marks()
		_warnings()
		_goal_arrow()
		if Quality.mini and _letter == "":
			_mini()
	if _talk_k > 0.01:
		var hh := 138.0 * smoothstep(0.0, 1.0, _talk_k)
		_on.draw_rect(Rect2(0, 0, size.x, hh * 0.44), Color(INK, 0.95))
		_on.draw_rect(Rect2(0, size.y - hh, size.x, hh), Color(INK, 0.95))
		if _speaker != "":
			Look.say(_on, Vector2(size.x * 0.5, size.y - hh + 27.0), _speaker, 22, Look.ASH, 0, "strong")
	else:
		_toast_lines()
	_ward()
	_draw_hint()
	if countdown >= 0.0:
		Look.say_out(_on, Vector2(size.x * 0.5, 138), "%.1f" % countdown, 66, BLOOD if fmod(countdown, 1.0) > 0.5 else PAPER, 0, "num")
	if _letter != "":
		var r := Vector2(748, 460)
		_on.draw_rect(Rect2(Vector2.ZERO, size), Color(Look.CARBON, 0.72))
		_on.draw_set_transform(size * 0.5, -0.014)
		_on.draw_texture_rect(Look.pic("letter.png"), Rect2(-r * 0.5 + Vector2(5, 10), r), false, Color(0, 0, 0, 0.4))
		_on.draw_texture_rect(Look.pic("letter.png"), Rect2(-r * 0.5, r), false)
		_on.draw_set_transform(Vector2.ZERO)


func _vignette() -> void:
	var low := 1.0 - clampf(_hp_shown / 0.45, 0.0, 1.0)
	var pulse := low * (0.75 + 0.25 * sin(_time * 5.0))
	for q in _hurts:
		pulse = maxf(pulse, q.t * 0.6)
	if game.hero.hidden:
		_edge(Color(0.02, 0.05, 0.02, 0.30), 130.0)
	if pulse > 0.01:
		_edge(Color(0.50, 0.03, 0.0, 0.40 * pulse), 150.0)
	var mid := size * 0.5
	for q in _hurts:
		var d: Vector3 = q.from - game.hero.global_position
		var a := _seen_way(Vector2(d.x, d.z)).angle()
		_on.draw_arc(mid, 150.0, a - 0.28, a + 0.28, 14, Color(BLOOD, q.t * 0.85), 9.0, true)


func _edge(c: Color, w: float) -> void:
	var clear := Color(c, 0.0)
	var s := size
	_on.draw_polygon([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x - w, w), Vector2(w, w)], [c, c, clear, clear])
	_on.draw_polygon([Vector2(0, s.y), Vector2(s.x, s.y), Vector2(s.x - w, s.y - w), Vector2(w, s.y - w)], [c, c, clear, clear])
	_on.draw_polygon([Vector2.ZERO, Vector2(w, w), Vector2(w, s.y - w), Vector2(0, s.y)], [c, clear, clear, c])
	_on.draw_polygon([Vector2(s.x, 0), Vector2(s.x - w, w), Vector2(s.x - w, s.y - w), Vector2(s.x, s.y)], [c, clear, clear, c])


func _to_screen(p: Vector3) -> Vector2:
	if game.behind.active():
		# What is beside or behind the eye has no place on the glass: it is pushed just before it, which puts it far outside on the right side.
		var c := game.camera.global_transform.affine_inverse() * p
		if c.z > -0.12:
			c.z = -0.12
			return game.camera.unproject_position(game.camera.global_transform * c)
	return game.camera.unproject_position(p)


## A way in the land as it lies on the glass.
func _seen_way(v: Vector2) -> Vector2:
	return game.behind.to_glass(v) if game.behind.active() else v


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
		_on.draw_polyline(line, Color(Look.CARBON, 0.45), 6.0, true)
		_on.draw_polyline(line, Look.BONE, 3.0, true)
		_circle(to, 5.2 if _gren_what == "grenade" else Game.STONE_HEARD, Color(Look.BONE, 0.85 if _gren_what == "grenade" else 0.45), 2.5)
		_on.draw_circle(_to_screen(to), 5.0, Look.BONE)
	for n in game.nades:
		if n.foe:
			var pulse := 0.65 + 0.35 * sin(_time * 14.0)
			_circle(n.at, n.reach, Color(Look.SIGNAL.lightened(0.12), pulse), 3.5)
			_alarm(_to_screen(n.at), 1.25)


## A red disc with an exclamation mark.
func _alarm(at: Vector2, big := 1.0) -> void:
	_on.draw_circle(at, 14.0 * big, Color(Look.CARBON, 0.75), true, -1.0, true)
	_on.draw_circle(at, 11.5 * big, Look.SIGNAL, true, -1.0, true)
	Look.say(_on, at, "!", int(19 * big), Look.BONE, 0, "num")


func _cycle() -> float:
	var h := game.hero
	return maxf(Person.GUNS[h.gun].cycle * h.pace_of("bolt"), 0.3) if h.gun != "" else 1.0


## The gun has just taken hold of someone.
func locked_on() -> void:
	_lock_t = 0.0
	if touch and not has_meta("bot"):
		Quality.buzz(14, 0.35)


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
	if game.behind.active():
		_cross()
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


## The cross in the middle: four strokes that close as the gun steadies, red on a man, gold when the round will sit.
func _cross() -> void:
	var h := game.hero
	if h.seated or game.hauling.size():
		return
	var mid := size * 0.5
	var up := h.aiming and h.figure.hold._aim > 0.4
	var man := h.target if up else null
	var ready := h.cool <= 0.0 and h.reloading <= 0.0 and h.in_mag > 0
	var c := Color(PAPER, 0.95 if up else 0.55)
	if man and man.alive:
		c = GOLD if h.focus > 0.9 and ready else Color(1.0, 0.27, 0.17)
	if up and not ready:
		c = Color(0.72, 0.70, 0.66, 0.9)
	var open := 9.0
	if up:
		# As wide as the rounds really scatter.
		open = clampf(tan(deg_to_rad(h.spread_now() * 0.5)) / tan(deg_to_rad(game.camera.fov * 0.5)) * size.y * 0.5, 5.0, 70.0) + 4.0
		var from := h.figure.hold.muzzle_position()
		var wall := game.ray(from, h.aim_point, 1)
		if not wall.is_empty() and not h.over and wall.position.distance_to(h.aim_point) > 0.7:
			# The barrel has something before it that the eye looks past.
			var e := _to_screen(wall.position)
			for k: float in [-1.0, 1.0]:
				_on.draw_line(e + Vector2(-8, -8 * k), e + Vector2(8, 8 * k), Color(INK, 0.6), 6.0, true)
				_on.draw_line(e + Vector2(-8, -8 * k), e + Vector2(8, 8 * k), Color(BLOOD.lightened(0.15), 0.95), 3.0, true)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_on.draw_line(mid + d * open, mid + d * (open + 11.0), Color(INK, 0.55 * c.a), 5.0, true)
		_on.draw_line(mid + d * open, mid + d * (open + 11.0), c, 2.4, true)
	_on.draw_circle(mid, 3.2, Color(INK, 0.55 * c.a))
	_on.draw_circle(mid, 2.0, c)
	if man and man.alive:
		_text(mid + Vector2(open + 20.0, -12.0), "%d m" % roundi(man.global_position.distance_to(h.global_position)), 16, Color(c, 0.95))


## Four short strokes round the place: white for a hit, red and wider for a man who will not get up, gold through the head.
func _strike_marks() -> void:
	for q in _strikes:
		if not game.in_view(q.at, 1.1):
			continue
		var long: float = 0.42 if q.dead else 0.22
		var k: float = q.t / long
		var a := 1.0 - k * k
		var c := BLOOD.lightened(0.18) if q.dead else PAPER
		if q.head:
			c = GOLD
		var open := lerpf(7.0, 13.0, 1.0 - pow(1.0 - k, 3.0)) * (1.45 if q.dead else 1.0)
		var arm := 12.0 if q.dead else 8.0
		var p := _to_screen(q.at)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := d.normalized()
			_on.draw_line(p + n * open, p + n * (open + arm), Color(INK, 0.55 * a), 6.0 if q.dead else 5.0, true)
			_on.draw_line(p + n * open, p + n * (open + arm), Color(c, a), 3.4 if q.dead else 2.4, true)


func _marks() -> void:
	for m in game.marks_near():
		if not game.in_view(m, 1.1):
			continue
		var p := _to_screen(m) + Vector2(0, sin(_time * 3.0) * 3.0)
		_on.draw_colored_polygon([p + Vector2(0, -9), p + Vector2(7, 0), p + Vector2(0, 9), p + Vector2(-7, 0)], Color(INK, 0.6))
		_on.draw_colored_polygon([p + Vector2(0, -6), p + Vector2(4.5, 0), p + Vector2(0, 6), p + Vector2(-4.5, 0)], PAPER)


func _warnings() -> void:
	var view := Rect2(Vector2.ZERO, size).grow(-10)
	var far: Array[Dictionary] = []
	for p in game.people:
		if not (p is Soldier) or not p.alive or not p.figure.visible:
			continue
		var s := p as Soldier
		var fight := s.mood == Soldier.Mood.FIGHT
		if s.notice < 0.06 and not fight and s.mood != Soldier.Mood.SEARCH:
			continue
		var at := _to_screen(s.global_position + Vector3(0, 2.15, 0))
		if not game.in_view(s.chest(), 0.97):
			_note_far(far, s, fight)
			continue
		at = at.clamp(view.position + Vector2(16, 30), view.end - Vector2(16, 6))
		if s.whistle > 0.0:
			# The officer has the whistle in his mouth: this is the time left to stop him.
			_on.draw_arc(at, 15.0, 0, TAU, 28, Color(INK, 0.6), 7.0, true)
			_on.draw_arc(at, 15.0, -PI * 0.5, -PI * 0.5 + TAU * (s.whistle / 3.4), 28, Look.BONE, 5.0, true)
			_alarm(at, 0.8)
		elif fight:
			_alarm(at)
			if s._duck > 0.2 and not (s is Dog) and s.kind != "gunner":
				# Rounds are passing close: he keeps his head down and does not shoot. The moment to move.
				_on.draw_circle(at + Vector2(27, 0), 12.0, Color(INK, 0.6), true, -1.0, true)
				_icon("pinned", at + Vector2(27, 0), 16.0, Color(Look.FRIEND, clampf(s._duck * 3.0, 0.0, 1.0)))
		else:
			var k := 1.0 if s.mood == Soldier.Mood.SEARCH else s.notice
			_on.draw_circle(at, 14.0, Color(INK, 0.75), true, -1.0, true)
			_on.draw_arc(at, 11.5, -PI * 0.5, -PI * 0.5 + TAU * k, 28, PAPER.lerp(BLOOD, clampf(k * 1.3 - 0.3, 0, 1)), 3.6, true)
			Look.say(_on, at, "?", 15, PAPER, 0, "num")


	_far_arrows(far)


## Someone the picture does not show is after the hero, or is about to be. Men in one direction share an arrow.
func _note_far(far: Array[Dictionary], s: Soldier, fight: bool) -> void:
	if fight and (s.foe != game.hero or s.lost > 6.0) or not fight and s.notice < 0.2:
		return
	var o := s.global_position - game.hero.global_position
	var d := Vector2(o.x, o.z).length()
	if d > 45.0:
		return
	var w := _seen_way(Vector2(o.x, o.z))
	var a := Vector2(w.x, w.y * 0.81).angle()
	for f in far:
		if f.fight == fight and absf(angle_difference(f.a, a)) < 0.22:
			f.n += 1
			if d < f.d:
				f.d = d
				f.a = a
			f.k = maxf(f.k, s.notice)
			return
	far.append({"a": a, "d": d, "n": 1, "fight": fight, "k": s.notice, "id": s.get_instance_id()})


## Red: he has seen you and is coming. Sand, filling up: he is making you out.
func _far_arrows(far: Array[Dictionary]) -> void:
	var fresh := {}
	var room := _safe.grow(-22.0)
	var from := _to_screen(game.hero.chest()).clamp(room.position + Vector2(80, 80), room.end - Vector2(80, 80))
	for f in far:
		fresh[f.id] = minf(float(_far_t.get(f.id, 0.0)) + get_process_delta_time(), 9.0)
		var dir := Vector2.from_angle(f.a)
		var go := INF
		if absf(dir.x) > 0.001:
			go = minf(go, ((room.end.x if dir.x > 0.0 else room.position.x) - from.x) / dir.x)
		if absf(dir.y) > 0.001:
			go = minf(go, ((room.end.y if dir.y > 0.0 else room.position.y) - from.y) / dir.y)
		# Not under a thumb.
		while go > 130.0 and covered(from + dir * go, 26.0):
			go -= 14.0
		var e := from + dir * go
		# No room towards the hero: aside, along the rim.
		for i in 16:
			if not covered(e, 26.0):
				break
			e.x += 14.0 if dir.x > 0.0 else -14.0
		var pop := 1.0 + 0.9 * exp(-7.0 * float(fresh[f.id]))
		var beat := 0.5 + 0.5 * sin(_time * 9.0)
		var big := lerpf(1.35, 0.95, clampf((f.d - 8.0) / 22.0, 0.0, 1.0)) * pop
		var n := dir.orthogonal()
		var c := BLOOD.lightened(0.10 + 0.14 * beat) if f.fight else PAPER
		var shape := func(at: Vector2, k: float) -> PackedVector2Array:
			return PackedVector2Array([at + dir * 21.0 * k, at - dir * 11.0 * k + n * 18.0 * k, at - dir * 4.0 * k, at - dir * 11.0 * k - n * 18.0 * k])
		if f.fight:
			_on.draw_circle(e, 40.0 * big, Color(BLOOD, 0.13 + 0.10 * beat), true, -1.0, true)
		var rim: PackedVector2Array = shape.call(e, big * 1.32)
		var body: PackedVector2Array = shape.call(e, big)
		_on.draw_colored_polygon(rim, Color(INK, 0.72))
		if f.fight:
			_on.draw_colored_polygon(body, c)
		else:
			_on.draw_colored_polygon(body, Color(c, 0.30))
			_on.draw_colored_polygon(shape.call(e - dir * 2.0 * (1.0 - f.k), maxf(big * f.k, 0.2)), c)
		body.append(body[0])
		_on.draw_polyline(body, Color(PAPER if f.fight else c, 0.85), 1.6, true)
		if f.n > 1:
			_text(e - dir * 34.0 * big + Vector2(0, 7), "%d" % f.n, 20, PAPER, HORIZONTAL_ALIGNMENT_CENTER, -1, true)
	_far_t = fresh


## Is this spot of the glass under a button or a stick?
func covered(at: Vector2, more := 0.0) -> bool:
	if not touch:
		return false
	if _spots_at != Engine.get_process_frames():
		_spots_at = Engine.get_process_frames()
		_spots.clear()
		var b := _buttons()
		for n: String in b:
			if _shown_button(n):
				_spots.append(Vector3(b[n][0].x, b[n][0].y, b[n][1]))
		for r: Vector2 in [_left_at if _left >= 0 else _rest_l(), _right_at if _right >= 0 else _rest_r()]:
			_spots.append(Vector3(r.x, r.y, RING))
	# The task at the top, health and rounds at the bottom.
	if Rect2(0, 0, _safe.position.x + 500.0, 66.0).grow(more).has_point(at) or _panel().grow(more).has_point(at):
		return true
	for s in _spots:
		if at.distance_to(Vector2(s.x, s.y)) < s.z + more:
			return true
	return false


## The comrade who is down: a cross over him, or at the rim towards him, louder as his time runs out.
func _ward() -> void:
	var c := game.ward()
	if c == null or c.bleed < 0.0 or game.talking:
		return
	var at := _to_screen(c.global_position + Vector3(0, 1.9, 0))
	# Clear of the task at the top and the buttons in its corner.
	var room := _safe.grow_individual(-60.0, -96.0, -60.0, -60.0)
	at = at.clamp(room.position, room.end)
	var beat := 0.5 + 0.5 * sin(_time * lerpf(14.0, 6.0, c.bleed / Comrade.BLEEDS))
	_on.draw_circle(at, 24.0 + 5.0 * beat, Color(BLOOD, 0.35), true, -1.0, true)
	_on.draw_circle(at, 18.0, Color(GLASS, 0.75), true, -1.0, true)
	_on.draw_arc(at, 20.0, -PI * 0.5, -PI * 0.5 + TAU * c.bleed / Comrade.BLEEDS, 32, BLOOD.lightened(0.2), 4.0, true)
	_icon("bandage", at, 22.0)


func _goal_arrow() -> void:
	if game.goal_at != Vector3.INF:
		_way_to(game.goal_at, SAND)
	if game.chart.pin != Vector3.INF and (game.goal_at == Vector3.INF or game.goal_at.distance_to(game.chart.pin) > 4.0):
		_way_to(game.chart.pin, PAPER)


func _way_to(to: Vector3, c_: Color) -> void:
	var g := to + Vector3(0, 1.6, 0)
	var d := Vector2(g.x - game.hero.global_position.x, g.z - game.hero.global_position.z).length()
	if d < 3.0:
		return
	var at := _to_screen(g)
	var mid := size * 0.5
	# It makes room for whatever is being said at the top.
	var top := 100.0 if _toasts.is_empty() and _hint_t <= 0.0 else 228.0
	var view := Rect2(Vector2(70, top), size - Vector2(140, top + 110.0))
	var inside := view.has_point(at) and not game.camera.is_position_behind(g)
	if inside:
		at.y += sin(_time * 3.0) * 4.0
		_on.draw_colored_polygon([at + Vector2(-10, -16), at + Vector2(10, -16), at], Color(INK, 0.6))
		_on.draw_colored_polygon([at + Vector2(-7, -14), at + Vector2(7, -14), at + Vector2(0, -3)], c_)
		_text(at + Vector2(0, -24), "%d m" % int(d), 17, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var w := _seen_way(Vector2(g.x - game.hero.global_position.x, g.z - game.hero.global_position.z))
		var dir := Vector2(w.x, w.y * 0.85).normalized()
		var c := view.get_center()
		var e := c + dir * minf(view.size.x * 0.5 / maxf(absf(dir.x), 0.01), view.size.y * 0.5 / maxf(absf(dir.y), 0.01))
		var n := dir.orthogonal()
		_on.draw_circle(e, 19.0, Color(GLASS, 0.42), true, -1.0, true)
		_on.draw_colored_polygon([e + dir * 11.0, e - dir * 6.5 + n * 8.0, e - dir * 2.5, e - dir * 6.5 - n * 8.0], c_)
		_text(e - dir * 40.0 + Vector2(0, 6), "%d m" % int(d), 17, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	if mid.x < 0:
		return


func _goal_text() -> void:
	if _goal == "":
		return
	var k := clampf(_goal_t * 2.0, 0.0, 1.0)
	var t := Tr.t(_goal)
	var w := Look.wide(t, 22, "strong")
	var r := Rect2(_safe.position.x, _safe.position.y + 2.0, w + 34.0, 40.0)
	_plate(r, DEEP * k)
	_on.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(Look.GOAL, k))
	Look.say(_on, Vector2(r.position.x + 18.0, r.get_center().y), t, 22, Color(Look.BONE, k), -1, "strong")
	var more := game.side_line()
	_task_end = r.end.x
	if more != "":
		_task_end = maxf(_task_end, r.position.x + Look.wide(more, 17) + 34.0)
		var q := Rect2(r.position.x, r.end.y + 3.0, Look.wide(more, 17) + 34.0, 31.0)
		_plate(q, 0.60)
		_on.draw_rect(Rect2(q.position, Vector2(4, q.size.y)), Color(Look.ASH, 0.8))
		Look.say(_on, Vector2(q.position.x + 18.0, q.get_center().y), more, 17, Look.BONE)


func _gem(at: Vector2, r: float, c: Color) -> void:
	_on.draw_colored_polygon([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)], c)


# ---------------------------------------------------------------- the small map

var _paper: Texture2D
var _mini_node: Control


## How many metres it shows from the middle to the rim.
func _mini_far() -> float:
	return 52.0


func _mini_spot(p: Vector3, at: Vector2, k: float) -> Vector2:
	var h := game.hero.get_global_transform_interpolated().origin
	return at + Vector2(p.x - h.x, p.z - h.z) * k


## What only one kind of land has on it.
func _mini_more(_at: Vector2, _r: float, _k: float) -> void:
	pass


## The circle they comb, as far as it is on this piece of the map. Out of it, unseen, and they give up.
func _mini_hunt(at: Vector2, r: float, k: float) -> void:
	if game.hunt.is_empty():
		return
	var mid := _mini_spot(game.hunt.at, at, k)
	var c := BLOOD if game.hunt.hot else SAND
	var fade := clampf(game.hunt.left / 6.0, 0.25, 1.0)
	var line := PackedVector2Array()
	for i in 49:
		line.append(at + (mid + Vector2.from_angle(TAU * i / 48.0) * game.hunt.r * k - at).limit_length(r - 1.0))
	var body := line.duplicate()
	body.remove_at(48)
	if Geometry2D.triangulate_polygon(body).size():
		_on.draw_colored_polygon(body, Color(c, 0.24 * fade))
	_on.draw_polyline(line, Color(c, 0.95 * fade), 2.4, true)


## The paper itself lies on a node of its own beneath the rest: in the open land a shader inks in what he has seen.
func _draw_mini_paper() -> void:
	if game == null or not is_instance_valid(game) or game.hero == null:
		return
	var own: Array = Layout.all(_safe).mini
	var r: float = own[1]
	var far := _mini_far()
	var h := game.hero.get_global_transform_interpolated().origin
	var d := game.data
	var ring := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 48:
		var v := Vector2.from_angle(TAU * i / 48.0)
		ring.append(own[0] + v * r)
		# Past the edge of the paper there is only its rim.
		uv.append(Vector2((h.x + v.x * far - d.origin.x) / d.size.x, (h.z + v.y * far - d.origin.y) / d.size.y).clamp(Vector2.ZERO, Vector2.ONE))
	_mini_node.draw_polygon(ring, [Color(1, 1, 1, 0.96 * own[2])], uv, _paper)


func _lay_paper(shown: bool) -> void:
	if _mini_node == null:
		_paper = load(MapView.picture(game))
		_mini_node = Control.new()
		_mini_node.show_behind_parent = true
		_mini_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if game is Land:
			_mini_node.material = game.chart.paper()
		_mini_node.draw.connect(_draw_mini_paper)
		add_child(_mini_node)
	_mini_node.visible = shown
	if shown:
		game.chart.ink_picture()
		_mini_node.queue_redraw()


## The way he drew, as far as it lies on this piece.
func _mini_pencil(at: Vector2, r: float, k: float) -> void:
	var way := game.chart.route
	for i in range(maxi(game.chart.walked, 0) + 1, way.size()):
		var a := _mini_spot(Vector3(way[i - 1].x, 0, way[i - 1].y), at, k)
		var b := _mini_spot(Vector3(way[i].x, 0, way[i].y), at, k)
		if a.distance_to(at) < r - 3.0 and b.distance_to(at) < r - 3.0:
			_on.draw_line(a, b, MapView.PENCIL, 3.2, true)


## A round piece of the sheet in the ring of a compass, with the hero in the middle. North is up, as on the screen. Soldiers
## are on it when the player could know of them: they stand in the picture, or they are after him.
func _mini() -> void:
	var own: Array = Layout.all(_safe).mini
	var at: Vector2 = own[0]
	var r: float = own[1]
	var see: float = own[2]
	var k := r / _mini_far()
	_on.draw_arc(at, r + 4.0, 0, TAU, 72, Color(Look.CARBON, 0.80 * see), 10.0, true)
	for i in 24:
		var v := Vector2.from_angle(TAU * i / 24.0)
		var big := i % 6 == 0
		_on.draw_line(at + v * (r + (2.0 if big else 4.0)), at + v * (r + 7.0), Color(Look.BONE, (0.95 if big else 0.42) * see), 2.0 if big else 1.2, true)
	_mini_hunt(at, r, k)
	_mini_pencil(at, r, k)
	_mini_more(at, r, k)
	for p in game.people:
		if p == game.hero or not p.alive or not p.figure.visible:
			continue
		var q := _mini_spot(p.global_position, at, k)
		var off := (q - at).length()
		var c := MapView.LEAF.lightened(0.15)
		if p is Beast:
			if not game.in_view(p.chest()):
				continue
			c = MapView.SAND
		if p is Soldier:
			var s := p as Soldier
			var after := s.mood == Soldier.Mood.FIGHT and s.foe == game.hero
			if not after and not game.in_view(p.chest()) and game.told_t <= 0.0 and not game.marked(p):
				continue
			c = Look.SIGNAL if after or s.mood == Soldier.Mood.SEARCH else Color(0.62, 0.30, 0.20)
			if off > r - 5.0:
				if not after and not game.marked(p):
					continue
				q = at + (q - at) * (r - 5.0) / off
		elif p is Stranger and p.bond != "ally":
			if not game.in_view(p.chest()):
				continue
			c = Look.SIGNAL if p.bond == "foe" else Color(0.45, 0.52, DEEP)
			if off > r - 5.0:
				continue
		elif off > r - 5.0:
			q = at + (q - at) * (r - 5.0) / off
		_on.draw_circle(q, 4.6, Look.BONE, true, -1.0, true)
		_on.draw_circle(q, 3.4, c, true, -1.0, true)
	if game.goal_at != Vector3.INF:
		var g := _mini_spot(game.goal_at, at, k)
		if g.distance_to(at) > r - 7.0:
			g = at + (g - at).normalized() * (r - 7.0)
		_gem(g, 7.5, Look.CARBON)
		_gem(g, 5.2, Look.GOAL)
	if game.chart.pin != Vector3.INF:
		var q := at + (_mini_spot(game.chart.pin, at, k) - at).limit_length(r - 8.0)
		_on.draw_circle(q, 7.0, Look.BONE, true, -1.0, true)
		_on.draw_circle(q, 5.0, MapView.PENCIL, true, -1.0, true)
	var v := Vector2(-sin(game.hero._yaw), -cos(game.hero._yaw))
	if game.behind.active():
		# Where the eye looks.
		v = Vector2(-sin(game.behind.yaw), -cos(game.behind.yaw))
		_on.draw_colored_polygon([at, at + v.rotated(-0.75) * (r - 4.0), at + v.rotated(-0.38) * (r - 3.0), at + v * (r - 3.0), at + v.rotated(0.38) * (r - 3.0), at + v.rotated(0.75) * (r - 4.0)], Color(Look.BONE, 0.20))
	var n := v.orthogonal()
	_on.draw_colored_polygon([at + v * 12.0, at - v * 8.5 + n * 8.5, at - v * 4.0, at - v * 8.5 - n * 8.5], Look.BONE)
	_on.draw_colored_polygon([at + v * 8.5, at - v * 5.6 + n * 5.4, at - v * 2.4, at - v * 5.6 - n * 5.4], Look.CARBON)


func _bar(r: Rect2, c: Color) -> void:
	_on.draw_rect(r, c)


func _icon(n: String, at: Vector2, size_px: float, c := Look.BONE) -> void:
	Look.icon(_on, n, at, size_px, c)


## The place at the foot of the glass that says how he is and what is in his hands.
func _panel() -> Rect2:
	return Rect2(size.x * 0.5 - 150.0, _safe.end.y - 62.0, 300.0, 66.0)


func _status() -> void:
	var h := game.hero
	var p := _panel()
	var armed := h.gun != "" and not h.seated
	if not h.seated:
		# In a seat the dial brings its own.
		_plate(p if armed else Rect2(p.position + Vector2(0, 42), Vector2(p.size.x, 24)), DEEP)
	# Health: only loud when it matters.
	var bar := Rect2(p.position.x + 14.0, p.end.y - 16.0, p.size.x - 28.0, 6.0)
	Look.gauge(_on, bar, _hp_shown, Look.SIGNAL.lightened(0.08) if _hp_shown < 0.34 else Look.BONE, 4, 0.0)
	if armed:
		var mag: int = Person.GUNS[h.gun].mag
		var y := p.position.y + 25.0
		var low := h.in_mag <= mag / 5
		# The gun itself. While he loads it fills up again from its muzzle.
		var pic := Look.pic("items/%s_line.png" % h.gun)
		var long := 104.0 if not h.gun in ["pistol", "silent"] else (58.0 if h.gun == "pistol" else 72.0)
		var g := Rect2(p.position.x + 14.0, y - long * pic.get_height() / pic.get_width() * 0.5, long, long * pic.get_height() / pic.get_width())
		var full := 1.0
		if h.reloading > 0.0:
			full = clampf(1.0 - h.reloading / (Person.GUNS[h.gun].reload * h.pace_of("load")), 0.0, 1.0)
			_on.draw_texture_rect(pic, g, false, Color(Look.BONE, 0.26))
		_on.draw_texture_rect_region(pic, Rect2(g.position, Vector2(g.size.x * full, g.size.y)), Rect2(0, 0, pic.get_width() * full, pic.get_height()), Look.BONE)
		var x := p.end.x - 62.0
		var w := Look.say(_on, Vector2(x, y), str(h.in_mag), 42, Look.SIGNAL.lightened(0.2) if low else Look.BONE, 1, "num")
		Look.say(_on, Vector2(x + 10.0, y + 6.0), str(h.spare), 21, Look.ASH if h.spare else Look.SIGNAL.lightened(0.2), -1, "num")
		if mag <= 6:
			# The rounds in the gun, one by one.
			for i in mag:
				_on.draw_rect(Rect2(x - w - 16.0 - (mag - i) * 9.0, y - 9.0, 5.0, 18.0), Look.BONE if i < h.in_mag else Color(Look.ASH, 0.28))
	# At night: is he in the light?
	var sign_ := game.light_sign()
	if sign_ >= 0:
		var r := Rect2(p.end.x + 6.0, p.position.y, 44.0, p.size.y)
		_plate(r, DEEP)
		if sign_ > 0:
			_on.draw_rect(Rect2(r.position.x, r.end.y - 4.0, r.size.x, 4.0), Look.SIGNAL)
		_icon("lit" if sign_ else "dark", r.get_center(), 25.0, Look.BONE if sign_ else Look.ASH)
	# The one he has to bring home.
	var ward := game.ward_sign()
	if ward.size():
		var down: bool = ward[1] >= 0
		var r := Rect2(_safe.position.x, _safe.position.y + 82.0, 176.0, 44.0)
		_plate(r, DEEP)
		Look.say(_on, r.position + Vector2(18, 17), Tr.t(ward[0]), 19, Look.SIGNAL.lightened(0.2) if down else Look.BONE, -1, "strong")
		if down:
			Look.say(_on, Vector2(r.end.x - 14.0, r.position.y + 17.0), str(ward[1]), 21, Look.SIGNAL.lightened(0.2), 1, "num")
		var full: float = ward[1] / Comrade.BLEEDS if down else ward[2] / 100.0
		Look.gauge(_on, Rect2(r.position + Vector2(18, 32), Vector2(r.size.x - 32.0, 4)), full, Look.SIGNAL if down or full < 0.4 else Look.FRIEND, 0, 0.0)
	var guise := game.guise_sign()
	if h.hidden or guise.size():
		var t: String = Tr.t("quiet") if h.hidden else guise[0]
		var c: Color = Look.FRIEND if h.hidden else [Look.FRIEND, Look.BONE, Look.SIGNAL.lightened(0.2)][guise[1]]
		var tw := Look.wide(t, 18, "strong") + 48.0
		var r := Rect2(p.get_center().x - tw * 0.5, p.position.y - 38.0, tw, 30.0)
		_plate(r, 0.66)
		_icon("unseen" if h.hidden else ["guise", "eye", "bad"][guise[1]], Vector2(r.position.x + 20.0, r.get_center().y), 19.0, c)
		Look.say(_on, Vector2(r.position.x + 36.0, r.get_center().y), t, 18, c, -1, "strong")


## Something else stands where the hints are written.
func _busy_top() -> bool:
	return false


## The middle of a short word at the top that is this wide.
func _toast_x(_w: float) -> float:
	return size.x * 0.5


func _toast_lines() -> void:
	var y := _safe.position.y + (_hint_y + 64.0 if _hint_t > 0.0 and not _busy_top() else (74.0 if size.x * 0.5 - 200.0 > _task_end else 104.0))
	for q in _toasts:
		var a := clampf(q.t * 6.0, 0.0, 1.0) * clampf((3.0 - q.t) * 2.0, 0.0, 1.0)
		var w := Look.wide(q.text, 21, "strong") + 40.0
		var x := _toast_x(w)
		_plate(Rect2(x - w * 0.5, y - 17.0, w, 34.0), 0.66 * a)
		Look.say(_on, Vector2(x, y), q.text, 21, Color(Look.BONE, a), 0, "strong")
		y += 38.0


func _draw_hint() -> void:
	if _hint_t <= 0.0 or game.talking or _letter != "" or _busy_top():
		return
	var a := clampf(_hint_t, 0.0, 1.0) * clampf((7.5 - _hint_t) * 3.0, 0.0, 1.0)
	var w := Look.wide(_hint, 20) + 44.0
	_hint_y = 84.0 if size.x * 0.5 - w * 0.5 < _task_end + 14.0 else 54.0
	var r := Rect2(size.x * 0.5 - w * 0.5, _safe.position.y + _hint_y, w, 40.0)
	_plate(r, 0.78 * a)
	# How long it stays.
	_on.draw_rect(Rect2(r.position.x, r.end.y - 2.0, w * clampf(_hint_t / 7.5, 0.0, 1.0), 2.0), Color(Look.BONE, 0.75 * a))
	Look.say(_on, r.get_center(), _hint, 20, Color(Look.BONE, a), 0)


func _rest_l() -> Vector2:
	return Vector2(_safe.end.x - 132 if Layout.mirror else _safe.position.x + 132, _safe.end.y - 132)


func _rest_r() -> Vector2:
	return Vector2(_safe.position.x + 128 if Layout.mirror else _safe.end.x - 128, _safe.end.y - 134)


func _ring(at: Vector2, held: bool, run: bool) -> void:
	_on.draw_circle(at, RING, Color(Look.CARBON, 0.30 if held else 0.18), true, -1.0, true)
	_on.draw_arc(at, RING, 0, TAU, 72, Color(Look.BONE, 0.95 if run else (0.55 if held else 0.26)), 3.0 if run else 1.5, true)
	for i in 4:
		var v := Vector2.from_angle(i * PI * 0.5)
		_on.draw_line(at + v * (RING - 9.0), at + v * RING, Color(Look.BONE, 0.7 if held else 0.36), 2.0, true)


func _knob(held: bool, aim: bool) -> void:
	_on.draw_circle(Vector2.ZERO, 27.0, Color(Look.BONE, 0.88 if held else 0.20), true, -1.0, true)
	if not held:
		_on.draw_arc(Vector2.ZERO, 26.5, 0, TAU, 40, Color(Look.BONE, 0.45), 1.4, true)
	if aim:
		_icon("aim", Vector2.ZERO, 27.0, Look.CARBON if held else Color(Look.BONE, 0.75))


## The picture on each button, and how much of the button it fills.
const PICTURE := {"fire": ["fire", 1.05], "fire_l": ["fire", 1.0], "map": ["map", 1.0], "pause": ["pause", 0.86], "low": ["low", 1.16], "roll": ["roll", 1.10], "load": ["load", 1.22],
	"grenade": ["grenade", 1.16], "stone": ["stone", 1.10], "bandage": ["bandage", 1.06], "swap": ["swap", 1.04], "ord_hit": ["hit", 1.12], "mini": ["map", 0.7], "body": ["drag", 1.16], "bag": ["bag", 1.02], "phrase": ["phrase", 1.0], "glass": ["camera", 1.08], "view": ["eye", 1.0], "aim": ["aim", 1.15]}
const ACT := {"do_off": "out", "do_trade": "swap", "do_flag": "flag", "do_drink": "drink", "do_sleep": "sleep", "do_open": "chest", "do_search": "bag", "do_supply": "chest", "do_pack": "tent", "do_camp": "camp", "do_wood": "take", "do_knife": "knife", "do_butt": "butt", "do_ask": "ask", "do_talk": "talk", "do_read": "read", "do_charge": "charge", "do_free": "free", "do_raise": "bandage", "do_cut": "knife", "do_power": "free", "do_strip": "guise", "do_trap": "trap"}


func _draw_buttons() -> void:
	var b := _buttons()
	var h := game.hero
	for n: String in b:
		if not _shown_button(n) or n == "mini":
			continue
		var at: Vector2 = b[n][0]
		var see: float = b[n][2]
		var r: float = b[n][1]
		var push := float(_press.get(n, 0.0))
		if n == "stone" and h._stone > 0.0:
			see *= 0.45
		var shot := n.begins_with("fire")
		var on: bool = n == "act" or (n == "low" and h.low) or (n == "body" and game.hauling.size() > 0) or (n == "glass" and game.looking_far()) or (n == "aim" and game.behind.aim)
		var hot := shot and h.trigger and (n == _fire_name or _fire < 0 and n == "fire")
		var c := Look.thumb(_on, at, r, "fire" if shot else ("on" if on else ""), push, see, hot)
		if shot and h.gun != "":
			# The rim fills again while the bolt is worked, and is gold when the gun is steady on a man.
			var wait := clampf(h.cool / _cycle(), 0.0, 1.0)
			if wait > 0.02:
				_on.draw_arc(at, r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - wait), 56, Color(Look.BONE, 0.95), 3.0, true)
			elif h.locked and h.focus > 0.9:
				_on.draw_arc(at, r + 5.0, 0, TAU, 56, Look.GOAL, 3.4, true)
		if PICTURE.has(n):
			_icon(PICTURE[n][0], at, r * PICTURE[n][1], c)
		match n:
			"ord_go":
				_icon("go" if game.holding() else "stay", at, r * 1.05, c)
			"grenade":
				Look.tally(_on, at, r, h.grenades, see)
			"bandage":
				Look.tally(_on, at, r, h.bandages, see)
			"act":
				_icon(game.action.icon if game.action.has("icon") else ACT.get(game.action.key, "take"), at, r * 1.05, c)
				var t := str(game.action.get("text", Tr.t(game.action.key))) + ("" if touch else "  (E)")
				var w := Look.wide(t, 19, "strong") + 24.0
				_plate(Rect2(at.x - w * 0.5, at.y + r + 5.0, w, 28.0), 0.72)
				Look.say(_on, at + Vector2(0, r + 19.0), t, 19, Look.BONE, 0, "strong")

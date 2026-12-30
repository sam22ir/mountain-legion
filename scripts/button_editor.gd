class_name ButtonEditor
extends Control
## Drag a button to where the thumb wants it, make it bigger or fainter, turn the whole glass round for the left hand.

signal done

const GLASS := Hud.GLASS
const SAND := Hud.SAND
const PAPER := Hud.PAPER
## The picture of buttons whose picture changes in the game.
const ICON := {"act": ["take", 1.05], "ord_go": ["stay", 1.05]}

## The button being changed; "" means all of them.
var pick := ""
var main: Node
var safe := Rect2()
var _held := ""
var _from := Vector2.ZERO
var _off := Vector2.ZERO
var _dragging := false
var _panel: PanelContainer
var _name: Label
var _size: Label
var _see: Label
var _left: Button
var _one: Button
var _bold: Font = preload("res://ui/IBMPlexSansArabic-Bold.ttf")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	safe = Hud.safe_glass(self)
	_panel = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(GLASS, 0.90)
	box.set_corner_radius_all(20)
	box.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", box)
	_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.rtl() else Control.LAYOUT_DIRECTION_LTR
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	_name = _word(24, SAND, true)
	v.add_child(_name)
	_size = _row(v, "b_size", func(d: float) -> void: _each(func(n: String) -> void: Layout.grow(n, d * 0.1)))
	_see = _row(v, "b_see", func(d: float) -> void: _each(func(n: String) -> void: Layout.fade(n, d * 0.1)))
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 10)
	v.add_child(low)
	_left = _press(low, "", func() -> void: Layout.set_mirror(not Layout.mirror))
	_one = _press(low, "b_reset", func() -> void: Layout.reset(pick))
	_press(low, "b_done", func() -> void:
		Layout.save()
		done.emit(), true)
	resized.connect(_fit)
	_show()
	_fit.call_deferred()


func _fit() -> void:
	safe = Hud.safe_glass(self)
	_panel.reset_size()
	_panel.position = Vector2((size.x - _panel.size.x) * 0.5, 28.0).round()
	queue_redraw()


func _word(px: int, c: Color, bold := false) -> Label:
	var l: Label = main._label("", px, c, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _press(row: Control, key: String, f: Callable, big := false) -> Button:
	var b: Button = main._button(row, Tr.t(key) if key != "" else "", func() -> void:
		f.call()
		_show(), big)
	b.custom_minimum_size = Vector2(150, 48)
	b.add_theme_font_size_override("font_size", 20)
	return b


## A name, minus, how much it is now, plus.
func _row(box: Control, key: String, f: Callable) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var l := _word(20, PAPER)
	l.text = Tr.t(key)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(l)
	var how := _word(20, PAPER, true)
	how.custom_minimum_size.x = 84
	for d: float in [-1.0, 1.0]:
		var b := _press(row, "", func() -> void: f.call(d))
		b.text = "–" if d < 0.0 else "+"
		b.custom_minimum_size = Vector2(62, 46)
		if d < 0.0:
			row.add_child(how)
	return how


func _each(f: Callable) -> void:
	if pick != "":
		f.call(pick)
		return
	for n: String in Layout.home(safe):
		f.call(n)


func _show() -> void:
	_name.text = Tr.t("b_" + pick) if pick != "" else Tr.t("b_all")
	if pick != "":
		_size.text = "%d%%" % roundi(Layout.size_of(pick) * 100.0)
		_see.text = "%d%%" % roundi(Layout.see_of(pick) * 100.0)
	else:
		_size.text = _span(Layout.size_of)
		_see.text = _span(Layout.see_of)
	_left.text = Tr.t("b_right" if Layout.mirror else "b_left")
	_one.text = Tr.t("b_reset" if pick != "" else "b_reset_all")
	queue_redraw()


## One number when all are alike, a dash when they are not.
func _span(f: Callable) -> String:
	var first := -1.0
	for n: String in Layout.home(safe):
		var k: float = f.call(n)
		if first >= 0.0 and not is_equal_approx(first, k):
			return "..."
		first = k
	return "%d%%" % roundi(first * 100.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_held = _at(event.position)
			pick = _held
			_from = event.position
			_dragging = false
			if _held != "":
				_off = Layout.all(safe)[_held][0] - event.position
			_show()
		else:
			if _dragging:
				Layout.save()
			_held = ""
			_dragging = false
			_panel.modulate.a = 1.0
			_panel.mouse_filter = Control.MOUSE_FILTER_STOP
			queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and _held != "":
		if not _dragging and event.position.distance_to(_from) < 7.0:
			return
		_dragging = true
		# The panel gets out of the way: a button may go behind it.
		_panel.modulate.a = 0.25
		var b: Array = Layout.all(safe)[_held]
		Layout.put(_held, Layout.inside(event.position + _off, b[1], safe), safe)
		queue_redraw()
		accept_event()


func _at(at: Vector2) -> String:
	return Hud.nearest(Layout.all(safe), at)


## Those that lie on another one.
func crowded() -> Dictionary:
	var b := Layout.all(safe)
	var bad := {}
	for n: String in b:
		for m: String in b:
			if n < m and b[n][0].distance_to(b[m][0]) < b[n][1] + b[m][1] - 2.0:
				bad[n] = true
				bad[m] = true
	return bad


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.03, 0.62))
	# Where the thumbs rest.
	for s: float in [0.0, 1.0]:
		var c := Vector2(safe.position.x + 132.0, safe.end.y - 133.0)
		if s > 0.5:
			c.x = safe.position.x + safe.end.x - c.x
		draw_arc(c, Hud.RING, 0, TAU, 64, Color(1, 1, 1, 0.14), 1.4, true)
		var walk := (s < 0.5) != Layout.mirror
		var i: Texture2D = load("res://ui/icons/%s.svg" % ("go" if walk else "aim"))
		draw_texture_rect(i, Rect2(c - Vector2(17, 17), Vector2(34, 34)), false, Color(1, 1, 1, 0.22))
	var b := Layout.all(safe)
	var bad := crowded()
	for n: String in b:
		var at: Vector2 = b[n][0]
		var r: float = b[n][1]
		var see: float = b[n][2]
		var shot := n.begins_with("fire")
		draw_circle(at, r, Color(Hud.BLOOD, 0.52 * see) if shot else (Color(SAND, 0.92 * see) if n == "act" else Color(0.16, 0.18, 0.20, 0.9 * see)), true, -1.0, true)
		if not shot and n != "act":
			draw_arc(at, r - 0.7, 0, TAU, 48, Color(1, 1, 1, 0.22 * see), 1.4, true)
		var pic: Array = Hud.PICTURE.get(n, ICON.get(n, ["take", 1.0]))
		var w := r * float(pic[1])
		draw_texture_rect(load("res://ui/icons/%s.svg" % pic[0]), Rect2(at - Vector2.ONE * w * 0.5, Vector2.ONE * w), false, Color(Hud.INK if n == "act" else Color.WHITE, 0.95 * see))
		if bad.has(n):
			draw_arc(at, r + 5.0, 0, TAU, 48, Hud.BLOOD, 2.5, true)
		if n == pick:
			draw_arc(at, r + 9.0, 0, TAU, 48, SAND, 3.0, true)
	var t := Tr.t("b_crowded") if bad.size() else Tr.t("b_how")
	var tw := _bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(_bold, Vector2((size.x - tw) * 0.5, size.y - 28.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Hud.BLOOD.lightened(0.3) if bad.size() else Color(PAPER, 0.85))

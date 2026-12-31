class_name ButtonEditor
extends Control
## Drag a button to where the thumb wants it, make it bigger or fainter, turn the whole glass round for the left hand.

signal done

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
var _left: Parts.Key
var _one: Parts.Key


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	safe = Hud.safe_glass(self)
	_panel = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Look.CARBON, 0.95)
	box.border_color = Look.LINE
	box.set_border_width_all(1)
	box.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", box)
	_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.rtl() else Control.LAYOUT_DIRECTION_LTR
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	_name = _word(Look.LEAD, Look.BONE, "strong")
	v.add_child(_name)
	v.add_child(Parts.Rule.new(5.0))
	_size = _row(v, "b_size", func(d: float) -> void: _each(func(n: String) -> void: Layout.grow(n, d * 0.1)))
	_see = _row(v, "b_see", func(d: float) -> void: _each(func(n: String) -> void: Layout.fade(n, d * 0.1)))
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 10)
	v.add_child(low)
	_left = _press(low, "", func() -> void: Layout.set_mirror(not Layout.mirror))
	_one = _press(low, "", func() -> void: Layout.reset(pick))
	_press(low, Tr.t("b_done"), func() -> void:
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


func _word(px: int, c: Color, kind := "body") -> Label:
	var l := Look.label("", px, c, kind, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _press(row: Control, text: String, f: Callable, big := false) -> Parts.Key:
	var b := Parts.Key.new(text, func() -> void:
		f.call()
		_show(), {"loud": big, "custom_minimum_size": Vector2(158, 50)})
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	return b


## A name, minus, how much it is now, plus.
func _row(box: Control, key: String, f: Callable) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var l := _word(Look.TEXT, Look.ASH)
	l.text = Tr.t(key)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(l)
	var how := _word(Look.LEAD, Look.BONE, "num")
	how.custom_minimum_size.x = 84
	for d: float in [-1.0, 1.0]:
		var b := _press(row, "", func() -> void: f.call(d))
		b.pic = "less" if d < 0.0 else "more"
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.custom_minimum_size = Vector2(62, 48)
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
	_left.words = Tr.t("b_right" if Layout.mirror else "b_left")
	_one.words = Tr.t("b_reset" if pick != "" else "b_reset_all")
	for k: Parts.Key in [_left, _one]:
		k.queue_redraw()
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(Look.CARBON, 0.66))
	# Where the thumbs rest.
	for s: float in [0.0, 1.0]:
		var c := Vector2(safe.position.x + 132.0, safe.end.y - 133.0)
		if s > 0.5:
			c.x = safe.position.x + safe.end.x - c.x
		draw_arc(c, Hud.RING, 0, TAU, 64, Color(Look.BONE, 0.22), 1.5, true)
		Look.icon(self, "go" if (s < 0.5) != Layout.mirror else "aim", c, 34.0, Color(Look.BONE, 0.3))
	var b := Layout.all(safe)
	var bad := crowded()
	for n: String in b:
		var at: Vector2 = b[n][0]
		var r: float = b[n][1]
		var see: float = b[n][2]
		# Drawn by the same hand as in the game: what is seen here is what will be there.
		var c := Look.thumb(self, at, r, "fire" if n.begins_with("fire") else ("act" if n == "act" else ""), 0.0, see)
		var pic: Array = Hud.PICTURE.get(n, ICON.get(n, ["take", 1.0]))
		Look.icon(self, pic[0], at, r * float(pic[1]), c)
		if bad.has(n):
			draw_arc(at, r + 5.0, 0, TAU, 48, Look.SIGNAL, 2.5, true)
		if n == pick:
			draw_arc(at, r + 9.0, 0, TAU, 48, Look.BONE, 3.0, true)
	var t := Tr.t("b_crowded") if bad.size() else Tr.t("b_how")
	var w := Look.wide(t, 20) + 44.0
	# Under the panel, where no button lies as delivered.
	var y := _panel.position.y + _panel.size.y + 28.0
	draw_rect(Rect2(size.x * 0.5 - w * 0.5, y - 19.0, w, 38.0), Color(Look.CARBON, 0.85))
	Look.say(self, Vector2(size.x * 0.5, y), t, 20, Look.SIGNAL.lightened(0.25) if bad.size() else Look.BONE, 0)

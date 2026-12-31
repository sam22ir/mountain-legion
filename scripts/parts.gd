class_name Parts
extends Object
## The pieces the menus are put together from. All of them draw themselves with Look and turn round for Arabic.


## A line of a list one can press: what it is, a smaller word under it, and something at its far end.
class Row extends Button:
	var words := ""
	var under := ""
	var end := ""
	var pic := ""
	var loud := false
	var warn := false
	var line := true

	func _init(t: String, f: Callable, more := {}) -> void:
		words = t
		for k: String in more:
			set(k, more[k])
		focus_mode = Control.FOCUS_NONE
		flat = true
		for s: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		custom_minimum_size = Vector2(0, 76 if under != "" else 58)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pressed.connect(func() -> void:
			Sfx.ui("tap")
			f.call())

	func _draw() -> void:
		var down := is_pressed() or button_pressed
		var block := loud != down
		var ink := Look.CARBON if block else (Look.SIGNAL.lightened(0.15) if warn else Look.BONE)
		if disabled:
			ink = Color(Look.ASH, 0.5)
			block = false
		if block:
			draw_rect(Rect2(Vector2.ZERO, size), Look.BONE)
		elif line:
			Look.rule(self, Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), 0.8)
		var back := is_layout_rtl()
		var at := func(x: float) -> float: return size.x - x if back else x
		var side := 1 if back else -1
		var x := 20.0
		if pic != "":
			Look.icon(self, pic, Vector2(at.call(x + 13.0), size.y * 0.5), 26.0, ink)
			x += 44.0
		var room := size.x - x - 24.0 - (Look.wide(end, Look.TEXT, "strong") + 16.0 if end != "" else 0.0)
		if under == "":
			Look.say(self, Vector2(at.call(x), size.y * 0.5), words, Look.LEAD, ink, side, "strong", room)
		else:
			Look.say(self, Vector2(at.call(x), size.y * 0.5 - 13.0), words, Look.LEAD, ink, side, "strong", room)
			Look.say(self, Vector2(at.call(x), size.y * 0.5 + 16.0), under, Look.SMALL, Color(ink, 0.78) if block else Look.ASH, side, "body", room)
		if end != "":
			Look.say(self, Vector2(at.call(size.x - 20.0), size.y * 0.5), end, Look.TEXT, ink if block else Look.GOAL, -side, "strong")


## A button that stands by itself.
class Key extends Button:
	var words := ""
	var pic := ""
	var loud := false
	## Over bright paper: a dark rim, so that it does not melt into it.
	var rim := false
	## As wide as there is room.
	var fill := false

	func _init(t: String, f: Callable, more := {}) -> void:
		words = t
		for k: String in more:
			set(k, more[k])
		focus_mode = Control.FOCUS_NONE
		flat = true
		for s: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		if custom_minimum_size == Vector2.ZERO:
			custom_minimum_size = Vector2(maxf(Look.wide(words, Look.TEXT, "strong") + (72.0 if pic != "" else 44.0), 52.0) if words != "" else 52.0, 52)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL if fill else Control.SIZE_SHRINK_BEGIN
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pressed.connect(func() -> void:
			Sfx.ui("tap")
			f.call())

	func _draw() -> void:
		Look.key(self, Rect2(Vector2.ZERO, size), words, loud, is_pressed(), pic, disabled)
		if rim:
			Look.frame(self, Rect2(Vector2.ZERO, size), Look.CARBON, 3.0)


## All that can be chosen, side by side; the one that holds is printed the other way round.
class Choice extends Control:
	var all := []
	var on := 0
	var picked: Callable
	var _down := -1

	func _init(options: Array, now: int, f: Callable, cell := 0.0) -> void:
		all = options
		on = now
		picked = f
		for t: String in all:
			cell = maxf(cell, Look.wide(t, Look.SMALL + 1, "strong") + 30.0)
		custom_minimum_size = Vector2(maxf(cell, 62.0) * all.size(), 46)
		size_flags_horizontal = Control.SIZE_SHRINK_END
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _cell(i: int) -> Rect2:
		var w := size.x / all.size()
		return Rect2(roundf(w * (all.size() - 1 - i if is_layout_rtl() else i)), 0, roundf(w), size.y)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Look.CARBON, 0.7))
		for i in all.size():
			var r := _cell(i)
			var yes := i == on or i == _down
			if yes:
				draw_rect(r, Look.BONE)
			elif i > 0 and i - 1 != on:
				var x := r.position.x if not is_layout_rtl() else r.end.x
				draw_line(Vector2(x, 10), Vector2(x, size.y - 10), Look.LINE, 1.0)
			Look.say(self, r.get_center(), all[i], Look.SMALL + 1, Look.CARBON if yes else Look.ASH, 0, "strong", r.size.x - 12.0)
		Look.frame(self, Rect2(Vector2.ZERO, size))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if e.pressed:
				for i in all.size():
					if _cell(i).has_point(e.position):
						_down = i
			elif _down >= 0:
				var i := _down
				_down = -1
				if _cell(i).grow(12.0).has_point(e.position) and i != on:
					on = i
					Sfx.ui("tap")
					picked.call(i)
			queue_redraw()


## Carbon paper behind something, with the border of the sheet along one side or along none.
class Paper extends Control:
	var solid := 1.0
	var hills := 0.13
	var from := Vector2.ZERO
	## Where the border runs: "", "right", "left".
	var edge := ""

	func _init(more := {}) -> void:
		for k: String in more:
			set(k, more[k])
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Look.sheet(self, Rect2(Vector2.ZERO, size), solid, hills, from)
		if edge == "right":
			Look.border(self, Vector2(size.x + 7, 0), Vector2(size.x + 7, size.y))
		elif edge == "left":
			Look.border(self, Vector2(7, 0), Vector2(7, size.y))


## A thin line across.
class Rule extends Control:
	func _init(room := 1.0) -> void:
		custom_minimum_size.y = room
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Look.rule(self, Vector2(0, floorf(size.y * 0.5)), Vector2(size.x, floorf(size.y * 0.5)))


## A picture with a name and a few words at its foot.
class Plate extends Control:
	var picture := ""
	var words := ""
	var under := ""
	## A word in its corner: where he stands.
	var note := ""
	var dim := false

	func _init(more := {}) -> void:
		for k: String in more:
			set(k, more[k])
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		clip_contents = true

	func _draw() -> void:
		var p := Look.pic("plates/%s.jpg" % picture)
		var s := p.get_size()
		var k := minf(s.x / size.x, s.y / size.y)
		var part := Rect2((s - size * k) * 0.5, size * k)
		draw_texture_rect_region(p, Rect2(Vector2.ZERO, size), part, Color(0.45, 0.48, 0.52) if dim else Color.WHITE)
		var foot := 92.0 if under != "" else 64.0
		draw_rect(Rect2(0, size.y - foot, size.x, foot), Color(Look.CARBON, 0.90))
		var back := is_layout_rtl()
		var x := size.x - 22.0 if back else 22.0
		var side := 1 if back else -1
		if under != "":
			Look.say(self, Vector2(x, size.y - 62.0), words, 30, Look.BONE, side, "head", size.x - 44.0)
			Look.say(self, Vector2(x, size.y - 27.0), under, Look.SMALL, Look.ASH, side, "body", size.x - 44.0)
		else:
			Look.say(self, Vector2(x, size.y - 32.0), words, 30, Look.BONE, side, "head", size.x - 44.0)
		if note != "":
			var w := Look.wide(note, Look.SMALL, "strong") + 24.0
			var r := Rect2(size.x - w if not back else 0.0, 0, w, 34)
			draw_rect(r, Look.BONE)
			Look.say(self, r.get_center(), note, Look.SMALL, Look.CARBON, 0, "strong")
		Look.frame(self, Rect2(Vector2.ZERO, size))


## Something that is shown or not: its signs as they stand on the paper, its name, what belongs to it, and a box to tick.
class Tick extends Button:
	var words := ""
	var under := ""
	var on := true
	## [[icon, colour], ...]
	var signs := []

	func _init(t: String, now: bool, f: Callable, more := {}) -> void:
		words = t
		on = now
		for k: String in more:
			set(k, more[k])
		focus_mode = Control.FOCUS_NONE
		flat = true
		for s: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		custom_minimum_size = Vector2(0, 64)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pressed.connect(func() -> void:
			Sfx.ui("tap")
			on = not on
			queue_redraw()
			f.call(on))

	func _draw() -> void:
		var back := is_layout_rtl()
		var at := func(x: float) -> float: return size.x - x if back else x
		var side := 1 if back else -1
		var x := 0.0
		if signs.size():
			MapView.disc(self, Vector2(at.call(17.0), size.y * 0.5), signs[0][0], Color(signs[0][1], 1.0 if on else 0.45), 13.0)
			x = 46.0
		var room := size.x - x - 48.0
		if under == "":
			Look.say(self, Vector2(at.call(x), size.y * 0.5), words, Look.TEXT, Look.BONE if on else Look.ASH, side, "strong", room)
		else:
			Look.say(self, Vector2(at.call(x), size.y * 0.5 - 11.0), words, Look.TEXT, Look.BONE if on else Look.ASH, side, "strong", room)
			Look.say(self, Vector2(at.call(x), size.y * 0.5 + 14.0), under, Look.TINY, Look.ASH, side, "body", room)
		var b := Rect2(at.call(size.x - 14.0) - 14.0, size.y * 0.5 - 14.0, 28, 28)
		if on:
			draw_rect(b, Look.BONE)
			Look.icon(self, "check", b.get_center(), 20.0, Look.CARBON)
		else:
			Look.frame(self, b, Look.ASH, 1.4)
		Look.rule(self, Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), 0.7)

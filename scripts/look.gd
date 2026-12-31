class_name Look
extends Object
## How everything on the glass and on the screens looks: a survey sheet. Carbon paper with the contour lines of the land, letters in bone white,
## what is chosen printed the other way round. Red means danger, yellow means the task, green means friends, and nothing else has a colour.

const CARBON := Color(0.067, 0.102, 0.133)
const RAISED := Color(0.110, 0.157, 0.196)
const LINE := Color(0.275, 0.357, 0.420)
const BONE := Color(0.929, 0.914, 0.867)
const ASH := Color(0.624, 0.690, 0.737)
const SIGNAL := Color(0.918, 0.290, 0.188)
const GOAL := Color(0.965, 0.733, 0.239)
const FRIEND := Color(0.510, 0.800, 0.655)

## The sizes there are. Nothing smaller than TINY: it is read on a phone at arm's length.
const TINY := 16
const SMALL := 18
const TEXT := 21
const LEAD := 26
const HEAD := 40
const HUGE := 62

static var _fonts := {}
static var _pics := {}


## head: big words and numbers; body: everything that is read; strong: names; hand: letters in the hand of who wrote them.
static func font(kind: String) -> Font:
	var key := kind + ("a" if Tr.rtl() else "")
	if not _fonts.has(key):
		var arabic := "IBMPlexSansArabic-%s" % {"head": "Bold", "num": "Bold", "strong": "SemiBold", "body": "Medium", "hand": "Regular"}[kind]
		var latin: String = {"head": "IBMPlexSansCondensed-Bold", "num": "IBMPlexSansCondensed-Bold", "strong": "IBMPlexSansCondensed-SemiBold", "body": "IBMPlexSansArabic-Medium", "hand": "IBMPlexSerif-Italic"}[kind]
		var f := FontVariation.new()
		f.base_font = load("res://ui/fonts/%s.ttf" % (arabic if Tr.rtl() else latin))
		f.fallbacks = [load("res://ui/fonts/%s.ttf" % (latin if Tr.rtl() else arabic))] as Array[Font]
		_fonts[key] = f
	return _fonts[key]


static func pic(path: String) -> Texture2D:
	if not _pics.has(path):
		_pics[path] = load("res://ui/" + path)
	return _pics[path]


static func wide(text: String, px: int, kind := "body") -> float:
	return font(kind).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Which way a line runs. A Latin name at its head must not turn an Arabic line round, and numbers alone stay as they are.
static func run(text: String) -> TextServer.Direction:
	if Tr.rtl():
		for i in text.length():
			var c := text.unicode_at(i)
			if c >= 0x0600 and c <= 0x06ff:
				return TextServer.DIRECTION_RTL
	return TextServer.DIRECTION_AUTO


## One line of words. at: its middle in height. side: -1 begins there, 0 centred, 1 ends there.
static func say(c: CanvasItem, at: Vector2, text: String, px: int, colour: Color, side := -1, kind := "body", most := -1.0) -> float:
	var f := font(kind)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if most > 0.0 and w > most:
		# Too long for its place: a little smaller, never cut.
		px = maxi(int(px * most / w), 12)
		w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := at.x - w * (0.5 * (side + 1))
	c.draw_string(f, Vector2(x, base(at.y, px, kind)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour, TextServer.JUSTIFICATION_NONE, run(text))
	return w


## The same text in lines no wider than this.
static func lines(text: String, px: int, most: float, kind := "body") -> PackedStringArray:
	var out := PackedStringArray()
	var row := ""
	for w in text.split(" ", false):
		var more := w if row == "" else row + " " + w
		if row != "" and wide(more, px, kind) > most:
			out.append(row)
			row = w
		else:
			row = more
	if row != "":
		out.append(row)
	return out


## Where the feet of the letters stand when they are to be centred on y.
static func base(y: float, px: int, kind := "body") -> float:
	# Capitals are about 0.70 of the size; Arabic letters sit a little lower.
	return roundf(y + px * (0.30 if Tr.rtl() else 0.35))


## Over the living picture: with a thin dark edge, so that it can be read on grass and on stone.
static func say_out(c: CanvasItem, at: Vector2, text: String, px: int, colour: Color, side := -1, kind := "body") -> float:
	var f := font(kind)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := Vector2(at.x - w * (0.5 * (side + 1)), base(at.y, px, kind))
	c.draw_string_outline(f, p + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(CARBON, 0.55 * colour.a))
	c.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)
	return w


static func icon(c: CanvasItem, n: String, at: Vector2, px: float, colour := BONE) -> void:
	c.draw_texture_rect(pic("icons/%s.svg" % n), Rect2((at - Vector2.ONE * px * 0.5), Vector2.ONE * px), false, colour)


## A sheet of carbon paper with the hills of the land on it. from: which piece of them.
static func sheet(c: CanvasItem, r: Rect2, solid := 1.0, hills := 0.13, from := Vector2.ZERO) -> void:
	c.draw_rect(r, Color(CARBON, solid))
	if hills <= 0.0:
		return
	var p := pic("contours.png")
	var k := 1.28
	var part := Rect2(from, r.size * k)
	var most := p.get_size()
	if part.size.x > most.x or part.size.y > most.y:
		part.size *= minf(most.x / part.size.x, most.y / part.size.y)
	part.position = part.position.clamp(Vector2.ZERO, most - part.size)
	c.draw_texture_rect_region(p, r, part, Color(ASH, hills))


## The border of a map sheet: a strip that is black and white by turns, each piece one length on the ground.
static func border(c: CanvasItem, from: Vector2, to: Vector2, thick := 7.0, a := 0.92, piece := 36.0) -> void:
	var d := (to - from).normalized()
	var n := d.orthogonal() * thick
	var long := from.distance_to(to)
	var at := 0.0
	var on := true
	c.draw_colored_polygon(PackedVector2Array([from, to, to + n, from + n]), CARBON)
	while at < long:
		var e := minf(at + piece, long)
		if on:
			c.draw_colored_polygon(PackedVector2Array([from + d * at, from + d * e, from + d * e + n, from + d * at + n]), Color(BONE, a))
		at = e
		on = not on
	c.draw_line(from, to, Color(BONE, a), 1.0)
	c.draw_line(from + n, to + n, Color(BONE, a), 1.0)


static func rule(c: CanvasItem, from: Vector2, to: Vector2, a := 1.0) -> void:
	c.draw_line(from.round() + Vector2(0, 0.5), to.round() + Vector2(0, 0.5), Color(LINE, a), 1.0)


static func frame(c: CanvasItem, r: Rect2, colour := LINE, thick := 1.0) -> void:
	c.draw_rect(r.grow(-thick * 0.5), colour, false, thick)


## A bar in a groove. part: 0 to 1.
static func gauge(c: CanvasItem, r: Rect2, part: float, colour: Color, notches := 0, back := 0.55) -> void:
	c.draw_rect(r.grow(1.0), Color(CARBON, back))
	c.draw_rect(r, Color(BONE, 0.16))
	if part > 0.004:
		c.draw_rect(Rect2(r.position, Vector2(maxf(r.size.x * clampf(part, 0.0, 1.0), 1.0), r.size.y)), colour)
	for i in range(1, notches):
		var x := roundf(r.position.x + r.size.x * i / notches)
		c.draw_rect(Rect2(x - 1.0, r.position.y, 2.0, r.size.y), Color(CARBON, 0.85))


## A place to press. loud: the thing most people want here. on: held down now.
static func key(c: CanvasItem, r: Rect2, text: String, loud := false, on := false, pic_ := "", off := false) -> void:
	var back := Color(BONE, 1.0) if loud != on else Color(RAISED, 0.92)
	var ink := CARBON if loud != on else BONE
	if off:
		back = Color(RAISED, 0.45)
		ink = Color(ASH, 0.55)
	c.draw_rect(r, back)
	if not loud and not on:
		frame(c, r, Color(LINE, 0.45 if off else 1.0))
	var m := r.get_center()
	if text == "":
		icon(c, pic_, m, minf(r.size.y * 0.52, 30.0), ink)
		return
	var px := TEXT if r.size.y >= 44.0 else SMALL
	if pic_ == "":
		say(c, m, text, px, ink, 0, "strong", r.size.x - 20.0)
		return
	var w := wide(text, px, "strong")
	var x := m.x - (w + 32.0) * 0.5
	icon(c, pic_, Vector2(x + 11.0 if not Tr.rtl() else x + w + 21.0, m.y), 22.0, ink)
	say(c, Vector2(x + 32.0 if not Tr.rtl() else x, m.y), text, px, ink, -1, "strong")


## A round button for a thumb. style: "", "fire", "act" (what can be done here), "on" (switched on).
static func thumb(c: CanvasItem, at: Vector2, r: float, style := "", push := 0.0, see := 1.0, hot := false) -> Color:
	r *= 1.0 - 0.07 * push
	match style:
		"fire":
			c.draw_circle(at, r, Color(SIGNAL, 0.95 * see) if hot else Color(CARBON, 0.62 * see), true, -1.0, true)
			c.draw_arc(at, r - 2.0, 0, TAU, 64, Color(SIGNAL, see), 4.0, true)
			return Color(BONE, see)
		"act", "on":
			c.draw_circle(at, r, Color(BONE, 0.95 * see), true, -1.0, true)
			return Color(CARBON, see)
	c.draw_circle(at, r, Color(CARBON, (0.58 + 0.30 * push) * see), true, -1.0, true)
	c.draw_arc(at, r - 0.8, 0, TAU, 56, Color(BONE, (0.34 + 0.5 * push) * see), 1.6, true)
	return Color(BONE, 0.96 * see)


## How many of a thing are left, at the foot of its button.
static func tally(c: CanvasItem, at: Vector2, r: float, n: int, see := 1.0) -> void:
	var p := at + Vector2(r * 0.72, r * 0.72)
	c.draw_circle(p, 11.5, Color(CARBON, 0.92 * see), true, -1.0, true)
	c.draw_arc(p, 11.0, 0, TAU, 28, Color(BONE, 0.55 * see), 1.2, true)
	say(c, p, str(n), 16, Color(BONE, see), 0, "num")


static func label(text: String, px: int, colour := BONE, kind := "body", wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_constant_override("line_spacing", int(-px * 0.32) if kind == "head" else 2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if run(text) == TextServer.DIRECTION_RTL:
		l.text_direction = Control.TEXT_DIRECTION_RTL
	return l

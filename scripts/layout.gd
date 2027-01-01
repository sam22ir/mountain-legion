class_name Layout
extends Object
## Where the buttons sit, how big they are and how much shows through them: the maker's way, or the player's.
## Only what was moved is kept (user://buttons.cfg), as a part of the glass, so it fits any screen.

const FILE := "user://buttons.cfg"
const SMALL := 0.6
const BIG := 1.8
const FAINT := 0.2

## name -> {"x", "y" (0..1 of the safe glass), "size", "see"}
static var moved := {}
## Left-handed: walking right, aiming and shooting left.
static var mirror := false
## Goes up with every change, so the screen knows when to draw again.
static var count := 0
static var _read := false


## Everything a thumb can press, where the maker put it. s is the part of the glass free of corners and camera holes.
static func home(s: Rect2, every := false) -> Dictionary:
	var a := s.position
	var e := s.end
	var all := {
		"pause": [Vector2(e.x - 28, a.y + 26), 24.0], "map": [Vector2(e.x - 86, a.y + 26), 24.0],
		"fire": [Vector2(e.x - 292, e.y - 146), 50.0], "fire_l": [Vector2(a.x + 162, e.y - 306), 36.0],
		"low": [Vector2(e.x - 366, e.y - 48), 33.0], "roll": [Vector2(e.x - 400, e.y - 140), 33.0],
		"load": [Vector2(e.x - 44, e.y - 284), 33.0], "grenade": [Vector2(e.x - 134, e.y - 304), 33.0], "stone": [Vector2(e.x - 132, e.y - 386), 29.0],
		"bandage": [Vector2(a.x + 50, e.y - 306), 33.0], "swap": [Vector2(e.x - 44, e.y - 366), 30.0],
		"act": [Vector2(e.x - 290, e.y - 270), 44.0],
		"mini": [Vector2(e.x - 62, a.y + 126), 60.0],
		"view": [Vector2(e.x - 204, a.y + 26), 24.0], "aim": [Vector2(e.x - 128, e.y - 148), 44.0],
		"bag": [Vector2(e.x - 146, a.y + 28), 27.0], "phrase": [Vector2(a.x + 50, e.y - 390), 31.0],
		"body": [Vector2(e.x - 394, e.y - 232), 31.0], "glass": [Vector2(a.x + 162, e.y - 390), 31.0],
		"ord_go": [Vector2(a.x + 30, a.y + 162), 28.0], "ord_hit": [Vector2(a.x + 104, a.y + 162), 28.0],
	}
	if not every and Quality.view != "behind":
		# Only over the shoulder there is a button for it.
		all.erase("aim")
	if mirror:
		for n: String in all:
			if not n in ["pause", "map", "bag", "view", "mini", "ord_go", "ord_hit"]:
				all[n][0].x = a.x + e.x - all[n][0].x
	return all


## The same with the player's changes: [place, half width, how solid].
static func all(s: Rect2) -> Dictionary:
	load_file()
	var b := home(s)
	for n: String in b:
		b[n].append(1.0)
		if moved.has(n):
			var m: Dictionary = moved[n]
			b[n][1] *= m.size
			b[n][2] = m.see
			b[n][0] = inside(s.position + Vector2(m.x, m.y) * s.size if m.x >= 0.0 else b[n][0], b[n][1], s)
	return b


## No button can be pushed off the glass.
static func inside(at: Vector2, r: float, s: Rect2) -> Vector2:
	var room := s.grow(6.0)
	return at.clamp(room.position + Vector2(r, r), room.end - Vector2(r, r))


static func _of(n: String) -> Dictionary:
	if not moved.has(n):
		# x below zero: still where the maker put it.
		moved[n] = {"x": -1.0, "y": -1.0, "size": 1.0, "see": 1.0}
	return moved[n]


static func put(n: String, at: Vector2, s: Rect2) -> void:
	var m := _of(n)
	m.x = (at.x - s.position.x) / s.size.x
	m.y = (at.y - s.position.y) / s.size.y
	count += 1


static func size_of(n: String) -> float:
	return moved[n].size if moved.has(n) else 1.0


static func see_of(n: String) -> float:
	return moved[n].see if moved.has(n) else 1.0


static func grow(n: String, by: float) -> void:
	_of(n).size = clampf(snappedf(size_of(n) + by, 0.1), SMALL, BIG)
	count += 1


static func fade(n: String, by: float) -> void:
	_of(n).see = clampf(snappedf(see_of(n) + by, 0.1), FAINT, 1.0)
	count += 1


static func set_mirror(on: bool) -> void:
	if on == mirror:
		return
	mirror = on
	for n: String in moved:
		if moved[n].x >= 0.0 and not n in ["pause", "map", "bag", "view", "mini", "ord_go", "ord_hit"]:
			moved[n].x = 1.0 - moved[n].x
	count += 1


## Everything back, or one button only.
static func reset(n := "") -> void:
	if n == "":
		moved.clear()
		mirror = false
	else:
		moved.erase(n)
	count += 1


static func save() -> void:
	var c := ConfigFile.new()
	c.set_value("buttons", "mirror", mirror)
	c.set_value("buttons", "moved", moved)
	c.save(FILE)


static func load_file() -> void:
	if _read:
		return
	_read = true
	var c := ConfigFile.new()
	if c.load(FILE) != OK:
		return
	mirror = c.get_value("buttons", "mirror", false) == true
	var v: Variant = c.get_value("buttons", "moved", {})
	if v is Dictionary:
		var known := home(Rect2(0, 0, 100, 100), true)
		for n: Variant in v:
			var m: Variant = v[n]
			if known.has(n) and m is Dictionary and m.has_all(["x", "y", "size", "see"]):
				moved[n] = {"x": float(m.x), "y": float(m.y), "size": clampf(m.size, SMALL, BIG), "see": clampf(m.see, FAINT, 1.0)}

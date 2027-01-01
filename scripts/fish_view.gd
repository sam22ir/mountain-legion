class_name FishView
extends Control
## The fishing game on the glass: the line, the sign when something bites, and the bar with the fish on it. The whole glass is one button.

var game: Land
var _say := ""
var _say_t := 0.0
var _time := 0.0
var _born := 0
var _out: Rect2


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_born = Time.get_ticks_msec()


func say(key: String) -> void:
	_say = Tr.t(key)
	_say_t = 1.8


func _process(delta: float) -> void:
	_time += delta
	_say_t = maxf(_say_t - delta, 0.0)
	queue_redraw()


## True when this was for the game of fishing.
func hear(e: InputEvent) -> bool:
	var at := Vector2.INF
	var down := false
	if e is InputEventScreenTouch:
		at = e.position
		down = e.pressed
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		at = e.position
		down = e.pressed
	elif e is InputEventKey and not e.echo and e.physical_keycode in [KEY_SPACE, KEY_E]:
		game.fishing.press(e.pressed)
		return true
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		game.fishing.stop()
		return true
	else:
		return e is InputEventScreenDrag or e is InputEventMouse
	if Time.get_ticks_msec() - _born < 350:
		# The finger that began it.
		return true
	if down and _out.grow(8.0).has_point(at):
		Sfx.ui("tap")
		game.fishing.stop()
		return true
	game.fishing.press(down)
	return true


func _draw() -> void:
	var f := game.fishing
	if not f.on:
		return
	var safe := Hud.safe_glass(self)
	_out = Rect2(safe.position.x + 8.0 if Tr.rtl() else safe.end.x - 64.0, safe.position.y + 8.0, 56, 56)
	Look.key(self, _out, "", false, false, "close")
	var cam := game.camera
	# The line.
	if f.phase != Fishing.REST:
		var a := cam.unproject_position(game.hero.figure.bone_position("hand_r") + Vector3(0, 0.55, 0) + game.hero.forward() * 0.95)
		var b := cam.unproject_position(f._float.global_position) if is_instance_valid(f._float) else a
		var tight := 1.0 if f.phase == Fishing.REEL else 0.35
		var line := PackedVector2Array()
		for i in 13:
			var k := i / 12.0
			line.append(a.lerp(b, k) + Vector2(0, sin(k * PI) * 34.0 * (1.0 - tight)))
		draw_polyline(line, Color(1, 1, 1, 0.62), 1.6, true)
		var rod := cam.unproject_position(game.hero.figure.bone_position("hand_r"))
		draw_line(rod, a, Color(0.30, 0.20, 0.12), 4.0, true)
		if f.phase == Fishing.BITE:
			var r := 26.0 + 10.0 * sin(_time * 22.0)
			draw_circle(b, r, Color(Look.GOAL, 0.28), true, -1.0, true)
			draw_arc(b, r, 0, TAU, 32, Look.GOAL, 4.0, true)
			Look.say(self, b + Vector2(0, -50), "!", 54, Look.GOAL, 0, "head")
	# To one side: the float must stay free.
	var mid := Vector2(size.x * (0.77 if Tr.rtl() else 0.23), safe.end.y - 60.0)
	var words := Tr.t({Fishing.WAIT: "fish_wait", Fishing.BITE: "fish_now", Fishing.REEL: "fish_hold", Fishing.REST: "fish_again"}[f.phase])
	var c: Color = Look.GOAL if f.phase == Fishing.BITE else Look.BONE
	var w := Look.wide(words, 24, "strong") + 44.0
	draw_rect(Rect2(mid - Vector2(w * 0.5, 22), Vector2(w, 44)), Color(Look.CARBON, 0.86))
	Look.say(self, mid, words, 24, c, 0, "strong")
	var n := f._left(f.here)
	Look.icon(self, "fish", mid + Vector2(-26, -42), 24.0, Look.ASH)
	Look.say(self, mid + Vector2(8, -42), str(n), 21, Look.ASH, -1, "num")
	if _say_t > 0.0:
		var at := Vector2(size.x * 0.5, safe.position.y + 96.0)
		var sw := Look.wide(_say, 30, "head") + 52.0
		draw_rect(Rect2(at - Vector2(sw * 0.5, 27), Vector2(sw, 54)), Color(Look.CARBON, 0.86 * minf(_say_t * 3.0, 1.0)))
		Look.say(self, at, _say, 30, Color(Look.BONE, minf(_say_t * 3.0, 1.0)), 0, "head")
	if f.phase != Fishing.REEL:
		return
	# The bar: green is his, the fish is the fish's.
	var tall := minf(size.y * 0.56, 420.0)
	var bar := Rect2(size.x * 0.5 + 210.0, (size.y - tall) * 0.5 - 20.0, 58.0, tall)
	draw_rect(bar.grow(5.0), Color(Look.CARBON, 0.92))
	draw_rect(bar, Color(Look.RAISED, 1.0))
	var y := func(k: float) -> float: return bar.end.y - k * bar.size.y
	var g0 := Rect2(bar.position.x, y.call(f.green + f.wide * 0.5), bar.size.x, f.wide * bar.size.y)
	var good := f.inside()
	draw_rect(g0, Color(Look.FRIEND, 0.95 if good else 0.45))
	draw_rect(g0, Look.FRIEND.lightened(0.3) if good else Look.FRIEND, false, 2.0)
	var fat := Vector2(bar.get_center().x, y.call(f.fish))
	draw_circle(fat, 24.0, Color(Look.CARBON, 0.92), true, -1.0, true)
	draw_arc(fat, 24.0, 0, TAU, 32, Look.BONE if good else Look.SIGNAL.lightened(0.2), 2.5, true)
	Look.icon(self, "fish", fat, 30.0 + 4.0 * f.size, Look.BONE if good else Look.SIGNAL.lightened(0.3))
	# How far it is out.
	var up := Rect2(bar.end.x + 14.0, bar.position.y, 14.0, bar.size.y)
	draw_rect(up.grow(4.0), Color(Look.CARBON, 0.92))
	draw_rect(Rect2(up.position.x, up.end.y - up.size.y * clampf(f.out, 0.0, 1.0), up.size.x, up.size.y * clampf(f.out, 0.0, 1.0)), Look.FRIEND if f.out > 0.25 else Look.SIGNAL)

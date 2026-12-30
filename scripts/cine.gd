class_name Cine
extends Node3D
## Film scenes inside the game: a camera of its own, actors (Extra) in place of the people, light for the mood,
## black bars, words, and a way to skip. The scenes themselves are in scenes.gd.

const INK := Color(0.03, 0.035, 0.04)

## Light and air. sun: height and turn in degrees, colour, strength. air: fog colour, where it begins and ends. grade: contrast, saturation.
const MOODS := {
	"day": {"sun": [-34.0, 52.0, Color(1.0, 0.89, 0.74), 1.85], "air": [Color(0.66, 0.65, 0.61), 18.0, 95.0], "earth": [Color(0.50, 0.465, 0.42), 0.80],
		"sky": [Color(0.78, 0.74, 0.66), Color(0.34, 0.46, 0.60), Color(1.0, 0.80, 0.55), 0.7], "grade": [1.10, 0.98]},
	"smoke": {"sun": [-17.0, 60.0, Color(1.0, 0.66, 0.38), 2.3], "air": [Color(0.52, 0.42, 0.34), 7.0, 72.0], "earth": [Color(0.48, 0.42, 0.38), 0.85],
		"sky": [Color(0.66, 0.50, 0.36), Color(0.27, 0.27, 0.30), Color(1.0, 0.56, 0.26), 0.9], "grade": [1.12, 0.90]},
	"dusk": {"sun": [-9.0, 118.0, Color(1.0, 0.50, 0.24), 2.5], "air": [Color(0.58, 0.40, 0.33), 14.0, 100.0], "earth": [Color(0.40, 0.40, 0.50), 0.95],
		"sky": [Color(0.86, 0.50, 0.30), Color(0.17, 0.21, 0.36), Color(1.0, 0.46, 0.18), 1.0], "grade": [1.12, 1.02]},
	"night": {"sun": [-36.0, -46.0, Color(0.60, 0.74, 1.0), 0.95], "air": [Color(0.045, 0.066, 0.108), 12.0, 85.0], "earth": [Color(0.34, 0.44, 0.62), 0.42],
		"sky": [Color(0.075, 0.105, 0.165), Color(0.014, 0.022, 0.050), Color(0.30, 0.38, 0.55), 0.55], "grade": [1.10, 0.96], "night": 1.0},
	"dawn": {"sun": [-8.0, -112.0, Color(1.0, 0.66, 0.46), 1.35], "air": [Color(0.42, 0.42, 0.50), 12.0, 95.0], "earth": [Color(0.44, 0.47, 0.60), 0.75],
		"sky": [Color(0.86, 0.60, 0.48), Color(0.20, 0.27, 0.43), Color(1.0, 0.60, 0.36), 0.8], "grade": [1.10, 0.98], "night": 0.25},
	"cell": {"sun": [-34.0, 52.0, Color(1.0, 0.88, 0.70), 2.4], "air": [Color(0.66, 0.65, 0.61), 18.0, 95.0], "earth": [Color(0.34, 0.36, 0.42), 0.42],
		"sky": [Color(0.78, 0.74, 0.66), Color(0.34, 0.46, 0.60), Color(1.0, 0.80, 0.55), 0.7], "grade": [1.10, 0.94]},
}

var game: Game
var on := false
var skipped := false
var cam: Camera3D
## Everyone on the set, by any name the scene likes.
var cast := {}
var _next := false
var _t := 0.0
var _len := 1.0
var _soft := false
var _p0 := Vector3.ZERO
var _p1 := Vector3.ZERO
var _a0: Variant
var _a1: Variant
var _f0 := 40.0
var _f1 := 40.0
var _hand := 1.0
var _time := 0.0
var _hide := true
var _still: Array[Person] = []
var _was := {}
var _made: Array[Node] = []
var _dome: MeshInstance3D
var _layer: CanvasLayer
var _screen: Control
var _bars := 0.0
var _black := 0.0
var _black_to := 0.0
var _black_time := 0.4
var _name := ""
var _words: Label
var _who: Label
var _card: Label
var _card_low: Label
var _card_k := 0.0
var _card_to := 0.0
var _skip: Label
var _blend := -1.0
var _blend_from := Transform3D()


func _ready() -> void:
	name = "Film"
	cam = Camera3D.new()
	cam.near = 0.12
	cam.far = 420.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	_dome = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 300.0
	s.height = 600.0
	s.radial_segments = 48
	s.rings = 24
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dome.gdshader")
	m.render_priority = -100
	s.material = m
	_dome.mesh = s
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.visible = false
	add_child(_dome)
	_layer = CanvasLayer.new()
	_layer.layer = 3
	_layer.visible = false
	add_child(_layer)
	_screen = Control.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.draw.connect(_paint)
	_layer.add_child(_screen)
	_who = _label(20, Hud.SAND, true)
	_words = _label(25, Hud.PAPER, false)
	_card = _label(54, Hud.PAPER, true)
	_card_low = _label(25, Hud.SAND, false)
	_skip = _label(20, Hud.PAPER, true)


func _label(px: int, c: Color, bold: bool) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", load("res://ui/IBMPlexSansArabic-%s.ttf" % ("Bold" if bold else "Medium")))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(INK, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(l)
	return l


# ---------------------------------------------------------------- opening and closing

## Stops the game and takes the picture over. hide: the people of the game make room for actors.
func open(mood := "day", hide := true, black := false) -> void:
	on = true
	skipped = false
	_next = false
	_hide = hide
	_blend = -1.0
	game.talking = true
	game.filming = true
	game.hud.visible = false
	game.hero.stick = Vector2.ZERO
	game.hero.trigger = false
	_still.clear()
	for p in game.people:
		_still.append(p)
		p.process_mode = Node.PROCESS_MODE_DISABLED
		if hide and p.alive:
			p.visible = false
	var e := game.stage.env
	var s := game.stage.sun
	_was = {"rot": s.rotation, "col": s.light_color, "pow": s.light_energy, "fog": e.fog_light_color, "from": e.fog_depth_begin, "to": e.fog_depth_end,
		"earth": e.ambient_light_color, "earth_k": e.ambient_light_energy, "con": e.adjustment_contrast, "sat": e.adjustment_saturation, "back": e.background_color}
	game.stage.life.film(true)
	RenderingServer.global_shader_parameter_set("hero_at", Vector3(0, 5000, 0))
	_dome.visible = true
	light(mood)
	_black = 1.0 if black else 0.0
	_black_to = _black
	_layer.visible = true
	_bars = 0.0 if not black else 1.0
	_skip.text = Tr.t("film_skip")
	cam.current = true


## The picture goes dark; the set is built behind it, because making six men takes a phone a moment. Ends with raise_curtain().
func curtain() -> void:
	game.talking = true
	game.hero.stick = Vector2.ZERO
	_layer.visible = true
	_black_to = 1.0
	_black_time = 0.22
	while _black < 1.0:
		await get_tree().process_frame


func raise_curtain(time := 0.45) -> void:
	for i in 3:
		await get_tree().process_frame
	_black_to = 0.0
	_black_time = time


func light(mood: String) -> void:
	var m: Dictionary = MOODS[mood]
	var e := game.stage.env
	var s := game.stage.sun
	s.rotation = Vector3(deg_to_rad(m.sun[0]), deg_to_rad(m.sun[1]), 0)
	s.light_color = m.sun[2]
	s.light_energy = m.sun[3]
	e.fog_light_color = m.air[0]
	e.background_color = m.air[0]
	e.fog_depth_begin = m.air[1]
	e.fog_depth_end = m.air[2]
	e.ambient_light_color = m.earth[0]
	e.ambient_light_energy = m.earth[1]
	var new := Quality.engine_now() == "new"
	e.adjustment_contrast = m.grade[0] if new else 1.0 + (m.grade[0] - 1.0) * 0.4
	e.adjustment_saturation = m.grade[1]
	RenderingServer.global_shader_parameter_set("night", m.get("night", 0.0))
	var d: ShaderMaterial = _dome.mesh.surface_get_material(0)
	d.set_shader_parameter("low", m.sky[0])
	d.set_shader_parameter("high", m.sky[1])
	d.set_shader_parameter("glow", m.sky[2])
	d.set_shader_parameter("clouds", m.sky[3])
	d.set_shader_parameter("to_sun", s.global_basis.z)


## The set goes, the game's own people and light come back. stand: where the game's own people are found afterwards, {person: [spot, what he faces]}.
func strike(stand := {}) -> void:
	for p: Person in stand:
		if is_instance_valid(p):
			var turn := Person.yaw_of(stand[p][1] - stand[p][0])
			p.global_position = game.data.on_ground(stand[p][0]) + Vector3(0, 0.05, 0)
			p.velocity = Vector3.ZERO
			p.want = Vector3.ZERO
			p._yaw = turn
			p.aim_yaw = turn
			p.figure.rotation.y = turn
			if p is Comrade and (p as Comrade).hold_at != Vector3.INF:
				(p as Comrade).look_at_yaw = turn
	game.fx.forget(_made)
	for n in _made:
		if is_instance_valid(n):
			n.queue_free()
	_made.clear()
	cast.clear()
	for p in _still:
		if is_instance_valid(p):
			p.process_mode = Node.PROCESS_MODE_INHERIT
			p.visible = true
	_still.clear()
	var e := game.stage.env
	var s := game.stage.sun
	s.rotation = _was.rot
	s.light_color = _was.col
	s.light_energy = _was.pow
	e.fog_light_color = _was.fog
	e.background_color = _was.back
	e.fog_depth_begin = _was.from
	e.fog_depth_end = _was.to
	e.ambient_light_color = _was.earth
	e.ambient_light_energy = _was.earth_k
	e.adjustment_contrast = _was.con
	e.adjustment_saturation = _was.sat
	RenderingServer.global_shader_parameter_set("night", 1.0 if game.stage.dark() else 0.0)


## Ends the scene: the eye flies from where it is to where the player's eye would be. A skipped scene just cuts.
func close(stand := {}, time := 1.5) -> void:
	Sfx.film(false)
	_say_nothing()
	strike(stand)
	game.settle_camera()
	if skipped or time <= 0.0:
		_blend = -1.0
		_black = maxf(_black, 0.85)
		_black_to = 0.0
		_black_time = 0.35
	else:
		_blend_from = cam.global_transform
		_f0 = cam.fov
		_blend = 0.0
		while _blend < 1.0 and not skipped:
			await get_tree().process_frame
			if not get_tree().paused:
				_blend = minf(_blend + get_process_delta_time() / time, 1.0)
	_blend = -1.0
	game.camera.current = true
	_dome.visible = false
	game.stage.life.film(false)
	game.hud.visible = true
	game.talking = false
	game.filming = false
	on = false


# ---------------------------------------------------------------- what a scene is made of

## A point over the ground.
func g(x: float, up: float, z: float) -> Vector3:
	return Vector3(x, game.data.height(x, z) + up, z)


func actor(key: String, who: String, at: Vector3, look: Vector3, gun := "", how := "back") -> Extra:
	var x := Extra.make(game.data, who, at)
	add_child(x)
	x.face(look)
	x.figure.rotation.y = x.yaw
	x.give(gun, how)
	cast[key] = x
	_made.append(x)
	return x


func prop(path: String, at: Vector3, turn := 0.0) -> Node3D:
	var n: Node3D = (load(path) as PackedScene).instantiate()
	add_child(n)
	n.position = at
	n.rotation.y = turn
	_made.append(n)
	return n


## Fire and smoke that burn only for the scene.
func burn(at: Vector3, flame := true, smoke := 1.0) -> void:
	var n := game.fx.get_child_count()
	if flame:
		game.fx.fire(at)
	if smoke > 0.0:
		game.fx.smoulder(at + Vector3(0, 0.6, 0), smoke)
	for i in range(n, game.fx.get_child_count()):
		_made.append(game.fx.get_child(i))


## A lamp no one sees: lifts a face out of the shade.
func lamp(at: Vector3, c := Color(1.0, 0.86, 0.70), power := 0.7, reach := 4.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = power
	l.omni_range = reach
	l.light_specular = 0.2
	add_child(l)
	l.position = at
	_made.append(l)
	return l


## A spot measured from an actor: to his right, up, and in front of him.
func by(x: Extra, right: float, up: float, front: float) -> Vector3:
	return x.position + Basis(Vector3.UP, x.yaw) * Vector3(right, up, -front)


## His face. side: from his right (1) or his left (-1).
func face_of(x: Extra, side := 1.0, fov := 25.0, time := 6.0) -> void:
	shot(by(x, 0.72 * side, 1.60, 1.80), x, {"to": by(x, 0.62 * side, 1.61, 1.66), "fov": fov, "time": time})


## Over the shoulder of one, on the face of the other.
func over(a: Extra, b: Extra, side := 1.0, time := 6.0) -> void:
	var d := (b.position - a.position) * Vector3(1, 0, 1)
	var f := d.normalized()
	var r := Vector3(-f.z, 0, f.x) * side
	shot(a.position - f * 0.85 + r * 0.52 + Vector3(0, 1.70, 0), b, {"to": a.position - f * 0.70 + r * 0.50 + Vector3(0, 1.69, 0), "fov": 31.0, "time": time})


## A new picture. from: where the camera stands. at: what it looks at, a point or an actor (his head).
## more: to, at2, fov, fov2, time, soft (starts and stops gently), hand (how much it breathes).
func shot(from: Vector3, at: Variant, more := {}) -> void:
	_p0 = from
	_p1 = more.get("to", from)
	_a0 = at
	_a1 = more.get("at2", at)
	_f0 = more.get("fov", 36.0)
	_f1 = more.get("fov2", _f0)
	_len = more.get("time", 5.0)
	_soft = more.get("soft", false)
	_hand = more.get("hand", 1.0)
	_t = 0.0
	_aim_camera()


## The ground the picture is about, for the birds, the ash and the haze.
func middle() -> Vector3:
	return game.data.on_ground(cam.global_position - cam.global_basis.z * 9.0)


func _spot(v: Variant) -> Vector3:
	if v is Extra:
		return (v as Extra).head() if is_instance_valid(v) else _p1 + Vector3.FORWARD
	return v


func _aim_camera() -> void:
	var k := clampf(_t / _len, 0.0, 1.0)
	if _soft:
		k = smoothstep(0.0, 1.0, k)
	var p := _p0.lerp(_p1, k)
	var a := _spot(_a0).lerp(_spot(_a1), k)
	# A hand holds this camera, not a rail.
	var d := maxf(p.distance_to(a), 0.5) * 0.0045 * _hand
	a += Vector3(sin(_time * 0.83) + 0.5 * sin(_time * 1.9), sin(_time * 1.07 + 2.0) + 0.4 * sin(_time * 2.3), cos(_time * 0.71)) * d
	var low := game.data.height(p.x, p.z) + 0.12
	p.y = maxf(p.y, low)
	cam.global_position = p
	if p.distance_to(a) > 0.05:
		cam.look_at(a)
	cam.fov = lerpf(_f0, _f1, k)
	_dome.global_position = p


func hold(time: float) -> void:
	while time > 0.0 and not skipped:
		await get_tree().process_frame
		if not get_tree().paused:
			time -= get_process_delta_time()


## Someone speaks; the next touch goes on. after: silence before the next.
func line(who: String, key: String, after := 0.35) -> void:
	if skipped:
		return
	_next = false
	var x: Extra = cast.get(who)
	_who.text = Tr.t(who)
	_words.text = Tr.t(key)
	if x:
		x.gaze.speaking = true
		if x.figure.hold.gun == null and x.arrived() and x.figure._stay_target == 0.0:
			x.figure.play_upper("talk", 0.9)
	var spoken := Sfx.say(key)
	var left := spoken + 0.15 if spoken > 0.0 else 1.7 + Tr.t(key).length() * 0.048
	while left > 0.0 and not _next and not skipped:
		await get_tree().process_frame
		if not get_tree().paused:
			left -= get_process_delta_time()
	if _next or skipped:
		Sfx.hush()
	if x and is_instance_valid(x):
		x.gaze.speaking = false
		x.figure.stop_actions()
	_say_nothing()
	if not _next:
		await hold(after)
	_next = false


func _say_nothing() -> void:
	_who.text = ""
	_words.text = ""


func fade(to: float, time := 0.5) -> void:
	_black_to = to
	_black_time = maxf(time, 0.01)
	await hold(time)


func title(big: String, small: String, time: float) -> void:
	_card.text = big
	_card_low.text = small
	_card_to = 1.0
	await hold(time)
	_card_to = 0.0


## The last scene of a chapter ends in the dark: the list of what was done comes over it.
func end_black() -> void:
	_say_nothing()
	strike()
	_black = 1.0
	_black_to = 0.0
	_black_time = 1.2
	_card_to = 0.0
	_card_k = 0.0
	Sfx.film(false)
	game.settle_camera()
	game.camera.current = true
	_dome.visible = false
	game.stage.life.film(false)
	game.talking = false
	game.filming = false
	on = false


func skip() -> void:
	if on and not skipped:
		skipped = true
		Sfx.hush()


func _input(event: InputEvent) -> void:
	if not on or get_tree().paused:
		return
	var at := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		at = event.position
	elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		at = event.position
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			skip()
		else:
			_next = true
		get_viewport().set_input_as_handled()
		return
	if at == Vector2.INF:
		return
	if _skip_area().has_point(at):
		skip()
	else:
		_next = true


func _skip_area() -> Rect2:
	return _skip.get_rect().grow(18.0)


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if _layer.visible:
		_bars = move_toward(_bars, 1.0 if on and _blend < 0.35 else 0.0, delta * 2.2)
		_black = move_toward(_black, _black_to, delta / _black_time)
		_card_k = move_toward(_card_k, _card_to, delta * 1.3)
		_lay_out()
		_screen.queue_redraw()
		if not on and _bars <= 0.0 and _black <= 0.0:
			_layer.visible = false
	if not on:
		return
	_time += delta
	_t += delta
	if _blend >= 0.0:
		var k := _blend * _blend * (3.0 - 2.0 * _blend)
		var to := game.camera.global_transform
		var up := Vector3(0, sin(k * PI) * 0.8, 0)
		cam.global_transform = Transform3D(Basis(_blend_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), _blend_from.origin.lerp(to.origin, k) + up)
		cam.fov = lerpf(_f0, game.camera.fov, k)
		_dome.global_position = cam.global_position
	else:
		_aim_camera()


func _lay_out() -> void:
	var s := _screen.size
	var safe := Hud.safe_glass(_screen)
	var low := 112.0
	_who.position = Vector2(s.x * 0.15, s.y - low + 6.0)
	_who.size = Vector2(s.x * 0.7, 30)
	_words.position = Vector2(s.x * 0.12, s.y - low + 36.0)
	_words.size = Vector2(s.x * 0.76, 44)
	_card.position = Vector2(0, s.y * 0.5 - 62.0)
	_card.size = Vector2(s.x, 76)
	_card_low.position = Vector2(0, s.y * 0.5 + 14.0)
	_card_low.size = Vector2(s.x, 40)
	_card.modulate.a = _card_k
	_card_low.modulate.a = _card_k
	_skip.reset_size()
	_skip.position = Vector2(safe.end.x - _skip.size.x - 8.0, 12.0)
	_skip.modulate.a = 0.72 * _bars if on and not skipped else 0.0


func _paint() -> void:
	var s := _screen.size
	var b := smoothstep(0.0, 1.0, _bars)
	if _black > 0.0:
		_screen.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, _black))
	_screen.draw_rect(Rect2(0, 0, s.x, 54.0 * b), INK)
	_screen.draw_rect(Rect2(0, s.y - 112.0 * b, s.x, 112.0 * b + 1.0), INK)

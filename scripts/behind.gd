class_name Behind
extends Node3D
## A TEST (Samir asked, 1 Jan 2027): the same game seen over the hero's shoulder. Everything that only this view needs is here;
## the view from above stays as it was. Switched by the eye button or in the settings (Quality.view).

const CALM := {"dist": 3.5, "side": 0.46, "fov": 54.0}
const CLOSE := {"dist": 1.75, "side": 0.52, "fov": 40.0}
const GLASS := {"dist": 0.9, "side": 0.30, "fov": 15.0}
## How far up and down he can look.
const LOW := -1.12
const HIGH := 0.80
## Radians for each point the thumb travels on the glass.
const TURN := 0.0044
## How far off things are still drawn and alive, against the view from above.
const WIDER := 1.75
const RIDES := {"mule": [4.6, 1.9], "motorbike": [5.0, 1.7], "jeep": [6.6, 2.0], "truck": [9.5, 3.0]}

var g: Game
var yaw := 0.0
var pitch := -0.10
## The gun is at his shoulder because the player pressed the aim button.
var aim := false
## The film dome of the scenes, over the game itself.
var _dome: MeshInstance3D
var _k := 0.0
var _glass := 0.0
var _high := 1.5
var _back := 3.5
var _dressed := false
var _idle := 9.0
var _grab := 0.0
var _was := {}
var _ball := SphereShape3D.new()


func _ready() -> void:
	name = "Behind"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ball.radius = 0.17
	_dome = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 300.0
	s.height = 600.0
	s.radial_segments = 32
	s.rings = 16
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dome.gdshader")
	m.render_priority = -100
	s.material = m
	_dome.mesh = s
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.visible = false
	_dome.ignore_occlusion_culling = true
	add_child(_dome)


func _exit_tree() -> void:
	_dress(false)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Through the binoculars the old eye looks: it is made for that.
func active() -> bool:
	return Quality.view == "behind" and not g.looking_far()


## The player has changed the view.
func change() -> void:
	aim = false
	if Quality.view == "behind":
		yaw = g.hero.look_yaw()
		pitch = -0.10
	g.settle_camera()


func settle() -> void:
	yaw = g.hero.look_yaw()
	pitch = -0.10
	aim = false
	_k = 0.0
	_glass = 0.0
	_back = CALM.dist


## The mouse belongs to the eye while nothing else is open.
func _process(_delta: float) -> void:
	if g == null or g.hud == null or g.hud.touch:
		return
	var own: bool = active() and not g.filming and not get_tree().paused and g.hud.is_visible_in_tree() and not g.hud.hands_full() and DisplayServer.get_name() != "headless"
	var want := Input.MOUSE_MODE_CAPTURED if own else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != want:
		Input.mouse_mode = want


# ---------------------------------------------------------------- thumb and eye

func look() -> Vector3:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD


## A way on the glass as a way in the land, and back.
func to_land(v: Vector2) -> Vector2:
	return v.rotated(-yaw)


func to_glass(v: Vector2) -> Vector2:
	return v.rotated(yaw)


## The thumb has moved by d.
func turn(d: Vector2) -> void:
	if g.talking or not g.hero.alive:
		return
	# Finer through the sights, and a little heavier on a man.
	var k: float = TURN * Quality.turn * g.camera.fov / CALM.fov
	if g.hero.target != null and Quality.aim == "lock":
		k *= 0.62
	yaw = wrapf(yaw - d.x * k, -PI, PI)
	pitch = clampf(pitch - d.y * k, LOW, HIGH)
	if d.length() > 0.5:
		_idle = 0.0


## The gun has just come up: for a moment it may swing to the man he meant.
func grab() -> void:
	_grab = 0.35


## The man nearest the middle of the picture.
func find(cone: float, far: float) -> Person:
	var h := g.hero
	var from := g.camera.global_position
	var way := look()
	var best := 1.0
	var out: Person = null
	for p in g.people:
		if not p.alive or p.side == h.side or not p.is_in_group("shootable"):
			continue
		var d := p.global_position.distance_to(h.global_position)
		if d > far or d < 0.3:
			continue
		var off := rad_to_deg(way.angle_to(p.chest() - from))
		var room := cone + 20.0 / maxf(d, 2.5)
		var k := off / room + d * 0.004 - (0.2 if p == h.locked else 0.0) + (0.5 if p is Beast else 0.0)
		if off < room and k < best and g.on_screen(p, 1.0) and g.seen(h._tall(), p):
			best = k
			out = p
	return out


func cone() -> float:
	if Quality.aim != "lock":
		return 0.6
	return 15.0 if _grab > 0.0 else 3.6


## Where the round should go: to what lies under the cross, or to the man it is on.
func point(man: Person) -> Vector3:
	var from := g.camera.global_position
	var way := look()
	if man:
		# As high on him as the cross stands: the head is there for whoever aims at it.
		var foot := man.global_position + Vector3(0, 0.25, 0)
		var top := man.global_position + Vector3(0, man.tall() - 0.08, 0)
		var q := Geometry3D.get_closest_points_between_segments(from, from + way * 90.0, foot, top)
		return q[1]
	# What stands between the eye and the hero does not count.
	var skip := maxf((g.hero.global_position + Vector3(0, 1.2, 0) - from).dot(way), 0.0) + 0.4
	var hit := g.ray(from + way * skip, from + way * 90.0, 1)
	return hit.position if hit else from + way * 70.0


## Where something thrown without aiming lands.
func throw_at() -> Vector3:
	var h := g.hero.global_position
	var p := point(null)
	var flat := Vector3(p.x - h.x, 0, p.z - h.z).limit_length(16.0)
	return g.data.on_ground(h + flat)


## Nobody steers: the eye stays on the man the gun has found.
func _follow(delta: float) -> void:
	_idle += delta
	_grab = maxf(_grab - delta, 0.0)
	var h := g.hero
	if Quality.aim != "lock" or not h.aiming or h.target == null or _idle < 0.10:
		return
	var to := h.target.chest() - g.camera.global_position
	var fast := 1.0 - exp(-(13.0 if _grab > 0.0 else 5.0) * delta)
	yaw = lerp_angle(yaw, Person.yaw_of(to), fast)
	var rise := atan2(to.y, Vector2(to.x, to.z).length())
	# Up and down he is left alone as long as the cross is on the body.
	var half := atan2(0.5, to.length())
	if absf(rise - pitch) > half or _grab > 0.0:
		pitch = lerpf(pitch, rise, fast)


# ---------------------------------------------------------------- the camera

func camera(delta: float) -> void:
	_dress(true)
	_follow(delta)
	var h := g.hero
	var at := h.get_global_transform_interpolated().origin
	g._settle_push(delta)
	g._cam_at = Vector3(at.x, lerpf(g._cam_at.y, at.y, 1.0 - exp(-14.0 * delta)) if absf(g._cam_at.y - at.y) < 3.0 and delta > 0.0 else at.y, at.z)
	var up := h.aiming and aim
	_k = move_toward(_k, 1.0 if up else (0.35 if h.aiming else 0.0), delta * 5.0)
	_glass = move_toward(_glass, 1.0 if up and h.gun == "scoped" else 0.0, delta * 4.0)
	var k := smoothstep(0.0, 1.0, _k)
	var dist := lerpf(lerpf(CALM.dist, CLOSE.dist, k), GLASS.dist, _glass)
	var side := lerpf(lerpf(CALM.side, CLOSE.side, k), GLASS.side, _glass)
	var wide := lerpf(lerpf(CALM.fov, CLOSE.fov, k), GLASS.fov, _glass)
	var high := 1.06 if h.ducked() else 1.56
	var skip: Array[RID] = [h.get_rid()]
	var ride: Node3D = g.riding if g is Land else null
	if ride:
		var r: Array = RIDES.get(ride.get("kind"), RIDES.jeep)
		dist = r[0]
		high = r[1]
		side = 0.0
		skip.append((ride as CollisionObject3D).get_rid())
		# It turns with the road when he leaves it alone.
		if _idle > 1.0 and absf(ride.get("speed")) > 1.0:
			yaw = lerp_angle(yaw, ride.get("yaw") if ride.get("speed") > 0.0 else yaw, 1.0 - exp(-1.8 * delta))
	elif h.speed_flat() > 5.0:
		dist += 0.5
		wide += 4.0
	_high = lerpf(_high, high, 1.0 - exp(-10.0 * delta)) if delta > 0.0 else high
	var inside := g is Land and (g as Land).land.home.size() > 0
	if inside:
		dist = minf(dist, 2.1)
		side *= 0.7
	var turn_ := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(pitch + g._push.length() * 0.05, LOW, HIGH))
	var eye := g._cam_at + Vector3(0, _high, 0)
	var aside := eye + Basis(Vector3.UP, yaw) * Vector3(side, 0, 0)
	aside = eye.lerp(aside, _room(eye, aside, skip))
	var back := aside + turn_ * Vector3(0, 0, dist)
	if inside:
		# Under the ceiling.
		back.y = minf(back.y, (g as Land).land.home.at.y + 2.15)
	var free := dist * _room(aside, back, skip)
	# In at once, out slowly: no wall ever shows its inner side.
	_back = free if free < _back or delta <= 0.0 else lerpf(_back, free, 1.0 - exp(-5.0 * delta))
	var pos := aside + (back - aside).normalized() * maxf(_back, 0.25)
	pos.y = maxf(pos.y, g.data.height(pos.x, pos.z) + 0.22)
	g._shake = maxf(g._shake - delta * 1.9, 0.0)
	var t := Time.get_ticks_msec() * 0.001
	var s := g._shake * g._shake * 0.10
	g.camera.fov = wide
	g.camera.global_transform = Transform3D(turn_ * Basis.from_euler(Vector3(cos(t * 53.0), sin(t * 61.0), sin(t * 47.0)) * s), pos)
	# Nothing may be in the way right before his own back.
	h.figure.visible = pos.distance_to(eye) > 0.55 and _glass < 0.7 or h.seated
	_dome.global_position = pos
	_sky()


## Which part of the way from a to b is free.
func _room(a: Vector3, b: Vector3, skip: Array[RID]) -> float:
	if a.distance_squared_to(b) < 0.0001:
		return 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.transform = Transform3D(Basis(), a)
	q.motion = b - a
	q.collision_mask = 1
	q.exclude = skip
	var r := g._space.cast_motion(q)
	return r[0] if r.size() else 1.0


# ---------------------------------------------------------------- the land up to the sky

## The stage gets a sky, air one can see further through and land up to the horizon; off: as it was.
func _dress(on: bool) -> void:
	if on == _dressed or g == null or not is_instance_valid(g.stage):
		return
	_dressed = on
	_dome.visible = on
	g.stage.open_up(on)
	if is_instance_valid(g.camera):
		g.camera.near = 0.08 if on else 1.0
		g.camera.far = 420.0 if on else 140.0
		if not on:
			g.camera.fov = 34.0
	if not on and is_instance_valid(g.hero) and g.hero.figure and not g.looking_far():
		g.hero.figure.visible = true


func undress() -> void:
	_dress(false)


## The same air at the foot of the sky as on the last hills.
func _sky() -> void:
	_dome.visible = _dressed and not g.filming
	var e := g.stage.env
	var gloom: float = (g as Land).land.gloom if g is Land else (1.0 if g.stage.dark() else 0.0)
	var key := [e.fog_light_color, snappedf(gloom, 0.01)]
	if _was.get("key") == key:
		return
	_was["key"] = key
	var low := e.fog_light_color
	var m: ShaderMaterial = _dome.mesh.surface_get_material(0)
	m.set_shader_parameter("low", low)
	m.set_shader_parameter("high", Color(0.30, 0.44, 0.62).lerp(low, 0.25).lerp(Color(0.012, 0.020, 0.045), gloom))
	m.set_shader_parameter("glow", Color(1.0, 0.80, 0.56).lerp(Color(0.16, 0.20, 0.28), gloom))
	m.set_shader_parameter("clouds", lerpf(0.7, 0.35, gloom))
	m.set_shader_parameter("to_sun", g.stage.sun.global_basis.z)

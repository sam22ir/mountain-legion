class_name Person
extends CharacterBody3D
## Anyone who walks, aims, shoots and can be shot. Hero, soldiers and comrades build on this.

signal died(who: Person)
signal hurt(who: Person, from: Vector3)

enum Side { REBEL, ARMY, OTHER }

const GUNS := {
	"rifle": {"mag": 5, "cycle": 1.1, "bolt": true, "reload": 2.7, "damage": 100.0, "spread": 0.35, "loose": 6.0, "focus": 0.75, "noise": 36.0, "kick": 1.0,
		"muzzle": Vector3(0, 0.045, -0.88), "left": Vector3(0, -0.005, -0.38), "right": Vector3(0, -0.035, 0.03), "butt": Vector3(0, -0.045, 0.345), "bolt_at": Vector3(0.05, 0.05, -0.02)},
	"smg": {"mag": 32, "cycle": 0.11, "bolt": false, "reload": 2.2, "damage": 36.0, "spread": 1.6, "loose": 7.0, "focus": 0.5, "noise": 32.0, "kick": 0.32,
		"muzzle": Vector3(0, 0.04, -0.41), "left": Vector3(0, -0.07, -0.15), "right": Vector3(0, -0.03, 0.035), "butt": Vector3(0, 0.0, 0.28), "bolt_at": Vector3(0.0, -0.06, -0.15)},
	# Held out in both hands: the butt the shoulder reaches for lies far behind it.
	"pistol": {"mag": 6, "cycle": 0.38, "bolt": false, "reload": 2.6, "damage": 50.0, "spread": 1.5, "loose": 7.0, "focus": 0.55, "noise": 27.0, "kick": 0.55,
		"muzzle": Vector3(0, 0.045, -0.24), "left": Vector3(0.012, -0.055, 0.03), "right": Vector3(0, -0.04, 0.036), "butt": Vector3(0, -0.02, 0.50), "bolt_at": Vector3(0.0, 0.03, -0.06)},
	"lmg": {"mag": 60, "cycle": 0.10, "bolt": false, "reload": 4.6, "damage": 27.0, "spread": 1.7, "loose": 7.0, "focus": 0.9, "noise": 46.0, "kick": 0.24,
		"muzzle": Vector3(0, 0.045, -0.85), "left": Vector3(0, 0.0, -0.32), "right": Vector3(0, -0.05, 0.05), "butt": Vector3(0, 0.0, 0.33), "bolt_at": Vector3(0.03, 0.12, -0.16)},
	# The army's rifle with a glass on it: slow, and true at any distance the player can see.
	"scoped": {"mag": 5, "cycle": 1.5, "bolt": true, "reload": 2.9, "damage": 135.0, "spread": 0.10, "loose": 8.5, "focus": 1.0, "noise": 38.0, "kick": 1.05,
		"muzzle": Vector3(0, 0.045, -0.88), "left": Vector3(0, -0.005, -0.38), "right": Vector3(0, -0.035, 0.03), "butt": Vector3(0, -0.045, 0.345), "bolt_at": Vector3(0.05, 0.05, -0.02)},
	# Worked by hand after every shot. "hush": no flash, and only those beside him hear it.
	"silent": {"mag": 6, "cycle": 0.95, "bolt": false, "reload": 2.5, "damage": 62.0, "spread": 0.9, "loose": 6.0, "focus": 0.5, "noise": 6.5, "kick": 0.36, "hush": true,
		"muzzle": Vector3(0, 0.04, -0.27), "left": Vector3(0.012, -0.055, 0.03), "right": Vector3(0, -0.04, 0.036), "butt": Vector3(0, -0.02, 0.50), "bolt_at": Vector3(0.0, 0.04, 0.08)},
}
const TURN := 11.0

var game: Game
var side := Side.ARMY
var who := "soldier"
var figure: Figure
var gun := ""
var gun_node: Node3D
var in_mag := 0
var spare := 0
var hp := 100.0
var max_hp := 100.0
var alive := true
var low := false
## Rising for a moment from behind cover while staying crouched at heart.
var up := false
var aiming := false
var aim_yaw := 0.0
var aim_pitch := 0.0
var want := Vector3.ZERO
var face_move := true
## Seconds until the next shot, and until a reload is done.
var cool := 0.0
var reloading := 0.0
var busy := 0.0
## 0 is a loose aim, 1 as steady as it gets.
var focus := 0.0
## Damage taken is multiplied by this.
var armour := 1.0
## Sits in or on something that moves: somebody else decides where he is.
var seated := false
var ride: Ride = null
## The gun that slid out of his hands.
var fallen_gun: Node3D = null
## He lies on his back.
var on_back := false
var step_len := 0.0
var _plants := 0
var _yaw := 0.0
var _shape: CollisionShape3D
var _bolt_t := -1.0
var _step_side := false


func setup(g: Game, person: String, at: Vector3, yaw: float) -> void:
	game = g
	who = person
	collision_layer = 2
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.45
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.7
	_shape.shape = cap
	_shape.position.y = 0.87
	add_child(_shape)
	figure = _body(person)
	add_child(figure)
	_yaw = yaw
	aim_yaw = yaw
	figure.rotation.y = yaw
	position = game.data.on_ground(at) + Vector3(0, 0.05 + maxf(at.y, 0.0), 0)
	game.people.append(self)


## How long he takes over the bolt and the magazine; 1 is an ordinary soldier.
func pace_of(_what: String) -> float:
	return 1.0


## How fast his aim settles.
func nerve() -> float:
	return 1.0


func _body(person: String) -> Figure:
	return Figure.make(person)


## How high he can be hit.
func tall() -> float:
	return 1.02 if ducked() else 1.68


func arm(kind: String, mag := -1, rounds := 0) -> void:
	if gun_node:
		gun_node.queue_free()
		gun_node = null
	gun = kind
	_bolt_t = -1.0
	reloading = 0.0
	figure.hold.load = -1.0
	figure.hold.bolt = -1.0
	figure.hold.gun = null
	if kind == "":
		return
	gun_node = (load("res://art/props/%s.glb" % kind) as PackedScene).instantiate()
	figure.skeleton.add_child(gun_node)
	var g: Dictionary = GUNS[kind]
	in_mag = g.mag if mag < 0 else mag
	spare = rounds
	var h := figure.hold
	h.gun = gun_node
	h.muzzle = g.muzzle
	h.left_grip = g.left
	h.right_grip = g.right
	h.butt = g.butt
	h.bolt_at = g.bolt_at


## Really down behind something, not on his way over it.
func ducked() -> bool:
	return low and not up


## Swallowed by a bush or tall grass.
func concealed() -> bool:
	return ducked() and game.data.hidden_at(global_position)


func eye() -> Vector3:
	return global_position + Vector3(0, 0.95 if ducked() else 1.6, 0)


func chest() -> Vector3:
	return global_position + Vector3(0, 0.62 if ducked() else 1.22, 0)


func forward() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


func look_dir() -> Vector3:
	return Vector3(-sin(aim_yaw), 0, -cos(aim_yaw)) if aiming else forward()


func look_yaw() -> float:
	return aim_yaw if aiming else _yaw


static func yaw_of(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func speed_flat() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _physics_process(delta: float) -> void:
	if not alive:
		return
	cool = maxf(cool - delta, 0.0)
	busy = maxf(busy - delta, 0.0)
	_work_gun(delta)
	think(delta)
	var v := Vector3(velocity.x, 0, velocity.z)
	v = v.move_toward(want, (22.0 if want.length() > v.length() else 28.0) * delta)
	velocity = Vector3(v.x, velocity.y - 22.0 * delta, v.z)
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = -2.0
	move_and_slide()
	if global_position.y < -40.0:
		global_position = game.data.on_ground(global_position) + Vector3.UP
	_turn(delta)
	_steps(delta)
	var g: Dictionary = GUNS.get(gun, {})
	if not g.is_empty():
		var steady := 1.0 - clampf(speed_flat() / 3.2, 0.0, 1.0) * 0.75
		focus = move_toward(focus, steady if aiming and reloading <= 0.0 else 0.0, delta / (g.focus * nerve() if focus < steady else 0.25))


## Nobody walks sideways for long: the hips turn some way towards where he goes. way: from the barrel to there.
var _backs := false
func hips(way: float) -> float:
	var a := absf(way)
	_backs = a > (1.60 if _backs else 1.92)
	return signf(way) * (clampf(a - 0.70, 0.0, 0.95) if not _backs else clampf(a - 2.45, -0.95, 0.0))


## Filled in by hero, soldiers and comrades: decide where to go and what to aim at.
func think(_delta: float) -> void:
	pass


func _turn(delta: float) -> void:
	var v := Vector3(velocity.x, 0, velocity.z)
	var moving := v.length() > 0.4
	var target := _yaw
	if aiming:
		var off := wrapf(aim_yaw - _yaw, -PI, PI)
		# Standing still the feet stay put until the chest has turned as far as it goes.
		if moving:
			target = aim_yaw + (0.0 if ducked() else hips(wrapf(yaw_of(v) - aim_yaw, -PI, PI)))
		elif absf(off) > 0.95:
			target = aim_yaw
		elif absf(off) > 0.5:
			target = _yaw + off * 0.4
	elif moving and face_move:
		target = yaw_of(v)
	elif not face_move:
		target = aim_yaw
	_yaw += clampf(wrapf(target - _yaw, -PI, PI), -TURN * delta, TURN * delta) if absf(wrapf(target - _yaw, -PI, PI)) < 0.03 else wrapf(target - _yaw, -PI, PI) * (1.0 - exp(-TURN * delta))
	figure.rotation.y = _yaw
	var local := Basis(Vector3.UP, -_yaw) * v
	figure.velocity = Vector2(local.x, -local.z)
	figure.crouch = 1.0 if ducked() else 0.0
	var h := figure.hold
	h.aim = 1.0 if aiming and busy <= 0.0 else 0.0
	h.yaw = lerp_angle(h.yaw, clampf(wrapf(aim_yaw - _yaw, -PI, PI), -1.15, 1.15) if aiming else 0.0, 1.0 - exp(-16.0 * delta))
	h.pitch = lerpf(h.pitch, aim_pitch if aiming else 0.0, 1.0 - exp(-12.0 * delta))
	h.grip = 0.0 if busy > 0.0 else 1.0


func _steps(delta: float) -> void:
	var s := speed_flat()
	if s < 0.5 or not is_on_floor():
		return
	var now := false
	if figure.cadence > 0.0:
		# As often as his feet come down; for whoever is close, exactly when they do.
		step_len += delta * figure.cadence
		now = figure.plants != _plants if figure.every == 1 else step_len >= 1.0
		_plants = figure.plants
	else:
		step_len += s * delta
		now = step_len > 0.8 + s * 0.13
	if now:
		step_len = 0.0
		_step_side = not _step_side
		var loud := s * (0.35 if low else 1.0)
		game.footstep(self, loud)


func _work_gun(delta: float) -> void:
	var h := figure.hold
	if _bolt_t >= 0.0:
		_bolt_t += delta / (GUNS[gun].cycle * pace_of("bolt") * 0.86)
		h.bolt = clampf(_bolt_t, 0.0, 1.0)
		if _bolt_t >= 1.0:
			_bolt_t = -1.0
			h.bolt = -1.0
	if reloading > 0.0:
		reloading -= delta
		h.load = clampf(1.0 - reloading / (GUNS[gun].reload * pace_of("load")), 0.0, 1.0)
		if reloading <= 0.0:
			var take: int = mini(GUNS[gun].mag - in_mag, spare)
			in_mag += take
			spare -= take
			h.load = -1.0
			reloading = 0.0


func can_reload() -> bool:
	return gun != "" and reloading <= 0.0 and busy <= 0.0 and in_mag < int(GUNS[gun].mag) and spare > 0


func reload() -> void:
	if not can_reload():
		return
	_bolt_t = -1.0
	figure.hold.bolt = -1.0
	reloading = GUNS[gun].reload * pace_of("load")
	Sfx.at("reload" if GUNS[gun].bolt else "reload_smg", global_position, -4.0)


func spread_now() -> float:
	var g: Dictionary = GUNS[gun]
	return lerpf(g.loose, g.spread, focus) * (0.8 if low else 1.0)


func _power() -> float:
	return GUNS[gun].damage


## Sends one round towards a point. Returns true if the gun went off.
func shoot_at(point: Vector3, extra_spread := 0.0) -> bool:
	if gun == "" or cool > 0.0 or reloading > 0.0 or busy > 0.0:
		return false
	if in_mag <= 0:
		return false
	var g: Dictionary = GUNS[gun]
	in_mag -= 1
	cool = g.cycle * (pace_of("bolt") if g.bolt else 1.0)
	var from := figure.hold.muzzle_position()
	# The barrel may poke through a wall: then the round starts behind it.
	var inner := chest() + Vector3(0, 0.12, 0)
	var block := game.ray(inner, from, 1)
	if block:
		from = inner
	var dir := (point - from).normalized()
	var s := deg_to_rad(spread_now() + extra_spread)
	dir = dir.rotated(Vector3.UP, randfn(0.0, s * 0.5))
	dir = (dir + Vector3.UP * randfn(0.0, s * 0.18)).normalized()
	game.bullets.fire(self, from, dir, _power())
	figure.hold.kick(g.kick)
	focus *= 0.35 if g.bolt else 0.93
	if g.bolt and in_mag > 0:
		_bolt_t = 0.0
		get_tree().create_timer(0.3, false).timeout.connect(func() -> void:
			if alive and gun != "" and GUNS[gun].bolt:
				Sfx.at("bolt", global_position, -6.0))
	game.muzzle(self, from, dir, g)
	return true


func take_hit(damage: float, from: Vector3, by: Person) -> void:
	if not alive:
		return
	hp -= damage * armour
	hurt.emit(self, from)
	if hp <= 0.0:
		_fall(from, by)
	else:
		Sfx.at("pain", global_position, -4.0)
		figure.play_upper(["hit_chest", "hit_l", "hit_r", "hit_stomach"].pick_random(), 1.4)


## What a round does to a man who stays on his feet: metres a second he is thrown back, and how long he needs to find himself.
const BLOW := {"rifle": [4.0, 0.75], "pistol": [1.8, 0.35], "smg": [2.0, 0.35], "lmg": [2.6, 0.40], "scoped": [4.4, 0.9], "silent": [1.8, 0.4]}
func stumble(from: Vector3, by: Person) -> float:
	var b: Array = BLOW.get(by.gun if by else "", [1.2, 0.3])
	var away := (global_position - from) * Vector3(1, 0, 1)
	velocity += away.normalized() * float(b[0])
	return b[1]


func _fall(from: Vector3, _by: Person) -> void:
	if ride:
		ride.throw_out(self)
	alive = false
	want = Vector3.ZERO
	_shape.disabled = true
	collision_layer = 0
	set_physics_process(false)
	var away := global_position - from
	away.y = 0
	# Hit from the front they go back, hit from behind they go forward.
	var front := forward().dot(away.normalized()) < 0.0
	on_back = front
	figure.die("death_a" if front else "death_b")
	global_position = game.data.on_ground(global_position) if not test_move(global_transform, Vector3.DOWN * 0.3) else global_position
	_drop_gun()
	died.emit(self)


func _drop_gun() -> void:
	if gun_node == null:
		return
	var t := figure.hold.gun_transform()
	gun_node.get_parent().remove_child(gun_node)
	game.add_child(gun_node)
	gun_node.global_transform = t
	var ground := game.data.on_ground(t.origin + forward() * 0.3)
	if global_position.y > ground.y + 1.5:
		ground.y = global_position.y
	var end := Transform3D(Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.BACK, PI * 0.5), ground + Vector3(0, 0.05, 0))
	var node := gun_node
	fallen_gun = node
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(node):
			node.global_transform = t.interpolate_with(end, k), 0.0, 1.0, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	gun_node = null


## Walks along a list of points. Returns true when the last one is reached.
var _path := PackedVector3Array()
var _path_i := 0
var _path_goal := Vector3.INF
var _path_wait := 0.0
var _jam := 0.0
var _slide := 0.0
var _slide_way := 1.0
func walk_to(goal: Vector3, speed: float, delta: float, near := 0.6) -> bool:
	_path_wait -= delta
	var flat := Vector2(goal.x - global_position.x, goal.z - global_position.z).length()
	if flat < near:
		want = Vector3.ZERO
		return true
	if (goal.distance_to(_path_goal) > 1.2 or (_path_wait <= 0.0 and speed_flat() < 0.2)) and game.path_turn():
		_path_goal = goal
		_path = game.data.path(global_position, goal)
		_path_i = 0
		_path_wait = 1.0 + randf() * 0.5
	while _path_i < _path.size() and Vector2(_path[_path_i].x - global_position.x, _path[_path_i].z - global_position.z).length() < 0.55:
		_path_i += 1
	if _path_i >= _path.size():
		want = Vector3.ZERO
		return _path.size() > 0
	var d := _path[_path_i] - global_position
	d.y = 0
	want = d.normalized() * speed
	# The map of free ground is coarse: a corner of a rock may still be in the way. Slide round it, the other side next time.
	_jam = _jam + delta if speed_flat() < 0.25 else maxf(_jam - delta * 2.0, 0.0)
	if _jam > 0.7:
		_jam = 0.0
		_slide = 0.6
		_slide_way = -_slide_way
	if _slide > 0.0:
		_slide -= delta
		want = want.rotated(Vector3.UP, 1.75 * _slide_way)
	# Keep out of each other's way.
	for p in game.people:
		if p != self and p.alive:
			var o := global_position - p.global_position
			o.y = 0
			var l := o.length()
			if l < 0.9 and l > 0.01:
				want += o / l * (0.9 - l) * 3.5
	return false

class_name Extra
extends Node3D
## An actor in a film scene: the same body as in the game, without its mind. Walks along marks, looks where he is told.

var figure: Figure
var gaze: Gaze
var data: WorldData
var gun_node: Node3D
var yaw := 0.0
var speed := 0.0
var _path: Array[Vector3] = []
var _pace := 1.3
var _step := 0.0
var _off := Vector3.ZERO
## Heard walking.
var loud := true


static func make(d: WorldData, who: String, at: Vector3, turn := 0.0) -> Extra:
	var e := Extra.new()
	e.data = d
	e.name = who
	e.figure = Figure.make(who)
	e.add_child(e.figure)
	e.gaze = Gaze.new()
	e.figure.skeleton.add_child(e.gaze)
	e.place(at, turn)
	return e


func place(at: Vector3, turn := INF) -> void:
	position = data.on_ground(at) + Vector3(0, at.y, 0)
	_off.y = at.y
	if turn != INF:
		yaw = turn
	figure.rotation.y = yaw
	_path.clear()


## Yaw that faces a spot.
func face(at: Vector3) -> void:
	yaw = Person.yaw_of(at - position)


func go(points: Array, pace := 1.3) -> void:
	_path.assign(points)
	_pace = pace


func arrived() -> bool:
	return _path.is_empty()


## "hands": low and ready. "back": slung across the shoulders, hands free. "": nothing.
func give(kind: String, how := "back") -> void:
	figure.hold.gun = null
	if gun_node:
		var p := gun_node.get_parent()
		gun_node.queue_free()
		if p is BoneAttachment3D:
			p.queue_free()
		gun_node = null
	if kind == "":
		return
	gun_node = (load("res://art/props/%s.glb" % kind) as PackedScene).instantiate()
	if how == "back":
		var b := BoneAttachment3D.new()
		figure.skeleton.add_child(b)
		b.bone_name = "spine_03"
		b.add_child(gun_node)
		var rest := figure.skeleton.get_bone_global_rest(figure.skeleton.find_bone("spine_03"))
		# Butt at the right hip, barrel over the left shoulder.
		var want := Transform3D(Basis.looking_at(Vector3(0.42, 1.0, 0.10).normalized(), Vector3(0, 0, -1)), Vector3(-0.02, 1.20, -0.20))
		gun_node.transform = rest.affine_inverse() * want
		return
	figure.skeleton.add_child(gun_node)
	var g: Dictionary = Person.GUNS[kind]
	var h := figure.hold
	h.gun = gun_node
	h.muzzle = g.muzzle
	h.left_grip = g.left
	h.right_grip = g.right
	h.butt = g.butt
	h.bolt_at = g.bolt_at


## In a pose from the first picture on.
func settle(clip: String) -> void:
	figure.stay(clip)
	figure._stay = 1.0


func head() -> Vector3:
	return figure.bone_position("head") + Vector3(0, 0.09, 0)


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func _process(delta: float) -> void:
	var want := 0.0
	if _path.size():
		var to := _path[0] - position
		to.y = 0
		if to.length() < maxf(0.12, speed * delta * 1.2):
			_path.remove_at(0)
		else:
			want = _pace
			yaw = lerp_angle(yaw, Person.yaw_of(to), 1.0 - exp(-7.0 * delta))
	speed = move_toward(speed, want, 7.0 * delta)
	if speed > 0.01:
		position += forward() * speed * delta
	position.y = lerpf(position.y, data.height(position.x, position.z) + _off.y, 1.0 - exp(-18.0 * delta))
	figure.rotation.y = lerp_angle(figure.rotation.y, yaw, 1.0 - exp(-8.0 * delta))
	figure.velocity = Vector2(0, speed)
	if loud and speed > 0.5:
		_step += speed * delta
		if _step > 0.72 + speed * 0.13:
			_step = 0.0
			Sfx.at("step", position, -9.0 if speed < 3.0 else -5.0)

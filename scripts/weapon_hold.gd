class_name WeaponHold
extends SkeletonModifier3D
## Puts a long gun in both hands on top of whatever the body is doing: turns the chest to the
## target, sets the gun at the shoulder or low, then bends each arm to reach it.

## Turn of the target from where the hips face, and its rise, in radians.
var yaw := 0.0
var pitch := 0.0
var aim := 0.0
var crouch := 0.0
var sprint := 0.0
var stride := 0.0
## 0 to 1 while the bolt is worked or a clip is loaded, otherwise -1.
var bolt := -1.0
var load := -1.0
## 1 when both hands are on the gun. Knife, bandage and roll take it down to 0.
var grip := 1.0
var gun: Node3D
var muzzle := Vector3(0, 0.03, -0.8)
var right_grip := Vector3(0, -0.03, 0.02)
var left_grip := Vector3(0, -0.01, -0.36)
var bolt_at := Vector3(0.05, 0.05, -0.02)
var butt := Vector3(0, -0.03, 0.34)

var _kick := 0.0
var _kick_v := 0.0
var _aim := 0.0
var _grip := 1.0
var _b := {}
var _palm := {}
var _fingers := {}
var _time := 0.0
var _gun_pose := Transform3D()
var _sway := Vector2.ZERO


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null or sk.get_bone_count() == 0:
		return
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "clavicle_r", "upperarm_l", "lowerarm_l", "hand_l",
			"upperarm_r", "lowerarm_r", "hand_r", "middle_01_l", "middle_01_r", "index_01_l", "index_01_r", "pinky_01_l", "pinky_01_r"]:
		_b[n] = sk.find_bone(n)
	for s in ["l", "r"]:
		var w := sk.get_bone_global_rest(_b["hand_" + s])
		var along := (sk.get_bone_global_rest(_b["middle_01_" + s]).origin - w.origin).normalized()
		var across := (sk.get_bone_global_rest(_b["index_01_" + s]).origin - sk.get_bone_global_rest(_b["pinky_01_" + s]).origin).normalized()
		var palm := along.cross(across).normalized() * (1.0 if s == "l" else -1.0)
		# How the hand bone sits inside the frame made of its fingers and its palm.
		_palm[s] = _frame(along, palm).inverse() * w.basis.orthonormalized()
	var clip: Animation = Figure.MOVES.get_animation("grip")
	for t in clip.get_track_count():
		var bone := clip.track_get_path(t).get_concatenated_subnames()
		for f in ["index", "middle", "ring", "pinky", "thumb"]:
			if bone.begins_with(f) and clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				_fingers[sk.find_bone(bone)] = clip.rotation_track_interpolate(t, 0.0)


static func _frame(along: Vector3, palm: Vector3) -> Basis:
	var z := palm.slide(along.normalized()).normalized()
	return Basis(along.normalized().cross(z), along.normalized(), z)


func kick(power := 1.0) -> void:
	_kick_v += 9.0 * power


## The gun leaves the hands for good.
func release() -> void:
	active = false


func gun_transform() -> Transform3D:
	return get_skeleton().global_transform * _gun_pose


func muzzle_position() -> Vector3:
	return gun_transform() * muzzle


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if gun == null or sk == null:
		return
	_time += delta
	_aim = lerpf(_aim, aim, 1.0 - exp(-14.0 * delta))
	_grip = lerpf(_grip, grip, 1.0 - exp(-14.0 * delta))
	# A spring: up and back with the shot, then settling.
	_kick_v += (-_kick * 260.0 - _kick_v * 21.0) * delta
	_kick = clampf(_kick + _kick_v * delta, -0.1, 1.0)
	var turn := yaw * _grip
	# The model looks down +Z inside the skeleton, so a turn to the right is negative.
	# The left shoulder leads when the gun is up.
	var blade := -0.42 * _aim * _grip
	for i in 3:
		var b: int = _b["spine_0%d" % (i + 1)]
		var g := sk.get_bone_global_pose(b)
		var side := Basis(Vector3.UP, turn) * Vector3.RIGHT
		g.basis = Basis(Vector3.UP, turn / 3.0 + blade / 3.0) * Basis(side, (-pitch * 0.5 + _aim * 0.10 - _kick * 0.05) * _grip / 3.0) * g.basis
		sk.set_bone_global_pose(b, g)
	var facing := Basis(Vector3.UP, turn)
	var h := sk.get_bone_global_pose(_b["head"])
	var look := facing * Basis(Vector3.RIGHT, 0.10 + 0.12 * _aim - pitch)
	var rest_h := sk.get_bone_global_rest(_b["head"]).basis
	h.basis = h.basis.orthonormalized().slerp((look * rest_h).orthonormalized(), 0.85 * _grip)
	sk.set_bone_global_pose(_b["head"], h)

	var shoulder := sk.get_bone_global_pose(_b["upperarm_r"]).origin
	var neck := sk.get_bone_global_pose(_b["neck_01"]).origin
	# Three ways to carry it, all in the frame of the target: +Z ahead, +X to the left.
	var bob := sin(_time * TAU * 1.9) * 0.012 * stride
	var breathe := sin(_time * 1.7) * 0.004
	var up := Transform3D(facing * Basis(Vector3.RIGHT, -pitch), Vector3.ZERO)
	var flip := Basis(Vector3.UP, PI)
	var aimed := Transform3D(up.basis * Basis(Vector3.RIGHT, -_kick * 0.24) * flip, Vector3.ZERO)
	var butt_at := shoulder.lerp(neck, 0.34) + facing * Vector3(0, -0.035 + breathe, 0.075 - _kick * 0.10)
	aimed.origin = butt_at - aimed.basis * butt
	var low_b := facing * Basis(Vector3.UP, 0.62) * Basis(Vector3.RIGHT, 0.42) * flip
	var low := Transform3D(low_b, neck + facing * Vector3(-0.10, -0.33 + bob + breathe, 0.20) - low_b * Vector3(0, 0, 0.05))
	var port_b := facing * Basis(Vector3.UP, 0.95) * Basis(Vector3.RIGHT, -0.55) * flip
	var port := Transform3D(port_b, neck + facing * Vector3(-0.07, -0.26 + bob * 1.6, 0.21))
	var pose := low.interpolate_with(port, sprint)
	pose = pose.interpolate_with(aimed, smoothstep(0.0, 1.0, _aim))
	if load >= 0.0:
		var k := smoothstep(0.0, 0.12, load) * (1.0 - smoothstep(0.88, 1.0, load))
		var rb := facing * Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -0.35) * flip * Basis(Vector3.BACK, 0.35)
		pose = pose.interpolate_with(Transform3D(rb, neck + facing * Vector3(-0.06, -0.30, 0.24)), k)
	elif bolt >= 0.0:
		var k2 := sin(clampf(bolt, 0.0, 1.0) * PI)
		pose.basis = pose.basis * Basis(Vector3.BACK, 0.16 * k2) * Basis(Vector3.RIGHT, -0.05 * k2)
	var hr := sk.get_bone_global_pose(_b["hand_r"])
	if _grip < 0.99:
		# One hand keeps it while the other works.
		var carry := Transform3D(facing * Basis(Vector3.UP, 0.2) * Basis(Vector3.RIGHT, 0.9) * flip, hr.origin + Vector3(0, -0.02, 0))
		pose = carry.interpolate_with(pose, _grip)
	_gun_pose = pose
	gun.transform = pose

	if _grip > 0.02:
		var rt := pose * right_grip
		var r_along := pose.basis * Vector3(-0.30, -0.42, -0.85)
		var r_palm := pose.basis * Vector3(-0.95, 0.05, 0.30)
		var work := 0.0
		if bolt >= 0.0:
			work = smoothstep(0.08, 0.28, bolt) * (1.0 - smoothstep(0.80, 0.98, bolt))
			var pull := smoothstep(0.28, 0.48, bolt) * (1.0 - smoothstep(0.55, 0.78, bolt))
			rt = rt.lerp(pose * (bolt_at + Vector3(0.02, 0.02, 0.10 * pull)), work)
		elif load >= 0.0:
			# To the pouch and back to the breech, three rounds of it.
			var c := fmod(clampf((load - 0.1) / 0.8, 0.0, 0.999) * 3.0, 1.0)
			var on := smoothstep(0.04, 0.14, load) * (1.0 - smoothstep(0.88, 0.97, load))
			var pouch := sk.get_bone_global_pose(_b["pelvis"]).origin + facing * Vector3(-0.17, 0.10, 0.12)
			var there := (pose * (bolt_at + Vector3(0, 0.03, -0.02))).lerp(pouch, 0.5 + 0.5 * cos(c * TAU))
			rt = rt.lerp(there, on)
			work = on
		r_along = r_along.lerp(pose.basis * Vector3(-0.55, -0.35, -0.6), work)
		_reach(sk, "r", rt, r_along, r_palm, facing * Vector3(-0.75, -0.62 - 0.2 * _aim, -0.35), _grip)
		var l_along := pose.basis * Vector3(0.62, 0.30, -0.72)
		var l_palm := pose.basis * Vector3(0.25, 0.95, 0.10)
		_reach(sk, "l", pose * left_grip, l_along, l_palm, facing * Vector3(0.45, -1.0, 0.10), _grip)
		for f: int in _fingers:
			var q := sk.get_bone_pose_rotation(f)
			sk.set_bone_pose_rotation(f, q.slerp(_fingers[f], 0.9 * _grip))


## Bends one arm so its palm lands on a point. pole: the way the elbow should go.
func _reach(sk: Skeleton3D, s: String, target: Vector3, along: Vector3, palm: Vector3, pole: Vector3, w: float) -> void:
	var ua: int = _b["upperarm_" + s]
	var la: int = _b["lowerarm_" + s]
	var ha: int = _b["hand_" + s]
	var gu := sk.get_bone_global_pose(ua)
	var gl := sk.get_bone_global_pose(la)
	var gh := sk.get_bone_global_pose(ha)
	# The palm is what touches the gun, not the wrist.
	var hand_basis: Basis = _frame(along, palm) * _palm[s]
	var wrist := target - along.normalized() * 0.075 - palm.normalized() * 0.022
	wrist = gh.origin.lerp(wrist, w)
	var a := gu.origin.distance_to(gl.origin)
	var b := gl.origin.distance_to(gh.origin)
	var to := wrist - gu.origin
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.005)
	var dir := to.normalized()
	var bend := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var side := pole.slide(dir).normalized()
	var elbow := gu.origin + dir * cos(bend) * a + side * sin(bend) * a
	elbow = gl.origin.lerp(elbow, w)
	elbow = gu.origin + (elbow - gu.origin).normalized() * a
	gu.basis = Basis(Quaternion((gl.origin - gu.origin).normalized(), (elbow - gu.origin).normalized())) * gu.basis
	sk.set_bone_global_pose(ua, gu)
	gl = sk.get_bone_global_pose(la)
	var now := sk.get_bone_global_pose(ha).origin
	var end := gu.origin + dir * d
	gl.basis = Basis(Quaternion((now - gl.origin).normalized(), (end - gl.origin).normalized())) * gl.basis
	sk.set_bone_global_pose(la, gl)
	gh = sk.get_bone_global_pose(ha)
	gh.basis = gh.basis.orthonormalized().slerp(hand_basis.orthonormalized(), w)
	sk.set_bone_global_pose(ha, gh)

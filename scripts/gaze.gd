class_name Gaze
extends SkeletonModifier3D
## Turns head and neck towards a point in the world, as far as a neck goes, and lets them live a little while he speaks.

var at := Vector3.INF
var speaking := false
## Seconds until the head has turned.
var ease_time := 0.35
var _k := 0.0
var _dir := Vector3(0, 0, 1)
var _t := randf() * 9.0


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_t += delta
	var head := sk.find_bone("head")
	var neck := sk.find_bone("neck_01")
	var pose := sk.get_bone_global_pose(head)
	# The rig looks down +Z.
	var face := pose.basis.orthonormalized() * sk.get_bone_global_rest(head).basis.orthonormalized().inverse() * Vector3(0, 0, 1)
	var goal := face
	if at != Vector3.INF:
		goal = (sk.global_transform.affine_inverse() * at - pose.origin).normalized()
		var body := Vector3(0, 0, 1)
		var off := body.angle_to(goal)
		if off > 1.25:
			goal = body.slerp(goal, 1.25 / off)
	_k = move_toward(_k, 1.0 if at != Vector3.INF else 0.0, delta / ease_time)
	_dir = _dir.slerp(goal, 1.0 - exp(-delta / ease_time * 2.2)).normalized()
	var to := face.slerp(_dir, smoothstep(0.0, 1.0, _k)).normalized()
	if speaking:
		to = to.rotated(Vector3.RIGHT, 0.055 * sin(_t * 5.1) * sin(_t * 1.7)).rotated(Vector3.UP, 0.05 * sin(_t * 2.3 + 1.0))
	var turn := Quaternion(face, to)
	var half := Quaternion.IDENTITY.slerp(turn, 0.42)
	var np := sk.get_bone_global_pose(neck)
	sk.set_bone_global_pose(neck, Transform3D(Basis(half) * np.basis, np.origin))
	pose = sk.get_bone_global_pose(head)
	sk.set_bone_global_pose(head, Transform3D(Basis(Quaternion.IDENTITY.slerp(turn, 0.58)) * pose.basis, pose.origin))

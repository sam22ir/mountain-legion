extends SceneTree
## Moves the CC0 Quaternius clips onto our own skeleton and saves one library.
##   godot --headless -s tools/godot/retarget.gd -- <folder with UAL1.glb and UAL2.glb>
## Every bone takes the turn it makes in the source, measured from a rest pose that is first
## lined up with ours, so an A-pose and a T-pose agree.

const FPS := 30.0
const OUT := "res://art/people/moves.res"

## our name: [file, clip]
const CLIPS := {
	"idle": [1, "Idle_Loop"], "look": [1, "Idle_LookAround_Loop"], "talk": [1, "Idle_Talking_Loop"],
	"tired": [1, "Idle_Tired_Loop"], "sit": [1, "GroundSit_Idle_Loop"], "sit_up": [1, "GroundSit_Exit"],
	"walk_f": [2, "Walk_Fwd_Loop"], "walk_fl": [2, "Walk_Fwd_L_Loop"], "walk_fr": [2, "Walk_Fwd_R_Loop"],
	"walk_l": [2, "Walk_L_Loop"], "walk_r": [2, "Walk_R_Loop"], "walk_b": [2, "Walk_Bwd_Loop"],
	"walk_bl": [2, "Walk_Bwd_L_Loop"], "walk_br": [2, "Walk_Bwd_R_Loop"],
	"jog_f": [1, "Jog_Fwd_Loop"], "jog_fl": [1, "Jog_Fwd_L_Loop"], "jog_fr": [1, "Jog_Fwd_R_Loop"],
	"jog_l": [1, "Jog_Left_Loop"], "jog_r": [1, "Jog_Right_Loop"], "jog_b": [1, "Jog_Bwd_Loop"],
	"jog_bl": [1, "Jog_Bwd_L_Loop"], "jog_br": [1, "Jog_Bwd_R_Loop"], "sprint": [1, "Sprint_Loop"],
	"crouch": [1, "Crouch_Idle_Loop"], "crouch_f": [1, "Crouch_Fwd_Loop"], "crouch_fl": [1, "Crouch_Fwd_L_Loop"],
	"crouch_fr": [1, "Crouch_Fwd_R_Loop"], "crouch_l": [1, "Crouch_Left_Loop"], "crouch_r": [1, "Crouch_Right_Loop"],
	"crouch_b": [1, "Crouch_Bwd_Loop"], "crouch_bl": [1, "Crouch_Bwd_L_Loop"], "crouch_br": [1, "Crouch_Bwd_R_Loop"],
	"death_a": [1, "Death01"], "death_b": [1, "Death02"], "hit_chest": [1, "Hit_Chest"], "hit_l": [1, "Hit_Shoulder_L"],
	"hit_r": [1, "Hit_Shoulder_R"], "hit_stomach": [1, "Hit_Stomach"], "roll": [1, "Roll"], "kneel_work": [1, "Fixing_Kneeling"],
	"pickup": [1, "PickUp_Kneeling"], "interact": [1, "Interact"], "stab": [1, "Sword_Attack"], "grip": [1, "Pistol_Idle_Loop"],
	"throw": [2, "OverhandThrow"], "bandage": [2, "Bandage_Loop"], "vault": [2, "SafetyVault"], "stand_up": [2, "LayToIdle"], "drive": [1, "Driving_Loop"],
}

## Which child shows where a bone points. Bones not listed keep their own direction.
const POINTS := {
	"clavicle_l": "upperarm_l", "upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l", "hand_l": "middle_01_l",
	"clavicle_r": "upperarm_r", "upperarm_r": "lowerarm_r", "lowerarm_r": "hand_r", "hand_r": "middle_01_r",
	"thigh_l": "calf_l", "calf_l": "foot_l", "thigh_r": "calf_r", "calf_r": "foot_r",
}


func _initialize() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	var tgt := _skeleton(_load("res://art/people/mourad.glb"))
	var lib := AnimationLibrary.new()
	var src_scene := {1: _load(folder.path_join("UAL1.glb")), 2: _load(folder.path_join("UAL2.glb"))}
	for name: String in CLIPS:
		var from: Array = CLIPS[name]
		var scene: Node = src_scene[from[0]]
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var clip: Animation = null
		for n in player.get_animation_list():
			if String(n).get_file() == from[1]:
				clip = player.get_animation(n)
		if clip == null:
			push_error("no clip " + from[1])
			continue
		lib.add_animation(name, _retarget(name, clip, _skeleton(scene), tgt, String(from[1]).ends_with("_Loop")))
	ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("saved ", OUT, " ", FileAccess.get_file_as_bytes(OUT).size() / 1024, " KB")
	quit()


func _load(path: String) -> Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	assert(doc.append_from_file(ProjectSettings.globalize_path(path), state) == OK)
	return doc.generate_scene(state)


func _skeleton(n: Node) -> Skeleton3D:
	return n.find_children("*", "Skeleton3D", true, false)[0]


func _find(sk: Skeleton3D, bone: String) -> int:
	for b in [bone, bone.capitalize(), bone.to_lower()]:
		var i := sk.find_bone(b)
		if i >= 0:
			return i
	return -1


func _retarget(name: String, clip: Animation, src: Skeleton3D, tgt: Skeleton3D, loop: bool) -> Animation:
	var out := Animation.new()
	# Every stride lasts one second here: the clips then stay in step while they blend, and the
	# game sets the pace from the real speed.
	var stretch := 1.0
	for w in ["walk_", "jog_", "sprint", "crouch_"]:
		if name.begins_with(w):
			stretch = 1.0 / clip.length
	out.length = clip.length * stretch
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	out.step = 1.0 / FPS
	var rot := {}
	var pos := {}
	for t in clip.get_track_count():
		var b := src.find_bone(clip.track_get_path(t).get_concatenated_subnames())
		if clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			rot[b] = t
		elif clip.track_get_type(t) == Animation.TYPE_POSITION_3D:
			pos[b] = t
	var align := {}
	for i in tgt.get_bone_count():
		var n := tgt.get_bone_name(i)
		align[i] = Quaternion.IDENTITY
		if POINTS.has(n):
			var c := tgt.find_bone(POINTS[n])
			var a := (tgt.get_bone_global_rest(c).origin - tgt.get_bone_global_rest(i).origin).normalized()
			var s := (src.get_bone_global_rest(_find(src, POINTS[n])).origin - src.get_bone_global_rest(_find(src, n)).origin).normalized()
			align[i] = Quaternion(a, s)
		else:
			# Fingers follow the hand they sit on.
			for side in ["_l", "_r"]:
				if n.ends_with(side) and (n.begins_with("index") or n.begins_with("middle") or n.begins_with("ring") or n.begins_with("pinky") or n.begins_with("thumb")):
					align[i] = align[tgt.find_bone("hand" + side)]
	var hip_t := tgt.find_bone("pelvis")
	var hip_s := _find(src, "pelvis")
	var scale := tgt.get_bone_global_rest(hip_t).origin.y / src.get_bone_global_rest(hip_s).origin.y
	var tracks := {}
	for i in tgt.get_bone_count():
		if _find(src, tgt.get_bone_name(i)) < 0 or tgt.get_bone_parent(i) < 0:
			continue
		var t := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(t, "Rig/Skeleton3D:" + tgt.get_bone_name(i))
		tracks[i] = t
	var hip_track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hip_track, "Rig/Skeleton3D:pelvis")
	var frames := int(round(clip.length * FPS)) + 1
	var stride := []
	for f in frames:
		var time := minf(f / FPS, clip.length)
		var sg: Array[Transform3D] = []
		sg.resize(src.get_bone_count())
		for i in src.get_bone_count():
			var rest := src.get_bone_rest(i)
			var q := rest.basis.get_rotation_quaternion()
			var p := rest.origin
			if rot.has(i):
				q = clip.rotation_track_interpolate(rot[i], time)
			if pos.has(i):
				p = clip.position_track_interpolate(pos[i], time)
			var x := Transform3D(Basis(q), p)
			var par := src.get_bone_parent(i)
			sg[i] = x if par < 0 else sg[par] * x
		var tg: Array[Quaternion] = []
		tg.resize(tgt.get_bone_count())
		for i in tgt.get_bone_count():
			var rest_g := tgt.get_bone_global_rest(i).basis.get_rotation_quaternion()
			var par := tgt.get_bone_parent(i)
			if not tracks.has(i):
				tg[i] = rest_g
				continue
			var s := _find(src, tgt.get_bone_name(i))
			var d := sg[s].basis.get_rotation_quaternion() * src.get_bone_global_rest(s).basis.get_rotation_quaternion().inverse()
			tg[i] = (d * align[i] * rest_g).normalized()
			out.rotation_track_insert_key(tracks[i], time * stretch, (tg[par].inverse() * tg[i]).normalized())
		var shift := (sg[hip_s].origin - src.get_bone_global_rest(hip_s).origin) * scale
		var hp := tgt.get_bone_global_rest(tgt.get_bone_parent(hip_t)).affine_inverse() * (tgt.get_bone_global_rest(hip_t).origin + shift)
		out.position_track_insert_key(hip_track, time * stretch, hp)
		stride.append([sg[_find(src, "foot_l")].origin * scale, sg[_find(src, "foot_r")].origin * scale])
	# How fast the ground should pass under the planted foot, so feet do not slide.
	if loop:
		var fastest := []
		for k in 2:
			for f in range(1, frames):
				var a: Vector3 = stride[f - 1][k]
				var b: Vector3 = stride[f][k]
				var low := minf(stride[f - 1][k].y, stride[f][k].y)
				var floor_y := INF
				for g in stride:
					floor_y = minf(floor_y, g[k].y)
				if low < floor_y + 0.03:
					fastest.append(Vector2(b.x - a.x, b.z - a.z).length() * FPS)
		fastest.sort()
		var v: float = fastest[fastest.size() / 2] if fastest.size() else 0.0
		print("%-10s %.2fs  %.2f m/s" % [name, clip.length, v])
		out.set_meta("speed", v)

	return out

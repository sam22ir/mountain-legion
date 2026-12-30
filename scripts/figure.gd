class_name Figure
extends Node3D
## One animated person: the mesh, the blend of moves under it and the hold on the weapon.
## The owner sets a few numbers (speed, crouch, aim) and calls play_*; nothing else is needed.

const MOVES: AnimationLibrary = preload("res://art/people/moves.res")
const DIRS := {"f": Vector2(0, 1), "fl": Vector2(-0.707, 0.707), "fr": Vector2(0.707, 0.707), "l": Vector2(-1, 0), "r": Vector2(1, 0),
	"b": Vector2(0, -1), "bl": Vector2(-0.707, -0.707), "br": Vector2(0.707, -0.707)}
const LEGS := ["root", "Root", "pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]
const JOG := 4.4
const SPRINT := 6.2
## How fast each clip really walks, in metres a second at its own pace: ahead, slanting ahead, aside, slanting back, back.
## Measured from the planted foot; with these the foot on the ground stays where it is.
const PACE_WALK := [1.26, 1.26, 0.72, 1.34, 1.34]
const PACE_JOG := [5.83, 5.85, 1.79, 3.84, 3.56]
const PACE_LOW := [1.46, 1.46, 0.90, 1.42, 1.46]
const PACE_SPRINT := 5.58

## Local velocity in metres a second: x to the right, y forwards.
var velocity := Vector2.ZERO
var crouch := 0.0
var skeleton: Skeleton3D
var hold: WeaponHold
var mesh: MeshInstance3D
var tree: AnimationTree
var _shown := Vector2.ZERO
var _crouch := 0.0
var _upper_until := 0.0
var _stay := 0.0
var _stay_target := 0.0
var _time := 0.0
var _dead := false
## Bones are worked out every so many frames: 1 for whoever is close, more for a man nobody can see.
var every := 1
## Steps a second, and how many times a foot has come down.
var cadence := 0.0
var plants := 0
var _left_low := false
var _foot := [0, 0]
## He leans into a start, a stop and a turn.
var _lean := Vector2.ZERO
var _body: Node3D
var _owed := 0.0
var _count := randi() % 4


static func make(who: String) -> Figure:
	var f := Figure.new()
	f.name = "Figure"
	var body: Node3D = load("res://art/people/%s.glb" % who).instantiate()
	body.name = "Body"
	f.add_child(body)
	f._build(body)
	return f


func _build(body: Node3D) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	mesh = skeleton.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.extra_cull_margin = 1.0
	dress(mesh)
	_blob()
	# The rig looks down +Z; the game looks down -Z.
	body.rotation.y = PI
	_body = body
	var player := AnimationPlayer.new()
	player.name = "Moves"
	body.add_child(player)
	player.root_node = NodePath("..")
	player.add_animation_library("", MOVES)
	tree = AnimationTree.new()
	tree.name = "Tree"
	tree.tree_root = _tree()
	body.add_child(tree)
	tree.anim_player = NodePath("../Moves")
	tree.active = true
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	_foot = [skeleton.find_bone("ball_l"), skeleton.find_bone("ball_r")]
	hold = WeaponHold.new()
	hold.name = "Hold"
	skeleton.add_child(hold)


## The model comes with a plain material; people get their own, one for each picture of clothes.
static var _suits := {}
static func dress(m: MeshInstance3D) -> void:
	for i in m.mesh.get_surface_count():
		var old := m.mesh.surface_get_material(i) as BaseMaterial3D
		if old == null or old.albedo_texture == null:
			continue
		var tex := old.albedo_texture
		if not _suits.has(tex):
			var s := ShaderMaterial.new()
			s.shader = load("res://shaders/person.gdshader")
			s.set_shader_parameter("albedo_tex", tex)
			s.set_shader_parameter("weave", load("res://art/surfaces/folds_n.jpg"))
			_suits[tex] = s
		m.set_surface_override_material(i, _suits[tex])


static var _patch: PlaneMesh
func _blob() -> void:
	if _patch == null:
		_patch = PlaneMesh.new()
		_patch.size = Vector2(1.5, 1.5)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/blob.gdshader")
		m.render_priority = -3
		_patch.material = m
	var b := MeshInstance3D.new()
	b.name = "Blob"
	b.mesh = _patch
	b.position.y = 0.03
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b)


func _clip(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


func _ring(space: AnimationNodeBlendSpace2D, set_name: String, r: float) -> void:
	for d: String in DIRS:
		space.add_blend_point(_clip(set_name + "_" + d), DIRS[d] * r, -1, set_name + "_" + d)


func _tree() -> AnimationNodeBlendTree:
	var t := AnimationNodeBlendTree.new()
	var stand := AnimationNodeBlendSpace2D.new()
	stand.min_space = Vector2(-3, -3)
	stand.max_space = Vector2(3, 3)
	stand.sync = true
	_ring(stand, "walk", 1.0)
	_ring(stand, "jog", 2.0)
	stand.add_blend_point(_clip("sprint"), Vector2(0, 3), -1, "sprint")
	stand.add_blend_point(_clip("walk_f"), Vector2(0, 0.0), -1, "middle")
	var low := AnimationNodeBlendSpace2D.new()
	low.min_space = Vector2(-1.1, -1.1)
	low.max_space = Vector2(1.1, 1.1)
	low.sync = true
	_ring(low, "crouch", 1.0)
	low.add_blend_point(_clip("crouch_f"), Vector2.ZERO, -1, "middle")
	t.add_node("stand_move", stand)
	t.add_node("low_move", low)
	t.add_node("stand_pace", AnimationNodeTimeScale.new())
	t.add_node("low_pace", AnimationNodeTimeScale.new())
	t.connect_node("stand_pace", 0, "stand_move")
	t.connect_node("low_pace", 0, "low_move")
	t.add_node("idle", _clip("idle"))
	t.add_node("low_idle", _clip("crouch"))
	t.add_node("stand", AnimationNodeBlend2.new())
	t.connect_node("stand", 0, "idle")
	t.connect_node("stand", 1, "stand_pace")
	t.add_node("low", AnimationNodeBlend2.new())
	t.connect_node("low", 0, "low_idle")
	t.connect_node("low", 1, "low_pace")
	t.add_node("height", AnimationNodeBlend2.new())
	t.connect_node("height", 0, "stand")
	t.connect_node("height", 1, "low")
	t.add_node("stay_clip", _clip("talk"))
	t.add_node("stay", AnimationNodeBlend2.new())
	t.connect_node("stay", 0, "height")
	t.connect_node("stay", 1, "stay_clip")
	# Upper body only: throwing, bandaging, being hit, all while the legs keep going.
	var upper := AnimationNodeOneShot.new()
	upper.fadein_time = 0.12
	upper.fadeout_time = 0.22
	upper.filter_enabled = true
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		if not LEGS.has(n):
			upper.set_filter_path(NodePath("Rig/Skeleton3D:" + n), true)
	t.add_node("upper_clip", _clip("hit_chest"))
	t.add_node("upper_pace", AnimationNodeTimeScale.new())
	t.connect_node("upper_pace", 0, "upper_clip")
	t.add_node("upper", upper)
	t.connect_node("upper", 0, "stay")
	t.connect_node("upper", 1, "upper_pace")
	var full := AnimationNodeOneShot.new()
	full.fadein_time = 0.10
	full.fadeout_time = 0.25
	t.add_node("full_clip", _clip("roll"))
	t.add_node("full_pace", AnimationNodeTimeScale.new())
	t.connect_node("full_pace", 0, "full_clip")
	t.add_node("full", full)
	t.connect_node("full", 0, "upper")
	t.connect_node("full", 1, "full_pace")
	t.connect_node("output", 0, "full")
	return t


func _process(delta: float) -> void:
	if _dead:
		return
	_owed += delta
	_count += 1
	if _count % every != 0:
		return
	delta = _owed
	_owed = 0.0
	_time += delta
	_shown = _shown.lerp(velocity, 1.0 - exp(-10.0 * delta))
	_crouch = lerpf(_crouch, crouch, 1.0 - exp(-9.0 * delta))
	_stay = move_toward(_stay, _stay_target, delta * 3.0)
	var speed := _shown.length()
	var dir := _shown / speed if speed > 0.01 else Vector2.ZERO
	# Rings of the blend space: 1 is a walk, 2 a run, 3 a sprint. How long his strides are follows from how fast his legs
	# should go, and then the clip is run at just the pace that keeps the lower foot in its place.
	var aside := acos(clampf(dir.y, -1.0, 1.0)) / (PI * 0.25) if speed > 0.01 else 0.0
	var walks := _along(PACE_WALK, aside)
	var jogs := _along(PACE_JOG, aside)
	var level := clampf(speed / walks, 0.0, 1.0)
	var own := walks
	if speed > walks:
		var legs := remap(clampf(speed, 1.2, JOG), 1.2, JOG, 1.0, 1.24)
		var x := clampf((speed / legs - walks) / (jogs - walks), 0.0, 1.0)
		own = lerpf(walks, jogs, x)
		# Backwards a little of the run already makes long strides.
		level = 1.0 + (x if aside <= 2.0 else lerpf(x, x * x, minf(aside - 2.0, 1.0)))
	if speed > JOG and dir.y > 0.8:
		var k := clampf((speed - JOG) / (SPRINT - 0.2 - JOG), 0.0, 1.0)
		level = lerpf(level, 3.0, k)
		own = lerpf(walks, jogs, level - 1.0) if level < 2.0 else lerpf(jogs, PACE_SPRINT, level - 2.0)
	tree.set("parameters/stand_move/blend_position", dir * level)
	var pace := clampf(speed / own, 0.5, 1.85)
	if level > 2.0:
		pace = maxf(pace, 1.16)
	tree.set("parameters/stand_pace/scale", pace)
	tree.set("parameters/stand/blend_amount", smoothstep(0.05, 0.6, speed))
	tree.set("parameters/low_move/blend_position", dir)
	var creep := clampf(speed / _along(PACE_LOW, aside), 0.4, 1.75)
	tree.set("parameters/low_pace/scale", creep)
	cadence = 2.0 * lerpf(pace, creep, _crouch) if speed > 0.4 else 0.0
	tree.set("parameters/low/blend_amount", smoothstep(0.05, 0.5, speed))
	tree.set("parameters/height/blend_amount", _crouch)
	tree.set("parameters/stay/blend_amount", smoothstep(0.0, 1.0, _stay))
	hold.crouch = _crouch
	hold.sprint = lerpf(hold.sprint, smoothstep(JOG + 0.4, SPRINT - 0.3, speed) if dir.y > 0.7 else 0.0, 1.0 - exp(-10.0 * delta))
	hold.stride = lerpf(hold.stride, clampf(speed / JOG, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
	tree.advance(delta)
	skeleton.advance(delta)
	if every > 1:
		return
	# The other foot is the lower one now: a step.
	var over := skeleton.get_bone_global_pose(_foot[0]).origin.y - skeleton.get_bone_global_pose(_foot[1]).origin.y
	if absf(over) > 0.018 and (over < 0.0) != _left_low:
		_left_low = over < 0.0
		plants += 1
	# What he wants to do and what he does: the difference is what he leans into.
	var pull := (velocity - _shown).limit_length(4.0) * (1.0 - hold._aim * 0.75) * (1.0 - _stay) * (1.0 - 0.5 * _crouch)
	_lean = _lean.lerp(pull * 0.05, 1.0 - exp(-11.0 * delta))
	_body.basis = Basis(Vector3.RIGHT, -_lean.y) * Basis(Vector3.BACK, -_lean.x) * Basis(Vector3.UP, PI)


static func _along(five: Array, aside: float) -> float:
	var i := clampi(int(aside), 0, 3)
	return lerpf(five[i], five[i + 1], clampf(aside - i, 0.0, 1.0))


func length_of(clip: String) -> float:
	return MOVES.get_animation(clip).length


## Runs a move on the whole body. Returns how long it takes.
func play_full(clip: String, pace := 1.0) -> float:
	var node: AnimationNodeBlendTree = tree.tree_root
	(node.get_node("full_clip") as AnimationNodeAnimation).animation = clip
	tree.set("parameters/full_pace/scale", pace)
	tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	return length_of(clip) / pace


func play_upper(clip: String, pace := 1.0) -> float:
	var node: AnimationNodeBlendTree = tree.tree_root
	(node.get_node("upper_clip") as AnimationNodeAnimation).animation = clip
	tree.set("parameters/upper_pace/scale", pace)
	tree.set("parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	return length_of(clip) / pace


func stop_actions() -> void:
	tree.set("parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


## Settles into a looping pose (talking, sitting, kneeling at work); "" goes back to normal.
func stay(clip: String) -> void:
	_stay_target = 0.0 if clip == "" else 1.0
	if clip != "":
		((tree.tree_root as AnimationNodeBlendTree).get_node("stay_clip") as AnimationNodeAnimation).animation = clip


func die(clip: String) -> void:
	hold.release()
	if _body:
		_body.basis = Basis(Vector3.UP, PI)
	((tree.tree_root as AnimationNodeBlendTree).get_node("full") as AnimationNodeOneShot).fadeout_time = 0.0
	var t := play_full(clip, 1.15)
	await get_tree().create_timer(t - 0.05, false).timeout
	if not is_inside_tree():
		return
	# The last frame stays; a body on the ground costs nothing from here on.
	_dead = true
	tree.active = false
	set_process(false)


func bone_position(bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin

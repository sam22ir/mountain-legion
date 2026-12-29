class_name DogFigure
extends Figure
## A body without bones: the shader moves the legs. It answers to the same calls as a person's.

var _mats: Array[ShaderMaterial] = []
var _stride := 0.0
var _snap := 0.0


func _init() -> void:
	name = "Figure"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var body: Node3D = (load("res://art/places/dog.glb") as PackedScene).instantiate()
	body.name = "Body"
	add_child(body)
	mesh = body.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.extra_cull_margin = 0.6
	for k in mesh.mesh.get_surface_count():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/goat.gdshader")
		m.set_shader_parameter("tint", Color(0.36, 0.22, 0.11) if k == 0 else Color(0.05, 0.04, 0.035))
		mesh.set_surface_override_material(k, m)
		_mats.append(m)
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	tree = AnimationTree.new()
	tree.active = false
	add_child(tree)
	hold = WeaponHold.new()
	hold.active = false
	skeleton.add_child(hold)


func _process(delta: float) -> void:
	if _dead:
		return
	var v := velocity.length()
	_stride += v * delta * 3.6
	_snap = maxf(_snap - delta * 3.5, 0.0)
	for m in _mats:
		m.set_shader_parameter("stride", _stride)
		m.set_shader_parameter("walk", clampf(v * 0.45, 0.0, 2.1))
		m.set_shader_parameter("graze", -0.35 * sin(_snap * PI))
	position.z = 0.0


func snap() -> void:
	_snap = 1.0


func length_of(_clip: String) -> float:
	return 0.5


func play_full(_clip: String, _pace := 1.0) -> float:
	return 0.5


func play_upper(_clip: String, _pace := 1.0) -> float:
	return 0.5


func stop_actions() -> void:
	pass


func stay(_clip: String) -> void:
	pass


func die(_clip: String) -> void:
	_dead = true
	for m in _mats:
		m.set_shader_parameter("walk", 0.6)
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "rotation:z", PI * 0.5, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", 0.12, 0.35).set_ease(Tween.EASE_IN)


func bone_position(_bone: String) -> Vector3:
	return global_position + Vector3(0, 0.6, 0)

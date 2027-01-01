class_name BeastFigure
extends Figure
## The body of an animal: no bones, the shader of the goats walks its legs, that of the crows beats its wings.

const SHOWN := {"hare": 0.42, "boar": 1.0, "partridge": 1.35}
const COATS := {"hare": Color(0.33, 0.24, 0.15), "hare_pale": Color(0.70, 0.62, 0.52), "boar": Color(0.23, 0.185, 0.145), "boar_dark": Color(0.085, 0.068, 0.056), "horn": Color(0.80, 0.74, 0.60),
	"partridge": Color(0.34, 0.28, 0.23), "partridge_pale": Color(0.62, 0.52, 0.40), "partridge_red": Color(0.38, 0.12, 0.07)}

var kind := ""
var graze := 1.0
var wings: Node3D
var _mats: Array[ShaderMaterial] = []
var _stride := 0.0
var _sit: Node3D


func _init(k := "hare") -> void:
	kind = k
	name = "Figure"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sit = _model(k if k != "partridge" else "partridge_sit")
	mesh = _sit.find_children("*", "MeshInstance3D", true, false)[0]
	if k == "partridge":
		wings = _model("partridge_fly")
		wings.visible = false
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	tree = AnimationTree.new()
	tree.active = false
	add_child(tree)
	hold = WeaponHold.new()
	hold.active = false
	skeleton.add_child(hold)


static func look(what: String, flying: bool) -> Material:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bird.gdshader" if flying else "res://shaders/goat.gdshader")
	m.set_shader_parameter("tint", COATS.get(what, Color(0.3, 0.25, 0.2)))
	if flying:
		m.set_shader_parameter("rate", 44.0)
		m.set_shader_parameter("phase", randf() * TAU)
		m.set_shader_parameter("reach", 1.15)
	return m


func _model(file: String) -> Node3D:
	var n: Node3D = (load("res://art/places/%s.glb" % file) as PackedScene).instantiate()
	n.name = "Body" if _sit == null else "Wings"
	n.scale = Vector3.ONE * float(SHOWN[kind])
	add_child(n)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 0.6
		for i in m.mesh.get_surface_count():
			var s := look(m.mesh.surface_get_material(i).resource_name, file.ends_with("_fly"))
			m.set_surface_override_material(i, s)
			if not file.ends_with("_fly"):
				_mats.append(s)
	return n


func fly() -> void:
	_sit.visible = false
	wings.visible = true


func _process(delta: float) -> void:
	if _dead:
		return
	var v := velocity.length()
	_stride += v * delta * (3.0 if kind == "boar" else 2.6)
	if kind == "hare":
		# It does not run, it leaps.
		_sit.position.y = absf(sin(_stride * 0.9)) * clampf(v * 0.045, 0.0, 0.30)
		_sit.rotation.x = cos(_stride * 0.9) * clampf(v * 0.04, 0.0, 0.32) * (1.0 if sin(_stride * 0.9) > 0.0 else -1.0)
	elif kind == "partridge":
		_sit.rotation.x = -0.55 * graze * maxf(sin(Time.get_ticks_msec() * 0.006 + _stride), 0.0) if v < 0.2 else 0.0
		return
	for m in _mats:
		m.set_shader_parameter("stride", _stride)
		m.set_shader_parameter("walk", clampf(v * 0.36, 0.0, 1.8))
		m.set_shader_parameter("graze", graze * 0.55 if v < 0.3 else 0.0)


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
	if wings:
		wings.visible = false
		_sit.visible = true
	_sit.position.y = 0.0
	for m in _mats:
		m.set_shader_parameter("walk", 0.5)
		m.set_shader_parameter("graze", 0.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "rotation:z", PI * 0.5, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", {"hare": 0.06, "boar": 0.18, "partridge": 0.05}[kind], 0.35).set_ease(Tween.EASE_IN)


func bone_position(_bone: String) -> Vector3:
	return global_position + Vector3(0, 0.3, 0)

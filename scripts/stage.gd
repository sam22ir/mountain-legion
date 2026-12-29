class_name Stage
extends Node3D
## The valley with its light: late afternoon, low warm sun, haze in the distance.

var data: WorldData
var sun: DirectionalLight3D
var life: Life


static func make() -> Stage:
	var s := Stage.new()
	s.name = "Stage"
	s.data = load("res://world/valley_data.res")
	if s.data.grid == null:
		s.data.prepare()
	s.add_child((load("res://world/valley.scn") as PackedScene).instantiate())
	s._plant()
	s._spare_shadows()
	s._light()
	return s


func _ready() -> void:
	wake(null)


## The animals and the weather begin anew with every game.
func wake(g: Game) -> void:
	if life:
		life.queue_free()
	life = Life.make(self)
	life.game = g
	add_child(life)


func _plant() -> void:
	var green := Node3D.new()
	green.name = "Nature"
	for k: String in data.plants:
		var key := k.get_slice("|", 0)
		var buf: PackedFloat32Array = data.plants[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = load("res://world/mesh/%s.res" % key.replace("/", "_"))
		mm.instance_count = buf.size() / 12
		mm.buffer = buf
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if key.contains("tuft") or key.contains("rock") or key.contains("flower"):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 60.0
		green.add_child(mmi)
	add_child(green)


## The hills and the small things on the ground cast no shadow anyone would miss.
func _spare_shadows() -> void:
	for m: MeshInstance3D in get_node("Valley").find_children("*", "MeshInstance3D", true, false):
		if m.get_parent().name == "Ground" or m.get_aabb().size.y * m.scale.y < 0.3:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _light() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-38.0), deg_to_rad(52.0), 0)
	sun.light_color = Color(1.0, 0.89, 0.73)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_fade_start = 0.9
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	sun.shadow_opacity = 0.92
	add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.58, 0.52)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.52, 0.60, 0.76)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.95
	e.tonemap_white = 5.0
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color(0.72, 0.62, 0.48)
	e.fog_depth_begin = 19.0
	e.fog_depth_end = 95.0
	e.fog_depth_curve = 1.2
	e.fog_density = 0.85
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 0.9
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)

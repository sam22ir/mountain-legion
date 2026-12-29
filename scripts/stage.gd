class_name Stage
extends Node3D
## The valley with its light: late afternoon, low warm sun, haze in the distance.

var data: WorldData
var sun: DirectionalLight3D
var life: Life
var env: Environment
## The grass, thinned out where the phone is slow.
var _grass: Array[MultiMesh] = []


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
		if key.contains("tuft"):
			_grass.append(mm)
		green.add_child(mmi)
	add_child(green)


func thin(part: float) -> void:
	for mm in _grass:
		# The tall grass that hides a man stays thick enough to be believed.
		var k := maxf(part, 0.6) if mm.mesh.resource_path.contains("tuft_a") else part
		mm.visible_instance_count = -1 if k >= 1.0 else ceili(mm.instance_count * k)


## The hills and the small things on the ground cast no shadow anyone would miss.
func _spare_shadows() -> void:
	for m: MeshInstance3D in get_node("Valley").find_children("*", "MeshInstance3D", true, false):
		if m.get_parent().name == "Ground" or m.get_aabb().size.y * m.scale.y < 0.3:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _light() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(52.0), 0)
	sun.light_color = Color(1.0, 0.90, 0.74)
	sun.light_energy = 2.3
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_fade_start = 0.9
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	sun.shadow_opacity = 0.96
	sun.shadow_blur = 0.75
	add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.60, 0.60, 0.58)
	# The warm light off the earth; the blue from above is added by the materials themselves (sky_fill).
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.50, 0.465, 0.42)
	e.ambient_light_energy = 0.70
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	e.tonemap_white = 5.5
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color(0.62, 0.62, 0.60)
	e.fog_depth_begin = 22.0
	e.fog_depth_end = 95.0
	e.fog_depth_curve = 1.3
	e.fog_density = 0.5 if Quality.engine_now() == "new" else 0.8
	# Fire, muzzles and tracers shine beyond their own edge.
	e.glow_enabled = true
	e.glow_normalized = false
	e.glow_intensity = 0.55
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.glow_hdr_threshold = 1.05
	for i in 7:
		e.set_glow_level(i, 1.0 if i in [1, 2, 3] else 0.0)
	e.adjustment_enabled = true
	# The two engines do not mean the same by this number.
	e.adjustment_contrast = 1.24 if Quality.engine_now() == "new" else 1.06
	e.adjustment_saturation = 1.10
	if Quality.engine_now() == "new":
		e.adjustment_color_correction = _grade()
	var w := WorldEnvironment.new()
	w.environment = e
	env = e
	add_child(w)


## The colours of the film: the darkest parts lean to blue-green, the brightest to warm paper.
func _grade() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([Color(0.012, 0.022, 0.034), Color(0.235, 0.252, 0.262), Color(0.500, 0.500, 0.490), Color(0.768, 0.752, 0.722), Color(1.0, 0.985, 0.945)])
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 256
	return t

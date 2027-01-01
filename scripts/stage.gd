class_name Stage
extends Node3D
## A land with its light. The valley: late afternoon, low warm sun, haze in the distance. The mountain: the moon.

var world := "valley"
var data: WorldData
var sun: DirectionalLight3D
var life: Life
var env: Environment
## The grass, thinned out where the phone is slow.
var _grass: Array[MultiMesh] = []


static func make(world_ := "valley") -> Stage:
	if world_ == "land":
		return LandStage.raise()
	var s := Stage.new()
	s.name = "Stage"
	s.world = world_
	s.data = load("res://world/%s_data.res" % world_)
	if s.data.grid == null:
		s.data.prepare()
	s.add_child((load("res://world/%s.scn" % world_) as PackedScene).instantiate())
	s._plant()
	s._spare_shadows()
	s._light()
	if s.dark():
		s._moon()
	RenderingServer.global_shader_parameter_set("night", 1.0 if s.dark() else 0.0)
	return s


func _ready() -> void:
	wake(null)


func dark() -> bool:
	return world == "mountain"


## A little after midnight, a day before the full moon: dark enough to hide in, never too dark to play in.
func _moon() -> void:
	sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(-38.0), 0)
	sun.light_color = Color(0.62, 0.76, 1.0)
	sun.light_energy = 0.62
	sun.shadow_opacity = 0.9
	sun.directional_shadow_max_distance = 32.0
	if Quality.engine_now() != "new":
		# The old engine shows the same numbers brighter.
		sun.light_energy = 0.44
	env.background_color = Color(0.030, 0.045, 0.075)
	env.ambient_light_color = Color(0.34, 0.44, 0.60)
	env.ambient_light_energy = 0.30 if Quality.engine_now() == "new" else 0.20
	env.fog_light_color = Color(0.042, 0.062, 0.100)
	env.fog_depth_begin = 20.0
	env.fog_depth_end = 80.0
	env.glow_intensity = 0.8
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.12 if Quality.engine_now() == "new" else 1.04


## For the view over the shoulder: how the air was, and whether it is open now.
var _closed := {}
var open := false


## Air one can see further through. The far hills melt into the foot of the sky.
func open_up(on: bool) -> void:
	open = on
	if life:
		life._level = -1
	if on and _closed.is_empty():
		_closed = {"from": env.fog_depth_begin, "to": env.fog_depth_end, "thick": env.fog_density, "curve": env.fog_depth_curve}
		env.fog_depth_begin = 26.0 if not dark() else 14.0
		env.fog_depth_end = 190.0 if not dark() else 120.0
		env.fog_density = 0.94
		env.fog_depth_curve = 0.9
	elif not on and _closed.size():
		env.fog_depth_begin = _closed.from
		env.fog_depth_end = _closed.to
		env.fog_density = _closed.thick
		env.fog_depth_curve = _closed.curve
		_closed = {}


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
		if key.contains("pine") or key.contains("olive"):
			# Its shadow is thrown by a barer copy: on the ground nobody can count the leaves.
			var sm := MultiMesh.new()
			sm.transform_format = MultiMesh.TRANSFORM_3D
			sm.mesh = _bare(mm.mesh)
			sm.instance_count = mm.instance_count
			sm.buffer = buf
			var si := MultiMeshInstance3D.new()
			si.multimesh = sm
			si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			green.add_child(si)
		green.add_child(mmi)
	add_child(green)


static var _bares := {}


## The same tree with two of five leaf cards.
static func _bare(m: Mesh) -> Mesh:
	if _bares.has(m):
		return _bares[m]
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var mat := m.surface_get_material(s)
		if mat.resource_path.contains("leaf"):
			var all: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var some := PackedInt32Array()
			for card in all.size() / 6:
				if card % 5 in [0, 2]:
					some.append_array(all.slice(card * 6, card * 6 + 6))
			a[Mesh.ARRAY_INDEX] = some
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	_bares[m] = out
	return out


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

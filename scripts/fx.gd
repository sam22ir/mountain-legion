class_name Fx
extends Node3D
## Dust, sparks, blood, smoke and flashes. Everything is made once and used again.

var game: Game
var _sets := {}
var _next := {}
var _flash: Array[OmniLight3D] = []
var _flash_i := 0
var _soft: Texture2D
var _star: MeshInstance3D
var _pools := []
var _stain_mat: StandardMaterial3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.width = 64
	g.height = 64
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.gradient = gr
	_soft = g
	_make("dust", 8, 12, 0.8, Color(0.62, 0.50, 0.36, 0.60), Vector2(0.14, 0.42), Vector2(1.0, 3.2), 34.0, -1.2, 2.4)
	_make("chips", 8, 7, 0.55, Color(0.55, 0.50, 0.44, 1.0), Vector2(0.03, 0.07), Vector2(2.5, 6.0), 38.0, -12.0, 1.0)
	_make("blood", 6, 14, 0.5, Color(0.34, 0.03, 0.02, 0.85), Vector2(0.05, 0.14), Vector2(1.2, 4.2), 26.0, -9.0, 1.4)
	_make("smoke", 6, 9, 0.8, Color(0.72, 0.69, 0.64, 0.30), Vector2(0.14, 0.32), Vector2(0.8, 2.4), 12.0, 0.5, 3.0)
	_make("step", 10, 3, 0.6, Color(0.60, 0.49, 0.36, 0.32), Vector2(0.16, 0.34), Vector2(0.2, 0.7), 60.0, 0.1, 2.0)
	_make("blast_fire", 2, 34, 0.55, Color(1.0, 0.55, 0.18, 0.95), Vector2(0.5, 1.3), Vector2(3.0, 9.0), 85.0, 2.0, 2.0, true)
	_make("blast_smoke", 2, 40, 3.6, Color(0.16, 0.14, 0.13, 0.75), Vector2(0.9, 2.0), Vector2(1.5, 6.5), 80.0, 1.2, 3.2)
	_make("blast_dirt", 2, 40, 1.5, Color(0.36, 0.28, 0.20, 1.0), Vector2(0.06, 0.20), Vector2(6.0, 15.0), 55.0, -16.0, 1.0)
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.75, 0.42)
		l.omni_range = 7.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_flash.append(l)
	_star = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _soft
	m.albedo_color = Color(1.0, 0.80, 0.42)
	q.material = m
	_star.mesh = q
	_star.visible = false
	add_child(_star)
	var n := FastNoiseLite.new()
	n.frequency = 0.05
	n.seed = 4
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 32, y - 32).length() / 32.0 + n.get_noise_2d(x, y) * 0.45
			img.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.85, 0.55, r)))
	_stain_mat = StandardMaterial3D.new()
	_stain_mat.albedo_texture = ImageTexture.create_from_image(img)
	_stain_mat.albedo_color = Color(0.17, 0.02, 0.015, 0.82)
	_stain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stain_mat.roughness = 0.35


func _make(name: String, copies: int, amount: int, life: float, colour: Color, size: Vector2, speed: Vector2, spread: float, gravity: float, grow: float, glow := false) -> void:
	var list := []
	for i in copies:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = amount
		p.lifetime = life
		p.direction = Vector3(0, 0, -1)
		p.spread = spread
		p.initial_velocity_min = speed.x
		p.initial_velocity_max = speed.y
		p.gravity = Vector3(0, gravity, 0)
		p.damping_min = 1.0 if gravity > -5.0 else 0.0
		p.damping_max = 3.0 if gravity > -5.0 else 0.0
		p.scale_amount_min = size.x
		p.scale_amount_max = size.y
		var c := Curve.new()
		c.max_value = grow
		c.add_point(Vector2(0, 1.0))
		c.add_point(Vector2(1, grow))
		p.scale_amount_curve = c
		var g := Gradient.new()
		g.set_color(0, colour)
		g.set_color(1, Color(colour.r, colour.g, colour.b, 0.0))
		p.color_ramp = g
		p.angle_max = 360.0
		var q := QuadMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glow else BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _soft
		if glow:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = m
		p.mesh = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		list.append(p)
	_sets[name] = list
	_next[name] = 0


func show_all(at: Vector3) -> void:
	for n: String in _sets:
		puff(n, at)
	stain(at)
	_star.global_position = at
	_star.visible = true
	for l in _flash:
		l.global_position = at
		l.omni_range = 40.0
		l.light_energy = 0.4
		l.visible = true


func hide_all() -> void:
	_star.visible = false
	for l in _flash:
		l.visible = false
	for n: String in _sets:
		for p: CPUParticles3D in _sets[n]:
			p.emitting = false
			# Out of sight until the next puff, which starts it afresh.
			p.visible = false
	while _pools.size():
		_pools.pop_back().queue_free()


func puff(name: String, at: Vector3, dir := Vector3.UP) -> void:
	var list: Array = _sets[name]
	var p: CPUParticles3D = list[_next[name]]
	_next[name] = (_next[name] + 1) % list.size()
	p.look_at_from_position(at, at + dir, Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT)
	p.visible = true
	p.restart()


func impact(at: Vector3, normal: Vector3, stone: bool) -> void:
	puff("dust", at + normal * 0.05, normal)
	if stone:
		puff("chips", at, normal)


func blood(at: Vector3, dir: Vector3) -> void:
	puff("blood", at, dir)


func muzzle(at: Vector3, dir: Vector3) -> void:
	puff("smoke", at, dir)
	_star.global_position = at + dir * 0.12
	_star.visible = true
	_star.scale = Vector3.ONE * randf_range(0.7, 1.15)
	_light(at + dir * 0.3, 3.0, 0.06)
	await get_tree().create_timer(0.045, false).timeout
	_star.visible = false


func _light(at: Vector3, energy: float, time: float, reach := 7.0) -> void:
	var l := _flash[_flash_i]
	_flash_i = (_flash_i + 1) % _flash.size()
	l.global_position = at
	l.omni_range = reach
	l.visible = true
	l.light_energy = energy
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, time)
	tw.tween_callback(func() -> void: l.visible = false)


func stain(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1.5, 1.3)
	q.material = _stain_mat
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a := game.data.on_ground(at)
	var n := (game.data.on_ground(at + Vector3(0.4, 0, 0)) - game.data.on_ground(at - Vector3(0.4, 0, 0))).cross(game.data.on_ground(at + Vector3(0, 0, 0.4)) - game.data.on_ground(at - Vector3(0, 0, 0.4)))
	n = -n.normalized() if n.y < 0 else n.normalized()
	if at.y > a.y + 0.6:
		a.y = at.y
		n = Vector3.UP
	add_child(mi)
	mi.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, randf() * TAU), a + n * 0.035)
	mi.scale = Vector3.ONE * 0.15
	create_tween().tween_property(mi, "scale", Vector3.ONE * randf_range(0.8, 1.1), 3.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).set_delay(0.7)
	_pools.append(mi)
	if _pools.size() > 24:
		_pools.pop_front().queue_free()


func blast(at: Vector3) -> void:
	puff("blast_fire", at, Vector3.UP)
	puff("blast_smoke", at + Vector3.UP * 0.4, Vector3.UP)
	puff("blast_dirt", at, Vector3.UP)
	_light(at + Vector3.UP * 1.5, 9.0, 0.5, 18.0)


## Smoke that keeps rising from a burnt house.
func smoulder(at: Vector3, strength := 1.0) -> void:
	var p := CPUParticles3D.new()
	p.amount = int(14 * strength)
	p.lifetime = 5.5
	p.preprocess = 5.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.3, 0.1, 1.1)
	p.direction = Vector3(0.35, 1, -0.1)
	p.spread = 12.0
	p.gravity = Vector3(0.35, 0.25, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var c := Curve.new()
	c.max_value = 3.0
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	g.colors = PackedColorArray([Color(0.10, 0.09, 0.09, 0.0), Color(0.16, 0.15, 0.15, 0.30), Color(0.35, 0.33, 0.32, 0.0)])
	p.color_ramp = g
	p.angle_max = 360.0
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _soft
	q.material = m
	p.mesh = q
	p.position = at
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


func fire(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 16
	p.lifetime = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.28
	p.direction = Vector3.UP
	p.spread = 14.0
	p.gravity = Vector3(0, 1.6, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 0.30
	p.scale_amount_max = 0.55
	var c := Curve.new()
	c.add_point(Vector2(0, 1.0))
	c.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.62, 0.20, 0.8))
	g.set_color(1, Color(0.8, 0.12, 0.02, 0.0))
	p.color_ramp = g
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _soft
	q.material = m
	p.mesh = q
	p.position = at
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.28)
	l.light_energy = 1.4
	l.omni_range = 5.0
	l.position = at + Vector3.UP * 0.6
	add_child(l)

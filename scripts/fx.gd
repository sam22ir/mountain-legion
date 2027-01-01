class_name Fx
extends Node3D
## Dust, sparks, blood, smoke, fire, flashes, and the marks they leave. Everything is made once and used again.
## The pictures come from tools/make_fx.py: four different ones to a sheet, already lit like the valley.

const HOLES := 56
const SHELLS := 48

var game: Game
var _sets := {}
var _next := {}
var _flash: Array[OmniLight3D] = []
var _flash_i := 0
var _star: MeshInstance3D
var _tongue: MeshInstance3D
var _pools := []
var _burns := []
var _stains: Array[StandardMaterial3D] = []
var _scorch: Array[StandardMaterial3D] = []
var _holes: MultiMesh
var _hole_i := 0
var _shells: MultiMesh
var _shell_i := 0
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
## Fires that flicker: [light, its strength, its beat]
var _fires := []
var _t := 0.0


static func look(tex: String, add := false, sheet := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if not add:
		m.albedo_color.a = lerpf(1.0, Quality.veil, 0.4)
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if tex != "":
		m.albedo_texture = load("res://art/fx/%s.png" % tex)
	if sheet:
		m.particles_anim_h_frames = 2
		m.particles_anim_v_frames = 2
	return m


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var pale := Color(0.80, 0.72, 0.60)
	# name, copies, how many, life, look, size, speed, spread, gravity, grows to, colours over its life
	_make("dust", 8, 7, 0.95, look("smoke"), Vector2(0.22, 0.50), Vector2(0.8, 3.0), 30.0, -0.8, 2.8, [Color(pale, 0.80), Color(pale, 0.35), Color(pale, 0.0)])
	_make("grit", 8, 9, 0.6, null, Vector2(0.5, 1.4), Vector2(2.0, 5.5), 40.0, -13.0, 1.0, [Color(0.50, 0.42, 0.32), Color(0.45, 0.38, 0.30)])
	_make("chips", 8, 9, 0.6, null, Vector2(0.7, 2.0), Vector2(2.5, 6.5), 38.0, -13.0, 1.0, [Color(0.78, 0.74, 0.68), Color(0.6, 0.57, 0.52)])
	_make("sparks", 6, 8, 0.28, null, Vector2(0.35, 0.8), Vector2(5.0, 12.0), 42.0, -9.0, 0.2, [Color(4.0, 2.6, 1.1), Color(2.4, 0.9, 0.2)])
	_make("blood", 6, 10, 0.5, look("smoke"), Vector2(0.10, 0.26), Vector2(1.0, 3.6), 24.0, -7.0, 1.8, [Color(0.42, 0.03, 0.02, 0.95), Color(0.28, 0.015, 0.01, 0.6), Color(0.2, 0.01, 0.01, 0.0)])
	_make("drops", 6, 9, 0.5, null, Vector2(0.35, 0.9), Vector2(1.5, 5.0), 30.0, -12.0, 1.0, [Color(0.30, 0.012, 0.01), Color(0.25, 0.01, 0.01)])
	_make("smoke", 8, 5, 1.1, look("smoke"), Vector2(0.14, 0.30), Vector2(0.6, 2.4), 10.0, 0.6, 4.2, [Color(0.86, 0.84, 0.80, 0.42), Color(0.80, 0.79, 0.77, 0.18), Color(0.8, 0.8, 0.8, 0.0)])
	_make("step", 10, 3, 0.8, look("smoke"), Vector2(0.18, 0.36), Vector2(0.2, 0.7), 60.0, 0.15, 2.4, [Color(pale, 0.34), Color(pale, 0.0)])
	_make("blast_fire", 2, 16, 0.75, look("flame"), Vector2(0.9, 1.9), Vector2(1.5, 6.5), 80.0, 2.5, 2.1, [Color(3.4, 2.7, 1.9, 1.0), Color(2.2, 1.3, 0.6, 0.95), Color(0.8, 0.25, 0.08, 0.5), Color(0.2, 0.06, 0.02, 0.0)])
	_make("blast_smoke", 3, 22, 4.2, look("smoke"), Vector2(1.0, 2.2), Vector2(1.2, 6.0), 75.0, 0.9, 3.4, [Color(0.20, 0.17, 0.15, 0.0), Color(0.26, 0.22, 0.19, 0.92), Color(0.42, 0.38, 0.34, 0.55), Color(0.55, 0.52, 0.48, 0.0)])
	_make("blast_dust", 2, 16, 2.4, look("smoke"), Vector2(0.8, 1.5), Vector2(5.0, 10.0), 88.0, 0.2, 3.0, [Color(pale, 0.75), Color(pale, 0.32), Color(pale, 0.0)], 6.0)
	_make("blast_dirt", 2, 46, 1.5, null, Vector2(0.9, 3.0), Vector2(5.0, 14.0), 52.0, -17.0, 1.0, [Color(0.13, 0.10, 0.07), Color(0.17, 0.13, 0.09)])
	_make("blast_sparks", 2, 26, 0.7, null, Vector2(0.6, 1.4), Vector2(8.0, 20.0), 70.0, -14.0, 0.2, [Color(5.0, 3.0, 1.1), Color(2.6, 0.8, 0.15)])
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.38)
		l.omni_range = 7.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_flash.append(l)
	_star = _quad(0.95, "flash")
	_tongue = _quad(0.7, "flame")
	_ring_mat = look("smoke", true, false)
	_ring_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_ring_mat.vertex_color_use_as_albedo = false
	var hoop := GradientTexture2D.new()
	hoop.fill = GradientTexture2D.FILL_RADIAL
	hoop.fill_from = Vector2(0.5, 0.5)
	hoop.fill_to = Vector2(0.5, 0.0)
	hoop.width = 128
	hoop.height = 128
	hoop.gradient = Gradient.new()
	hoop.gradient.offsets = PackedFloat32Array([0.0, 0.62, 0.86, 1.0])
	hoop.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	_ring_mat.albedo_texture = hoop
	_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	pm.material = _ring_mat
	_ring.mesh = pm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)
	for i in 4:
		_stains.append(_flat("blood", i, Color(0.20, 0.012, 0.008, 0.90), 0.22))
		_scorch.append(_flat("scorch", i, Color(1, 1, 1, 0.85), 0.95))
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/mark.gdshader")
	hm.set_shader_parameter("sheet", load("res://art/fx/hole.png"))
	var hp := PlaneMesh.new()
	hp.size = Vector2(1, 1)
	hp.material = hm
	_holes = _many(hp, HOLES)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.86, 0.62, 0.26)
	brass.metallic = 0.8
	brass.roughness = 0.32
	var cy := CylinderMesh.new()
	cy.top_radius = 0.010
	cy.bottom_radius = 0.013
	cy.height = 0.085
	cy.radial_segments = 6
	cy.rings = 1
	cy.material = brass
	_shells = _many(cy, SHELLS)


func _quad(size: float, tex: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := look(tex, true, false)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = false
	m.albedo_color = Color(2.6, 2.1, 1.5)
	m.uv1_scale = Vector3(0.5, 0.5, 1)
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func _flat(tex: String, cell: int, c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/fx/%s.png" % tex)
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.uv1_scale = Vector3(0.5, 0.5, 1)
	m.uv1_offset = Vector3(0.5 * (cell % 2), 0.5 * (cell / 2), 0)
	m.roughness = rough
	m.render_priority = -4
	return m


func _many(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -200, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-130, -30, -150), Vector3(260, 90, 300))
	add_child(mi)
	return mm


## A null look means solid crumbs instead of clouds.
func _make(name: String, copies: int, amount: int, life: float, m: StandardMaterial3D, size: Vector2, speed: Vector2, spread: float, gravity: float, grow: float, colours: Array, brake := 0.0) -> void:
	var mesh: Mesh
	if m:
		mesh = QuadMesh.new()
		(mesh as QuadMesh).material = m
	else:
		var hot: bool = colours[0].r > 1.5
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if hot else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		sm.roughness = 0.9
		if hot:
			mesh = BoxMesh.new()
			(mesh as BoxMesh).size = Vector3(0.022, 0.26, 0.022)
			(mesh as BoxMesh).material = sm
		else:
			mesh = PrismMesh.new()
			(mesh as PrismMesh).size = Vector3(0.05, 0.035, 0.045)
			(mesh as PrismMesh).left_to_right = 0.3
			(mesh as PrismMesh).material = sm
	var list := []
	for i in copies:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = amount
		p.lifetime = life
		p.lifetime_randomness = 0.35
		p.direction = Vector3(0, 0, -1)
		p.spread = spread
		p.initial_velocity_min = speed.x
		p.initial_velocity_max = speed.y
		p.gravity = Vector3(0, gravity, 0)
		p.damping_min = brake if brake > 0.0 else (1.5 if m else 0.0)
		p.damping_max = brake * 1.6 if brake > 0.0 else (3.5 if m else 0.0)
		p.scale_amount_min = size.x
		p.scale_amount_max = size.y
		var c := Curve.new()
		c.max_value = maxf(grow, 1.0)
		c.add_point(Vector2(0, 1.0), 0, (grow - 1.0) * 2.2)
		c.add_point(Vector2(1, grow))
		p.scale_amount_curve = c
		var g := Gradient.new()
		var at := PackedFloat32Array()
		for k in colours.size():
			at.append(k / float(colours.size() - 1))
		if name == "blast_smoke":
			at = PackedFloat32Array([0.05, 0.16, 0.5, 1.0])
		g.offsets = at
		g.colors = PackedColorArray(colours)
		p.color_ramp = g
		if m:
			# Turned only a little: the light on them comes from where the sun is.
			p.angle_min = -40.0
			p.angle_max = 40.0
			p.angular_velocity_min = -14.0
			p.angular_velocity_max = 14.0
			p.anim_offset_max = 1.0
		elif colours[0].r > 1.5:
			p.particle_flag_align_y = true
		else:
			p.particle_flag_rotate_y = true
			p.angle_max = 360.0
			p.angular_velocity_min = -700.0
			p.angular_velocity_max = 700.0
		p.mesh = mesh
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		list.append(p)
	_sets[name] = list
	_next[name] = 0


func _process(delta: float) -> void:
	_t += delta
	for i in range(_fires.size() - 1, -1, -1):
		var f: Array = _fires[i]
		if not is_instance_valid(f[0]):
			_fires.remove_at(i)
			continue
		f[0].light_energy = f[1] * (0.78 + 0.16 * sin(_t * 11.0 + f[2]) + 0.13 * sin(_t * 23.7 + f[2] * 2.0))


## These fires are about to be taken away.
func forget(gone: Array[Node]) -> void:
	_fires = _fires.filter(func(f: Array) -> bool: return not gone.has(f[0]))


func show_all(at: Vector3) -> void:
	for n: String in _sets:
		puff(n, at)
	stain(at)
	scorch(at)
	hole(at, Vector3.UP)
	for m: MeshInstance3D in [_star, _tongue, _ring]:
		m.global_position = at
		m.visible = true
	for l in _flash:
		l.global_position = at
		l.omni_range = 40.0
		l.light_energy = 0.4
		l.visible = true


func hide_all() -> void:
	for m: MeshInstance3D in [_star, _tongue, _ring]:
		m.visible = false
	for l in _flash:
		l.visible = false
	for n: String in _sets:
		for p: CPUParticles3D in _sets[n]:
			p.emitting = false
			# Out of sight until the next puff, which starts it afresh.
			p.visible = false
	for list: Array in [_pools, _burns]:
		while list.size():
			list.pop_back().queue_free()
	_holes.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -200, 0)))


func puff(name: String, at: Vector3, dir := Vector3.UP) -> void:
	var list: Array = _sets[name]
	var p: CPUParticles3D = list[_next[name]]
	_next[name] = (_next[name] + 1) % list.size()
	p.look_at_from_position(at, at + dir, Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT)
	p.visible = true
	p.restart()


func impact(at: Vector3, normal: Vector3, stone: bool) -> void:
	puff("dust", at + normal * 0.08, normal)
	if stone:
		puff("chips", at, normal)
		puff("sparks", at, normal)
	else:
		puff("grit", at, normal)
	hole(at, normal, 0.20 if stone else 0.26)


## The mark a bullet leaves; the oldest goes when there are too many.
func hole(at: Vector3, normal: Vector3, size := 0.2) -> void:
	var b := Basis(Quaternion(Vector3.UP, normal.normalized())) if normal.normalized().y > -0.99 else Basis(Vector3.RIGHT, PI)
	b = b * Basis(Vector3.UP, randf() * TAU)
	_holes.set_instance_transform(_hole_i, Transform3D(b.scaled_local(Vector3.ONE * size * randf_range(0.8, 1.3)), at + normal * 0.018))
	_hole_i = (_hole_i + 1) % HOLES


func blood(at: Vector3, dir: Vector3) -> void:
	puff("blood", at, dir)
	if not game.behind.active():
		# Seen from close by they are little red bricks.
		puff("drops", at, dir + Vector3.UP * 0.4)


func muzzle(at: Vector3, dir: Vector3) -> void:
	puff("smoke", at, dir)
	_star.global_position = at + dir * 0.10
	_star.scale = Vector3.ONE * randf_range(0.8, 1.25)
	_tongue.global_position = at + dir * 0.34
	_tongue.scale = Vector3.ONE * randf_range(0.6, 0.95)
	for m: MeshInstance3D in [_star, _tongue]:
		var mat: StandardMaterial3D = (m.mesh as QuadMesh).material
		mat.uv1_offset = Vector3(0.5 * (randi() % 2), 0.5 * (randi() % 2), 0)
		m.visible = true
	_light(at + dir * 0.4, 4.5, 0.07, 9.0)
	_shell(at - dir * 0.75, dir)
	await get_tree().create_timer(0.045, false).timeout
	_star.visible = false
	_tongue.visible = false


## A spent case hops out to the right and stays where it falls.
func _shell(at: Vector3, dir: Vector3) -> void:
	var i := _shell_i
	_shell_i = (_shell_i + 1) % SHELLS
	var side := dir.cross(Vector3.UP).normalized()
	var land := game.data.on_ground(at + side * randf_range(0.6, 1.2) + dir * randf_range(-0.4, 0.2)) + Vector3.UP * 0.02
	if at.y - land.y > 2.2:
		land.y = at.y - 1.3
	var turn := randf() * TAU
	var spin := randf_range(8.0, 14.0)
	create_tween().tween_method(func(k: float) -> void:
		var p := at.lerp(land, k) + Vector3.UP * sin(k * PI) * 0.32
		var b := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, PI * 0.5 + (1.0 - k) * spin)
		_shells.set_instance_transform(i, Transform3D(b, p)), 0.0, 1.0, 0.42)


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


## A flat picture on the land at this spot, leaning as the land does.
func _lay(at: Vector3, size: Vector2, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	q.material = m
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
	return mi


func stain(at: Vector3, size := 1.0) -> void:
	var mi := _lay(at, Vector2(1.9, 1.7) * size, _stains.pick_random())
	mi.scale = Vector3.ONE * 0.15
	create_tween().tween_property(mi, "scale", Vector3.ONE * randf_range(0.8, 1.1), 3.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).set_delay(0.7)
	_pools.append(mi)
	if _pools.size() > 24:
		_pools.pop_front().queue_free()


func scorch(at: Vector3) -> void:
	_burns.append(_lay(at, Vector2(5.2, 5.2) * randf_range(0.85, 1.1), _scorch.pick_random()))
	if _burns.size() > 10:
		_burns.pop_front().queue_free()


func blast(at: Vector3) -> void:
	puff("blast_fire", at + Vector3.UP * 0.3, Vector3.UP)
	puff("blast_smoke", at + Vector3.UP * 0.4, Vector3.UP)
	puff("blast_dust", at + Vector3.UP * 0.25, Vector3.UP)
	puff("blast_dirt", at, Vector3.UP)
	puff("blast_sparks", at + Vector3.UP * 0.2, Vector3.UP)
	scorch(at)
	_light(at + Vector3.UP * 1.6, 14.0, 0.55, 20.0)
	_ring.global_position = at + Vector3.UP * 0.25
	_ring.scale = Vector3.ONE * 0.4
	_ring.visible = true
	_ring_mat.albedo_color = Color(1.0, 0.92, 0.78, 0.55)
	var tw := create_tween().set_parallel()
	tw.tween_property(_ring, "scale", Vector3(5.6, 1, 5.6), 0.30).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_ring_mat, "albedo_color:a", 0.0, 0.30)
	tw.chain().tween_callback(func() -> void: _ring.visible = false)


## Smoke that keeps rising from a burnt house.
func smoulder(at: Vector3, strength := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = int(12 * strength)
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
	p.angle_min = -40.0
	p.angle_max = 40.0
	p.angular_velocity_min = -10.0
	p.angular_velocity_max = 10.0
	p.anim_offset_max = 1.0
	var c := Curve.new()
	c.max_value = 3.0
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	g.colors = PackedColorArray([Color(0.22, 0.20, 0.19, 0.0), Color(0.30, 0.28, 0.27, 0.42), Color(0.55, 0.54, 0.53, 0.0)])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.material = look("smoke")
	p.mesh = q
	p.position = at
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## parent: what the fire goes out with; the game itself otherwise.
func fire(at: Vector3, parent: Node3D = null) -> void:
	for layer in 2:
		var p := CPUParticles3D.new()
		p.amount = 12 if layer == 0 else 10
		p.lifetime = 0.85 if layer == 0 else 1.6
		p.preprocess = 1.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.24 if layer == 0 else 0.35
		p.direction = Vector3.UP
		p.spread = 12.0 if layer == 0 else 30.0
		p.gravity = Vector3(0.1, 1.5, 0)
		p.initial_velocity_min = 0.4
		p.initial_velocity_max = 1.0 if layer == 0 else 1.8
		p.lifetime_randomness = 0.4
		var c := Curve.new()
		c.add_point(Vector2(0, 0.5))
		c.add_point(Vector2(0.25, 1.0))
		c.add_point(Vector2(1, 0.15))
		p.scale_amount_curve = c
		var g := Gradient.new()
		if layer == 0:
			p.scale_amount_min = 0.55
			p.scale_amount_max = 0.95
			p.angle_min = -25.0
			p.angle_max = 25.0
			p.anim_offset_max = 1.0
			g.offsets = PackedFloat32Array([0.0, 0.15, 0.6, 1.0])
			g.colors = PackedColorArray([Color(1.6, 1.2, 0.8, 0.0), Color(1.9, 1.35, 0.8, 0.9), Color(1.4, 0.7, 0.3, 0.6), Color(0.6, 0.12, 0.03, 0.0)])
			var q := QuadMesh.new()
			q.material = look("flame", true)
			p.mesh = q
		else:
			# Sparks going up with the heat.
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.2
			p.tangential_accel_min = -2.0
			p.tangential_accel_max = 2.0
			g.set_color(0, Color(4.0, 1.9, 0.5))
			g.set_color(1, Color(1.6, 0.25, 0.05))
			var b := BoxMesh.new()
			b.size = Vector3(0.022, 0.022, 0.022)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.vertex_color_use_as_albedo = true
			b.material = m
			p.mesh = b
		p.color_ramp = g
		p.position = at
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(parent if parent else self).add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.56, 0.24)
	l.light_energy = 2.4
	l.omni_range = 6.5
	l.position = at + Vector3.UP * 0.6
	(parent if parent else self).add_child(l)
	_fires.append([l, 2.4, randf() * 9.0])

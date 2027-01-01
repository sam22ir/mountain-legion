class_name Life
extends Node3D
## What moves in the valley when nobody is fighting: fog, thin cloud, light between the trees, dust and ash
## in the air, crows that fly up, a flock overhead, an eagle, and the goats that are left.

const CROWS := [Vector2(-11, 75), Vector2(-26, 104), Vector2(3, 56), Vector2(13, 47), Vector2(-20, 24), Vector2(4, 9), Vector2(-26, -12), Vector2(-14, -36), Vector2(5, -50), Vector2(33, -30), Vector2(-46, -58), Vector2(-62, -80), Vector2(60, 50)]
const GOATS := [[Vector2(-27, 66), 4], [Vector2(-70, 55.5), 4], [Vector2(-36, 88), 2]]
const VILLAGE := Vector2(-20, 90)

var game: Game
var data: WorldData
var stage: Stage
var centre := Vector3.ZERO
var _r := RandomNumberGenerator.new()
var _wisps: Array[MeshInstance3D] = []
var _wisp_mat: ShaderMaterial
var _air: CPUParticles3D
var _ash: CPUParticles3D
var _leaves: CPUParticles3D
var _gusts: Array[CPUParticles3D] = []
var _gust_t := 3.0
var _flocks: Array[Dictionary] = []
var _goats: Array[Dictionary] = []
var _sky: Array[Dictionary] = []
var _sky_t := 6.0
var _eagle: Node3D
var _eagle_t := 30.0
var _eagle_on := 0.0
var _caw := 8.0
var _far := 25.0
var _wings: Array[ShaderMaterial] = []
var _level := -1
var _shafts: MultiMeshInstance3D
var _soft: GradientTexture2D


static func make(s: Stage) -> Life:
	var l := Life.new()
	l.name = "Life"
	l.stage = s
	l.data = s.data
	return l


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_r.seed = 12
	_soft = GradientTexture2D.new()
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(0.5, 0.0)
	_soft.width = 32
	_soft.height = 32
	_soft.gradient = Gradient.new()
	_soft.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var dark := stage.dark()
	centre = data.on_ground(Vector3(19, 0, -14) if dark else Vector3(VILLAGE.x, 0, VILLAGE.y))
	_make_wisps()
	_make_shafts()
	# By day dust in the sun; by night a few fireflies.
	_air = _floating(16, 7.0, Color(1.5, 1.7, 0.5, 0.95), Vector2(0.05, 0.09), Vector3(0.25, 0.05, 0.1), 0.9) if dark else _floating(46, 8.0, Color(1.0, 0.90, 0.66, 0.65), Vector2(0.035, 0.075), Vector3(0.5, -0.02, 0.15), 0.35)
	if dark:
		# One right before the lens of a film would be a football.
		var fly := (_air.mesh as QuadMesh).material as StandardMaterial3D
		fly.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		fly.distance_fade_min_distance = 3.0
		fly.distance_fade_max_distance = 7.0
	_ash = _floating(40, 9.0, Color(0.16, 0.15, 0.15, 0.85), Vector2(0.05, 0.11), Vector3(0.35, -0.35, 0.10), 0.5)
	_leaves = _floating(10, 6.0, Color(0.56, 0.42, 0.18, 1.0), Vector2(0.09, 0.15), Vector3(2.6, -0.45, 0.9), 0.9, false)
	for i in 3:
		_gusts.append(_make_gust())
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/bird.gdshader")
		m.set_shader_parameter("phase", i * 2.1)
		_wings.append(m)
	for c: Vector2 in ([] if dark else (stage.data.marks.crows if stage is LandStage else CROWS)):
		_make_crows(c)
	for g: Array in ([[Vector2(34, -25.2), 5]] if dark else (stage.data.marks.goats if stage is LandStage else GOATS)):
		for i in int(g[1]):
			_make_goat(g[0], i)
	for i in 7:
		var b := _bird(true, i)
		b.scale = Vector3.ONE * 1.05
		b.visible = false
		_sky.append({"node": b, "v": Vector3.ZERO})
	_eagle = _bird(true, 0)
	_eagle.scale = Vector3.ONE * 2.6
	_eagle.visible = false
	var em := ShaderMaterial.new()
	em.shader = load("res://shaders/bird.gdshader")
	em.set_shader_parameter("tint", Color(0.20, 0.13, 0.08))
	em.set_shader_parameter("rate", 1.6)
	em.set_shader_parameter("reach", 0.16)
	for m: MeshInstance3D in _eagle.find_children("*", "MeshInstance3D", true, false):
		m.material_override = em


# ---------------------------------------------------------------- air and light

func _make_wisps() -> void:
	_wisp_mat = ShaderMaterial.new()
	_wisp_mat.shader = load("res://shaders/wisp.gdshader")
	_wisp_mat.set_shader_parameter("noise", load("res://world/blotch.png"))
	var q := PlaneMesh.new()
	q.size = Vector2(24, 15)
	q.material = _wisp_mat
	for i in 6:
		var m := MeshInstance3D.new()
		m.mesh = q
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.rotation.y = _r.randf_range(-0.5, 0.5)
		m.position = centre + Vector3(_r.randf_range(-26, 26), 0, _r.randf_range(-22, 22))
		m.set_meta("up", _r.randf_range(4.5, 9.0))
		m.set_meta("pace", _r.randf_range(0.8, 1.7))
		add_child(m)
		_wisps.append(m)


func _make_shafts() -> void:
	var at: PackedVector3Array = data.marks.get("shafts", PackedVector3Array())
	var q := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shaft.gdshader")
	m.set_shader_parameter("toward_sun", stage.sun.global_basis.z.normalized())
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * _r.randf_range(0.8, 1.35)), at[i]))
	_shafts = MultiMeshInstance3D.new()
	_shafts.multimesh = mm
	_shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shafts.custom_aabb = AABB(Vector3(-130, -30, -150), Vector3(260, 90, 300))
	add_child(_shafts)


func _floating(n: int, life: float, c: Color, size: Vector2, wind: Vector3, wild: float, soft := true) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.preprocess = life
	p.randomness = 0.6
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(17, 2.2, 11)
	p.direction = wind.normalized()
	p.spread = 40.0
	p.initial_velocity_min = wind.length() * 0.6
	p.initial_velocity_max = wind.length() * 1.3
	p.gravity = Vector3.ZERO
	p.tangential_accel_min = -wild
	p.tangential_accel_max = wild
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	p.angle_max = 360.0
	p.angular_velocity_min = -120.0
	p.angular_velocity_max = 160.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	var none := Color(c.r, c.g, c.b, 0.0)
	g.colors = PackedColorArray([none, c, c, none])
	p.color_ramp = g
	p.mesh = _dot(soft)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _dot(soft: bool) -> QuadMesh:
	var q := QuadMesh.new()
	if not soft:
		q.size = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if soft:
		m.albedo_texture = _soft
	q.material = m
	return q


## A breath of wind that lifts dust off the ground and rolls it along.
func _make_gust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 13
	p.lifetime = 4.2
	p.explosiveness = 0.55
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.2, 0.15, 2.8)
	p.direction = Vector3(1, 0.10, 0.35)
	p.spread = 9.0
	p.gravity = Vector3(0.3, 0.10, 0)
	p.initial_velocity_min = 2.2
	p.initial_velocity_max = 4.0
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.6
	var c := Curve.new()
	c.max_value = 2.6
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(0.72, 0.62, 0.48, 0.0), Color(0.72, 0.62, 0.48, 0.15 * Quality.veil), Color(0.72, 0.64, 0.52, 0.0)])
	p.color_ramp = g
	p.angle_min = -40.0
	p.angle_max = 40.0
	p.anim_offset_max = 1.0
	var q := QuadMesh.new()
	q.material = Fx.look("smoke")
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


# ---------------------------------------------------------------- animals

func _bird(flying: bool, i: int) -> Node3D:
	var n: Node3D = (load("res://art/places/%s.glb" % ("crow_fly" if flying else "crow_sit")) as PackedScene).instantiate()
	add_child(n)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if flying:
			m.material_override = _wings[i % 3]
			m.extra_cull_margin = 0.5
		else:
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.03, 0.03, 0.035)
			s.roughness = 0.7
			m.material_override = s
	return n


func _make_crows(c: Vector2) -> void:
	var birds := []
	for i in _r.randi_range(4, 7):
		var at := data.on_ground(Vector3(c.x + _r.randfn(0, 1.5), 0, c.y + _r.randfn(0, 1.2)))
		var s := _bird(false, i)
		s.position = at
		s.rotation.y = _r.randf() * TAU
		var f := _bird(true, i)
		f.visible = false
		birds.append({"sit": s, "fly": f, "t": _r.randf() * 3.0, "v": Vector3.ZERO, "hop": 0.0, "wait": 0.0})
	_flocks.append({"at": data.on_ground(Vector3(c.x, 0, c.y)), "birds": birds, "up": false, "t": 0.0})


static func dress_goat(n: Node3D, i: int) -> Array:
	var mats := []
	var coat: Color = [Color(0.10, 0.075, 0.06), Color(0.62, 0.52, 0.40), Color(0.24, 0.15, 0.09), Color(0.74, 0.70, 0.62)][i % 4]
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 0.5
		for k in m.mesh.get_surface_count():
			var s := ShaderMaterial.new()
			s.shader = load("res://shaders/goat.gdshader")
			s.set_shader_parameter("tint", coat if k == 0 else Color(0.30, 0.26, 0.20))
			m.set_surface_override_material(k, s)
			mats.append(s)
	return mats


func _make_goat(home: Vector2, i: int) -> void:
	var n: Node3D = (load("res://art/places/%s.glb" % ["goat_a", "goat_b"][i % 2]) as PackedScene).instantiate()
	add_child(n)
	var mats := dress_goat(n, i)
	n.position = data.on_ground(Vector3(home.x + _r.randfn(0, 2.4), 0, home.y + _r.randfn(0, 2.0)))
	n.rotation.y = _r.randf() * TAU
	n.scale = Vector3.ONE * _r.randf_range(0.8, 1.05)
	_goats.append({"node": n, "mats": mats, "home": home, "to": n.position, "wait": _r.randf() * 5.0, "pace": 0.0, "stride": _r.randf() * 6.0, "graze": 1.0, "fear": 0.0, "say": _r.randf_range(4, 25)})


## Film scenes look from the side, where the beams are only painted strips.
var _film := false
func film(on: bool) -> void:
	_film = on
	_level = -1


## Behind the loading screen: everything that would otherwise be drawn for the first time in the middle of the game.
func show_all(at: Vector3) -> void:
	var once: Array[Node3D] = [_sky[0].node, _eagle, _goats[0].node]
	if _flocks.size():
		once.append(_flocks[0].birds[0].sit)
	for n in once:
		n.set_meta("was", n.position)
		n.visible = true
		n.position = at
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		for n in once:
			n.position = n.get_meta("was")
		_sky[0].node.visible = false)
	for g in _gusts:
		g.position = at
		g.restart()


## A shot or a blast: everything with wings goes up, the goats run.
func scare(at: Vector3, reach: float) -> void:
	for f in _flocks:
		if not f.up and f.at.distance_to(at) < reach:
			_up(f, at)
	for g in _goats:
		var d: float = g.node.position.distance_to(at)
		if d < reach:
			g.fear = 4.5
			var away: Vector3 = (g.node.position - at) * Vector3(1, 0, 1)
			var to: Vector3 = g.node.position + away.normalized() * 12.0 + Vector3(_r.randf_range(-4, 4), 0, _r.randf_range(-4, 4))
			g.to = data.on_ground(to) if data.is_free(to) else g.node.position


func _up(f: Dictionary, from: Vector3) -> void:
	f.up = true
	f.t = 0.0
	Sfx.at("wings", f.at, 0.0)
	Sfx.at("crow", f.at + Vector3(0, 2, 0), -5.0)
	var away: Vector3 = (f.at - from) * Vector3(1, 0, 1)
	var dir := away.normalized() if away.length() > 0.3 else Vector3.RIGHT
	for b in f.birds:
		b.wait = _r.randf() * 0.5
		b.v = dir.rotated(Vector3.UP, _r.randf_range(-0.7, 0.7)) * _r.randf_range(4.5, 7.5) + Vector3.UP * _r.randf_range(2.2, 3.4)


func _process(delta: float) -> void:
	var fighting := false
	if game and is_instance_valid(game) and game.hero:
		centre = game.film.middle() if game.filming else game._cam_at
		fighting = game._heat > 0.3
	else:
		var c := get_viewport().get_camera_3d()
		if c:
			var d := -c.global_basis.z
			centre = c.global_position + d * minf(26.0, (c.global_position.y - data.height(c.global_position.x, c.global_position.z)) / maxf(-d.y, 0.2))
	_air_moves(delta)
	_birds(delta)
	if not stage.dark():
		_sky_birds(delta)
	for g in _goats:
		_goat(g, delta)
	# Sounds that come from nowhere in particular.
	_far -= delta
	if _far <= 0.0:
		_far = _r.randf_range(50, 110)
		if not fighting:
			Sfx.at("owl" if stage.dark() else "guns_far", centre + Vector3(_r.randf_range(-1, 1), 0, -1).normalized() * 45.0, -3.0)


func _air_moves(delta: float) -> void:
	if _level != Quality.step:
		_level = Quality.step
		for i in _wisps.size():
			_wisps[i].visible = i < [6, 5, 3, 0][_level]
		# From the low camera of the title they would only be scratches in the sky.
		_shafts.visible = _level < 3 and game != null and not _film and not stage.open
		var mist := stage.get_node_or_null("Valley/Mist") as Node3D
		if mist:
			mist.visible = _level < 3 and not _film and not stage.open
	_wisp_mat.set_shader_parameter("middle", centre)
	for w in _wisps:
		w.position += Vector3(1.0, 0, 0.35) * float(w.get_meta("pace")) * delta
		# One that has drifted off the screen comes back on the other side.
		var off := w.position - centre
		if absf(off.x) > 30.0:
			w.position.x -= signf(off.x) * 60.0
			w.position.z = centre.z + _r.randf_range(-20, 20)
		if absf(off.z) > 26.0:
			w.position.z -= signf(off.z) * 52.0
		w.position.y = centre.y + float(w.get_meta("up"))
	var burnt := stage.world == "valley" and Vector2(centre.x, centre.z).distance_to(VILLAGE) < 34.0
	for p: CPUParticles3D in [_air, _ash, _leaves]:
		p.position = centre + Vector3(0, 2.6, 0)
	_ash.emitting = burnt
	_leaves.emitting = not stage.dark()
	_air.emitting = not burnt
	_gust_t -= delta
	if _gust_t <= 0.0:
		_gust_t = _r.randf_range(3.5, 7.0)
		var g: CPUParticles3D = _gusts.pop_front()
		_gusts.append(g)
		g.position = data.on_ground(centre + Vector3(_r.randf_range(-15, 6), 0, _r.randf_range(-9, 7))) + Vector3(0, 0.35, 0)
		g.restart()


func _birds(delta: float) -> void:
	for f in _flocks:
		var d: float = f.at.distance_to(centre)
		if not f.up:
			var near := d < 34.0
			for b in f.birds:
				b.sit.visible = near
				if not near:
					continue
				b.t -= delta
				if b.t <= 0.0:
					b.t = _r.randf_range(0.5, 2.6)
					if _r.randf() < 0.45:
						b.hop = 0.24
						b.sit.rotation.y += _r.randf_range(-1.2, 1.2)
				b.hop = maxf(b.hop - delta, 0.0)
				# A hop forward, or the beak in the ground.
				if b.hop > 0.0:
					b.sit.position = data.on_ground(b.sit.position - b.sit.basis.z * delta * 1.1) + Vector3(0, sin(b.hop / 0.24 * PI) * 0.12, 0)
					b.sit.rotation.x = 0.0
				else:
					b.sit.rotation.x = -0.75 if fmod(b.t, 0.5) < 0.16 else 0.0
			if game and is_instance_valid(game) and game.hero and near:
				for p in game.people:
					if p.alive and p.global_position.distance_to(f.at) < (4.0 if p.low or p.speed_flat() < 2.2 else 8.0) and p.speed_flat() > 0.5:
						_up(f, p.global_position)
						break
			continue
		f.t += delta
		for b in f.birds:
			if f.t < b.wait:
				continue
			if b.sit.visible:
				b.sit.visible = false
				b.fly.visible = true
				b.fly.position = b.sit.position + Vector3(0, 0.1, 0)
			if not b.fly.visible:
				continue
			b.v = b.v.rotated(Vector3.UP, delta * 0.25)
			b.fly.position += b.v * delta * clampf((f.t - b.wait) * 2.0 + 0.3, 0.0, 1.0)
			b.fly.look_at(b.fly.position + b.v * Vector3(1, 0.35, 1), Vector3.UP)
			if f.t > 9.0:
				b.fly.visible = false
		# They come back once the place has been quiet for long.
		if f.t > 80.0 and d > 40.0:
			f.up = false
			for b in f.birds:
				b.sit.position = data.on_ground(b.sit.position)


func _sky_birds(delta: float) -> void:
	_sky_t -= delta
	if _sky_t <= 0.0:
		_sky_t = _r.randf_range(24, 46)
		var v := Vector3(1, 0, 0).rotated(Vector3.UP, _r.randf_range(-0.6, 0.6)) * (1.0 if _r.randf() < 0.5 else -1.0) * 7.5
		var from := centre - v.normalized() * 34.0 + Vector3(0, 0, _r.randf_range(-7, 4))
		var side := v.normalized().cross(Vector3.UP)
		for i in _sky.size():
			var row := float((i + 1) / 2)
			_sky[i].node.position = Vector3(from.x, centre.y + 5.0 + _r.randf(), from.z) - v.normalized() * row * 1.5 + side * row * (1.0 if i % 2 else -1.0) * 1.35 + Vector3(_r.randf(), 0, _r.randf()) * 0.6
			_sky[i].node.visible = true
			_sky[i].v = v
			_sky[i].node.look_at(_sky[i].node.position + v, Vector3.UP)
	for b in _sky:
		if b.node.visible:
			b.node.position += b.v * delta
			if b.node.position.distance_to(centre) > 60.0:
				b.node.visible = false
	if _eagle_on > 0.0:
		_eagle_on -= delta
		var a := _eagle_on * 0.42
		var to := centre + Vector3(cos(a) * 11.0, 8.0, sin(a) * 7.5 - 1.0)
		if _eagle_on > 24.0:
			to += Vector3(30, 0, 0) * (_eagle_on - 24.0) / 5.0
		elif _eagle_on < 5.0:
			to += Vector3(-36, 0, -8) * (5.0 - _eagle_on) / 5.0
		var move := to - _eagle.position
		if move.length() > 0.01:
			_eagle.look_at(_eagle.position + move, Vector3.UP)
			_eagle.rotate_object_local(Vector3.BACK, 0.28)
		_eagle.position = to
		_eagle.visible = _eagle_on > 0.0
	else:
		_eagle.visible = false
		_eagle_t -= delta
		if _eagle_t <= 0.0:
			_eagle_t = _r.randf_range(70, 130)
			_eagle_on = 29.0
			Sfx.at("eagle", centre + Vector3(10, 12, -6), -4.0)


func _goat(g: Dictionary, delta: float) -> void:
	var n: Node3D = g.node
	var d := n.position.distance_to(centre)
	n.visible = d < 42.0
	if d > 55.0:
		return
	g.fear = maxf(g.fear - delta, 0.0)
	if g.fear <= 0.0 and game and is_instance_valid(game) and game.hero:
		# Mourad raised them; only a man who runs at them makes them step aside.
		var h := game.hero
		if h.global_position.distance_to(n.position) < 2.6 and h.speed_flat() > 3.0:
			scare(h.global_position, 3.5)
			g.fear = 1.2
	var to: Vector3 = (g.to - n.position) * Vector3(1, 0, 1)
	var fast: float = 3.6 if g.fear > 0.0 else 0.65
	if to.length() > 0.35:
		g.pace = move_toward(g.pace, fast, delta * 5.0)
		var y := Person.yaw_of(to)
		n.rotation.y = lerp_angle(n.rotation.y, y, 1.0 - exp(-(7.0 if g.fear > 0.0 else 2.5) * delta))
		var step: Vector3 = n.position - n.basis.z.normalized() * g.pace * delta
		if data.is_free(step):
			n.position = data.on_ground(step)
		else:
			g.to = n.position
	else:
		g.pace = move_toward(g.pace, 0.0, delta * 3.0)
		g.wait -= delta
		if g.wait <= 0.0:
			g.wait = _r.randf_range(3, 11)
			var p := Vector3(g.home.x + _r.randfn(0, 3.0), 0, g.home.y + _r.randfn(0, 2.6))
			if data.is_free(p):
				g.to = data.on_ground(p)
	g.stride += g.pace * delta * (6.5 if g.pace < 1.5 else 4.2)
	g.graze = move_toward(g.graze, 1.0 if g.pace < 0.1 and fmod(g.wait, 5.0) < 3.6 else 0.0, delta * 1.6)
	if n.visible:
		for m: ShaderMaterial in g.mats:
			m.set_shader_parameter("stride", g.stride)
			m.set_shader_parameter("walk", clampf(g.pace * 1.2, 0.0, 1.6))
			m.set_shader_parameter("graze", smoothstep(0.0, 1.0, g.graze))
	g.say -= delta
	if g.say <= 0.0:
		g.say = _r.randf_range(14, 40)
		if d < 30.0:
			Sfx.at("goat", n.position + Vector3.UP, -9.0)

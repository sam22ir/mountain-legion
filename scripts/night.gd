class_name Night
extends Node3D
## Who and what gives light on the mountain, and how much of it falls on a man.
## Soldiers carry lamps, fires and lanterns stand still, the big lamp on the tower wanders over the slopes.

const TORCH_REACH := 12.5
const TORCH_WIDE := 25.0
const WARM := Color(1.0, 0.83, 0.56)

var game: Game
## Lights that stay in one place: {at, reach, node, wire}. wire: goes out with the generator.
var lamps: Array[Dictionary] = []
var power := true
## The spot the big lamp shows now.
var spot := Vector3.INF
var _from := Vector3.ZERO
var _round: Array[Vector3] = []
var _round_i := 0
var _rest := 0.0
var _man: Soldier
var _beam: SpotLight3D
var _beam_cone: MeshInstance3D
var _lamp_body: MeshInstance3D
var _bearers: Array[Dictionary] = []
var _pool: Array[SpotLight3D] = []
var _share := 0.0
var _cone_mesh: Mesh
var _beam_mat: ShaderMaterial
var _flare: StandardMaterial3D
var _lit := {}
## Where a film looks, while it has the picture.
var stage_at := Vector3.INF


static func make(g: Game) -> Night:
	var n := Night.new()
	n.name = "Night"
	n.game = g
	return n


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = load("res://shaders/beam.gdshader")
	_cone_mesh = _cone(TORCH_REACH * 0.62, TORCH_WIDE - 4.0)
	_flare = StandardMaterial3D.new()
	_flare.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flare.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_flare.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flare.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flare.albedo_color = Color(1.0, 0.86, 0.58, 0.9)
	_flare.disable_fog = true
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 32
	t.height = 32
	t.gradient = Gradient.new()
	t.gradient.offsets = PackedFloat32Array([0.0, 0.10, 0.36, 1.0])
	t.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.10), Color(1, 1, 1, 0)])
	_flare.albedo_texture = t
	for i in 7:
		var l := SpotLight3D.new()
		l.light_color = WARM
		l.light_energy = 5.2
		l.spot_range = TORCH_REACH + 2.0
		l.spot_angle = TORCH_WIDE
		l.spot_attenuation = 0.9
		l.spot_angle_attenuation = 0.8
		l.light_specular = 0.2
		l.visible = false
		add_child(l)
		_pool.append(l)


## A cone along -z, open at both ends.
func _cone(long: float, wide: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r1 := tan(deg_to_rad(wide)) * long
	var n := 18
	for ring in 2:
		for i in n + 1:
			var a := TAU * i / n
			var r := 0.035 if ring == 0 else r1
			st.set_uv(Vector2(float(i) / n, ring))
			st.set_normal(Vector3(cos(a), sin(a), sin(deg_to_rad(wide))).normalized())
			st.add_vertex(Vector3(cos(a) * r, sin(a) * r, -long * ring))
	for i in n:
		for k: int in [i, i + 1, i + n + 1, i + 1, i + n + 2, i + n + 1]:
			st.add_index(k)
	return st.commit()


## A lamp for an actor in a film, hung on his chest.
func hang_on(x: Extra) -> void:
	var n := Node3D.new()
	x.figure.add_child(n)
	n.position = Vector3(0, 1.30, -0.26)
	n.rotation.x = -0.13
	var cone := MeshInstance3D.new()
	cone.mesh = _cone_mesh
	cone.material_override = _beam_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(cone)
	_glow(n, 0.5).position.z = -0.05
	var l := SpotLight3D.new()
	l.light_color = WARM
	l.light_energy = 4.0
	l.spot_range = TORCH_REACH
	l.spot_angle = TORCH_WIDE
	l.spot_attenuation = 0.9
	n.add_child(l)


func _glow(parent: Node3D, size: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = _flare
	m.mesh = q
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


# ---------------------------------------------------------------- what gives light

func give(s: Soldier) -> void:
	s.torch = true
	var n := Node3D.new()
	add_child(n)
	var body := MeshInstance3D.new()
	body.mesh = load("res://world/mesh/places_torch.res")
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The model looks along +z.
	body.rotation.y = PI
	n.add_child(body)
	var cone := MeshInstance3D.new()
	cone.mesh = _cone_mesh
	cone.material_override = _beam_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.position = Vector3(0, 0.04, -0.05)
	n.add_child(cone)
	_glow(n, 0.55).position = Vector3(0, 0.04, -0.07)
	_bearers.append({"who": s, "node": n, "cone": cone, "down": 0.0, "yaw": s._yaw})
	_carry(_bearers[-1], 1.0)


## One of each, for the loading screen.
func sample(at: Vector3) -> Array[Node3D]:
	var n := Node3D.new()
	add_child(n)
	n.global_position = at
	n.rotation = Vector3(-0.4, 0.6, 0)
	for m: Mesh in [_cone_mesh, load("res://world/mesh/places_torch.res"), load("res://world/mesh/places_beam_lamp.res")]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		if m == _cone_mesh:
			mi.material_override = _beam_mat
		n.add_child(mi)
	_glow(n, 0.5)
	var l := SpotLight3D.new()
	l.spot_range = 8.0
	n.add_child(l)
	return [n]


## A lantern or a fire. wire: it hangs on the generator.
func lamp(at: Vector3, reach: float, power_ := 1.6, wire := false, colour := WARM, light := true) -> void:
	var l: OmniLight3D = null
	if light:
		l = OmniLight3D.new()
		l.light_color = colour
		l.light_energy = power_
		l.omni_range = reach * 1.35
		l.light_specular = 0.2
		add_child(l)
		l.position = at
		_glow(l, 0.7)
	lamps.append({"at": at, "reach": reach, "node": l, "wire": wire})


## The big lamp: where it stands, the round it makes, and the man behind it.
func search(from: Vector3, round_: Array[Vector3], man: Soldier) -> void:
	_from = from
	_round = round_
	_man = man
	spot = _round[0]
	_beam = SpotLight3D.new()
	_beam.light_color = Color(0.93, 0.96, 1.0)
	_beam.light_energy = 26.0
	_beam.spot_range = 90.0
	_beam.spot_angle = 4.6
	_beam.spot_attenuation = 0.7
	_beam.spot_angle_attenuation = 0.35
	_beam.light_specular = 0.2
	add_child(_beam)
	_beam_cone = MeshInstance3D.new()
	_beam_cone.mesh = _cone(1.0, 4.0)
	var m := _beam_mat.duplicate() as ShaderMaterial
	m.set_shader_parameter("tint", Color(0.80, 0.88, 1.0))
	m.set_shader_parameter("strength", 0.30)
	_beam_cone.material_override = m
	_beam_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_cone)
	_glow(_beam, 2.4)
	_lamp_body = game.stage.get_node("Valley/BeamLamp")


func cut_power() -> void:
	power = false
	for l in lamps:
		if l.wire:
			if l.node:
				l.node.queue_free()
			l.reach = 0.0
	if _beam:
		_beam.visible = false
		_beam_cone.visible = false


# ---------------------------------------------------------------- what falls on a man

## 0 in the dark, 1 in full light. Worked out a few times a second for each who asks.
func on(p: Person) -> float:
	var was: Array = _lit.get(p, [-9.0, 0.0])
	var now: float = game.stats.time
	if now - was[0] > 0.12 or now < was[0]:
		was = [now, _falls(p)]
		_lit[p] = was
	return was[1]


func _falls(p: Person) -> float:
	var at := p.chest()
	var k := 0.0
	for l in lamps:
		if l.reach > 0.0:
			var d: float = at.distance_to(l.at)
			if d < l.reach and game.ray(l.at + Vector3(0, 0.3, 0), at, 1).is_empty():
				k = maxf(k, smoothstep(l.reach, l.reach * 0.55, d))
	for b in _bearers:
		if b.down > 0.0 and b.down < 1.0:
			continue
		var from: Vector3 = b.node.global_position
		var to := at - from
		var d := to.length()
		if d > TORCH_REACH:
			continue
		var off := rad_to_deg((-(b.node as Node3D).global_basis.z).angle_to(to / maxf(d, 0.01)))
		if off < TORCH_WIDE + 3.0 and game.ray(from, at, 1).is_empty():
			k = maxf(k, smoothstep(TORCH_REACH, TORCH_REACH * 0.6, d) * smoothstep(TORCH_WIDE + 3.0, TORCH_WIDE - 6.0, off))
	if in_beam(at):
		k = 1.0
	return k


func in_beam(at: Vector3) -> bool:
	return power and _beam != null and Vector2(at.x - spot.x, at.z - spot.z).length() < 3.0 and game.ray(_from + (at - _from).normalized() * 1.2, at, 1).is_empty()


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	for b in _bearers:
		_carry(b, delta)
	_share -= delta
	if _share <= 0.0:
		_share = 0.2
		_deal()
	for l in _pool:
		if l.has_meta("of"):
			var b: Dictionary = l.get_meta("of")
			if b.node.visible:
				l.global_transform = b.node.global_transform
	if _beam and power:
		_wander(delta)


func _carry(b: Dictionary, delta: float) -> void:
	var n: Node3D = b.node
	if not is_instance_valid(b.who):
		n.visible = false
		return
	var s: Soldier = b.who
	if not s.alive:
		# It falls beside him and goes on burning.
		if b.down < 1.0:
			b.down = minf(b.down + delta * 2.4, 1.0)
			var lie := game.data.on_ground(s.global_position + s.forward() * 0.7) + Vector3(0, 0.10, 0)
			n.global_position = n.global_position.lerp(lie, b.down * b.down)
			n.rotation = Vector3(lerpf(n.rotation.x, 0.03, b.down), n.rotation.y, lerpf(0.0, 1.3, b.down))
		return
	var at := s.get_global_transform_interpolated().origin
	n.visible = s.figure.visible and s.visible
	if not n.visible:
		return
	var yaw: float = s.aim_yaw if s.aiming else s._yaw + s._look_off
	b.yaw = lerp_angle(b.yaw, yaw, 1.0 - exp(-9.0 * delta))
	n.global_position = at + Vector3(0, 0.98 if s.ducked() else 1.32, 0) + Vector3(-sin(b.yaw), 0, -cos(b.yaw)) * 0.24
	# Held a little down: it shows the ground ahead of his feet.
	var bob := sin(s.step_len * 7.0) * 0.02
	n.rotation = Vector3((-0.05 if s.aiming else -0.17) + bob, b.yaw, 0)


## Real light for the nearest lamps; the others only glow.
func _deal() -> void:
	var c := _eye()
	var near: Array[Dictionary] = []
	for b in _bearers:
		if b.node.visible and b.node.global_position.distance_to(c) < 42.0:
			b["d"] = b.node.global_position.distance_to(c)
			near.append(b)
	near.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.d < y.d)
	var n := mini([7, 6, 5, 4][Quality.step], near.size())
	for i in _pool.size():
		_pool[i].visible = i < n
		if i < n:
			_pool[i].set_meta("of", near[i])
		else:
			_pool[i].remove_meta("of")


func _eye() -> Vector3:
	return stage_at if stage_at != Vector3.INF else game._cam_at


func _wander(delta: float) -> void:
	var seen_ := _man != null and is_instance_valid(_man) and _man.alive
	if seen_ and _man.mood == Soldier.Mood.FIGHT and _man.lost < 5.0:
		# He has you: the light follows, a little late.
		spot = spot.move_toward(game.data.on_ground(_man.last_seen), delta * 5.0)
	elif seen_ and _round.size():
		_rest -= delta
		if _rest <= 0.0:
			var to := game.data.on_ground(_round[_round_i])
			spot = spot.move_toward(to, delta * 4.2)
			if spot.distance_to(to) < 0.1:
				_round_i = (_round_i + 1) % _round.size()
				_rest = 1.6
	spot.y = game.data.height(spot.x, spot.z)
	var near := spot.distance_to(_eye()) < 55.0 or _from.distance_to(_eye()) < 45.0
	_beam.visible = near
	_beam_cone.visible = near
	if not near:
		return
	var way := spot - _from
	_beam.global_transform = Transform3D(Basis.looking_at(way.normalized(), Vector3.UP), _from + way.normalized() * 0.3)
	var long := way.length() * 0.97
	_beam_cone.global_transform = Transform3D(_beam.global_basis.scaled(Vector3(long, long, long)), _beam.global_position)
	if _lamp_body:
		# The model looks along +z.
		_lamp_body.global_basis = Basis.looking_at(-way.normalized(), Vector3.UP)

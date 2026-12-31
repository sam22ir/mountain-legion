class_name Ride
extends CharacterBody3D
## Something that carries people: a mule, a motorbike, a jeep, a truck. The thumb says where to go, it finds the way of turning there.

const KINDS := {
	"mule": {"size": Vector3(0.7, 1.5, 1.9), "fast": 7.2, "pull": 4.0, "turn": 2.6, "tank": 0.0, "room": 12, "seats": [Vector3(0, 0.90, -0.18)], "loud": 9.0, "off": 1.0},
	"motorbike": {"size": Vector3(0.6, 1.0, 1.9), "fast": 14.5, "pull": 8.0, "turn": 2.7, "tank": 10.0, "burn": 0.010, "room": 3, "seats": [Vector3(0, 0.39, 0.01), Vector3(0, 0.37, 0.42)], "loud": 42.0, "off": 0.72},
	"jeep": {"size": Vector3(1.5, 1.1, 3.2), "fast": 13.0, "pull": 5.5, "turn": 1.75, "tank": 30.0, "burn": 0.016, "room": 10, "seats": [Vector3(-0.34, 0.42, -0.10), Vector3(0.34, 0.42, -0.10), Vector3(-0.34, 0.54, 0.90), Vector3(0.34, 0.54, 0.90)], "loud": 46.0, "off": 0.66},
	"truck": {"size": Vector3(2.1, 2.0, 6.2), "fast": 9.5, "pull": 3.0, "turn": 1.05, "tank": 60.0, "burn": 0.030, "room": 24, "seats": [Vector3(-0.45, 0.70, -1.12), Vector3(0.45, 0.70, -1.12), Vector3(-0.6, 0.74, 0.5), Vector3(0.6, 0.74, 0.5), Vector3(-0.6, 0.74, 1.55), Vector3(0.6, 0.74, 1.55)], "loud": 55.0, "off": 0.50},
}

var kind := "jeep"
var id := 0
var game: Land
var trunk: Bag
var fuel := 0.0
## 0 is the driver.
var riders: Array[Person] = []
var speed := 0.0
var yaw := 0.0
var body: Node3D
var _mats: Array[ShaderMaterial] = []
var _stride := 0.0
var _graze := 0.0
var _hum: AudioStreamPlayer3D
var _loud_t := 0.0
var _up := Vector3.UP
var _still := 0.0
var _bump := 0.0
var _rev := -1.0
## Led along a line (convoy.gd says where it is): nothing at the side of the road holds it up.
var led := false
## It has to be mended before it goes anywhere.
var broken := false
var _smoke: Node3D
## Whom it has just hit, and when: once is enough.
var _hit := {}


static func make(g: Land, k: String, n: int, saved: Dictionary) -> Ride:
	var r := Ride.new()
	r.game = g
	r.kind = k
	r.id = n
	r.name = "Ride%d" % n
	r.fuel = saved.get("fuel", 0.0)
	r.trunk = Bag.back(saved.trunk) if saved.has("trunk") else Bag.make(KINDS[k].room)
	r.yaw = saved.get("yaw", 0.0)
	r.broken = saved.get("broken", false)
	r.position = saved.at
	return r


func keep() -> Dictionary:
	return {"kind": kind, "at": global_position, "yaw": yaw, "fuel": fuel, "trunk": trunk.keep()}


func _ready() -> void:
	var k: Dictionary = KINDS[kind]
	collision_layer = 1
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.7
	safe_margin = 0.03
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# The lowest part is left out, so stones and door sills do not stop it.
	box.size = k.size - Vector3(0, 0.25, 0)
	cs.shape = box
	cs.position.y = k.size.y * 0.5 + 0.28
	add_child(cs)
	var foot := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.34
	foot.shape = ball
	foot.position.y = 0.34
	add_child(foot)
	body = Node3D.new()
	add_child(body)
	if kind == "mule":
		var n: Node3D = (load("res://art/places/mule.glb") as PackedScene).instantiate()
		body.add_child(n)
		var m: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
		m.extra_cull_margin = 0.6
		for i in m.mesh.get_surface_count():
			var what := m.mesh.surface_get_material(i).resource_name
			if what.begins_with("mule"):
				var s := ShaderMaterial.new()
				s.shader = load("res://shaders/mule.gdshader")
				s.set_shader_parameter("tint", {"mule": Color(0.30, 0.235, 0.185), "mule_pale": Color(0.62, 0.55, 0.46), "mule_dark": Color(0.075, 0.06, 0.05)}[what])
				m.set_surface_override_material(i, s)
				_mats.append(s)
			else:
				m.set_surface_override_material(i, load("res://world/mat/%s.tres" % what))
	else:
		var m := MeshInstance3D.new()
		m.mesh = LandStage.mesh_of(kind)
		# Built looking the other way.
		m.rotation.y = PI
		body.add_child(m)
		_hum = Sfx.place("motor", self, global_position + Vector3.UP, -80.0, 70.0)
		_hum.stop()
	body.rotation.y = yaw
	_settle(1.0)
	if broken:
		_smoke = game.fx.smoulder(Vector3.ZERO, 0.8)
		_smoke.reparent(self, false)
		_smoke.position = Basis(Vector3.UP, yaw) * Vector3(0, 1.1, -float(k.size.z) * 0.36)


func name_key() -> String:
	return "v_" + kind


func driven() -> bool:
	while riders.size() and not is_instance_valid(riders[0]):
		riders.remove_at(0)
	return riders.size() > 0


func seat(i: int) -> Vector3:
	return body.global_transform * (KINDS[kind].seats[i] as Vector3)


func has_seat() -> bool:
	return riders.size() < KINDS[kind].seats.size()


func climb(p: Person) -> void:
	riders.append(p)
	p.seated = true
	p.ride = self
	p.velocity = Vector3.ZERO
	p.want = Vector3.ZERO
	p.aiming = false
	p.low = false
	p.set_physics_process(false)
	p._shape.disabled = true
	p.figure.velocity = Vector2.ZERO
	p.figure.crouch = 0.0
	p.figure.stop_actions()
	p.figure.stay("drive")
	p.figure.hold.influence = 0.0
	if p.gun_node:
		p.gun_node.visible = false
	# People do not stop the bullets meant for the rider, nor eyes: the hero can still be seen in it.
	collision_layer = 0
	if riders.size() == 1 and _hum and fuel > 0.0:
		Sfx.at("motor_start", global_position, -2.0)
		_hum.play()
	elif kind == "mule":
		Sfx.at("mule", global_position, -7.0)


## Hit in his seat: he drops beside it and does not get up.
func throw_out(p: Person) -> void:
	var i := riders.find(p)
	riders.erase(p)
	p.ride = null
	p.seated = false
	p.figure.stay("")
	p.figure.position = Vector3.ZERO
	p.figure.rotation = Vector3(0, yaw, 0)
	p._yaw = yaw
	if p.gun_node:
		p.gun_node.visible = true
	p.global_position = _beside(maxi(i, 0)) + Vector3(0, 0.05, 0)
	p.reset_physics_interpolation()
	_emptied()


func mend() -> void:
	broken = false
	if is_instance_valid(_smoke):
		_smoke.queue_free()


## Smoke from under it for a while, and an empty tank.
func limp(how_long: float) -> void:
	var p := game.fx.smoulder(Vector3.ZERO, 0.8)
	p.reparent(self, false)
	p.position = Vector3(0, 1.0, -KINDS[kind].size.z * 0.32)
	if _hum:
		_hum.stop()
	get_tree().create_timer(how_long, false).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.emitting = false
			get_tree().create_timer(6.0, false).timeout.connect(func() -> void:
				if is_instance_valid(p):
					p.queue_free()))


## Out he goes, on whichever side there is room.
func leave(p: Person) -> void:
	var i := riders.find(p)
	if i < 0:
		return
	riders.remove_at(i)
	p.seated = false
	p.ride = null
	p._shape.disabled = false
	p.figure.stay("")
	p.figure.hold.influence = 1.0
	if p.gun_node:
		p.gun_node.visible = true
	p.figure.position = Vector3.ZERO
	p.figure.rotation = Vector3(0, yaw, 0)
	p._yaw = yaw
	p.set_physics_process(true)
	p.global_position = _beside(i) + Vector3(0, 0.08, 0)
	p.reset_physics_interpolation()
	_emptied()


func _emptied() -> void:
	if riders.is_empty():
		led = false
		collision_layer = 1
		speed = 0.0
		if _hum:
			_hum.stop()


## Free ground next to the seat.
func _beside(i: int) -> Vector3:
	var out := Vector3.INF
	var wide: float = KINDS[kind].size.x * 0.5 + 0.75
	for d: Vector3 in [Vector3(-wide, 0, i * 0.8), Vector3(wide, 0, i * 0.8), Vector3(0, 0, KINDS[kind].size.z * 0.5 + 0.8), Vector3(0, 0, -KINDS[kind].size.z * 0.5 - 0.8)]:
		var q := game.data.on_ground(global_position + Basis(Vector3.UP, yaw) * d)
		if game.data.is_free(q) and absf(q.y - global_position.y) < 1.4 and game.ray(global_position + Vector3(0, 1.0, 0), q + Vector3(0, 1.0, 0), 1).is_empty():
			out = q
			break
	if out == Vector3.INF:
		var c := game.data.nearest_free(game.data.cell(global_position))
		out = game.data.on_ground(Vector3(game.data.origin.x + c.x, 0, game.data.origin.y + c.y))
	return out


## stick: where the driver wants to go, as the thumb shows it.
func drive(stick: Vector2, delta: float) -> void:
	var k: Dictionary = KINDS[kind]
	var push := minf(stick.length(), 1.0)
	var dry: bool = k.tank > 0.0 and fuel <= 0.0
	var top: float = k.fast * (1.0 if game.data.road_at(global_position) else float(k.off))
	if game.data.wet_at(global_position):
		top *= 0.35
	var goal := 0.0
	if push > 0.15:
		var off := wrapf(Person.yaw_of(Vector3(stick.x, 0, stick.y)) - yaw, -PI, PI)
		var back: bool = kind != "mule" and absf(off) > 2.2 and speed < 2.5
		if back:
			# Straight back is quicker than turning round.
			goal = -minf(top * 0.35, 3.5) * push
			off = wrapf(off - PI, -PI, PI)
			yaw += clampf(off, -1, 1) * float(k.turn) * 0.7 * delta * clampf(absf(speed) / 2.0, 0.0, 1.0)
		else:
			goal = top * push * (1.0 - 0.62 * clampf(absf(off) / 1.6, 0.0, 1.0))
			var grip := clampf(absf(speed) / 3.0, 0.25 if kind != "mule" else 0.7, 1.0) * (1.0 - 0.45 * clampf(speed / float(k.fast), 0.0, 1.0))
			yaw += clampf(off * 3.0, -1.0, 1.0) * float(k.turn) * grip * delta
	if dry:
		goal = 0.0
	var pull: float = k.pull
	speed = move_toward(speed, goal, delta * (pull if absf(goal) > absf(speed) and goal * speed >= 0.0 else (pull * 2.2 if push > 0.15 else pull * 0.9)))
	if k.tank > 0.0 and not dry:
		fuel = maxf(fuel - absf(speed) * delta * float(k.burn), 0.0)
		if fuel <= 0.0:
			if game.riding == self:
				game.hud.toast(Tr.t("no_fuel"))
			if _hum:
				_hum.stop()


func _physics_process(delta: float) -> void:
	if not driven() and absf(speed) < 0.05:
		if _still > 1.5:
			# Parked: the mule only shakes its head.
			if kind == "mule":
				_graze = move_toward(_graze, 1.0 if fmod(Time.get_ticks_msec() * 0.001 + id * 3.0, 14.0) < 8.0 else 0.0, delta * 0.7)
				for m in _mats:
					m.set_shader_parameter("graze", _graze)
					m.set_shader_parameter("walk", 0.0)
			return
		_still += delta
		speed = 0.0
	else:
		_still = 0.0
	if not driven():
		speed = move_toward(speed, 0.0, delta * 6.0)
	var d := Vector3(-sin(yaw), 0, -cos(yaw))
	velocity = Vector3(d.x * speed, velocity.y - 22.0 * delta, d.z * speed)
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = -2.0
	rotation = Vector3.ZERO
	var shape_yaw := Basis(Vector3.UP, yaw)
	(get_child(0) as CollisionShape3D).transform = Transform3D(shape_yaw, Vector3(0, KINDS[kind].size.y * 0.5 + 0.28, 0))
	var was := speed
	if led:
		velocity.y = 0.0
	else:
		move_and_slide()
	_bump = maxf(_bump - delta, 0.0)
	if not led and is_on_wall() and absf(was) > 1.0:
		var into := -get_wall_normal().dot(d * signf(was))
		if into > 0.35:
			speed = was * (1.0 - into) * 0.6
			if absf(was) > 5.0 and _bump <= 0.0:
				_bump = 0.8
				Sfx.at("crash", global_position, -4.0)
				game.shake(0.25)
				if game.riding == self:
					Quality.buzz(50, 1.0)
				if driven() and riders[0] == game.hero and absf(was) > 9.0:
					game.hero.take_hit((absf(was) - 8.0) * 5.0, global_position + d, null)
	if global_position.y < -30.0:
		global_position = game.data.on_ground(global_position) + Vector3.UP
	_settle(1.0 - exp(-12.0 * delta))
	_stride += absf(speed) * delta * 2.6
	for m in _mats:
		m.set_shader_parameter("stride", _stride)
		m.set_shader_parameter("walk", clampf(absf(speed) * 0.42, 0.0, 1.9))
		m.set_shader_parameter("graze", 0.0)
	_graze = 0.0
	for i in riders.size():
		var p := riders[i]
		if is_instance_valid(p) and p.is_inside_tree():
			p.global_position = seat(i) - Vector3(0, 0, 0)
			p._yaw = yaw
			p.figure.global_basis = body.global_basis.orthonormalized()
	if _hum and _hum.playing:
		var rev := clampf(absf(speed) / float(KINDS[kind].fast), 0.0, 1.0)
		if absf(rev - _rev) > 0.02:
			_rev = rev
			_hum.pitch_scale = {"motorbike": 1.45, "truck": 0.72}.get(kind, 1.0) * lerpf(0.8, 1.75, rev)
			_hum.volume_db = lerpf(-11.0, -3.0, rev)
	if driven():
		_loud_t -= delta
		if _loud_t <= 0.0:
			_loud_t = 0.7
			if absf(speed) > 1.0 or _hum:
				var far: float = KINDS[kind].loud * lerpf(0.45, 1.0, clampf(absf(speed) / float(KINDS[kind].fast), 0.0, 1.0)) if fuel > 0.0 or kind == "mule" else 0.0
				if far > 0.0:
					game.noise(global_position, far, riders[0], kind != "mule")
			if absf(speed) > 6.0 and kind != "mule":
				game.fx.puff("step", global_position - d * KINDS[kind].size.z * 0.5 + Vector3(0, 0.1, 0))
			if kind == "mule" and absf(speed) > 1.0:
				Sfx.at("hoof", global_position, -9.0)
		if absf(speed) > 5.5:
			_run_over(d)


## Leans with the ground under its wheels.
func _settle(k: float) -> void:
	var s: Vector3 = KINDS[kind].size * 0.42
	var b := Basis(Vector3.UP, yaw)
	var f := b * Vector3(0, 0, -s.z)
	var r := b * Vector3(s.x, 0, 0)
	var y := func(o: Vector3) -> float: return game.data.height(global_position.x + o.x, global_position.z + o.z)
	var deck := absf(game.data.height(global_position.x, global_position.z) - global_position.y) > 0.8
	var up := Vector3.UP
	if not deck:
		var along := Vector3(f.x, 0, f.z) * 2.0 + Vector3(0, y.call(f) - y.call(-f), 0)
		var across := Vector3(r.x, 0, r.z) * 2.0 + Vector3(0, y.call(r) - y.call(-r), 0)
		up = across.cross(along).normalized()
	_up = _up.lerp(up, k).normalized()
	var fwd := (b * Vector3.FORWARD).slide(_up).normalized()
	body.global_basis = Basis(fwd.cross(_up).normalized(), _up, -fwd)


func _run_over(d: Vector3) -> void:
	for p: Person in game.people.duplicate():
		if not p.alive or riders.has(p) or p.seated or p.side == riders[0].side or not p.is_in_group("shootable"):
			continue
		var o := p.global_position - global_position
		if absf(o.y) < 1.5 and absf(o.dot(d)) < KINDS[kind].size.z * 0.5 + 0.5 and absf(o.dot(d.cross(Vector3.UP))) < KINDS[kind].size.x * 0.5 + 0.35:
			if p is Hero and (p as Hero).slip > 0.0 or game.stats.time - float(_hit.get(p, -9.0)) < 1.2:
				continue
			_hit[p] = game.stats.time
			p.take_hit(absf(speed) * 16.0, global_position, riders[0])
			speed *= 0.8
			game.shake(0.2)

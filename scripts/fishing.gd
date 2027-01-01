class_name Fishing
extends Node
## Fishing from the end of a pier or from the bank of the river: wait for the float to go under, strike in time, then keep the fish in the green until it is out.
## The world goes on meanwhile; whoever shoots at him ends it.

enum { WAIT, BITE, REEL, REST }

## kind: how big, how wild, how wide the green is, how often.
const FISH := [[1, 0.75, 0.36, 5.0], [2, 1.05, 0.31, 3.5], [3, 1.45, 0.26, 1.2]]
## Good places along the river (z), on both banks.
const RIVER := [-210, -44, 84, 200, 318]
## So many bite at one place on one day.
const A_DAY := 7
const STRIKE := 0.95
const NEAR := 2.1

var g: Land
var on := false
var phase := WAIT
## Place -> [day, how many are left].
var left := {}
var here := 0
## {at: where he sits, to: where the float lies}. First the piers, then the river.
var spots: Array[Dictionary] = []
## The finger is down.
var pull := false
## Where the green is, where the fish is, how far it is out: all 0..1.
var green := 0.3
var fish := 0.5
var out := 0.3
var wide := 0.34
var size := 1
var float_at := Vector3.ZERO
var caught := 0
var _wild := 1.0
var _v := 0.0
var _goal := 0.5
var _goal_t := 0.0
var _t := 0.0
var _nib := 0.0
var _hp := 0.0
var _float: MeshInstance3D


func back(d: Dictionary) -> void:
	left = d.get("left", {})


func keep() -> Dictionary:
	return {"left": left}


func find() -> void:
	for p: Array in g.ground.marks.piers:
		spots.append({"at": Vector3(p[0], 2.165, 408.4), "to": Vector3(p[0], 0.02, 412.0)})
	for z: int in RIVER:
		var i := int(z - g.ground.origin.y)
		for side: float in [-1.0, 1.0]:
			var x: float = g.ground.river_x[i] + side * 5.7
			spots.append({"at": g.data.on_ground(Vector3(x, 0, z)), "to": Vector3(g.ground.river_x[i] + side * 1.3, g.ground.river[i] + 0.02, z + 0.4)})


func _left(i: int) -> int:
	var day := int(g.clock / 24.0)
	if not left.has(i) or int(left[i][0]) != day:
		left[i] = [day, A_DAY]
	return left[i][1]


func at_hand(h: Vector3) -> Dictionary:
	if on or g.fought():
		return {}
	for i in spots.size():
		if spots[i].at.distance_to(h) < NEAR:
			return {"key": "do_fish", "icon": "fish", "do": start.bind(i)}
	return {}


func start(i: int) -> void:
	if _left(i) <= 0:
		g.hud.toast(Tr.t("no_bites"))
		return
	here = i
	on = true
	caught = 0
	_hp = g.hero.hp
	pull = false
	var h := g.hero
	h.low = false
	h.stick = Vector2.ZERO
	h.aiming = false
	h._yaw = Person.yaw_of(spots[i].to - h.global_position)
	h.figure.stay("sit")
	h.figure.hold.influence = 0.0
	if h.gun_node:
		h.gun_node.visible = false
	g.glass.fish(true)
	g.hint("h_fish")
	cast()


func stop() -> void:
	if not on:
		return
	on = false
	pull = false
	var h := g.hero
	h.figure.stay("")
	h.figure.hold.influence = 1.0
	if h.gun_node:
		h.gun_node.visible = true
	if is_instance_valid(_float):
		_float.queue_free()
	g.glass.fish(false)


func cast() -> void:
	phase = WAIT
	var hour := fposmod(g.clock, 24.0)
	var good: bool = absf(hour - 6.5) < 2.0 or absf(hour - 18.5) < 2.0 or g.weather.raining() > 0.3
	_t = g._rng.randf_range(2.2, 6.5) * (0.6 if good else 1.0)
	_nib = g._rng.randf_range(0.8, 1.6)
	float_at = spots[here].to + _across() * g._rng.randf_range(-1.4, 1.4)
	if not is_instance_valid(_float):
		_float = MeshInstance3D.new()
		var b := SphereMesh.new()
		b.radius = 0.11
		b.height = 0.24
		b.radial_segments = 10
		b.rings = 6
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.80, 0.12, 0.07)
		m.roughness = 0.5
		b.material = m
		_float.mesh = b
		g.add_child(_float)
	_float.global_position = float_at
	_float.reset_physics_interpolation()
	g.hero.figure.play_upper("throw", 1.3)
	Sfx.at("throw", g.hero.global_position, -6.0)
	get_tree().create_timer(0.45, false).timeout.connect(func() -> void:
		if on:
			Sfx.at("splash", float_at, -12.0))


## Along the water, as he looks at it.
func _across() -> Vector3:
	var d: Vector3 = (spots[here].to - spots[here].at) * Vector3(1, 0, 1)
	return d.normalized().cross(Vector3.UP)


## The finger comes down or leaves the glass.
func press(down: bool) -> void:
	pull = down
	if not down or not on:
		return
	match phase:
		WAIT:
			if _t > 0.0 and is_instance_valid(_float):
				# Too soon: the line comes back empty.
				g.glass.fish_say("fish_soon")
				Sfx.ui("dry")
				_rest(0.9)
		BITE:
			_hook()
		REST:
			if _t <= 0.0:
				if _left(here) <= 0:
					g.hud.toast(Tr.t("no_bites"))
					stop()
				else:
					cast()


func _hook() -> void:
	var sum := 0.0
	for f: Array in FISH:
		sum += f[3]
	var k := g._rng.randf() * sum
	var f: Array = FISH[0]
	for q: Array in FISH:
		k -= q[3]
		if k <= 0.0:
			f = q
			break
	size = f[0]
	_wild = f[1]
	wide = f[2]
	phase = REEL
	out = 0.34
	green = 0.45
	fish = 0.5
	_v = 0.0
	_goal = 0.5
	_goal_t = 0.5
	_t = 0.0
	Quality.buzz(40, 0.8)
	Sfx.at("splash", float_at, -6.0)


func _rest(t: float) -> void:
	phase = REST
	_t = t


func _physics_process(delta: float) -> void:
	if not on:
		return
	var h := g.hero
	h.stick = Vector2.ZERO
	h._yaw = lerp_angle(h._yaw, Person.yaw_of(float_at - h.global_position), 1.0 - exp(-6.0 * delta))
	if not h.alive or g.over or h.hp < _hp - 0.6 and h._calm < 0.5 or g.fought() or g.talking:
		stop()
		return
	_hp = minf(_hp, h.hp)
	_t -= delta
	var bob := sin(Time.get_ticks_msec() * 0.003) * 0.025
	match phase:
		WAIT:
			_nib -= delta
			if _nib < 0.0 and _nib > -0.16:
				bob -= 0.07
			elif _nib <= -0.16:
				_nib = g._rng.randf_range(0.7, 2.2)
			if _t <= 0.0:
				phase = BITE
				_t = STRIKE
				Quality.buzz(70, 1.0)
				Sfx.at("splash", float_at, -3.0)
				Sfx.ui("spotted")
		BITE:
			bob = -0.26
			if _t <= 0.0:
				g.glass.fish_say("fish_late")
				Sfx.ui("dry")
				_rest(0.8)
		REEL:
			_reel(delta)
			bob = -0.14 + sin(Time.get_ticks_msec() * 0.02) * 0.05
			var near: Vector3 = (spots[here].to as Vector3).lerp(spots[here].at, 0.42 * clampf(out, 0.0, 1.0))
			near.y = spots[here].to.y
			float_at = near + _across() * (sin(Time.get_ticks_msec() * 0.0021 * _wild) * 0.8 + sin(Time.get_ticks_msec() * 0.0047) * 0.25)
	if is_instance_valid(_float):
		_float.visible = phase != REST
		_float.global_position = float_at + Vector3(0, bob, 0)


func _reel(delta: float) -> void:
	# The fish goes where it likes, in rushes.
	_goal_t -= delta * _wild
	if _goal_t <= 0.0:
		_goal_t = g._rng.randf_range(0.5, 1.4)
		_goal = clampf(fish + g._rng.randf_range(-0.55, 0.55), 0.06, 0.94)
	fish = move_toward(fish, _goal, delta * (0.34 + 0.46 * _wild) * clampf(absf(_goal - fish) * 5.0, 0.25, 1.0))
	# The green rises while he pulls and sinks when he lets go.
	_v += (2.5 if pull else -2.1) * delta
	_v = clampf(_v, -1.15, 1.15)
	green += _v * delta
	var half := wide * 0.5
	if green < half or green > 1.0 - half:
		green = clampf(green, half, 1.0 - half)
		_v *= -0.22
	out += delta * (0.165 if inside() else -0.18)
	if out >= 1.0:
		_land_it()
	elif out <= 0.0:
		g.glass.fish_say("fish_gone")
		Sfx.ui("dry")
		_rest(1.0)


func inside() -> bool:
	return absf(fish - green) < wide * 0.5 + 0.02


func _land_it() -> void:
	left[here][1] = maxi(_left(here) - 1, 0)
	caught += size
	var rest := g.gain("fish_raw", size)
	if rest < size:
		g.hud.toast("+ " + Items.label("fish_raw", size - rest))
	if rest > 0:
		g.leave_pile(g.hero.global_position, Bag.make(4, [["fish_raw", rest]]))
	g.stats["fish"] = int(g.stats.get("fish", 0)) + size
	g.glass.fish_say("fish_%d" % size)
	Sfx.at("splash", float_at, 0.0)
	Sfx.ui("take")
	Quality.buzz(60, 0.8)
	_rest(0.9)
	g.hint("h_raw")

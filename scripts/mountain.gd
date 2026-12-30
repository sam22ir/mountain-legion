class_name Mountain
extends Game
## Chapter two, "The hunt": one night, from the cave over the pass, with a brother who can hardly walk.
## The rules of the dark are here and in night.gd; everything else is the ordinary game.

const CAMP := Vector3(-46.0, 0, 101.0)
const FORD := Vector3(8.0, 0, 58.0)
const FALL := Vector3(34.5, 0, 14.5)
const HUT := Vector3(19.0, 0, -13.5)
const PASS := Vector3(-9.0, 0, -67.0)
const NEAR_END := Vector3(-8.0, 0, -82.6)
const FAR_END := Vector3(-8.0, 0, -100.2)
const GENERATOR := Vector3(-19.4, 0, -66.8)
## Behind the well, out of the way of the first shots.
const SHELTER := Vector3(26.6, 0, -17.0)
const RED := Vector3(-16.4, 0, -113.4)
## How long a trail keeps its smell.
const SMELL := 80.0

var night: Night
var _light := 0.0
var _step_at := Vector3.INF
var _smell_id := 0
var _cut := true
var _water: PackedVector2Array
var _wave := 0
var _wave_t := 0.0
var _siege: Array[Soldier] = []
var _nudge := 0.0
var _chased := false
var _cutting := false
var _hum: AudioStreamPlayer3D
var _t_ward := 0.0


func _init() -> void:
	chapter = 2


func _films() -> Cine:
	return NightScenes.new()


func _besides(_saved: Dictionary) -> void:
	pass


func _fires() -> void:
	_water = data.marks.water
	bridge(true)
	night = Night.make(self)
	add_child(night)
	fx.fire(data.on_ground(Vector3(-8.0, 0, -65.6)) + Vector3(0, 0.15, 0))
	Sfx.place("fire", self, data.on_ground(Vector3(-8.0, 0, -65.6)) + Vector3(0, 0.4, 0), -4.0, 24.0)
	night.lamp(data.on_ground(Vector3(-8.0, 0, -65.6)) + Vector3(0, 0.6, 0), 6.0, 0.0, false, Night.WARM, false)
	for l: Array in [[-11.6, 0.35, 60.4, false], [-31.4, 0.35, 27.2, false], [-15.6, 1.1, -72.0, true], [-10.9, 0.35, -81.4, true], [0.2, 0.35, -66.9, true]]:
		night.lamp(data.on_ground(Vector3(l[0], 0, l[2])) + Vector3(0, l[1], 0), 5.0, 1.5, l[3])
	night.lamp(data.on_ground(Vector3(24.1, 0, -18.3)) + Vector3(0, 0.35, 0), 3.6, 1.2)
	_hum = Sfx.place("engine", self, data.on_ground(GENERATOR) + Vector3(0, 0.6, 0), -9.0, 34.0)
	_spray(data.on_ground(Vector3(26.5, 0, 14.4)) + Vector3(0, 0.3, 0))
	Sfx.place("stream", self, data.on_ground(Vector3(26.5, 0, 14.0)) + Vector3(0, 1.0, 0), 1.0, 44.0)
	for w: Vector2 in [Vector2(26, 34), Vector2(7, 56), Vector2(-33, 62), Vector2(-8, -91)]:
		Sfx.place("stream", self, Vector3(w.x, data.height(w.x, w.y) + 0.5, w.y), -8.0, 24.0)


## What the fall throws up.
func _spray(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 12
	p.lifetime = 2.2
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.2, 0.1, 0.4)
	p.direction = Vector3(0, 0.7, 1)
	p.spread = 35.0
	p.gravity = Vector3(0, -0.1, 0.2)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.4
	p.angle_max = 360.0
	p.anim_offset_max = 1.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(0.42, 0.52, 0.66, 0.0), Color(0.42, 0.52, 0.66, 0.26), Color(0.42, 0.52, 0.66, 0.0)])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.material = Fx.look("smoke")
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = at


# ---------------------------------------------------------------- who is where

func _people(saved: Dictionary) -> void:
	var starts := {1: CAMP, 2: Vector3(9, 0, 60), 3: HUT, 4: Vector3(9, 0, -18), 5: FAR_END}
	var at: Vector3 = saved.get("at", starts.get(step, CAMP))
	_make_hero(saved, at, -0.5)
	if not saved.has("guns"):
		hero.give("rifle", 20)
		hero.bandages += 1
	yanis = _add(Comrade.new(), "yanis", at + Vector3(1.0, 0, 0.9), -0.5)
	yanis.offset = Vector3(0.9, 0, 1.3)
	yanis.frail = true
	yanis.legs = 4.7
	yanis.leader = hero
	yanis.hp = maxf(saved.get("ward", 100.0), 60.0)
	brother_done = true
	var n := data.nearest_free(data.cell(yanis.global_position))
	yanis.global_position = data.on_ground(Vector3(data.origin.x + n.x, 0, data.origin.y + n.y)) + Vector3(0, 0.1, 0)
	if step <= 2:
		_naming = "m"
		_search_line()
		_naming = ""
	elif step == 4:
		_naming = "p"
		_hold_pass()
		_naming = ""
	_after_garrison(saved)


func _safe_spots() -> Array[Vector3]:
	return [CAMP, Vector3(-24, 0, 100), Vector3(12, 0, 66), Vector3(27, 0, 44), Vector3(36, 0, 20), Vector3(-44, 0, 24), HUT, Vector3(9, 0, -18), Vector3(50, 0, -42), Vector3(-37, 0, -36)]


func _lit_man(at: Vector3, points: Array[Vector3], look: float, gun := "rifle", who := "soldier", wait := 3.0) -> Soldier:
	var s := _soldier(at, points, look, gun, who, wait)
	night.give(s)
	return s


## A line of lamps that combs the wood towards the cave, and those who watch the water.
func _search_line() -> void:
	var xs := [-39.0, -28.0, -16.5, -5.0, 7.0]
	for i in xs.size():
		var x: float = xs[i]
		var top := 67.0 + (3.0 if i % 2 else 0.0)
		var s := _lit_man(Vector3(x, 0, top + 2.0 * i), [Vector3(x + 2.0, 0, 92.0 - 1.5 * i), Vector3(x, 0, top)] as Array[Vector3], PI, "smg" if i == 2 else "rifle", "sergeant" if i == 2 else "soldier", 4.0 + i * 0.7)
		s.pace = 0.95
	var keeper := _lit_man(Vector3(-22, 0, 74), [Vector3(-34, 0, 88), Vector3(-14, 0, 81), Vector3(-22, 0, 72)] as Array[Vector3], PI, "smg", "soldier", 2.0)
	_dog(keeper)
	# The ford, with its lantern.
	_soldier(Vector3(-12.6, 0, 58.8), [], PI)
	# Along the water.
	_lit_man(Vector3(17, 0, 52), [Vector3(16, 0, 51), Vector3(29, 0, 42)] as Array[Vector3], 0.0, "rifle", "soldier", 3.0)
	_lit_man(Vector3(35, 0, 30), [Vector3(33.5, 0, 34), Vector3(33.5, 0, 22)] as Array[Vector3], 0.0, "smg", "soldier", 4.0)
	_soldier(Vector3(37.5, 0, 9.0), [], PI)
	# The mule road.
	_soldier(Vector3(-28.4, 0, 27.0), [], PI * 0.9)
	_lit_man(Vector3(-33, 0, 25), [Vector3(-33, 0, 24.5), Vector3(-41.5, 0, 10), Vector3(-42, 0, 1)] as Array[Vector3], 0.0, "rifle", "soldier", 3.0)


func _hold_pass() -> void:
	var up := _soldier(Vector3(-23.0, 4.42, -64.0), [], PI)
	up.fixed = true
	night.search(data.on_ground(Vector3(-23.0, 0, -64.0)) + Vector3(0, 5.95, 2.0),
		[Vector3(-31, 0, -38), Vector3(-32, 0, -46), Vector3(-26, 0, -50), Vector3(-14, 0, -46), Vector3(2, 0, -52), Vector3(14, 0, -54), Vector3(20, 0, -58), Vector3(8, 0, -56), Vector3(-6, 0, -54)] as Array[Vector3], up)
	_soldier(Vector3(-12.6, 0, -60.3), [], PI, "lmg", "gunner")
	var a := _soldier(Vector3(-6.5, 0, -66.6), [], 0.0)
	a.look_yaw_now(PI * 0.35)
	a.settle("sit")
	var b := _soldier(Vector3(-9.6, 0, -66.9), [], 0.0)
	b.look_yaw_now(-PI * 0.35)
	b.settle("sit")
	_soldier(Vector3(-13.5, 0, -70.6), [Vector3(-13.5, 0, -70.6), Vector3(-6.0, 0, -73.6)] as Array[Vector3], 0.0, "smg", "officer", 6.0)
	_lit_man(Vector3(-28, 0, -52), [Vector3(-28.5, 0, -52), Vector3(-30.5, 0, -42), Vector3(-19.5, 0, -33)] as Array[Vector3], 0.0, "rifle", "soldier", 2.5)
	_lit_man(Vector3(5, 0, -67), [Vector3(5.2, 0, -66.5), Vector3(4.4, 0, -77), Vector3(-2, 0, -76)] as Array[Vector3], 0.0, "smg", "soldier", 3.0)
	_lit_man(Vector3(41, 0, -54), [Vector3(42, 0, -53.5), Vector3(46.5, 0, -42), Vector3(39.5, 0, -30.5)] as Array[Vector3], 0.0, "rifle", "soldier", 4.0)
	var keeper := _lit_man(Vector3(-16, 0, -76), [Vector3(-17, 0, -76.6), Vector3(-9, 0, -76.6)] as Array[Vector3], 0.0, "rifle", "soldier", 5.0)
	_dog(keeper)
	_soldier(Vector3(-10.4, 0, -82.0), [], PI)
	_soldier(Vector3(-5.6, 0, -82.0), [], PI * 0.9)


# ---------------------------------------------------------------- the dark

func light_sign() -> int:
	if not hero.alive:
		return 0
	return 2 if _light > 0.7 or hero.exposed > 0.0 else (1 if _light > 0.25 else 0)


func ward() -> Comrade:
	return yanis


## In the dark a man is a shape at ten paces; in a lamp's light he is a man at once.
func reach(base: float, p: Person, by: Soldier) -> float:
	if p == null:
		return base * 0.5
	var lit := night.on(p)
	if p == hero and hero.exposed > 0.0:
		lit = 1.0
	var k := lerpf(0.36, 1.0, lit)
	if by.mood == Soldier.Mood.FIGHT:
		# Eyes that know where to look.
		k = maxf(k, 0.58)
	if by.fixed and by.kind == "" and night.power and by.global_position.y > data.ground(by.global_position.x, by.global_position.z) + 3.0:
		# The man at the big lamp sees what it shows, however far, and little else.
		return 70.0 if night.in_beam(p.chest()) else base * k * 0.6
	return base * k


func wet(at: Vector3) -> bool:
	var p := Vector2(at.x, at.z)
	for w in _water:
		if absf(w.x - p.x) < 1.7 and absf(w.y - p.y) < 1.7 and w.distance_squared_to(p) < 2.6:
			return true
	return false


func _wooden(at: Vector3) -> bool:
	return data.deck.size() > 0 and absf(at.x - data.deck[0]) < 1.2 and at.z < data.deck[1] and at.z > data.deck[2]


## The stream is louder than a careful man.
func step_noise(p: Person, loud: float) -> float:
	var n := super(p, loud)
	for w: Vector2 in [Vector2(26.5, 13.5), Vector2(26, 34), Vector2(16, 45), Vector2(7, 56), Vector2(-9, 64), Vector2(-33, 62)]:
		if w.distance_to(Vector2(p.global_position.x, p.global_position.z)) < 9.0:
			return n * 0.5
	return n


## Every step leaves something for the dogs, except in the water.
func _leave_trail() -> void:
	var at := hero.global_position
	if at.distance_to(_step_at) < 1.1:
		return
	_step_at = at
	if wet(at) or _wooden(at):
		_cut = true
	else:
		_smell_id += 1
		scent.append({"id": _smell_id, "at": at, "t": stats.time, "cut": _cut})
		_cut = false
	while scent.size() and stats.time - scent[0].t > SMELL:
		scent.pop_front()


func on_trail(d: Dog) -> void:
	if d.global_position.distance_to(hero.global_position) < 48.0:
		hint("h_scent")
		hud.toast(Tr.t("dog_on"))


func _physics_process(delta: float) -> void:
	super(delta)
	if hero == null or over or filming:
		return
	_light = lerpf(_light, night.on(hero), 1.0 - exp(-9.0 * delta))
	_leave_trail()
	_t_ward -= delta
	if _t_ward <= 0.0:
		_t_ward = 0.3
		_guard_ward()


## They shoot at him only once there is a fight and he can be seen.
func _guard_ward() -> void:
	if yanis.bleed >= 0.0:
		return
	var hot := _heat > 0.25
	yanis.cower = hot
	if yanis.fighting != hot:
		yanis.join(hot)
	if not hot and yanis.hp < 60.0:
		yanis.hp = minf(yanis.hp + 1.0, 60.0)


func on_down(_c: Comrade) -> void:
	hud.toast(Tr.t("ward_down"))
	Sfx.ui("spotted")
	hint("h_ward")


func on_bled(c: Comrade) -> void:
	c.figure.die("death_a")
	_lost("dead_yanis")


# ---------------------------------------------------------------- the story

func _begin(n: int, fresh := false) -> void:
	step = n
	match n:
		0:
			goal("g2_stream", FORD)
			await film.camp()
			_begin(1)
		1:
			goal("g2_stream", FORD)
			_save()
			hint("h_night")
			await _wait(11.0)
			hint("h_stone")
		2:
			goal("g2_hut", FALL if hero.global_position.x > -20.0 else HUT)
			_save()
		3:
			if not fresh:
				yanis.hold_at = data.on_ground(SHELTER)
				await film.hut()
			yanis.hold_at = data.on_ground(SHELTER)
			yanis.look_at_yaw = PI
			goal("g2_hold", Vector3.INF)
			_wave = 0
			_wave_t = 7.0
			_save()
			hint("h_hold")
		4:
			yanis.hold_at = Vector3.INF
			if not fresh:
				await film.captain()
			goal("g2_bridge", NEAR_END)
			_save()
			await _wait(1.0)
			hint("h_ways")
		5:
			goal("g2_cut", FAR_END)
			# He goes on over by himself.
			yanis.hold_at = data.on_ground(Vector3(-6.2, 0, -103.6))
			yanis.look_at_yaw = PI


func _story(delta: float) -> void:
	var h := hero.global_position
	var y := yanis.global_position
	match step:
		1:
			if h.z < 62.5 and (h.distance_to(data.on_ground(FORD)) < 11.0 or h.z < 56.0) or (h.x < -20.0 and h.z < 58.0):
				_begin(2)
		2:
			if goal_at.distance_to(data.on_ground(FALL)) < 1.0 and (h.z < 19.0 or h.x < -20.0):
				goal("g2_hut", HUT)
			if Vector2(h.x - HUT.x, h.z - HUT.z).length() < 9.0 and y.distance_to(h) < 15.0 and yanis.bleed < 0.0 and _heat < 0.15:
				_begin(3)
		3:
			_hold(delta)
		4:
			if not _hints.has("h_beam") and h.z < -26.0:
				hint("h_beam")
			if not _hints.has("h_power") and h.distance_to(data.on_ground(GENERATOR)) < 22.0 and night.power:
				hint("h_power")
			if not _chased and h.z < -80.0 and absf(h.x + 8.0) < 6.0:
				_chased = true
				_chase()
			if h.distance_to(data.on_ground(NEAR_END)) < 4.0 and goal_at.z > -90.0:
				goal("g2_cut", FAR_END)
			if h.z < -99.2:
				_begin(5)
		5:
			pass


## Three waves come for the hut, each from another side.
func _hold(delta: float) -> void:
	var left := 0
	for s in _siege:
		if is_instance_valid(s) and s.alive:
			left += 1
	_nudge -= delta
	if _nudge <= 0.0:
		_nudge = 7.0
		for s in _siege:
			# Nobody loses his way to the hut.
			if is_instance_valid(s) and s.alive and s.mood != Soldier.Mood.FIGHT:
				s.alert(hero.global_position, hero)
	_wave_t -= delta
	if _wave < 3 and (_wave_t <= 0.0 or (_wave > 0 and left == 0 and _wave_t > 5.0)):
		if _wave_t > 5.0:
			_wave_t = 5.0
			return
		_come(_wave)
		_wave += 1
		_wave_t = 40.0
	elif _wave == 3 and left == 0 and _siege.size() and yanis.bleed < 0.0 and _heat < 0.5 and not talking:
		step = -1
		_after_siege()


func _come(n: int) -> void:
	var from: Vector3 = [Vector3(38, 0, 8), Vector3(-24, 0, -10), Vector3(-12, 0, -30)][n]
	var men: Array = [["soldier", "soldier", "soldier"], ["soldier", "grenadier", "soldier", "soldier"], ["officer", "soldier", "soldier", "soldier", "dog"]][n]
	hud.toast(Tr.t(["came_s", "came_w", "came_n"][n]))
	Sfx.at("shout", data.on_ground(from) + Vector3.UP, 2.0)
	var lead: Soldier = null
	for i in men.size():
		if i > 0:
			await _wait(0.05)
			if over or not is_inside_tree():
				return
		var c := data.nearest_free(data.cell(from + Vector3((i % 2) * 2.2 - 1.0, 0, (i / 2) * 2.2)))
		var at := Vector3(data.origin.x + c.x, 0, data.origin.y + c.y)
		var s: Soldier
		if men[i] == "dog":
			s = _dog(lead)
			s.global_position = data.on_ground(at) + Vector3(0, 0.1, 0)
		else:
			s = _lit_man(at, [HUT] as Array[Vector3], PI, "smg" if i == 0 else "rifle", men[i])
			lead = s
		s.squad = "siege"
		_siege.append(s)
		s.alert(hero.global_position, hero)


func _after_siege() -> void:
	await _wait(2.2)
	if over:
		return
	hero.bandages += 1
	hero.hp = hero.max_hp
	yanis.hp = 100.0
	_worth("hut", 2)
	_begin(4)


## Behind the curtain of the captain's scene: those of the forest go, those of the pass take their places.
func change_guard() -> void:
	for p in people.duplicate():
		if p is Soldier:
			people.erase(p)
			p.queue_free()
	_naming = "p"
	_hold_pass()
	_naming = ""


func _chase() -> void:
	await _wait(3.0)
	hud.toast(Tr.t("came_bridge"))
	for i in 4:
		await _wait(0.05)
		if over or not is_inside_tree():
			return
		var s := _lit_man(Vector3(-20.0 + i * 2.0, 0, -58.0 - (i % 2)), [NEAR_END] as Array[Vector3], 0.0, "smg" if i == 0 else "rifle")
		s.squad = "chase"
		s.alert(hero.global_position, hero)


func _story_action(h: Vector3) -> Dictionary:
	if yanis.bleed >= 0.0 and yanis.alive and h.distance_to(yanis.global_position) < 2.1:
		return {"key": "do_raise", "do": _raise}
	if step == 4 and night.power and Vector2(h.x - GENERATOR.x, h.z - GENERATOR.z).length() < 2.6:
		return {"key": "do_power", "do": _cut_power}
	if step == 5 and not _cutting and Vector2(h.x - FAR_END.x, h.z - FAR_END.z).length() < 2.6 and h.z < -98.9 and yanis.global_position.z < -98.6:
		return {"key": "do_cut", "do": _cut_ropes}
	return {}


func _raise() -> void:
	hero.busy = 2.3
	hero.low = true
	hero.figure.play_full("kneel_work", 0.9)
	Sfx.at("bandage", hero.global_position, -3.0)
	yanis.bleed = maxf(yanis.bleed, 3.0)
	await _wait(2.2)
	if not hero.alive or over:
		return
	hero.figure.stop_actions()
	yanis.help_up()
	hud.toast(Tr.t("ward_up"))


func _cut_power() -> void:
	hero.busy = 1.3
	hero.figure.play_full("interact", 0.9)
	await _wait(0.8)
	if not hero.alive:
		return
	Sfx.at("lock", hero.global_position, 0.0)
	night.cut_power()
	_hum.stop()
	_worth("power", 1)
	hud.toast(Tr.t("power_off"))
	# Somebody will come and look.
	noise(data.on_ground(GENERATOR), 17.0, hero, false)


func _cut_ropes() -> void:
	_cutting = true
	hero.busy = 2.8
	hero.low = true
	hero._yaw = PI
	hero.figure.rotation.y = PI
	hero.figure.velocity = Vector2.ZERO
	# He does not move from the ropes, but he can be hit there.
	hero.set_physics_process(false)
	create_tween().tween_property(hero, "global_position", data.on_ground(Vector3(-8.2, 0, -99.7)) + Vector3(0, 0.03, 0), 0.3)
	hero.figure.play_full("kneel_work", 0.8)
	for i in 4:
		Sfx.at("rope", hero.global_position, -4.0)
		await _wait(0.62)
		if not hero.alive or over:
			_cutting = false
			return
	hero.figure.stop_actions()
	hero.set_physics_process(true)
	hero.busy = 0.0
	step = -1
	_drop_bridge()
	_ending()


## The planks as they hang now, or as they hung before.
func bridge(there: bool) -> void:
	data.hang(there)
	var ropes := stage.get_node("Valley/Ropes")
	for c: CollisionShape3D in ropes.get_node("Deck").get_children():
		c.disabled = not there
	if there:
		(ropes.get_node("Near") as Node3D).rotation = Vector3.ZERO
		(ropes.get_node("Far") as Node3D).rotation = Vector3(0, PI, 0)


func _drop_bridge() -> void:
	var ropes := stage.get_node("Valley/Ropes")
	Sfx.at("rope_snap", data.on_ground(FAR_END) + Vector3.UP, 4.0)
	var tw := create_tween().set_parallel()
	# Cut on this side: this end falls first and swings across, the other follows.
	tw.tween_property(ropes.get_node("Far"), "rotation:x", -1.45, 1.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(ropes.get_node("Near"), "rotation:x", -1.42, 1.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	for p in people.duplicate():
		if p is Soldier and p.alive and _wooden(p.global_position):
			p.take_hit(999.0, p.global_position + Vector3(0, 0, 1), hero)
	bridge(false)
	shake(0.35)


func _ending() -> void:
	for p in people:
		if p is Soldier:
			p.set_physics_process(false)
	over = true
	await _wait(1.3)
	await film.dawn()
	_worth("chapter2", 3)
	stats["shots"] = hero.shots + int(stats.get("shots", 0))
	finished.emit(true, stats)


func _supply_list() -> void:
	_supplies = [
		{"id": "n1", "at": Vector3(-47.6, 0, 99.8), "bandage": 1, "rounds": 5}, {"id": "n2", "at": Vector3(-11.6, 0, 57.0), "rounds": 10}, {"id": "l4", "at": Vector3(-14.0, 0, 60.6), "letter": "letter_4"},
		{"id": "n3", "at": Vector3(38.2, 0, -2.8), "grenade": 1, "bandage": 1}, {"id": "l5", "at": Vector3(-30.2, 0, 25.4), "letter": "letter_5"},
		{"id": "n4", "at": Vector3(19.2, 0, -15.4), "rounds": 15, "grenade": 2}, {"id": "n5", "at": Vector3(28.4, 0, -12.6), "bandage": 2},
		{"id": "n6", "at": Vector3(-2.0, 0, -65.0), "rounds": 15, "grenade": 1}, {"id": "l6", "at": Vector3(-14.0, 0, -72.6), "letter": "letter_6"},
	]
	var hid := [Vector3(-66, 0, 78), Vector3(42, 0, 62), Vector3(60, 0, 8), Vector3(-58, 0, -6), Vector3(-8, 0, 32), Vector3(56, 0, -60), Vector3(-44, 0, -62)]
	for i in hid.size():
		var id := "n_c%d" % i
		if not Gear.claimed.has(id):
			var c := data.nearest_free(data.cell(hid[i]))
			_supplies.append({"id": id, "at": Vector3(data.origin.x + c.x, 0, data.origin.y + c.y), "gear": 1, "rounds": 5})


func _warm_more(at: Vector3) -> Array[Node3D]:
	return night.sample(at)


func _save_more(d: Dictionary) -> void:
	d["ward"] = yanis.hp

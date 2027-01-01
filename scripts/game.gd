class_name Game
extends Node3D
## The rules everyone plays by, and the story of the first chapter. The second is mountain.gd, which builds on this.

signal finished(won: bool, stats: Dictionary)

## Damage to the hero, how fast they notice, how badly they shoot, how many at once, seconds between grenades.
const DIFFICULTY := [
	{"hurt": 0.55, "eyes": 0.65, "miss": 3.4, "guns": 1, "bombs": 16.0},
	{"hurt": 1.0, "eyes": 1.0, "miss": 2.2, "guns": 2, "bombs": 9.0},
	{"hurt": 1.35, "eyes": 1.3, "miss": 1.6, "guns": 3, "bombs": 6.0},
]
const RIDGE := Vector3(-42.5, 0, 26.5)
const WAIT_SPOT := Vector3(-14.5, 0, 16.4)
const RADIO := Vector3(45.0, 0, -68.5)
const CELL := Vector3(20.0, 0, -82.0)
## How far away the click of a thrown stone is noticed.
const STONE_HEARD := 13.0
const CAVE := Vector3(-74.0, 0, -95.0)
## Where the story is kept.
const SAVE := "user://save.dat"

var data: WorldData
var stage: Stage
var people: Array[Person] = []
var bodies: Array[Dictionary] = []
var hero: Hero
var lakhdar: Comrade
var meziane: Comrade
var yanis: Comrade
var bullets: Bullets
var fx: Fx
var hud: Hud
var camera: Camera3D
## The view over the shoulder, a test.
var behind: Behind
var talking := false
## A film scene has the picture (scenes.gd); everything else waits.
var filming := false
var film: Cine
var chapter := 1
## Why it was lost, when it was not the hero who fell: a key of tr.gd.
var why := ""
## Where the hero has walked, for the dogs: {id, at, t, cut}. Empty by day: there they go by the nose alone.
var scent: Array[Dictionary] = []
var step := 0
var radio_done := false
var brother_done := false
var stats := {"time": 0.0, "kills": 0, "seen": 0, "letters": []}
var taken := []
var over := false
var goal_at := Vector3.INF
var action := {}
## Soldiers of the outpost who are dead stay dead, also after a reload.
var fallen := []
## Grenades on their way: {at, left, reach}.
var nades: Array[Dictionary] = []
## The officer has called the others.
var whistled := false
## The comrade who came along, and Yanis once he is free, take orders.
var companion: Comrade = null
## What is on his map.
var chart: Chart
var side: Side
## The freed farmer has told where the caches are.
var known := false
var bleeding := false
var _bomb_at := -99.0
## Where they look for him: {at, r, left, hot}. Empty: nobody does. hot: somebody has his eyes on him.
var hunt := {}
## The body he pulls along, one of bodies; and the one he could.
var hauling := {}
var body_at_hand := {}
## A captured man has pointed out the others: seconds for which the map shows them.
var told_t := 0.0
var _ask_t := 0.0
var _naming := ""
var _named := 0

var _shake := 0.0
## The eye is pushed back by his own shot and swings to where it was.
var _push := Vector3.ZERO
var _push_v := Vector3.ZERO
## How far it runs ahead of him.
var _ahead := Vector3.ZERO
var _look := Vector3.ZERO
var _look_to := Vector3.ZERO
var _dist_to := 17.0
var _aim_hold := 0.0
## 0 to 1: how far the eye has gone out through the glass of the rifle.
var _scope := 0.0
var _aim_at := Vector3.ZERO
var _dist := 17.0
var _cam_at := Vector3.ZERO
var _supplies: Array[Dictionary] = []
var _sleep_t := 0.0
var _patrol: Array[Soldier] = []
var _guards: Array[Soldier] = []
var _base_fight := 0.0
var _waves := 0
var _charge_t := -1.0
var _talk_skip := false
var _hints := {}
var _space: PhysicsDirectSpaceState3D
var _heat := 0.0
var _cell_door: Node3D
var _radio_noise: AudioStreamPlayer3D


func start(s: Stage, h: Hud, saved: Dictionary) -> void:
	stage = s
	data = s.data
	hud = h
	hud.game = self
	_space = get_world_3d().direct_space_state
	bullets = Bullets.new()
	bullets.game = self
	add_child(bullets)
	fx = Fx.new()
	fx.game = self
	add_child(fx)
	_fires()
	camera = Camera3D.new()
	camera.fov = 34.0
	camera.near = 1.0
	camera.far = 140.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.current = true
	film = _films()
	film.game = self
	add_child(film)
	behind = Behind.new()
	behind.g = self
	add_child(behind)
	step = saved.get("step", 0)
	stats = saved.get("stats", stats).duplicate(true)
	taken = saved.get("taken", []).duplicate()
	fallen = saved.get("fallen", []).duplicate()
	_waves = saved.get("waves", 0)
	radio_done = saved.get("radio", false)
	brother_done = saved.get("brother", false)
	_people(saved)
	_besides(saved)
	chart = Chart.new()
	chart.setup(self, saved.get("chart", {}))
	_supply()
	_cam_at = hero.global_position
	stage.wake(self)
	_begin(step, true)


func _films() -> Cine:
	return Scenes.new()


## What there is to do besides the story.
func _besides(saved: Dictionary) -> void:
	side = Side.new()
	side.name = "Side"
	add_child(side)
	side.setup(self, saved.get("side", {}))
	known = side.all.prisoner.state == Side.DONE


## What burns and hums.
func _fires() -> void:
	for b: Vector3 in [Vector3(-24, 0.3, 92), Vector3(-9, 0.3, 86), Vector3(-31, 0.3, 78), Vector3(-14, 0.3, 104)]:
		fx.smoulder(data.on_ground(b) + Vector3(0, b.y, 0))
	fx.fire(data.on_ground(Vector3(-24.6, 0, 91.2)) + Vector3(0, 0.2, 0))
	fx.fire(data.on_ground(Vector3(-8.0, 0, 86.5)) + Vector3(0, 0.2, 0))
	fx.fire(data.on_ground(Vector3(-44, 0, 24)) + Vector3(0, 0.15, 0))
	fx.fire(data.on_ground(Vector3(27, 0, -70.5)) + Vector3(0, 0.15, 0))
	for f: Vector3 in [Vector3(-24.6, 0, 91.2), Vector3(-8.0, 0, 86.5), Vector3(-44, 0, 24), Vector3(27, 0, -70.5)]:
		Sfx.place("fire", self, data.on_ground(f) + Vector3(0, 0.4, 0), -4.0, 26.0)
	Sfx.place("engine", self, data.on_ground(Vector3(44, 0, -72.6)) + Vector3(0, 0.6, 0), -9.0, 40.0)


# ---------------------------------------------------------------- who is where

func _add(p: Person, who: String, at: Vector3, yaw := 0.0) -> Person:
	add_child(p)
	p.setup(self, who, at, yaw)
	p.died.connect(_on_died)
	return p


func _soldier(at: Vector3, points: Array[Vector3], look: float, gun := "rifle", who := "soldier", wait := 3.0) -> Soldier:
	var s: Soldier = _add(Soldier.new(), who, at, look)
	s.arm(gun, -1, 60)
	if _naming != "":
		s.id = "%s%d" % [_naming, _named]
		_named += 1
	var pts: Array[Vector3] = []
	for p in points:
		pts.append(data.on_ground(p))
	if pts.is_empty():
		pts.append(data.on_ground(at))
	s.post(pts, look, wait)
	if who in ["grenadier", "gunner", "officer"]:
		s.be(who)
	if who == "sergeant":
		s.hp = 160.0
		s.max_hp = 160.0
	return s


func _make_hero(saved: Dictionary, at: Vector3, yaw: float) -> void:
	hero = Hero.new()
	_add(hero, "mourad", at, yaw)
	hero.name = "Hero"
	hero.figure.hold.influence = 1.0
	# What the pouch holds when a try begins.
	hero.grenades = int(Gear.of("pouch", [0, 1, 2]))
	hero.bandages = 1 + int(Gear.of("pouch", [0, 1, 1]))
	if saved.has("guns"):
		hero.guns = saved.guns.duplicate(true)
		hero.grenades = maxi(saved.grenades, hero.grenades)
		hero.bandages = maxi(saved.bandages, hero.bandages)
		hero.hp = maxf(saved.hp, 60.0)
		if hero.guns.size():
			hero.equip(saved.gun)


## The dead stay dead, and nobody wakes up in the middle of the enemy.
func _after_garrison(saved: Dictionary) -> void:
	for p in people.duplicate():
		if p is Soldier and fallen.has(p.id):
			people.erase(p)
			p.queue_free()
	if saved.has("at"):
		_wake_safe()


func _people(saved: Dictionary) -> void:
	var starts := [Vector3(-27.5, 0, 97.5), Vector3(-15, 0, 80), Vector3(-34, 0, 27), Vector3(-30, 0, 21), Vector3(-14, 0, 17), Vector3(-6, 0, 6), Vector3(16, 0, -78), Vector3(8, 0, -72)]
	var at: Vector3 = saved.get("at", starts[clampi(step, 0, starts.size() - 1)])
	_make_hero(saved, at, -0.6 if step == 0 else 0.3)
	lakhdar = _add(Comrade.new(), "lakhdar", Vector3(-21.0, 0, 85.2) if step < 1 else RIDGE + Vector3(-1.6, 0, -0.6), 2.6)
	lakhdar.arm("rifle", -1, 60)
	lakhdar.hold_at = lakhdar.global_position
	lakhdar.look_at_yaw = Person.yaw_of(hero.global_position - lakhdar.global_position)
	meziane = _add(Comrade.new(), "meziane", RIDGE + Vector3(1.6, 0, -2.4), PI)
	meziane.arm("rifle", -1, 60)
	meziane.hold_at = meziane.global_position
	meziane.look_at_yaw = PI * 0.9
	if step >= 5:
		if saved.get("along", false):
			companion = meziane
			meziane.quiet = true
		_send_to_forest(true)
		if companion:
			_join_hero(meziane)
			meziane.global_position = data.on_ground(hero.global_position + Vector3(1.2, 0, 0.8)) + Vector3(0, 0.1, 0)
	if step < 2:
		_guards = [
			_soldier(Vector3(5, 0, 58.5), [Vector3(4.5, 0, 58.3), Vector3(12.5, 0, 57.8)], PI, "rifle", "soldier", 4.5),
			_soldier(Vector3(9.5, 0, 38.0), [], PI * 0.95),
		]
	if step < 7:
		_naming = "post"
		_garrison()
		_naming = ""
		_after_garrison(saved)
	yanis = _add(Comrade.new(), "yanis", CELL + Vector3(0.1, 0, 0.1), 0.0)
	yanis.offset = Vector3(1.1, 0, 1.5)
	yanis.face_move = true
	if brother_done:
		yanis.leader = hero
		yanis.global_position = hero.global_position + Vector3(1, 0.1, 1)
	else:
		yanis.figure.stay("sit")
		yanis.hold_at = yanis.global_position
	_cell_door = (load("res://art/places/cell_door.glb") as PackedScene).instantiate()
	add_child(_cell_door)
	var steel: Material = load("res://world/mat/steel.tres")
	for m: MeshInstance3D in _cell_door.find_children("*", "MeshInstance3D", true, false):
		m.material_override = steel
	var b := Basis(Vector3.UP, deg_to_rad(-30.0))
	_cell_door.transform = Transform3D(b * Basis(Vector3.UP, -1.9 if brother_done else 0.0), data.on_ground(CELL) + b * Vector3(-0.58, 0, 1.5))
	if radio_done:
		_fell_mast(true)
	else:
		_radio_noise = Sfx.place("radio", self, data.on_ground(Vector3(42.0, 0, -69.4)) + Vector3(0, 0.6, 0), -6.0, 22.0)


## Never wakes up in the middle of the enemy.
func _wake_safe() -> void:
	var clear := func(at: Vector3) -> float:
		var near := INF
		for p in people:
			if p is Soldier and p.alive:
				near = minf(near, Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length())
		return near
	if clear.call(hero.global_position) > 18.0:
		return
	var best := INF
	var spot := hero.global_position
	for c: Vector3 in _safe_spots():
		var d := c.distance_to(hero.global_position * Vector3(1, 0, 1))
		if d < best and data.is_free(c) and clear.call(c) > 16.0:
			best = d
			spot = data.on_ground(c)
	hero.global_position = spot + Vector3(0, 0.1, 0)


func _safe_spots() -> Array[Vector3]:
	return [Vector3(-2, 0, -69), Vector3(-6, 0, -50), Vector3(16, 0, -30), Vector3(48, 0, -30), Vector3(64, 0, -62), Vector3(18, 0, -100)]


func _garrison() -> void:
	var n := func(x: float, z: float) -> Vector3: return Vector3(x, 0, z)
	_soldier(n.call(27.8, -39.4), [], PI)
	_soldier(n.call(33.6, -39.0), [], PI * 0.85)
	var t := _soldier(Vector3(13.0, 4.42, -43.0), [], PI)
	t.fixed = true
	var t2 := _soldier(Vector3(48.0, 4.42, -81.0), [], PI * 0.75)
	t2.fixed = true
	_soldier(n.call(11.5, -52), [n.call(11.5, -50), n.call(11.5, -84), n.call(27, -85.5), n.call(11.5, -84)] as Array[Vector3], 0.0, "rifle", "soldier", 2.5)
	var keeper := _soldier(n.call(50, -50), [n.call(50.5, -46), n.call(50.5, -76), n.call(37, -80), n.call(50.5, -76)] as Array[Vector3], 0.0, "smg", "soldier", 2.5)
	_dog(keeper)
	_soldier(n.call(36, -46), [n.call(22, -48), n.call(38, -48)] as Array[Vector3], 0.0, "rifle", "grenadier", 3.5)
	# The gun behind the sandbags looks straight at the gate. Do not come that way.
	_soldier(n.call(30.5, -54.4), [], PI, "lmg", "gunner")
	_soldier(n.call(22.3, -79.0), [], PI * 0.9)
	if not radio_done:
		_soldier(n.call(42.4, -65.6), [n.call(42.4, -65.6), n.call(46.8, -71.6)] as Array[Vector3], 0.0, "smg", "soldier", 5.0)
	var a := _soldier(n.call(28.6, -70.2), [], 0.0)
	a.look_yaw_now(PI * 0.5)
	a.settle("sit")
	var b := _soldier(n.call(27.4, -72.2), [], 0.0)
	b.look_yaw_now(PI)
	b.settle("sit")
	_soldier(n.call(37.0, -60.5), [n.call(37.0, -60.5), n.call(31.5, -65.0)] as Array[Vector3], 0.0, "smg", "officer", 7.0)


func _dog(master: Soldier) -> Dog:
	var d: Dog = _add(Dog.new(), "dog", master.global_position + Vector3(1.0, 0, 0.6), 0.0)
	d.master = master
	if _naming != "":
		d.id = "%s%d" % [_naming, _named]
		_named += 1
	return d


## How hard it is: see DIFFICULTY.
func level(what: String) -> float:
	return DIFFICULTY[Quality.hard][what]


## The officer's whistle: every man who hears it comes.
func alarm(by: Soldier) -> void:
	if whistled:
		return
	whistled = true
	Sfx.at("whistle", by.global_position, 5.0)
	hud.toast(Tr.t("whistle"))
	for p in people:
		if p is Soldier and p != by and p.alive and p.global_position.distance_to(by.global_position) < 60.0:
			p.alert(by.last_seen, by.foe)
	if not radio_done:
		_base_fight = maxf(_base_fight, 14.0)


## One grenade at a time, and never without time to run.
func may_bomb(s: Soldier) -> bool:
	if stats.time - _bomb_at < level("bombs") or not plain(s.chest()):
		return false
	_bomb_at = stats.time
	hint("h_nade")
	return true


func _send_to_forest(now := false) -> void:
	var spots := [Vector3(-37.0, 0, -36.0), Vector3(-33.5, 0, -39.0)]
	for i in 2:
		var c: Comrade = [lakhdar, meziane][i]
		if c == companion:
			continue
		c.leader = null
		c.hold_at = data.on_ground(spots[i])
		c.look_at_yaw = -PI * 0.6
		c.join(true)
		if now:
			c.global_position = c.hold_at + Vector3(0, 0.1, 0)


# ---------------------------------------------------------------- the story

func _begin(n: int, fresh := false) -> void:
	step = n
	match n:
		0:
			goal("g_talk", lakhdar.global_position)
			if fresh:
				await film.tala()
				hint("h_move")
		1:
			goal("g_bridge", Vector3(8, 0, 42))
			lakhdar.hold_at = data.on_ground(RIDGE + Vector3(-1.6, 0, -0.6))
			lakhdar.look_at_yaw = PI
			hint("h_aim")
			_save()
			get_tree().create_timer(14.0, false).timeout.connect(func() -> void: hint("h_map"))
		2:
			goal("g_ridge", RIDGE)
			_save()
		3:
			goal("g_wait", WAIT_SPOT)
			for c: Comrade in [lakhdar, meziane]:
				c.join(false)
			lakhdar.hold_at = data.on_ground(Vector3(-22.2, 0, 15.4))
			meziane.hold_at = data.on_ground(Vector3(-26.8, 0, 14.0))
			lakhdar.look_at_yaw = -0.5
			meziane.look_at_yaw = -0.6
			_save()
		4:
			goal("g_ambush", Vector3.INF)
			hint("h_cover")
			for c: Comrade in [lakhdar, meziane]:
				c.join(true)
		5:
			# Meziane waits a moment: he would come along if he were asked.
			_send_to_forest()
			if fresh == false and companion == null:
				meziane.hold_at = data.on_ground(hero.global_position + Vector3(-1.6, 0, 1.2))
				_ask_t = 40.0
				hint("h_come")
			_goals_base()
			_save()
			if fresh == false:
				await _wait(4.0)
				hint("h_gap")
		7:
			_goals_base()
			_save()
			if fresh:
				_hunt()


func _goals_base() -> void:
	if not radio_done:
		goal("g_radio" if _charge_t < 0.0 else "g_run", RADIO)
	elif not brother_done:
		goal("g_brother", CELL + Vector3(0.9, 0, 2.6))
	else:
		step = 7
		goal("g_cave", CAVE)


func goal(key: String, at: Vector3) -> void:
	goal_at = data.on_ground(at) if at != Vector3.INF else Vector3.INF
	hud.set_goal(key)


func _process(delta: float) -> void:
	if hero == null:
		return
	_camera(delta)
	if not filming:
		var open := _open_at()
		RenderingServer.global_shader_parameter_set("hero_at", open[0])
		RenderingServer.global_shader_parameter_set("hole", open[1])


func _physics_process(delta: float) -> void:
	if hero == null or over or filming:
		return
	stats.time += delta
	_watch(delta)
	_search(delta)
	_pull_body()
	_sleep_t -= delta
	if _sleep_t <= 0.0:
		_sleep_t = 0.4
		_sleepers()
	if _ask_t > 0.0:
		_ask_t -= delta
		if companion or _ask_t <= 0.0 or meziane.global_position.distance_to(hero.global_position) > 24.0:
			_ask_t = 0.0
			_send_to_forest()
	_story(delta)
	for n in nades:
		n.left -= delta
	_find_action()
	_pace()
	var fight := false
	for p in people:
		if p is Soldier and p.alive and p.mood == Soldier.Mood.FIGHT:
			fight = true
	_heat = move_toward(_heat, 1.0 if fight else 0.0, delta * (0.8 if fight else 0.12))
	Sfx.tension(_heat)
	Sfx.fear(clampf(1.0 - hero.hp / 42.0, 0.0, 1.0) if hero.alive else 0.0)


func _story(delta: float) -> void:
	var h := hero.global_position
	match step:
		1:
			var left := 0
			for g in _guards:
				if g.alive:
					left += 1
			if not _hints.has("h_hide") and h.distance_to(_guards[0].global_position) < 24.0:
				hint("h_hide")
			elif not _hints.has("h_knife") and h.distance_to(_guards[0].global_position) < 13.0:
				hint("h_knife")
			if (left == 0 and h.z < 46.0) or h.distance_to(data.on_ground(RIDGE)) < 12.0:
				_begin(2)
		3:
			if _patrol.is_empty() and Vector2(h.x - WAIT_SPOT.x, h.z - WAIT_SPOT.z).length() < 5.0:
				_send_patrol()
				goal("g_wait", Vector3.INF)
			for p in _patrol:
				if not p.alive or p.mood == Soldier.Mood.FIGHT or p.mood == Soldier.Mood.SEARCH:
					_begin(4)
					break
		4:
			var left := 0
			for p in _patrol:
				if p.alive:
					left += 1
			if left == 0 and _patrol.size() and not talking:
				step = -1
				_after_ambush()
		5, 7:
			_outpost(delta)
			if step == 7 and Vector2(h.x - CAVE.x, h.z - CAVE.z).length() < 6.0 and yanis.global_position.distance_to(h) < 14.0:
				step = -1
				_ending()


func _send_patrol() -> void:
	var road: Array[Vector3] = [Vector3(25, 0, 4), Vector3(-9, 0, 4.2), Vector3(-15, 0, 0), Vector3(-20, 0, -10), Vector3(-10, 0, -22), Vector3(8, 0, -30), Vector3(26, 0, -35)]
	for i in 6:
		# One at a time: six men in one picture would be felt.
		if i > 0:
			await _wait(0.05)
			if hero == null or not is_inside_tree():
				return
		var side := 1.1 if i % 2 else -1.1
		var pts: Array[Vector3] = []
		for r in road:
			pts.append(r + Vector3((i / 2) * 1.8 if r.x == -9.0 else 0.0, 0, side))
		var s := _soldier(Vector3(33.0 + i * 1.7, 0, 5.2 + side), pts, PI * 0.5, "smg" if i == 3 else "rifle", ["soldier", "soldier", "sergeant", "soldier", "grenadier", "soldier"][i], 0.0)
		s.squad = "patrol"
		s.pace = 1.7
		# They stop to rest where the road bends, right under the ridge.
		s.halt = Vector2(1, 16.0)
		_patrol.append(s)


func _after_ambush() -> void:
	await _wait(1.6)
	var h := hero.global_position
	for c: Comrade in [lakhdar, meziane]:
		c.join(false)
		c.low = false
	lakhdar.hold_at = data.on_ground(h + Vector3(-1.7, 0, 0.8))
	meziane.hold_at = data.on_ground(h + Vector3(-1.2, 0, -1.6))
	if lakhdar.global_position.distance_to(h) > 16.0:
		await _wait(2.4)
	else:
		await _wait(1.4)
	lakhdar.look_at_yaw = Person.yaw_of(h - lakhdar.global_position)
	meziane.look_at_yaw = Person.yaw_of(h - meziane.global_position)
	await film.ambush()
	hero.grenades += 1
	hero.bandages += 1
	hero.hp = hero.max_hp
	_worth("ambush", 1)
	_begin(5)


func _outpost(delta: float) -> void:
	var fight := false
	for p in people:
		if p is Soldier and p.alive and p.mood == Soldier.Mood.FIGHT and data.marks.base.grow(14.0).has_point(Vector2(p.global_position.x, p.global_position.z)):
			fight = true
	if fight and not radio_done and _charge_t < 0.0:
		var before := _base_fight
		_base_fight += delta
		if _waves < 2 and before < 9.0 and _base_fight >= 9.0:
			hud.toast(Tr.t("radio_call"))
			Sfx.ui("spotted")
		if _waves < 2 and _base_fight > 22.0:
			_base_fight = 0.0
			_waves += 1
			hud.toast(Tr.t("came"))
			_reinforce(3)
	if _charge_t >= 0.0:
		var b := int(_charge_t)
		_charge_t -= delta
		hud.countdown = maxf(_charge_t, 0.0)
		if int(_charge_t) != b and _charge_t > 0.0:
			Sfx.at("tick", RADIO + Vector3.UP * data.height(RADIO.x, RADIO.z), 0.0)
		if _charge_t < 0.0:
			hud.countdown = -1.0
			_blow()


func _reinforce(n: int) -> void:
	for i in n:
		if i > 0:
			await _wait(0.05)
			if over or not is_inside_tree():
				return
		var at := Vector3(29.0 + i * 1.5, 0, -31.0 + i)
		var s := _soldier(at, [Vector3(30.5, 0, -50)] as Array[Vector3], PI, "smg" if i == 0 else "rifle", "grenadier" if i == 1 else "soldier")
		s.alert(hero.global_position, hero)


func _blow() -> void:
	radio_done = true
	_worth("radio", 1)
	var at := data.on_ground(RADIO)
	blast(at + Vector3(0, 0.5, 0), 6.0, hero)
	if _radio_noise:
		_radio_noise.stop()
	Sfx.at("mast", at, 3.0)
	film.radio(at)
	noise(at, 90.0, hero, true)
	_goals_base()
	_save()
	if brother_done:
		_hunt()


func _fell_mast(now: bool) -> void:
	var valley := stage.get_node("Valley")
	var mast: MeshInstance3D = valley.get_node_or_null("mast")
	if mast == null:
		return
	if not mast.has_meta("up"):
		mast.set_meta("up", mast.transform)
	var up: Transform3D = mast.get_meta("up")
	var set_fall := func(k: float) -> void:
		mast.transform = Transform3D(Basis(Vector3(0.4, 0, 1).normalized(), -1.48 * k) * up.basis, up.origin)
	if now:
		set_fall.call(1.0)
	else:
		create_tween().tween_method(set_fall, 0.0, 1.0, 1.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)


func _hunt() -> void:
	step = 7
	_goals_base()
	await _wait(5.0)
	if not over:
		_reinforce(4)


func _ending() -> void:
	for p in people:
		if p is Soldier:
			p.set_physics_process(false)
	await film.ending()
	over = true
	_worth("chapter", 2)
	stats["shots"] = hero.shots + int(stats.get("shots", 0))
	finished.emit(true, stats)


func say(lines: Array) -> void:
	talking = true
	hero.stick = Vector2.ZERO
	for l: Array in lines:
		_talk_skip = false
		hud.line(l[0], l[1])
		var c: Person = {"mourad": hero, "lakhdar": lakhdar, "meziane": meziane, "yanis": yanis}.get(l[0])
		if c and c.busy <= 0.0:
			c.figure.play_upper("talk", 1.1)
		var spoken := Sfx.say(l[1])
		var t := spoken + 0.45 if spoken > 0.0 else 1.7 + Tr.t(l[1]).length() * 0.048
		while t > 0.0 and not _talk_skip:
			await get_tree().physics_frame
			t -= get_physics_process_delta_time()
		if c:
			c.figure.stop_actions()
	Sfx.hush()
	hud.line("", "")
	talking = false


func skip_line() -> void:
	_talk_skip = true
	film._next = true


func _wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func hint(key: String) -> void:
	if _hints.has(key):
		return
	_hints[key] = true
	if Tr.TEXT.has(key):
		hud.hint(Tr.t(key))
	else:
		var how := "_touch" if hud.touch else "_pc"
		hud.hint(Tr.t(key + ("_behind" if behind.active() and hud.touch and Tr.TEXT.has(key + "_behind") else how)))


# ---------------------------------------------------------------- things to do

func _supply_list() -> void:
	_supplies = [
		{"id": "s1", "at": Vector3(-22.2, 0, 88), "bandage": 1}, {"id": "s2", "at": Vector3(5.6, 0, 37.6), "rounds": 5, "bandage": 1},
		{"id": "s3", "at": Vector3(-74.2, 0, 38.4), "grenade": 2, "rounds": 5}, {"id": "l1", "at": Vector3(-29.0, 0, 85.6), "letter": "letter_1"},
		{"id": "s4", "at": Vector3(70.5, 0, -7.5), "rounds": 15}, {"id": "s5", "at": Vector3(77.0, 0, 61.0), "bandage": 2, "rounds": 5},
		{"id": "l3", "at": Vector3(-76.0, 0, 31.0), "letter": "letter_3"}, {"id": "s6", "at": Vector3(25.0, 0, -67.8), "rounds": 10, "grenade": 2},
		{"id": "l2", "at": Vector3(33.0, 0, -57.5), "letter": "letter_2"},
	]
	# Things people hid from the soldiers, far from the road.
	var hid := [Vector3(-52, 0, 66), Vector3(40, 0, 72), Vector3(88, 0, 30), Vector3(-86, 0, 2), Vector3(-60, 0, -26), Vector3(-30, 0, -96), Vector3(66, 0, -92), Vector3(88, 0, -34)]
	for i in hid.size():
		var id := "c%d" % i
		if not Gear.claimed.has(id):
			var c := data.nearest_free(data.cell(hid[i]))
			_supplies.append({"id": id, "at": Vector3(data.origin.x + c.x, 0, data.origin.y + c.y), "gear": 1, "rounds": 5})


func _supply() -> void:
	_supply_list()
	for i in range(_supplies.size() - 1, -1, -1):
		var s := _supplies[i]
		if taken.has(s.id):
			_supplies.remove_at(i)
			continue
		s.at = data.on_ground(s.at)
		if s.has("gear"):
			var box := (load("res://art/props/ammo_box.glb") as PackedScene).instantiate() as Node3D
			add_child(box)
			box.position = s.at
			box.rotation.y = i * 0.9
			s["node"] = box
		if s.has("letter"):
			var m := MeshInstance3D.new()
			var q := BoxMesh.new()
			q.size = Vector3(0.30, 0.015, 0.21)
			var mt := StandardMaterial3D.new()
			mt.albedo_color = Color(0.93, 0.88, 0.74)
			q.material = mt
			m.mesh = q
			m.position = s.at + Vector3(0, 0.03, 0)
			m.rotation = Vector3(0.05, i * 1.3, 0.04)
			add_child(m)
			s["node"] = m


func marks_near() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s in _supplies:
		if s.at.distance_to(hero.global_position) < 11.0:
			out.append(s.at + Vector3(0, 0.9, 0))
	return out


func _save_more(_d: Dictionary) -> void:
	pass


func _find_action() -> void:
	action = {}
	if talking or hero.busy > 0.0 or not hero.alive:
		return
	var h := hero.global_position
	for p in people:
		if p is Soldier and not (p is Dog) and p.alive and p.mood != Soldier.Mood.FIGHT and not p._held and not p.seated:
			var to := h - p.global_position
			if absf(to.y) < 1.2 and Vector2(to.x, to.z).length() < 1.95 and p.forward().dot(Vector3(to.x, 0, to.z).normalized()) < 0.45:
				action = {"key": "do_knife", "who": p}
				if hero.gun != "" and (chapter != 1 or step >= 5):
					hint("h_holdup")
				return
	var near := in_reach()
	if near:
		action = {"key": "do_butt", "do": hero.butt.bind(near)}
		return
	if hauling.size():
		return
	for b in bodies:
		if b.has("tied") and not b.has("asked") and b.at.distance_to(h) < 2.2 and not fought():
			action = {"key": "do_ask", "do": _ask.bind(b)}
			return
	if side:
		action = side.action(h)
		if not action.is_empty():
			return
	action = _story_action(h)
	if not action.is_empty():
		return
	for s in _supplies:
		if s.at.distance_to(h) < 1.9:
			action = {"key": "do_read" if s.has("letter") else "do_take", "do": _take.bind(s)}
			return
	for b in bodies:
		if b.gun != "" and b.gun != "rifle" and not hero.guns.has(b.gun) and hero.gun != "" and b.at.distance_to(h) < 1.8:
			action = {"key": "do_swap", "do": _take_gun.bind(b)}
			return


## Somebody is after the hero: no time for anything he would only do in peace.
func pressed() -> bool:
	return _heat > 0.3 or fought()


## Somebody fights him this very moment.
func fought() -> bool:
	for p in people:
		if p.alive and p is Soldier and p.mood == Soldier.Mood.FIGHT and p.foe == hero:
			return true
	return false


## An enemy who fights and stands within reach of a blow, in front of him.
func in_reach() -> Person:
	var best := Hero.BUTT_REACH
	var out: Person = null
	for p in people:
		if p == hero or not _is_foe(p):
			continue
		var to := p.global_position - hero.global_position
		var d := Vector2(to.x, to.z).length()
		if d < best and absf(to.y) < 1.2 and hero.look_dir().dot(Vector3(to.x, 0, to.z).normalized()) > 0.1:
			best = d
			out = p
	return out


func _is_foe(p: Person) -> bool:
	return p.alive and p is Soldier and p.mood == Soldier.Mood.FIGHT and not p.seated


func _story_action(h: Vector3) -> Dictionary:
	if step == 0 and h.distance_to(lakhdar.global_position) < 3.0:
		return {"key": "do_talk", "do": _talk_first}
	if step == 2 and h.distance_to(data.on_ground(RIDGE)) < 5.0:
		return {"key": "do_talk", "do": _talk_ridge}
	if step == 5 and companion == null and not radio_done and is_instance_valid(meziane) and h.distance_to(meziane.global_position) < 2.8:
		return {"key": "do_come", "do": _take_along}
	if (step == 5 or step == 7) and not radio_done and _charge_t < 0.0 and Vector2(h.x - RADIO.x, h.z - RADIO.z).length() < 3.2:
		return {"key": "do_charge", "do": _place_charge}
	if step >= 5 and not brother_done and h.distance_to(data.on_ground(CELL + Vector3(0.95, 0, 2.2))) < 2.4:
		return {"key": "do_free", "do": _free}
	return {}


func _take_along() -> void:
	companion = meziane
	_join_hero(meziane)
	meziane.quiet = true
	hud.toast(Tr.t("comes") % Tr.t("meziane"))
	hint("h_orders")


func _join_hero(c: Comrade) -> void:
	c.leader = hero
	c.hold_at = Vector3.INF
	if c.gun != "":
		c.join(true)


## A dog has found where the hero walked.
func on_trail(_d: Dog) -> void:
	pass


## A frail comrade is down; his time has run out.
func on_down(_c: Comrade) -> void:
	pass


func on_bled(_c: Comrade) -> void:
	pass


## Those who listen to the hero.
func followers() -> Array[Comrade]:
	var out: Array[Comrade] = []
	if companion:
		out.append(companion)
	if brother_done and yanis.leader:
		out.append(yanis)
	return out


func holding() -> bool:
	return followers().any(func(c: Comrade) -> bool: return c.hold_at != Vector3.INF)


func order(what: String) -> void:
	var f := followers()
	if f.is_empty():
		return
	Sfx.ui("tap")
	if what == "go":
		var stay := not holding()
		for c in f:
			call_off(c)
			c.hold_at = data.on_ground(c.global_position) if stay else Vector3.INF
			c.look_at_yaw = hero._yaw
		hud.toast(Tr.t("ord_stay" if stay else "ord_follow"))
	elif what == "hit" and companion and hero._good(hero.mark):
		companion.prey = hero.mark
		hud.toast(Tr.t("ord_hit"))


# ---------------------------------------------------------------- sent somewhere from the map

## In the chapters nobody goes farther than this from the hero.
const LEASH := 50.0


## Whether he can be sent there, and if not, the word for it.
func may_send(c: Comrade, at: Vector3, what: String) -> String:
	if c.bleed >= 0.0:
		return "m_no_hurt"
	if what == "attack" and (c.gun == "" or not c.fighting):
		return "m_no_gun"
	if Vector2(at.x - hero.global_position.x, at.z - hero.global_position.z).length() > LEASH:
		return "m_no_leash"
	return ""


## what: "wait" (there he stays), "watch" (there he stays low and tells whom he sees), "attack" (he shoots at whoever he finds).
func send(c: Comrade, at: Vector3, what: String) -> void:
	call_off(c)
	var k := data.nearest_free(data.cell(at))
	c.hold_at = data.on_ground(Vector3(data.origin.x + k.x, 0, data.origin.y + k.y))
	c.look_at_yaw = Person.yaw_of(at - hero.global_position)
	c.errand = what
	c.told = false
	if what == "attack":
		c.set_meta("was_quiet", c.quiet)
		c.quiet = false
	Sfx.ui("tap")


## Whatever he was told is over.
func call_off(c: Comrade) -> void:
	c.prey = null
	c.errand = ""
	if c.has_meta("was_quiet"):
		c.quiet = c.get_meta("was_quiet")
		c.remove_meta("was_quiet")


func call_back(c: Comrade) -> void:
	call_off(c)
	c.hold_at = Vector3.INF


## Name for the map and the messages.
func called(c: Comrade) -> String:
	return Tr.t(c.who) if Tr.TEXT.has(c.who) else c.who.capitalize()


## Those who stand watch say what they see.
var _posts_t := 0.0
func _posts(delta: float) -> void:
	_posts_t -= delta
	if _posts_t > 0.0:
		return
	_posts_t = 2.0
	for c in followers():
		if c.errand != "" and c.hold_at != Vector3.INF and c.hold_at.distance_to(c.global_position) < 2.0:
			var n := _look_out(c) if c.errand == "watch" else 0
			if not c.told:
				c.told = true
				hud.toast((Tr.t("m_sees") % [called(c), n] if n else Tr.t("m_sees_none") % called(c)) if c.errand == "watch" else Tr.t("m_in_place") % called(c))


func _look_out(c: Comrade) -> int:
	var n := 0
	for p in people:
		if p is Soldier and p.alive and not (p is Dog) and p.global_position.distance_to(c.global_position) < 42.0 and seen(c.global_position + Vector3(0, 1.7, 0), p):
			chart.note(Chart.key_of(p), p.global_position, p.kind)
			n += 1
	return n


func act() -> void:
	if action.is_empty():
		return
	var a := action
	action = {}
	if a.has("who"):
		hero.knife(a.who)
	else:
		(a.do as Callable).call()


func _talk_first() -> void:
	step = -1
	await film.rifle()
	_begin(1)


func _talk_ridge() -> void:
	step = -1
	await film.ridge()
	hero.add_rounds("rifle", 10)
	hero.hp = hero.max_hp
	hud.toast(Tr.t("got_ammo") % 10)
	_begin(3)


func _place_charge() -> void:
	hero.low = true
	hero.busy = 1.7
	hero.figure.play_full("kneel_work", 1.0)
	await _wait(1.6)
	if not hero.alive:
		return
	hero.figure.stop_actions()
	_charge_t = 9.0
	_goals_base()
	Sfx.at("tick", hero.global_position, 0.0)


func _free() -> void:
	hero.busy = 1.4
	hero.figure.play_full("interact", 0.8)
	await _wait(0.8)
	if not hero.alive:
		return
	Sfx.at("lock", hero.global_position, 0.0)
	brother_done = true
	_worth("brother", 1)
	yanis.figure.stay("")
	yanis.global_position = data.on_ground(CELL + Basis(Vector3.UP, deg_to_rad(-30.0)) * Vector3(0, 0, 0.9)) + Vector3(0, 0.1, 0)
	yanis.hold_at = data.on_ground(CELL + Basis(Vector3.UP, deg_to_rad(-30.0)) * Vector3(0, 0, 3.0))
	await film.cell()
	yanis.hold_at = Vector3.INF
	yanis.leader = hero
	_goals_base()
	_save()
	if radio_done:
		_hunt()


## Something that counts towards better gear, once.
func _worth(id: String, n: int) -> void:
	var got := Gear.claim(id, n)
	if got:
		hud.toast(Tr.t("got_gear") % got)


func _take(s: Dictionary) -> void:
	_supplies.erase(s)
	taken.append(s.id)
	Sfx.ui("paper" if s.has("letter") else "take")
	hero.figure.play_upper("interact", 1.6)
	if s.has("letter"):
		stats.letters.append(s.letter)
		_worth(s.letter, 1)
		s.node.queue_free()
		hud.letter(s.letter)
		return
	if s.has("gear"):
		s.node.queue_free()
		_worth(s.id, 1)
	if s.has("rounds"):
		hero.add_rounds("rifle", s.rounds)
		if hero.gun == "":
			taken.erase(s.id)
			_supplies.append(s)
			return
		hud.toast(Tr.t("got_ammo") % s.rounds)
	if s.has("grenade"):
		hero.grenades += s.grenade
		hud.toast(Tr.t("got_grenade") % s.grenade)
	if s.has("bandage"):
		hero.bandages += s.bandage
		hud.toast(Tr.t("got_bandage") % s.bandage)


func _take_gun(b: Dictionary) -> void:
	hero.give(b.gun, 48)
	b.gun = ""
	Sfx.ui("take")


# ---------------------------------------------------------------- what everyone uses

func ray(a: Vector3, b: Vector3, mask: int) -> Dictionary:
	if a.distance_squared_to(b) < 0.0001:
		return {}
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask))


## What the player can see of the valley right now.
func on_screen(p: Person, spare := 0.97) -> bool:
	return in_view(p.chest(), spare)


func in_view(at: Vector3, spare := 0.97) -> bool:
	var c := camera.global_transform.affine_inverse() * at
	if c.z > -1.0:
		return false
	var t := tan(deg_to_rad(camera.fov * 0.5)) * spare
	var wide := clampf(hud.size.x / maxf(hud.size.y, 1.0), 1.3, 2.4)
	return absf(c.y / c.z) < t and absf(c.x / c.z) < t * wide


## Plainly in the picture: well inside its rim and not under a thumb or a button.
func plain(at: Vector3) -> bool:
	return in_view(at, 0.86) and not hud.covered(camera.unproject_position(at))


## How long each enemy has stood where the player can see him.
func _watch(delta: float) -> void:
	for p in people:
		if p is Soldier and p.alive and p.mood == Soldier.Mood.FIGHT:
			_show(p, delta)
	chart.tick(delta)
	_posts(delta)


func _show(p: Person, delta: float) -> void:
	if plain(p.chest()):
		p.set("shown", minf(p.get("shown") + delta, 1.0))
	elif behind.active():
		# Over the shoulder he can turn round in a moment: whoever is behind him shoots too, but only after the red arrow has stood there for two seconds.
		p.set("shown", minf(p.get("shown") + delta * 0.2, 1.0))
	else:
		p.set("shown", maxf(p.get("shown") - delta * 3.0, 0.0))


## Can the player answer this man?
func fair(p: Person) -> bool:
	return p.get("shown") >= 0.4 and (behind.active() or plain(p.chest()))


## How much further he sees than from above.
func wider() -> float:
	return Behind.WIDER if behind and behind.active() else 1.0


# ---------------------------------------------------------------- the search

## Seconds they go on looking after the last sign of him.
const HUNT := 34.0


## A sign of him here. They comb a circle round it: he is not where the last shot came from, if he is clever.
func seek(at: Vector3, room: float) -> void:
	if hunt.is_empty():
		hunt = {"at": at, "r": room, "left": HUNT, "hot": false}
		hint("h_hunt")
		return
	hunt.at = at if at.distance_to(hunt.at) > hunt.r else (hunt.at as Vector3).lerp(at, 0.6)
	hunt.r = maxf(room, hunt.r * 0.75)
	hunt.left = HUNT


func _search(delta: float) -> void:
	told_t = maxf(told_t - delta, 0.0)
	var looking := false
	var eyes := Vector3.INF
	for p in people:
		if p is Soldier and p.alive and not (p is Dog):
			if p.mood == Soldier.Mood.FIGHT and p.foe == hero:
				looking = true
				if p._saw:
					eyes = p.last_seen
			elif p.mood == Soldier.Mood.SEARCH:
				looking = true
	if eyes != Vector3.INF:
		hunt = {"at": eyes, "r": 9.0, "left": HUNT, "hot": true}
		return
	if hunt.is_empty():
		return
	hunt.hot = false
	# It widens while they find nothing, and they lose heart sooner when he is no longer in it.
	hunt.r = minf(hunt.r + delta * 0.45, 26.0)
	var mid: Vector3 = hunt.at
	var out: bool = Vector2(mid.x - hero.global_position.x, mid.z - hero.global_position.z).length() > float(hunt.r) + 1.0
	hunt.left -= delta * ((2.4 if out else 1.0) + (0.0 if looking else 3.0))
	if hunt.left > 0.0:
		return
	hunt = {}
	for p in people:
		if p is Soldier and p.alive and p.mood == Soldier.Mood.SEARCH:
			p.give_up()
	if hero.alive and looking:
		hud.toast(Tr.t("lost_you"))
		Sfx.ui("tap")


# ---------------------------------------------------------------- the dead, and those who gave up

## Takes hold of the body at hand, or lets go of the one he has.
func haul() -> void:
	if hauling.size():
		let_down()
		return
	if body_at_hand.is_empty() or hero.busy > 0.0 or hero.seated or talking:
		return
	hauling = body_at_hand
	hauling.erase("hid")
	hero.reloading = 0.0
	hero._lock(null)
	hero.figure.hold.load = -1.0
	hero.figure.hold.influence = 0.0
	if hero.gun_node:
		hero.gun_node.visible = false
	Sfx.at("cloth", hero.global_position, -5.0)


func let_down() -> void:
	if hauling.is_empty():
		return
	var b := hauling
	hauling = {}
	hero.face_move = true
	hero.figure.hold.influence = 1.0
	if hero.gun_node:
		hero.gun_node.visible = true
	Sfx.at("fall", b.at, -14.0)
	if tucked_away(b.at):
		b["hid"] = true
		hud.toast(Tr.t("body_hid"))


## Nobody walking by would see what lies here.
func tucked_away(at: Vector3) -> bool:
	return data.hidden_at(at)


func _pull_body() -> void:
	body_at_hand = {}
	if hauling.size():
		var who: Variant = hauling.who
		if not is_instance_valid(who) or not hero.alive or hero.seated:
			let_down()
			return
		var o: Vector3 = (who.global_position - hero.global_position) * Vector3(1, 0, 1)
		var l := o.length()
		if l > 1.7:
			var at := data.on_ground(hero.global_position + o / l * 1.7)
			if absf(at.y - hero.global_position.y) > 1.4:
				at.y = hero.global_position.y
			who.global_position = at
			hauling.at = at
		if l > 0.05:
			# Head first, towards him.
			var y := Person.yaw_of(o if who.on_back else -o)
			who.figure.rotation.y = lerp_angle(who.figure.rotation.y, y, 0.12)
		return
	if talking or hero.busy > 0.0 or not hero.alive or hero.seated:
		return
	var best := 1.9
	for b in bodies:
		if b.has("tied") or not is_instance_valid(b.who) or b.who is Dog:
			continue
		var d: float = b.at.distance_to(hero.global_position)
		if d < best:
			best = d
			body_at_hand = b
	if body_at_hand.size() and not body_at_hand.has("hid"):
		hint("h_body")


## A man has thrown his gun away. For the story he is as good as dead.
func on_yield(s: Soldier) -> void:
	Sfx.at("huh", s.global_position, -2.0)
	hud.toast(Tr.t("yields"))
	hint("h_ask")
	stats["spared"] = int(stats.get("spared", 0)) + 1
	chart.strike(s)
	if s.id != "":
		fallen.append(s.id)
	bodies.append({"at": s.global_position, "gun": "", "ammo": "smg" if s.gun == "smg" else "rifle", "rounds": {"rifle": 6, "smg": 20}.get(s.gun, 0), "who": s, "bomb": s.bombs > 0 and s.kind == "grenadier", "tied": true})
	people.erase(s)


func _ask(b: Dictionary) -> void:
	b["asked"] = true
	hero.busy = 1.5
	hero._yaw = Person.yaw_of(b.at - hero.global_position)
	hero.figure.play_upper("talk", 1.0)
	await _wait(1.3)
	if hero.alive and not over:
		Sfx.ui("paper")
		tell()


## What a captured man knows.
func tell() -> void:
	told_t = 90.0
	hud.toast(Tr.t("told_men"))


## The friends of one who fell: some lose heart.
func _shock(at: Vector3) -> void:
	for p in people:
		if p is Soldier and p.alive and p.global_position.distance_to(at) < 26.0:
			p.doubt(0.35)


## At most two men work out a way in the same moment; the rest a blink later.
var _turn_at := -1
var _turns := 0
func path_turn() -> bool:
	var now := Engine.get_physics_frames()
	if now != _turn_at:
		_turn_at = now
		_turns = 0
	_turns += 1
	return _turns <= 2


func seen(from: Vector3, p: Person) -> bool:
	return ray(from, p.chest(), 1).is_empty() or ray(from, p.eye(), 1).is_empty()


func noise(at: Vector3, radius: float, by: Person, loud: bool) -> void:
	if loud and stage.life:
		stage.life.scare(at, minf(radius, 45.0))
	for p in people:
		if p is Soldier and p.alive and p != by and (by == null or by.side != p.side):
			if p.global_position.distance_to(at) < radius:
				p.hear(at if at.distance_to(by.global_position) > 1.0 else by.global_position, loud, by)


func side_line() -> String:
	return side.line() if side else ""


## -1: day. 0: he stands in the dark. 1: something lights him. 2: he is plain to see.
func light_sign() -> int:
	return -1


## The comrade who must live, and what the glass shows of him: [name, seconds left or -1, health].
func ward() -> Comrade:
	return null


func ward_sign() -> Array:
	var c := ward()
	return [c.who, ceili(c.bleed) if c.bleed >= 0.0 else -1, roundi(c.hp)] if c else []


## How far a soldier makes someone out: by day as far as eyes reach.
func reach(base: float, _p: Person, _by: Soldier) -> float:
	return base


## On planks: the bridge of the valley.
func _wooden(at: Vector3) -> bool:
	return absf(at.x - 8.0) < 1.8 and absf(at.z - 47.5) < 5.3


func wet(_at: Vector3) -> bool:
	return false


## What he wears and what he has done to his guns; only the open land has any of it.
func shelter() -> float:
	return 1.0


func stride() -> float:
	return 1.0


func has_blade() -> bool:
	return false


## 0, 1 or 2 steps better than it came from the factory.
func tuned(_gun: String) -> int:
	return 0


func step_noise(p: Person, loud: float) -> float:
	return clampf(loud * 1.55, 0.0, 10.0) * (Gear.of("steps", [1.0, 0.7, 0.45]) if p == hero else 1.0)


func footstep(p: Person, loud: float) -> void:
	var d := p.global_position.distance_to(_cam_at)
	if d < 24.0:
		var wood := _wooden(p.global_position)
		var water := wet(p.global_position)
		Sfx.at("step_wood" if wood else ("splash" if water else "step"), p.global_position, (-20.0 if water else -24.0) + minf(loud * 2.2, 12.0))
		if data.hidden_at(p.global_position):
			Sfx.at("bush", p.global_position, -15.0 if p.low else -9.0)
		if loud > 3.5 and not wood and not water:
			fx.puff("step", p.global_position + Vector3(0, 0.05, 0))
	if p == hero and loud > 1.8:
		noise(p.global_position, step_noise(p, loud), p, false)


func muzzle(p: Person, at: Vector3, dir: Vector3, g: Dictionary) -> void:
	if g.has("hush"):
		# No light, a cough and a click.
		_push_v -= dir * Vector3(1, 0, 1) * 2.0
		fx.puff("smoke", at, dir)
		Sfx.at("silent", at, -4.0)
		noise(p.global_position, g.noise, p, false)
		return
	fx.muzzle(at, dir)
	if p == hero:
		_push_v -= dir * Vector3(1, 0, 1) * {"rifle": 9.0, "scoped": 9.0, "smg": 2.2, "lmg": 2.8}.get(p.gun, 3.0)
	var d := at.distance_to(_cam_at)
	Sfx.at("far" if d > 34.0 and p.gun != "lmg" else ("rifle" if g.bolt else ("mg" if p.gun == "lmg" else ("pistol" if p.gun == "pistol" else "smg"))), at, 2.0 if g.bolt else -2.0)
	noise(p.global_position, g.noise, p, true)
	if p == hero:
		for q in people:
			if q is Soldier and q.alive and q.global_position.distance_to(at) < 30.0 and ray(q.eye(), hero.global_position + Vector3(0, 1.0, 0), 1).is_empty():
				q.flash(hero.global_position, hero)


func shake(k: float) -> void:
	_shake = minf(_shake + k, 0.7)


func blast(at: Vector3, radius: float, by: Person) -> void:
	fx.blast(at)
	Sfx.at("blast", at, 6.0)
	shake(0.6 * clampf(1.3 - at.distance_to(hero.global_position) / 30.0, 0.15, 1.0))
	for p in people.duplicate():
		if not p.alive or not p.is_in_group("shootable"):
			continue
		var d: float = p.global_position.distance_to(at)
		if d < radius and (ray(at + Vector3.UP * 0.4, p.chest(), 1).is_empty() or d < 1.5):
			if by == hero and p.side != hero.side:
				hud.strike.call_deferred(p, p.chest(), false)
			p.take_hit(lerpf(190.0, 30.0, d / radius) * ((0.18 if hero.slip > 0.0 else 0.55) if p == hero else 1.0), at, by)


static func arc(from: Vector3, to: Vector3, k: float) -> Vector3:
	return from.lerp(to, k) + Vector3(0, (2.2 + from.distance_to(to) * 0.12) * 4.0 * k * (1.0 - k) + 0.1, 0)


func grenade(by: Person, from: Vector3, to: Vector3) -> void:
	var g: Node3D = (load("res://art/props/grenade.glb") as PackedScene).instantiate()
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(g)
	var t := 0.75 + from.distance_to(to) * 0.028
	var block := ray(from, from + (to - from) * 0.25 + Vector3(0, 1.4, 0), 1)
	if block:
		to = data.on_ground(block.position)
	var note := {"at": to, "left": t + 1.7, "reach": 5.2, "foe": by.side != hero.side}
	nades.append(note)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		g.global_position = arc(from, to, k)
		g.rotation = Vector3(k * 14.0, 1.0, 0), 0.0, 1.0, t)
	await tw.finished
	Sfx.at("dirt", to, -4.0)
	noise(to, 7.0, by, false)
	var roll := create_tween()
	roll.tween_property(g, "global_position", data.on_ground(to + (to - from).normalized() * Vector3(1, 0, 1) * 0.7) + Vector3(0, 0.08, 0), 0.6).set_ease(Tween.EASE_OUT)
	await _wait(1.1)
	var at := g.global_position
	g.queue_free()
	nades.erase(note)
	blast(at + Vector3(0, 0.3, 0), 5.2, by)
	noise(at, 60.0, by, true)


## A pebble, to make them look the other way.
func pebble(by: Person, from: Vector3, to: Vector3) -> void:
	var n := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.055
	m.height = 0.085
	m.radial_segments = 6
	m.rings = 3
	m.material = load("res://world/mat/stone.tres")
	n.mesh = m
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: n.global_position = arc(from, to, k), 0.0, 1.0, 0.45 + from.distance_to(to) * 0.03)
	await tw.finished
	Sfx.at("pebble", to, 0.0)
	fx.puff("step", to + Vector3(0, 0.05, 0))
	noise(to, STONE_HEARD, by, false)
	await _wait(3.0)
	n.queue_free()


func find_cover(s: Person, from: Vector3) -> Vector3:
	var best := Vector3.INF
	var score := INF
	for c: PackedFloat32Array in _covers(s.global_position):
		var at := Vector3(c[0], c[1], c[2])
		var d := at.distance_to(s.global_position)
		if d > 17.0:
			continue
		var away := at - from
		away.y = 0
		var far := away.length()
		if far < 5.0 or far > 32.0:
			continue
		away /= far
		var turn := Basis(Vector3.UP, -c[5]) * away
		var out := absf(turn.x) * c[3] + absf(turn.z) * c[4]
		var spot := data.on_ground(at + away * (out + 0.75))
		if not data.is_free(spot):
			spot = data.on_ground(at + away * (out + 1.3))
			if not data.is_free(spot):
				continue
		if s.get("foe") == hero and not plain(spot + Vector3.UP):
			# Cover from which he may not shoot is no use to him.
			continue
		var crowd := 0.0
		for p in people:
			if p != s and p is Soldier and p.alive and (p.global_position.distance_to(spot) < 1.6 or p._cover.distance_to(spot) < 1.2):
				crowd = 30.0
		var k := d + absf(far - 13.0) * 0.6 + crowd + randf() * 2.0
		if k < score:
			score = k
			best = spot
	return best


## The low walls worth looking at.
func _covers(_at: Vector3) -> Array:
	return data.cover


## Before a hit counts: who it came from.
func struck(_by: Person) -> void:
	pass


## The hero has been hit. The open land makes him bleed.
func on_hurt(_damage: float, _by: Person) -> void:
	pass


func friend_in_way(s: Person, foe: Person) -> bool:
	for p in people:
		if p == s or not p.alive or p.side != s.side:
			continue
		var c := Geometry3D.get_closest_point_to_segment(p.chest(), s.chest(), foe.chest())
		if c.distance_to(p.chest()) < 0.65 and p.global_position.distance_to(s.global_position) < foe.global_position.distance_to(s.global_position):
			return true
	return false


## However many they are, only a few rounds come at the hero at once: enough to pin him, not to erase him.
var _volleys := {}
func may_fire(s: Soldier, foe: Person) -> bool:
	if foe != hero:
		return true
	# Seen first, and for long enough to be answered; only then may he shoot.
	if not fair(s):
		return false
	return turn_to_fire(s, s.kind == "gunner")


## So many at a time, and no more; pushes: he does not ask.
func turn_to_fire(s: Person, pushes := false) -> bool:
	var now: float = stats.time
	var others := 0
	for k: Variant in _volleys.keys():
		if not is_instance_valid(k) or now - _volleys[k] > 1.1:
			_volleys.erase(k)
		elif k != s:
			others += 1
	if others >= int(level("guns")) and not pushes:
		return false
	_volleys[s] = now
	return true


func pass_word(s: Soldier, at: Vector3, by: Person) -> void:
	for p in people:
		if p is Soldier and p != s and p.alive and p.mood != Soldier.Mood.FIGHT and p.global_position.distance_to(s.global_position) < 20.0:
			p.alert(at, by)
			# He was told; he does not tell the next one. For that they have an officer.
			p._shouted = true


## How much of a soldier's look goes through to the hero: the open land knows a way of hiding in plain sight.
func guise(_s: Soldier, _p: Person, _d: float) -> float:
	return 1.0


## The hero has just done something no friend of theirs would do.
func deed() -> void:
	pass


## The text of the sign over his health, and whether it is good (0), doubtful (1) or bad (2). Empty: none.
func guise_sign() -> Array:
	return []


## Somebody the hero has marked: he stays on the small map.
func marked(_p: Person) -> bool:
	return false


## Where the trees must not be in the way, and how wide.
func _open_at() -> Array:
	if behind.active():
		# From close by only what really stands before the eye.
		return [hero.get_global_transform_interpolated().origin, 0.2]
	if _scope > 0.45 and hero.aiming:
		return [hero.target.global_position if hero.target else _aim_at - Vector3(0, 1.0, 0), 1.5]
	return [hero.get_global_transform_interpolated().origin, 1.0]


## He has the binoculars before his eyes.
func looking_far() -> bool:
	return false


## How far off something is, for what must be drawn: from the hero, or from where he looks.
func far_from_eye(at: Vector3) -> float:
	return at.distance_to(hero.global_position)


func on_spotted(s: Soldier) -> void:
	if s.foe == hero:
		stats.seen += 1
		Sfx.ui("spotted")


func _on_died(p: Person) -> void:
	fx.stain(p.global_position + p.forward() * -0.2)
	Sfx.at("death", p.global_position, -4.0)
	get_tree().create_timer(0.55, false).timeout.connect(func() -> void:
		if is_instance_valid(p):
			Sfx.at("fall", p.global_position, -5.0))
	if p == hero:
		_lost("dead")
		return
	stats.kills += 1
	chart.strike(p)
	if p is Soldier and p.id != "":
		fallen.append(p.id)
	if p is Soldier and p.kind == "officer":
		p.whistle = -1.0
		hud.toast(Tr.t("officer_down"))
		for q in people:
			if q is Soldier and q != p and q.alive and not (q is Dog) and q.global_position.distance_to(p.global_position) < 26.0:
				q.waver(randf_range(1.6, 3.2))
	var b := {"at": p.global_position, "gun": p.gun if p.gun != "lmg" else "", "ammo": "smg" if p.gun == "smg" else "rifle",
		"rounds": 0 if p is Dog else {"rifle": 6, "pistol": 6, "smg": 20, "lmg": 15}.get(p.gun, 0), "who": p, "bomb": p is Soldier and p.bombs > 0 and p.kind == "grenadier"}
	bodies.append(b)
	people.erase(p)
	if p is Soldier and not (p is Dog):
		_shock(p.global_position)


func _lost(key: String) -> void:
	if over:
		return
	over = true
	why = key
	Sfx.tension(0.0)
	Sfx.fear(0.0)
	await _wait(2.2)
	stats["shots"] = hero.shots + int(stats.get("shots", 0))
	finished.emit(false, stats)


func _loot() -> void:
	for b in bodies:
		if b.rounds > 0 and b.at.distance_to(hero.global_position) < 1.7 and hero.gun != "":
			if b.ammo == "smg" and not hero.guns.has("smg"):
				continue
			var kind: String = b.ammo
			if kind == "rifle" or hero.guns.has(kind):
				var many := int(b.rounds * Gear.of("pouch", [1.0, 1.5, 2.0]))
				hero.add_rounds(kind, many)
				hud.toast(Tr.t("got_ammo") % many)
				Sfx.ui("take")
				b.rounds = 0
				if b.bomb:
					b.bomb = false
					hero.grenades += 1
					hud.toast(Tr.t("got_grenade") % 1)


## People far from the hero stand still and cost nothing.
func _sleepers() -> void:
	_loot()
	for p in people:
		if p == hero or p.seated:
			continue
		var d := far_from_eye(p.global_position)
		var awake: bool = d < 46.0 * minf(wider(), 1.35) or (p is Soldier and (p.squad != "" or p.mood == Soldier.Mood.FIGHT or p.mood == Soldier.Mood.SEARCH)) or (p is Stranger and (p.foe != null or p.on_the_way())) or (p is Comrade and p.hold_at != Vector3.INF and p.hold_at.distance_to(p.global_position) > 1.0)
		p.set_physics_process(awake)
		var near := d < 48.0 * wider()
		p.figure.visible = near
		p.figure.tree.active = near
		p.figure.set_process(near)
	for b in bodies:
		if is_instance_valid(b.who):
			b.who.visible = far_from_eye(b.at) < 48.0 * wider()


## Whoever is on the screen moves at full rate; the others only as often as their aim needs.
func _pace() -> void:
	var n := Engine.get_physics_frames()
	for i in people.size():
		if (n + i) % 6 == 0 and people[i] != hero:
			var p := people[i]
			var at := p.global_position + Vector3(0, 1, 0)
			var near := camera.is_position_in_frustum(at) or camera.is_position_in_frustum(at + (_cam_at - at).normalized() * 2.5)
			p.figure.every = 1 if near else 4


## Shows every person, puff, flash and picture once behind the loading screen. The phone prepares
## each of them the first time it is drawn; without this the first shot of a game would stutter.
func warm_up() -> void:
	var at := hero.global_position + Vector3(0, 1.0, 0)
	var shown: Array[Node3D] = []
	var x := -3.0
	for f: String in ["soldier", "sergeant", "meziane", "yanis", "officer", "gunner", "grenadier", "farmer"]:
		var b: Node3D = load("res://art/people/%s.glb" % f).instantiate()
		shown.append(b)
		Figure.dress(b.find_children("*", "MeshInstance3D", true, false)[0])
		(b.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_overlay = Hero.RIM
	for f: String in ["rifle", "pistol", "smg", "lmg", "grenade", "knife"]:
		shown.append((load("res://art/props/%s.glb" % f) as PackedScene).instantiate())
	for n in shown:
		add_child(n)
		n.global_position = at + Vector3(x, 0, 0)
		x += 0.8
	film._dome.visible = true
	fx.show_all(at)
	stage.life.show_all(at)
	shown.append_array(_warm_more(at))
	bullets.show_one(at)
	_camera(1.0)
	for i in 6:
		await get_tree().process_frame
	for n in shown:
		n.queue_free()
	fx.hide_all()
	film._dome.visible = false


## What only this chapter draws. Thrown away with the rest behind the loading screen.
func _warm_more(_at: Vector3) -> Array[Node3D]:
	return []


## Where the eye goes instead, and how far off it stands: [Vector3, metres]. The open land uses it for riding and for rooms.
func _eye() -> Array:
	return []


func _camera(delta: float) -> void:
	if behind.active():
		behind.camera(delta)
		return
	behind.undress()
	var at := hero.get_global_transform_interpolated().origin
	var lead := Vector3.ZERO
	var far := 17.5
	# The eye keeps to the aim for a moment, so a thumb that lifts and lands does not swing it.
	_aim_hold = 0.45 if hero.aiming else maxf(_aim_hold - delta, 0.0)
	if hero.aiming:
		_aim_at = hero.aim_point
	if _aim_hold > 0.0:
		# The eye goes with the gun: half way to the man, or far out when it is still looking for one.
		var d := _aim_at - at
		d.y = 0
		var reach := clampf(d.length(), 3.0, 24.0) if hero.target else 22.0
		lead = d.normalized() * reach * (0.42 + 0.06 * maxf(d.normalized().z, 0.0))
		# Up and down the picture shows less than to the sides: there it backs off further.
		far = lerpf(20.5, 26.5 + 4.5 * absf(d.normalized().z), smoothstep(9.0, 21.0, reach))
	elif _heat > 0.3:
		far = 21.0
	elif hero.speed_flat() > 5.0:
		far = 21.0
	elif hero.speed_flat() > 3.0:
		far = 18.5
	elif step == 3 and _patrol.size():
		# Lying in wait: the eye goes to the road.
		lead = Vector3(1.0, 0, -3.2)
		far = 22.0
	var other := _eye()
	if other.size():
		lead = other[0]
		far = other[1]
	if _heat > 0.3 and other.is_empty():
		# In a fight the eye leans towards those who shoot, and backs off while one of them is out of the picture.
		var sum := Vector3.ZERO
		var n := 0.0
		for p in people:
			if p is Soldier and p.alive and p.mood == Soldier.Mood.FIGHT:
				var o := p.global_position - at
				if o.length() < 28.0:
					# The near ones and the ones it does not show yet count for more.
					var k := (1.0 if p.shown > 0.1 else 2.0) / maxf(o.length(), 6.0)
					sum += o * Vector3(1, 0, 1) * k
					n += k
					if p.shown <= 0.1 and p.foe == hero:
						far = maxf(far, 24.0)
		if n > 0.0:
			var lean := (sum / n).limit_length(20.0) * 0.36
			lead = lead * 0.85 + lean * 0.3 if _aim_hold > 0.0 else lean
	# Where he runs, the eye runs ahead: most of all towards the bottom of the picture, where it shows least.
	var run := hero.velocity * Vector3(1, 0, 1)
	var fast := smoothstep(2.0, 6.0, run.length())
	var go := run * (0.35 + 0.65 * fast) * Vector3(0.75, 0, 1.15 if run.z > 0.0 else 0.75) if hero.alive and not hero.seated and not talking else Vector3.ZERO
	_ahead = _ahead.lerp(go * (0.4 if _aim_hold > 0.0 or _heat > 0.3 else 1.0), 1.0 - exp(-3.2 * delta))
	if other.is_empty():
		lead += _ahead
	# No further than leaves the hero himself in the open part of the glass, clear of the thumbs.
	if other.size() < 3:
		lead /= maxf(Vector2(lead.x / 8.4, lead.z / (6.0 if lead.z < 0.0 else 10.2)).length(), 1.0)
	# Through the glass of the rifle, standing still, the eye leaves him and goes out to where the round would go.
	var still := hero.aiming and hero.gun == "scoped" and hero.speed_flat() < 0.6 and (hero.target != null or not pressed())
	_scope = move_toward(_scope, 1.0 if still else 0.0, delta * (1.6 if still else 3.0))
	if _scope > 0.0:
		var d := (_aim_at - at) * Vector3(1, 0, 1)
		var k := smoothstep(0.0, 1.0, _scope)
		lead = lead.lerp(d.normalized() * (clampf(d.length() * 0.85, 9.0, 27.0) if hero.target else 23.0), k)
		far = lerpf(far, 23.0, k)
	if talking and not filming:
		far = 10.5
	# Smoothed twice: it sets off as gently as it arrives.
	_look_to = _look_to.lerp(lead, 1.0 - exp(-4.5 * delta))
	_look = _look.lerp(_look_to, 1.0 - exp(-5.5 * delta))
	# Out quickly, back in slowly: it must not pump.
	_dist_to = lerpf(_dist_to, far, 1.0 - exp(-(4.0 if far > _dist_to else 1.5) * delta))
	_dist = lerpf(_dist, _dist_to, 1.0 - exp(-4.0 * delta))
	_cam_at = _cam_at.lerp(at, 1.0 - exp(-13.0 * delta))
	_settle_push(delta)
	_shake = maxf(_shake - delta * 1.9, 0.0)
	var t := Time.get_ticks_msec() * 0.001
	var jolt := Vector3(sin(t * 61.0), cos(t * 53.0), sin(t * 47.0)) * _shake * _shake * 0.9
	var el := deg_to_rad(54.0 if filming or not talking else 44.0)
	var focus := _cam_at + _look + _push + Vector3(0, 0.7, -0.9 if filming or not talking else 0.2)
	camera.global_position = focus + Vector3(0, sin(el), cos(el)) * _dist + jolt
	camera.look_at(focus + jolt * 0.4)


## A stiff spring: out with the shot, home in a fifth of a second.
func _settle_push(delta: float) -> void:
	var left := minf(delta, 0.05)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		_push_v += (-_push * 420.0 - _push_v * 30.0) * dt
		_push += _push_v * dt
		left -= dt


## After a film scene: straight to where the player's eye belongs.
func settle_camera() -> void:
	_cam_at = hero.global_position
	_look = Vector3.ZERO
	_look_to = Vector3.ZERO
	_ahead = Vector3.ZERO
	_push = Vector3.ZERO
	_push_v = Vector3.ZERO
	_aim_hold = 0.0
	_dist = 17.5
	_dist_to = 17.5
	_shake = 0.0
	behind.settle()
	_camera(0.0)


func _save() -> void:
	if step == 0 or step < 0:
		return
	if hero.gun != "":
		hero.guns[hero.gun] = {"mag": hero.in_mag, "spare": hero.spare}
	var s := stats.duplicate(true)
	s["shots"] = hero.shots + int(stats.get("shots", 0))
	var d := {"step": step, "guns": hero.guns, "gun": hero.gun, "grenades": hero.grenades, "bandages": hero.bandages, "hp": hero.hp, "stats": s, "taken": taken,
		"radio": radio_done, "brother": brother_done, "fallen": fallen, "waves": _waves, "along": companion != null, "side": side.states() if side else {}, "chapter": chapter, "at": Vector3(hero.global_position.x, 0, hero.global_position.z), "chart": chart.keep()}
	_save_more(d)
	if Keep.write(SAVE, d):
		hud.toast(Tr.t("checkpoint"))

class_name Hero
extends Person
## Mourad. Reads the controls and turns them into a careful or a desperate man.

const WALK := 1.7
const RUN := 4.3
const SPRINT := 6.1
const CROUCH := 1.75
const AIM_WALK := 2.1
## What a blow with the gun takes, and how far his arms reach.
const BUTT := 40.0
const BUTT_REACH := 1.9
## From how close a gun in the back is enough.
const HOLD_UP := 5.5
## How fast he pulls a body.
const HAUL := 1.45
const RIM: ShaderMaterial = preload("res://world/mat/rim.tres")

## Filled by the screen, the keyboard, or a test.
var stick := Vector2.ZERO
var aim_stick := Vector2.ZERO
var trigger := false
var sprint := false
var mouse_point := Vector3.INF

var guns := {}
var grenades := 0
var bandages := 1
var target: Person = null
var aim_point := Vector3.ZERO
var hidden := false
var shots := 0
var _calm := 0.0
var _roll := 0.0
var _roll_dir := Vector3.ZERO
var _dry := 0.0
## True while a thumb is really pointing somewhere; false when the gun only stays up.
var steer := true
## The man the gun follows, and the one it would take if you fired now.
var locked: Person = null
var mark: Person = null
var _unseen := 0.0
## Seconds for which his own shot gives him away, bush or no bush.
var exposed := 0.0
## Bullets pass him while he rolls.
var slip := 0.0
## Crouched behind something he can shoot over by rising.
var over := false
var _rise := 0.0
var _risen := 0.0
var _roll_wait := 0.0
var _stone := 0.0
## Too hungry, thirsty or cold to sprint.
var tired := false
## On his way over a low wall: seconds gone, from where, to where. Below zero: not.
var _vault := -1.0
var _vault_a := Vector3.ZERO
var _vault_b := Vector3.ZERO
var _press := 0.0
## Where the right thumb points while he looks through his binoculars.
var look_stick := Vector2.ZERO
## How long he has held his gun on a man who does not know it.
var _hold_up := 0.0
const VAULT := 0.56


func _ready() -> void:
	add_to_group("shootable")
	side = Side.REBEL
	# A rifle round takes two fifths of him: three hits, not one.
	armour = 0.40 * Gear.of("coat", [1.0, 0.87, 0.75])


func give(kind: String, rounds: int) -> void:
	if guns.has(kind):
		add_rounds(kind, rounds)
		return
	guns[kind] = {"mag": mini(rounds, GUNS[kind].mag), "spare": maxi(rounds - int(GUNS[kind].mag), 0)}
	equip(kind)


func add_rounds(kind: String, n: int) -> void:
	if kind == gun:
		spare += n
	elif guns.has(kind):
		guns[kind].spare += n


func equip(kind: String) -> void:
	if gun != "" and guns.has(gun):
		guns[gun] = {"mag": in_mag, "spare": spare}
	arm(kind, guns[kind].mag, guns[kind].spare)
	Sfx.at("cloth", global_position, -8.0)


func swap() -> void:
	if guns.size() < 2 or busy > 0.0:
		return
	var names := guns.keys()
	equip(names[(names.find(gun) + 1) % names.size()])


func toggle_low() -> void:
	low = not low
	Sfx.at("cloth", global_position, -14.0)


func roll() -> void:
	if busy > 0.0 or stick.length() < 0.2:
		return
	game.let_down()
	# Towards a low wall the same button takes him over it.
	var over_ := over_wall(Vector3(stick.x, 0, stick.y).normalized(), 1.5)
	if over_ != Vector3.INF:
		vault(over_)
		return
	if _roll_wait > 0.0:
		return
	reloading = 0.0
	_roll_wait = 1.5
	figure.hold.load = -1.0
	var pace := 1.75
	busy = figure.play_full("roll", pace) - 0.12
	_roll = busy
	slip = busy
	# Whoever had him in his sights has to find him again.
	for p in game.people:
		if p is Soldier and p.alive and p.foe == self:
			p.cool = maxf(p.cool, busy + randf_range(0.15, 0.6))
	_roll_dir = Vector3(stick.x, 0, stick.y).normalized()
	_yaw = yaw_of(_roll_dir)
	low = false
	Sfx.at("roll", global_position, -4.0)


## Where he would land beyond a low wall right in front of him; INF when there is none, or no room behind it.
func over_wall(dir: Vector3, near := 0.62) -> Vector3:
	var p := global_position
	var low_ := game.ray(p + Vector3(0, 0.45, 0), p + Vector3(0, 0.45, 0) + dir * (near + 0.3), 1)
	if low_.is_empty() or (low_.normal as Vector3).dot(dir) > -0.65 or low_.collider is CharacterBody3D:
		return Vector3.INF
	var high := p + Vector3(0, 1.28, 0)
	for k in 6:
		var far := maxf(p.distance_to(low_.position * Vector3(1, 0, 1) + Vector3(0, p.y, 0)), 0.3) + 0.85 + k * 0.25
		var q := game.data.on_ground(p + dir * far)
		if absf(q.y - p.y) > 0.9 or not game.data.is_free(q) or game.wet(q):
			continue
		# Nothing at the height of his chest, nothing where he comes down, no wire.
		if not game.ray(high, p + dir * far + Vector3(0, 1.28, 0), 1 | 8).is_empty() or not game.ray(p + dir * far + Vector3(0, 1.28, 0), q + Vector3(0, 0.12, 0), 1).is_empty():
			continue
		if not game.ray(p + Vector3(0, 0.7, 0), q + Vector3(0, 0.7, 0), 8).is_empty():
			return Vector3.INF
		return q
	return Vector3.INF


func vault(to: Vector3) -> void:
	if busy > 0.0 or _vault >= 0.0 or seated:
		return
	_vault = 0.0
	_vault_a = global_position
	_vault_b = to
	busy = VAULT
	low = false
	reloading = 0.0
	figure.hold.load = -1.0
	figure.play_full("vault", 0.733 / VAULT)
	Sfx.at("cloth", global_position, -4.0)


func _physics_process(delta: float) -> void:
	if _vault < 0.0 or not alive:
		_vault = -1.0
		super(delta)
		return
	_vault += delta
	var k := clampf(_vault / VAULT, 0.0, 1.0)
	busy = maxf(VAULT - _vault, 0.0)
	cool = maxf(cool - delta, 0.0)
	exposed = maxf(exposed - delta, 0.0)
	aiming = false
	hidden = false
	var d := _vault_b - _vault_a
	_yaw = lerp_angle(_yaw, yaw_of(d), 1.0 - exp(-18.0 * delta))
	velocity = Vector3(d.x, 0, d.z) / VAULT
	global_position = _vault_a.lerp(_vault_b, k) + Vector3(0, 0.03, 0)
	_turn(delta)
	if k >= 1.0:
		_vault = -1.0
		_press = 0.0
		Sfx.at("step", global_position, -6.0)
		game.noise(global_position, 5.0, self, false)


func bandage() -> void:
	if bandages <= 0 or busy > 0.0 or (hp > max_hp - 5.0 and not game.bleeding):
		return
	bandages -= 1
	game.bleeding = false
	busy = 2.4
	figure.play_upper("bandage", 0.667 / 2.4 * 2.0)
	Sfx.at("bandage", global_position, -3.0)
	for i in 6:
		await get_tree().create_timer(0.38, false).timeout
		if not alive:
			return
		hp = minf(hp + Gear.of("medic", [11.0, 14.0, 18.0]), max_hp)


## Without a place it goes to the man the gun would take, or straight ahead.
func throw_grenade(at := Vector3.INF) -> void:
	if grenades <= 0 or busy > 0.0:
		return
	grenades -= 1
	var to := at
	if at == Vector3.INF and game.behind.active():
		to = game.behind.throw_at()
	elif at == Vector3.INF:
		to = aim_point if aiming else (mark.global_position if Quality.aim == "lock" and _good(mark) else global_position + forward() * 11.0)
	var flat := to - global_position
	flat.y = 0
	to = game.data.on_ground(global_position + flat.limit_length(17.0))
	busy = 0.95
	_yaw = yaw_of(flat)
	figure.play_upper("throw", 1.35)
	Sfx.at("throw", global_position, -3.0)
	await get_tree().create_timer(0.42, false).timeout
	if alive:
		game.grenade(self, figure.bone_position("hand_r"), to)


## A pebble makes them look elsewhere. Without a place it goes straight ahead.
func throw_stone(at := Vector3.INF) -> void:
	if busy > 0.0 or _stone > 0.0:
		return
	_stone = 2.5
	if at == Vector3.INF and game.behind.active():
		at = game.behind.throw_at()
	var flat := (at if at != Vector3.INF else global_position + look_dir() * 11.0) - global_position
	flat.y = 0
	var to := game.data.on_ground(global_position + flat.limit_length(16.0))
	busy = 0.7
	_yaw = yaw_of(flat)
	figure.play_upper("throw", 1.6)
	Sfx.at("throw", global_position, -9.0)
	await get_tree().create_timer(0.36, false).timeout
	if alive:
		game.pebble(self, figure.bone_position("hand_r"), to)


## The knife comes into his hand and the gun out of the way. Free what comes back, and show the gun again.
func _draw_blade() -> Node3D:
	var k: Node3D = load("res://art/props/knife.glb").instantiate()
	var hand := BoneAttachment3D.new()
	hand.bone_name = "hand_r"
	figure.skeleton.add_child(hand)
	k.position = Vector3(0, 0.09, 0.02)
	k.rotation = Vector3(PI * 0.5, 0, 0)
	hand.add_child(k)
	if gun_node:
		gun_node.visible = false
	return hand


func knife(v: Person) -> void:
	if busy > 0.0:
		return
	busy = figure.play_full("stab", 1.5)
	game.deed()
	v.set_meta("clean", true)
	_yaw = yaw_of(v.global_position - global_position)
	_roll = 0.0
	var hand := _draw_blade()
	Sfx.at("cloth", global_position, -6.0)
	v.call("grabbed")
	await get_tree().create_timer(0.36, false).timeout
	if is_instance_valid(v) and v.alive:
		Sfx.at("knife", v.global_position, -2.0)
		game.fx.blood(v.chest(), forward())
		v.take_hit(999.0, global_position, self)
	await get_tree().create_timer(0.5, false).timeout
	hand.queue_free()
	if gun_node:
		gun_node.visible = true


## With the butt of the gun, or his fists: no round needed, and it works on a man who is fighting.
func butt(v: Person) -> void:
	if busy > 0.0 or not _good(v):
		return
	reloading = 0.0
	figure.hold.load = -1.0
	low = false
	busy = figure.play_full("stab", 2.1)
	game.deed()
	_yaw = yaw_of(v.global_position - global_position)
	_roll = 0.0
	Sfx.at("cloth", global_position, -3.0)
	var blade := game.has_blade()
	if blade:
		# With a long knife one blow is enough.
		var hand := _draw_blade()
		get_tree().create_timer(busy, false).timeout.connect(func() -> void:
			if is_instance_valid(hand):
				hand.queue_free()
			if gun_node and is_instance_valid(gun_node):
				gun_node.visible = true)
	await get_tree().create_timer(0.26, false).timeout
	if not alive or not _good(v) or v.global_position.distance_to(global_position) > BUTT_REACH + 0.9:
		return
	if blade:
		Sfx.at("knife", v.global_position, 0.0)
		game.fx.blood(v.chest(), forward())
	else:
		Sfx.at("flesh", v.global_position, 1.0)
		Sfx.at("stone", v.global_position, -9.0)
	Quality.buzz(30, 0.7)
	game.shake(0.12)
	v.take_hit(110.0 if blade else BUTT, global_position, self)
	if v.alive:
		v.call("dazed", global_position)
	game.hud.strike(v, v.chest(), false)


func think(delta: float) -> void:
	_calm += delta
	_dry = maxf(_dry - delta, 0.0)
	_stone = maxf(_stone - delta, 0.0)
	if _calm > 9.0 and hp < 40.0:
		hp = minf(hp + delta * 2.0, 40.0)
	exposed = maxf(exposed - delta, 0.0)
	slip = maxf(slip - delta, 0.0)
	_roll_wait = maxf(_roll_wait - delta, 0.0)
	_rise = maxf(_rise - delta, 0.0)
	up = low and _rise > 0.0
	_risen = _risen + delta if up else 0.0
	hidden = concealed()
	if _roll > 0.0:
		_roll -= delta
		want = _roll_dir * 6.6 * clampf(_roll * 3.5, 0.45, 1.0)
		aiming = false
		return
	if game.talking:
		want = Vector3.ZERO
		aiming = false
		return
	var push := minf(stick.length(), 1.0)
	var mouse := mouse_point != Vector3.INF
	if game.hauling.size():
		if aim_stick.length() > 0.22 or mouse or trigger or busy > 0.0:
			game.let_down()
		else:
			# Backwards, bent down, with a man's shoulders in his hands.
			aiming = false
			low = true
			hidden = false
			face_move = false
			var o: Vector3 = game.hauling.at - global_position
			if Vector2(o.x, o.z).length() > 0.05:
				aim_yaw = yaw_of(o)
			want = Vector3(stick.x, 0, stick.y).normalized() * (HAUL if push > 0.12 else 0.0)
			return
	aiming = gun != "" and busy <= 0.0 and (aim_stick.length() > 0.22 or mouse)
	var speed := 0.0
	if push > 0.12:
		if low:
			speed = CROUCH * Gear.of("steps", [1.0, 1.2, 1.4])
		elif aiming:
			speed = lerpf(1.5, 2.7, smoothstep(0.3, 0.95, push))
			if gun == "smg":
				# Light enough to run and shoot with.
				speed = lerpf(1.7, 3.9, smoothstep(0.3, 0.95, push))
			elif gun == "lmg":
				speed = 1.5
		elif sprint and not tired and reloading <= 0.0 and push > 0.6:
			speed = SPRINT * game.stride() * (0.88 if gun == "lmg" else 1.0)
		else:
			# Up to the middle of the ring a quiet walk; from there it grows with the thumb.
			speed = lerpf(WALK, RUN * game.stride(), smoothstep(0.45, 0.95, push))
	if busy > 0.0:
		speed = minf(speed, 1.2)
	want = Vector3(stick.x, 0, stick.y).normalized() * speed if speed > 0.0 else Vector3.ZERO
	# Running straight at a low wall takes him over it. Not while he is hunted: then he runs to a wall to hide behind it,
	# and going over is what the roll button is for.
	_press = _press + delta if push > 0.85 and not low and not aiming and busy <= 0.0 and speed > 3.5 and (Engine.get_physics_frames() % 2 != 0 or over_wall(want.normalized()) != Vector3.INF and not game.pressed()) else 0.0
	if _press > 0.07 and not game.pressed():
		var there := over_wall(want.normalized())
		if there != Vector3.INF:
			vault(there)
			return
	_aim(mouse, delta)
	if trigger and aiming:
		_pull()


## Where he would point the gun by himself: at the nearest man in front of him, or straight ahead.
func guess_dir() -> Vector2:
	if Quality.aim == "lock" and _good(mark):
		var m := mark.global_position - global_position
		return Vector2(m.x, m.z).normalized()
	var f := look_dir()
	var best := 26.0
	for p in game.people:
		if not p.alive or p.side == side or not p.is_in_group("shootable"):
			continue
		var to := p.global_position - global_position
		to.y = 0
		var d := to.length()
		if d < best and game.on_screen(p) and rad_to_deg(forward().angle_to(to)) < 60.0 and game.seen(_tall(), p):
			best = d
			f = to
	return Vector2(f.x, f.z).normalized()


func concealed() -> bool:
	return exposed <= 0.0 and super()


func pace_of(_what: String) -> float:
	return Gear.of("bolt", [1.0, 0.86, 0.74]) * (0.80 if game.tuned(gun) >= 2 else 1.0)


func nerve() -> float:
	return Gear.of("steady", [1.0, 0.78, 0.60]) * (0.82 if game.tuned(gun) >= 1 else 1.0)


func _power() -> float:
	return {"smg": 52.0, "lmg": 60.0}.get(gun, super())


func spread_now() -> float:
	var s := super()
	if gun == "smg":
		s = lerpf(3.6, 1.5, focus) * (0.8 if low else 1.0)
	if game.tuned(gun) >= 1:
		s *= 0.80
	if _good(target):
		# A man who runs is hard to hit, even with a steady hand.
		s += clampf(target.speed_flat() / 4.2, 0.0, 1.3) * lerpf(3.0, 1.9 if gun == "rifle" else (0.9 if gun == "scoped" else 1.3), focus)
	return s


func _tall() -> Vector3:
	return global_position + Vector3(0, 1.55, 0)


func _good(p: Variant) -> bool:
	return is_instance_valid(p) and p.alive and p.is_inside_tree()


## Who would be shot if the button were pressed now: near, in sight and on the screen.
func _find_mark() -> void:
	var best := INF
	var was := mark
	mark = null
	if gun == "" or game.talking or game.looking_far():
		return
	if game.behind.active():
		mark = game.behind.find(9.0, 50.0 if gun == "scoped" else 34.0)
		return
	for p in game.people:
		if not p.alive or p.side == side or not p.is_in_group("shootable"):
			continue
		var to := p.global_position - global_position
		to.y = 0
		var d := to.length()
		if d > (46.0 if gun == "scoped" else 30.0) or not game.on_screen(p):
			continue
		# An animal only when nobody else is there.
		var k := d + rad_to_deg(forward().angle_to(to)) * 0.06 - (3.0 if p == was else 0.0) + (40.0 if p is Beast else 0.0)
		if k < best and game.seen(_tall(), p):
			best = k
			mark = p


func _aim(mouse: bool, delta: float) -> void:
	target = null
	if (Engine.get_physics_frames() % 6) == 0:
		_find_mark()
	if not aiming:
		_lock(null)
		return
	if game.behind.active():
		_aim_behind(delta)
		return
	var dir := Vector3(aim_stick.x, 0, aim_stick.y).normalized()
	if mouse:
		dir = mouse_point - global_position
		dir.y = 0
		dir = dir.normalized()
	if dir.length() < 0.1:
		dir = look_dir()
	var lock := Quality.aim == "lock" and not mouse
	if lock and not steer and _good(locked) and game.on_screen(locked, 1.03):
		# Nobody is steering: stay on him, even for a moment behind a wall.
		_unseen = 0.0 if game.seen(_tall(), locked) else _unseen + delta
		if _unseen < 0.8:
			target = locked
	if target == null:
		# The man nearest the line of the barrel is the one you meant; the one already held is let go last.
		var best := 1.0
		for p in game.people:
			if not p.alive or p.side == side or not p.is_in_group("shootable"):
				continue
			var to := p.global_position - global_position
			to.y = 0
			var d := to.length()
			if d > (50.0 if gun == "scoped" else 34.0) or d < 0.3:
				continue
			var off := rad_to_deg(dir.angle_to(to))
			var room := 4.0 + 26.0 / maxf(d, 3.0)
			if mouse:
				room = 2.0 + 18.0 / maxf(d, 3.0)
			elif lock:
				room = 17.0 + 45.0 / maxf(d, 3.0)
			var k := off / room + d * 0.01 - (0.25 if lock and p == locked else 0.0) + (0.5 if p is Beast else 0.0)
			# Only what the player can see: the eye follows the gun, so whoever is out there comes into the picture first.
			if off < room and k < best and game.on_screen(p, 1.03 if p == locked else 0.97) and game.seen(_tall(), p):
				best = k
				target = p
		_unseen = 0.0
	_lock(target if lock else null)
	_threaten(delta)
	over = false
	if target:
		aim_point = target.chest()
		if low and not game.ray(eye(), target.chest(), 1).is_empty():
			aim_point = target.eye()
		if lock:
			# A little ahead of a man who runs.
			aim_point += Vector3(target.velocity.x, 0, target.velocity.z) * (global_position.distance_to(target.global_position) / Bullets.SPEED)
	else:
		var far := 20.0 if not mouse else clampf(Vector2(mouse_point.x - global_position.x, mouse_point.z - global_position.z).length(), 3.0, 34.0)
		var e := global_position + dir * far
		aim_point = Vector3(e.x, game.data.height(e.x, e.z) + 1.0, e.z)
	_level_gun()


## Over the shoulder: the gun goes where the cross in the middle stands.
func _aim_behind(delta: float) -> void:
	target = game.behind.find(game.behind.cone(), 72.0 if gun == "scoped" else 55.0)
	_lock(target)
	_threaten(delta)
	over = false
	aim_point = game.behind.point(target)
	if target and Quality.aim == "lock":
		aim_point += Vector3(target.velocity.x, 0, target.velocity.z) * (global_position.distance_to(target.global_position) / Bullets.SPEED)
	_level_gun()


func _level_gun() -> void:
	var to2 := aim_point - (global_position + Vector3(0, 1.4 if not low else 0.8, 0))
	if low:
		var way := to2.normalized()
		var from := global_position + Vector3(0, 0.8, 0)
		over = not game.ray(from, from + Vector3(way.x, 0, way.z).normalized() * 2.4, 1).is_empty() and game.ray(_tall(), aim_point if target else _tall() + way * 5.0, 1).is_empty()
	aim_yaw = yaw_of(to2)
	aim_pitch = clampf(atan2(to2.y, Vector2(to2.x, to2.z).length()), -0.6, 0.6)


## Behind a man who has not noticed, close, with the gun on him: he gives up without a shot.
func _threaten(delta: float) -> void:
	var s := target as Soldier
	if s == null or s is Dog or s is Officer or trigger or s.mood == Soldier.Mood.FIGHT or s.kind == "gunner" or s.seated or s.yielded or figure.hold._aim < 0.8 or game.pressed():
		_hold_up = 0.0
		return
	var to := (global_position - s.global_position) * Vector3(1, 0, 1)
	if to.length() > HOLD_UP or s.forward().dot(to.normalized()) > 0.45:
		_hold_up = 0.0
		return
	_hold_up += delta
	if _hold_up > 0.55:
		_hold_up = 0.0
		s.yielded = true
		s.surrender.call_deferred()


func _lock(p: Person) -> void:
	if p == locked:
		return
	if locked != null and is_instance_valid(locked):
		locked.figure.mesh.material_overlay = null
	locked = p
	if p:
		p.figure.mesh.material_overlay = RIM
		focus = minf(focus, 0.35)
		game.hud.locked_on()


func _pull() -> void:
	# First the body comes round, then the shot.
	if figure.hold._aim < 0.8 or absf(wrapf(aim_yaw - _yaw - figure.hold.yaw, -PI, PI)) > 0.30:
		return
	if in_mag <= 0 and cool <= 0.0 and reloading <= 0.0:
		var near := game.in_reach()
		if near and busy <= 0.0:
			# Nothing in the barrel and a man in front of it.
			butt(near)
		elif spare > 0:
			reload()
		elif _dry <= 0.0:
			_dry = 0.7
			Sfx.at("dry", global_position, -4.0)
			game.hud.toast(Tr.t("empty"))
		return
	if over and cool <= 0.0 and reloading <= 0.0:
		# Up, shoot, down again.
		_rise = 0.55
		if _risen < 0.24:
			return
	if shoot_at(aim_point):
		shots += 1
		# The quiet one does not give a bush away for long.
		exposed = 0.8 if GUNS[gun].has("hush") else 3.5
		game.deed()
		if over:
			_rise = 0.22 if GUNS[gun].bolt else 0.5
		game.shake({"rifle": 0.30, "scoped": 0.32, "smg": 0.13, "lmg": 0.17, "silent": 0.06}.get(gun, 0.2))
		game.hud.recoil(gun)
		if in_mag <= 0 and spare > 0:
			await get_tree().create_timer(0.55, false).timeout
			if alive and in_mag <= 0:
				reload()


func near_miss(by: Person) -> void:
	Sfx.at("whiz", global_position, -7.0)
	game.shake(0.05)
	_calm = 0.0


func take_hit(damage: float, from: Vector3, by: Person) -> void:
	if game.filming:
		return
	_calm = 0.0
	game.let_down()
	game.struck(by)
	super(damage * game.level("hurt") * game.shelter(), from, by)
	game.on_hurt(damage, by)
	game.shake(0.35)
	game.hud.hurt(from)

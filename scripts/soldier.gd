class_name Soldier
extends Person
## A colonial soldier: keeps his post, sees, hears, looks for you, takes cover and shoots.

enum Mood { POST, WONDER, FIGHT, SEARCH }

var mood := Mood.POST
## Places he walks between. One place: he stands there.
var beat: Array[Vector3] = []
var beat_wait := 3.0
var beat_look := 0.0
var pace := 1.35
## A longer stop at one of the points: index and seconds.
var halt := Vector2(-1, 0)
## Stays where he is even in a fight (the man in the tower).
var fixed := false
var pose := ""
var squad := ""
var notice := 0.0
var id := ""
## "", "grenadier", "gunner" or "officer".
var kind := ""
var bombs := 0
## Once he has been shot at he never quite relaxes again.
var wary := false
## Counts down to the whistle; below zero it has gone, or there is none.
var whistle := -1.0
var _bomb_t := 3.0
var _still := 0.0
var foe: Person = null
## Carries a lamp at night (night.gd draws it).
var torch := false
## His dog, when it has a trail: he goes after it.
var dog: Dog = null
var last_seen := Vector3.INF
var lost := 0.0
## Seconds he has been plainly in the picture; he does not shoot at the hero before the player could see him.
var shown := 0.0
var _beat_i := 0
var _wait := 0.0
var _think := 0.0
var _saw := false
var _react := 0.0
var _cover := Vector3.INF
var _cover_t := 0.0
var _peek := 0.0
var _burst := 0
var _duck := 0.0
## How long he has had a man in sight and a round in the barrel without being able to use it.
var _balked := 0.0
var _stall := 0.0
var _look_off := 0.0
var _search_i := 0
var _shouted := false
var _held := false
var _sway := randf() * TAU
## He has given up: out of the war, but alive.
var yielded := false
## Whose round was the last that hit him.
var hurt_by: Person = null
var _alone := 0.0


func _ready() -> void:
	add_to_group("shootable")
	side = Side.ARMY
	_think = randf() * 0.12


func post(points: Array[Vector3], look: float, wait := 3.0) -> void:
	beat = points
	beat_look = look
	beat_wait = wait


func settle(clip: String) -> void:
	pose = clip
	figure.stay(clip)
	figure.hold.influence = 0.0


func be(k: String) -> void:
	kind = k
	match k:
		"grenadier": bombs = 3
		"officer":
			hp = 130.0
			max_hp = 130.0
		"gunner":
			armour = 0.6
			fixed = true


func call_out(n: String) -> void:
	Sfx.at(n, global_position, -3.0 if n == "shout" else -8.0)


## His officer is dead, or the shooting is too much: head down for a while.
func waver(t: float) -> void:
	_react = maxf(_react, t)
	_duck = maxf(_duck, t)
	cool = maxf(cool, t * 0.8)


func _rouse() -> void:
	if pose != "":
		pose = ""
		figure.stay("")
		figure.hold.influence = 1.0
		busy = maxf(busy, 0.5)


func grabbed() -> void:
	_held = true
	want = Vector3.ZERO
	busy = 2.0


func near_miss(by: Person) -> void:
	_duck = maxf(_duck, randf_range(0.7, 1.5))
	doubt(0.15)
	if mood != Mood.FIGHT:
		alert(by.global_position, by)


func hear(at: Vector3, loud: bool, by: Person) -> void:
	if mood == Mood.FIGHT:
		if foe == null or lost > 2.0:
			last_seen = at
		return
	if loud:
		# An ear knows the direction, not the place: the further off, the less.
		var d := global_position.distance_to(at)
		var off := clampf((d - 6.0) * 0.32, 0.0, 10.0)
		last_seen = game.data.on_ground(at + Vector3(randf_range(-off, off), 0, randf_range(-off, off)))
		wary = true
		if d > FAR_OFF and mood == Mood.POST:
			# One shot somewhere: he goes to look. A second one, and he knows.
			notice = maxf(notice, 0.45)
			_change(Mood.WONDER)
			return
		if by == null or by.side == Side.REBEL:
			game.seek(last_seen, 9.0 + off * 0.5)
		_change(Mood.SEARCH)
		_react = randf_range(0.3, 0.9)
	else:
		notice = maxf(notice, 0.45)
		last_seen = at
		_change(Mood.WONDER)


## From here on a shot is only a shot somewhere.
const FAR_OFF := 24.0


## A flash in the bushes: he may not see the man, but he knows where to shoot.
func flash(at: Vector3, by: Person) -> void:
	last_seen = at
	foe = by
	lost = 0.0
	if mood != Mood.FIGHT:
		alert(at, by)


func alert(at: Vector3, by: Person) -> void:
	last_seen = at
	foe = by if by and by.alive and by.side != side else foe
	if mood != Mood.FIGHT:
		_react = randf_range(0.45, 0.95)
		_change(Mood.FIGHT)


func _change(m: Mood) -> void:
	if m == mood:
		return
	if m == Mood.FIGHT:
		_shouted = false
		game.on_spotted(self)
		wary = true
		if kind == "officer" and whistle < 0.0 and not game.whistled:
			whistle = 3.4
		call_out("shout")
	elif m == Mood.WONDER:
		call_out("huh")
	if m == Mood.SEARCH:
		wary = true
	mood = m
	lost = 0.0
	_wait = 0.0
	_search_i = 0
	_cover = Vector3.INF
	_rouse()


## How plainly he can make someone out, 0 to about 4 a second.
func _sight(p: Person) -> float:
	var to := p.global_position - global_position
	var d := Vector2(to.x, to.z).length()
	var reach := 27.0 + (10.0 if fixed else 0.0) + (8.0 if mood == Mood.FIGHT else 0.0)
	reach = game.reach(reach, p, self)
	if p.ducked():
		reach *= 0.58
	if p.concealed():
		reach = 2.6 if mood != Mood.FIGHT or lost > 0.6 else 9.0
	if d > reach:
		return 0.0
	var angle := absf(wrapf(yaw_of(to) - (aim_yaw if aiming else _yaw) - _look_off, -PI, PI))
	var cone := 1.05 if mood == Mood.POST and not wary else 1.35
	if kind == "gunner":
		# He watches what lies before his barrel.
		cone = 0.8
	if angle > cone and d > 1.15:
		return 0.0
	if not game.seen(eye(), p):
		return 0.0
	var k := lerpf(4.2, 0.55, sqrt(d / reach))
	if angle > 0.6:
		k *= 0.55
	if p.speed_flat() > 3.0:
		k *= 1.35
	if wary:
		k *= 1.5
	if p is Hero and mood != Mood.FIGHT and d > 6.0 and not game.in_view(chest(), 1.0):
		# The player cannot see him yet: he takes longer to be sure of what he sees.
		k *= 0.38
	return k * game.level("eyes") * game.guise(self, p, d)


func think(delta: float) -> void:
	_think -= delta
	if _held:
		want = Vector3.ZERO
		return
	if _think <= 0.0:
		_look(0.12)
		_think = 0.12
	_react = maxf(_react - delta, 0.0)
	_duck = maxf(_duck - delta, 0.0)
	match mood:
		Mood.POST:
			_do_post(delta)
		Mood.WONDER:
			_do_wonder(delta)
		Mood.FIGHT:
			_do_fight(delta)
		Mood.SEARCH:
			_do_search(delta)


func _look(dt: float) -> void:
	_saw = false
	var best := 0.0
	var who_seen: Person = null
	for p in game.people:
		if p.side == side or not p.alive or p is Beast or not p.is_in_group("shootable"):
			continue
		if p is Comrade and not (p as Comrade).fighting:
			continue
		var k := _sight(p)
		if k > best:
			best = k
			who_seen = p
	if who_seen:
		notice = minf(notice + best * dt, 1.0)
		if mood == Mood.FIGHT or notice >= 1.0:
			_saw = true
			foe = who_seen
			last_seen = who_seen.global_position
			lost = 0.0
			if mood != Mood.FIGHT:
				alert(last_seen, who_seen)
		elif notice > 0.4 and mood == Mood.POST:
			last_seen = who_seen.global_position
			_change(Mood.WONDER)
	else:
		notice = maxf(notice - dt * (0.22 if mood == Mood.POST else 0.10), 0.0)
	# A dead friend in plain sight.
	if mood == Mood.POST:
		for b in game.bodies:
			if not b.has("found") and not b.has("hid") and b.at.distance_to(global_position) < game.reach(15.0, null, self):
				var a := absf(wrapf(yaw_of(b.at - global_position) - _yaw - _look_off, -PI, PI))
				if a < 1.0 and game.ray(eye(), b.at + Vector3(0, 0.4, 0), 1).is_empty():
					b["found"] = true
					last_seen = b.at
					game.seek(b.at, 13.0)
					_change(Mood.SEARCH)
					game.noise(global_position, 16.0, self, false)
					break


func _do_post(delta: float) -> void:
	low = false
	aiming = false
	if pose != "":
		want = Vector3.ZERO
		return
	if is_instance_valid(dog) and dog.alive and dog.trail >= 0:
		_look_off = 0.0
		walk_to(dog.global_position, 2.7 if dog.global_position.distance_to(global_position) > 5.0 else 1.9, delta, 2.0)
		return
	if beat.is_empty():
		want = Vector3.ZERO
		return
	if fixed:
		_scan(delta)
		return
	if beat.size() == 1:
		if walk_to(beat[0], pace, delta, 0.5):
			_scan(delta)
		return
	if _wait > 0.0:
		_wait -= delta
		want = Vector3.ZERO
		_look_off = sin(_wait * 1.3) * 0.7
		return
	_look_off = 0.0
	# A stone he cannot get round: he turns back rather than push against it all night.
	_stall = _stall + delta if speed_flat() < 0.3 else 0.0
	if walk_to(beat[_beat_i], pace * (1.3 if wary else 1.0), delta, 0.6) or _stall > 4.0:
		_stall = 0.0
		_wait = halt.y if int(halt.x) == _beat_i else beat_wait
		_beat_i = (_beat_i + 1) % beat.size()


func _scan(delta: float) -> void:
	want = Vector3.ZERO
	_sway += delta * (0.9 if wary else 0.45)
	var y := beat_look + sin(_sway) * (0.65 if kind != "gunner" else 0.35)
	_yaw = lerp_angle(_yaw, y, 1.0 - exp(-2.5 * delta))


func _do_wonder(delta: float) -> void:
	aiming = false
	low = false
	_wait += delta
	var to := last_seen - global_position
	if _wait < 1.3 or fixed:
		want = Vector3.ZERO
		_yaw = lerp_angle(_yaw, yaw_of(to), 1.0 - exp(-5.0 * delta))
		if fixed and _wait > 5.0:
			_change(Mood.POST)
		return
	if walk_to(last_seen, 1.6, delta, 1.8) or _wait > 14.0:
		want = Vector3.ZERO
		_look_off = sin(_wait * 1.6) * 0.8
		lost += delta
		if lost > 4.0:
			_look_off = 0.0
			notice = 0.0
			_change(Mood.POST)


func _do_search(delta: float) -> void:
	low = false
	_wait += delta
	aiming = true
	face_move = true
	var to := last_seen - global_position
	if _react > 0.0 or fixed:
		want = Vector3.ZERO
		aim_yaw = lerp_angle(aim_yaw, yaw_of(to), 1.0 - exp(-5.0 * delta))
		aim_pitch = 0.0
		if fixed and _wait > 12.0:
			_change(Mood.POST)
		return
	var goal := last_seen
	var ring: bool = game.hunt.size() > 0 and game.hunt.at.distance_to(global_position) < 52.0
	if _search_i > 0:
		# All of them comb the same circle, each his own corner of it.
		var mid: Vector3 = game.hunt.at if ring else last_seen
		var far: float = game.hunt.r * (0.30 + 0.70 * fposmod(_search_i * 0.618 + _sway, 1.0)) if ring else 4.0 + _search_i * 2.0
		goal = mid + Vector3(cos(_search_i * 2.4 + _sway), 0, sin(_search_i * 2.4 + _sway)) * far
		if not game.data.is_free(goal):
			goal = last_seen
	var there := walk_to(goal, 2.1, delta, 1.6)
	if want.length() > 0.3:
		aim_yaw = lerp_angle(aim_yaw, yaw_of(want) + sin(_wait * 1.4) * 0.6, 1.0 - exp(-4.0 * delta))
	aim_pitch = 0.0
	if there:
		lost += delta
		aim_yaw += sin(_wait * 1.2) * delta * 1.4
		if lost > 2.2:
			lost = 0.0
			_search_i += 1
	if (_search_i > 4 or _wait > 32.0) and not ring or _wait > 75.0:
		give_up()


## He has looked long enough.
func give_up() -> void:
	notice = 0.0
	_change(Mood.POST)


func _do_fight(delta: float) -> void:
	if foe and not foe.alive:
		foe = null
		for p in game.people:
			if p.side != side and p.alive and not p is Beast and p.is_in_group("shootable") and p.global_position.distance_to(global_position) < 30.0 and (p is Hero or (p as Comrade).fighting):
				foe = p
		if foe == null:
			_change(Mood.SEARCH)
			return
	if not _saw:
		lost += delta
	if not _shouted and _react <= 0.0:
		_shouted = true
		game.pass_word(self, last_seen, foe)
	if lost > 9.0 and not fixed:
		if foe == game.hero:
			game.seek(last_seen, 10.0)
		_change(Mood.SEARCH)
		return
	_alone += delta
	if _alone > 3.0:
		_alone = 0.0
		doubt(0.10)
	var to := last_seen + Vector3(0, 1.1, 0) - eye()
	aiming = true
	# A heavy gun swings slowly: that is the way round it.
	aim_yaw = lerp_angle(aim_yaw, yaw_of(to), 1.0 - exp(-(2.4 if kind == "gunner" else 7.0) * delta))
	aim_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.6)
	var d := Vector2(to.x, to.z).length()
	if in_mag <= 0 and reloading <= 0.0:
		spare = maxi(spare, 75)
		reload()
	if whistle > 0.0:
		whistle -= delta
		if whistle <= 0.0:
			game.alarm(self)
	if bombs > 0:
		_bomb(d, delta)
		if busy > 0.0:
			want = Vector3.ZERO
			return
	if _react > 0.0:
		want = Vector3.ZERO
		return
	if fixed:
		low = _duck > 0.0 or reloading > 0.0
		if not low:
			_fire(d, delta)
		return
	_cover_t -= delta
	if _cover_t <= 0.0:
		_cover = game.find_cover(self, last_seen)
		_cover_t = randf_range(4.0, 8.0)
	var at_cover := false
	if _cover != Vector3.INF:
		at_cover = Vector2(_cover.x - global_position.x, _cover.z - global_position.z).length() < 0.7
	# The hero cannot answer a man he cannot see, so that man does not shoot: he comes closer.
	if foe is Hero and d > 4.5 and shown <= 0.0:
		low = false
		aiming = false
		walk_to(last_seen, 4.0, delta, 8.0)
		return
	if lost > 3.0 and _duck <= 0.0:
		# He has gone quiet: go and look, from the side.
		low = false
		var flank := last_seen + Vector3(to.z, 0, -to.x).normalized() * (4.0 if int(_sway * 10.0) % 2 else -4.0) * clampf(d / 14.0, 0.0, 1.0)
		walk_to(flank if game.data.is_free(flank) else last_seen, 2.6, delta, 1.5)
		return
	# He sees him, but a swell of the ground is in the way of the barrel: he does not wait there for ever.
	_balked = _balked + delta if _saw and cool <= 0.0 and reloading <= 0.0 and in_mag > 0 else 0.0
	if _balked > 3.5:
		low = false
		var side_step := Vector3(to.z, 0, -to.x).normalized() * (5.0 if int(_sway * 10.0) % 2 else -5.0) + Vector3(to.x, 0, to.z).normalized() * 4.0
		var there := global_position + side_step
		walk_to(there if game.data.is_free(there) else last_seen, 3.4, delta, 1.0)
		_fire(d, delta)
		if _balked > 6.5:
			_balked = 0.0
			_cover_t = 0.0
		return
	if _cover != Vector3.INF and not at_cover:
		low = false
		aiming = d < 12.0
		walk_to(_cover, 4.2 if not aiming else 3.0, delta, 0.6)
		if aiming:
			_fire(d, delta)
		return
	want = Vector3.ZERO
	if at_cover:
		_peek -= delta
		if _peek <= 0.0:
			_peek = randf_range(1.6, 2.8) if low else randf_range(0.8, 1.8)
			low = not low
		if _duck > 0.0 or reloading > 0.0:
			low = true
		if not low:
			_fire(d, delta)
	else:
		low = d > 9.0
		if d < 4.0 and _saw:
			want = -Vector3(to.x, 0, to.z).normalized() * 1.6
		_fire(d, delta)


## A man who sits still behind a wall or in a bush gets a grenade.
func _bomb(d: float, delta: float) -> void:
	_bomb_t -= delta
	_still = _still + delta if foe and foe.speed_flat() < 0.6 else 0.0
	if _bomb_t > 0.0 or busy > 0.0 or reloading > 0.0 or not (foe is Hero) or d < 6.5 or d > 21.0:
		return
	if (lost < 0.7 and _still < 2.6) or lost > 6.0 or not game.may_bomb(self):
		return
	bombs -= 1
	_bomb_t = 9.0
	busy = 0.95
	call_out("shout")
	var to := game.data.on_ground(last_seen + Vector3(randf_range(-1.1, 1.1), 0, randf_range(-1.1, 1.1)))
	_yaw = yaw_of(to - global_position)
	figure.play_upper("throw", 1.35)
	await get_tree().create_timer(0.42, false).timeout
	if alive:
		game.grenade(self, figure.bone_position("hand_r"), to)


func _fire(d: float, _delta: float) -> void:
	if foe == null or cool > 0.0 or reloading > 0.0 or busy > 0.0:
		return
	# Out of sight but not forgotten: he keeps the place under fire for a while.
	var blind := not _saw
	var at := foe.chest() + Vector3(0, 0.05, 0)
	if blind:
		at = last_seen + Vector3(0, 0.75, 0)
		if lost > 3.2 or d > 26.0 or not game.ray(eye(), at, 1).is_empty():
			return
	if absf(wrapf(aim_yaw - yaw_of(at - global_position), -PI, PI)) > 0.12 or figure.hold._aim < 0.85:
		return
	if game.friend_in_way(self, foe) or not game.may_fire(self, foe):
		return
	# Never as good a shot as he thinks, worse at a runner, worse far off.
	var miss := game.level("miss") + d * 0.12 + foe.speed_flat() * 0.85 + (1.6 if foe.ducked() else 0.0)
	focus = 0.75
	if blind:
		miss += 1.6
	if shoot_at(at, miss):
		if gun == "smg":
			_burst += 1
			if _burst >= 5:
				_burst = 0
				cool = randf_range(0.8, 1.5)
		elif gun == "lmg":
			_burst += 1
			if _burst >= 15:
				_burst = 0
				cool = randf_range(1.3, 2.1)
		else:
			cool += randf_range(0.25, 1.0)


func take_hit(damage: float, from: Vector3, by: Person) -> void:
	hurt_by = by
	super(damage, from, by)
	if alive:
		alert(from, by)
		_duck = 1.0
		doubt(0.45)
		if kind == "gunner" or fixed:
			# Behind his gun, or up on a tower with no room to fall back: it only stops him for a moment.
			_react = maxf(_react, 0.3)
		else:
			var t := stumble(from, by)
			_react = maxf(_react, t)
			cool = maxf(cool, t + 0.25)
			low = false


## The last one standing, or badly hurt with friends dead round him: does he go on? k: how likely this moment breaks him.
func doubt(k: float) -> void:
	if yielded or not alive or fixed or seated or kind in ["officer", "gunner"] or (self as Soldier) is Dog or not game.hero.alive:
		return
	if global_position.distance_to(game.hero.global_position) > 20.0 or not game.in_view(chest()):
		return
	for p in game.people:
		if p != self and p is Soldier and p.alive and not (p is Dog) and not p.yielded and p.mood != Mood.POST and p.global_position.distance_to(global_position) < 26.0:
			return
	var dead := 0
	for b in game.bodies:
		if b.at.distance_to(global_position) < 28.0:
			dead += 1
	if dead < 2 and (hp > max_hp * 0.45 or dead == 0):
		return
	if randf() < k * (1.25 - 0.3 * Quality.hard):
		yielded = true
		surrender.call_deferred()


## Hands where they can be seen. He counts as out of it from now on, and can be asked what he knows.
func surrender() -> void:
	if not alive:
		return
	yielded = true
	alive = false
	want = Vector3.ZERO
	velocity = Vector3.ZERO
	aiming = false
	low = false
	set_physics_process(false)
	remove_from_group("shootable")
	collision_layer = 0
	figure.velocity = Vector2.ZERO
	figure.crouch = 0.0
	_drop_gun()
	figure.hold.release()
	figure.stay("sit")
	if not test_move(global_transform, Vector3.DOWN * 0.3):
		global_position = game.data.on_ground(global_position)
	_yaw = yaw_of(game.hero.global_position - global_position)
	figure.rotation.y = _yaw
	game.on_yield(self)


## A blow with the gun: for a moment he can do nothing at all.
func dazed(from: Vector3) -> void:
	velocity += ((global_position - from) * Vector3(1, 0, 1)).normalized() * 3.0
	_react = maxf(_react, 1.15)
	cool = maxf(cool, 1.3)
	reloading = 0.0


func look_yaw_now(y: float) -> void:
	_yaw = y
	beat_look = y
	figure.rotation.y = y

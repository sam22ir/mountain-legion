class_name Dog
extends Soldier
## The guard dog. A bush does not hide you from its nose; it runs faster than you do, and one round stops it.

var master: Soldier = null
var _sniff := 0.0
## The piece of the hero's trail it has its nose on (Game.scent), or -1.
var trail := -1
var _rest := 0.0
var _cast := 0.0


func _ready() -> void:
	super()
	hp = 45.0
	max_hp = 45.0


func _body(_who: String) -> Figure:
	return DogFigure.new()


func setup(g: Game, person: String, at: Vector3, yaw: float) -> void:
	super(g, person, at, yaw)
	(_shape.shape as CapsuleShape3D).height = 0.9
	_shape.position.y = 0.46


func tall() -> float:
	return 0.88


func eye() -> Vector3:
	return global_position + Vector3(0, 0.75, 0)


func chest() -> Vector3:
	return global_position + Vector3(0, 0.5, 0)


func call_out(n: String) -> void:
	Sfx.at("bark", global_position, 1.0 if n == "shout" else -6.0)


func think(delta: float) -> void:
	aiming = false
	low = false
	_react = maxf(_react - delta, 0.0)
	_think -= delta
	if game is Land and (game as Land).wild:
		var q := (game as Land).wild.bait_for(self)
		if q.size():
			# Meat on the ground: for as long as it lasts there is nothing else in the world.
			notice = 0.0
			_sniff = 0.0
			trail = -1
			if mood != Mood.POST:
				_change(Mood.POST)
			if walk_to(q.at, 4.5, delta, 0.9):
				want = Vector3.ZERO
				q.left -= delta
			return
	if _think <= 0.0:
		_think = 0.15
		_look(0.15)
		_nose(0.15)
	if mood == Mood.FIGHT:
		_chase(delta)
		return
	if mood == Mood.SEARCH or mood == Mood.WONDER:
		_wait += delta
		walk_to(last_seen, 3.4, delta, 1.2)
		if _wait > 14.0:
			notice = 0.0
			_change(Mood.POST)
		return
	if game.scent.size() and _follow(delta):
		return
	if master and master.alive:
		var by := master.global_position + Basis(Vector3.UP, master._yaw) * Vector3(0.9, 0, -0.5)
		if walk_to(by if game.data.is_free(by) else master.global_position, clampf(global_position.distance_to(by) * 1.6, 0.8, 4.5), delta, 0.7):
			_yaw = lerp_angle(_yaw, master._yaw, 1.0 - exp(-3.0 * delta))
	else:
		want = Vector3.ZERO


## Finds where he walked and goes after him, piece by piece. Water washes the trail away.
func _follow(delta: float) -> bool:
	_rest = maxf(_rest - delta, 0.0)
	if trail < 0:
		if _rest > 0.0:
			return false
		_rest = 0.5
		for s in game.scent:
			# The freshest piece near its nose.
			if s.at.distance_to(global_position) < 4.5:
				trail = s.id
		if trail >= 0:
			call_out("huh")
			if master:
				master.dog = self
			game.on_trail(self)
		return false
	var here: Dictionary = {}
	var next: Dictionary = {}
	for s in game.scent:
		if s.id == trail:
			here = s
		elif s.id == trail + 1:
			next = s
	if here.is_empty():
		trail = -1
		return false
	# It waits for the man at the other end of the leash.
	if master and master.alive and master.global_position.distance_to(global_position) > 5.5:
		want = Vector3.ZERO
		return true
	if not walk_to(here.at, 2.5, delta, 0.8):
		_cast = 0.0
		return true
	if next.is_empty() or next.cut:
		# Lost: it casts about for a while, then goes home.
		_cast += delta
		want = Vector3.ZERO
		_yaw += sin(_cast * 3.0) * delta * 2.5
		if _cast > 5.0:
			_cast = 0.0
			trail = -1
			_rest = 14.0
		return true
	trail = next.id
	return true


## Smells what it cannot see. Lying still only slows it down.
func _nose(dt: float) -> void:
	var h := game.hero
	var d := h.global_position.distance_to(global_position)
	if not h.alive or d > 9.0 or mood == Mood.FIGHT:
		_sniff = maxf(_sniff - dt * 0.4, 0.0)
		return
	_sniff += dt * lerpf(1.5, 0.35, d / 9.0) * (0.6 if h.ducked() and h.speed_flat() < 0.3 else 1.0) * game.level("eyes")
	notice = maxf(notice, minf(_sniff, 1.0))
	if _sniff >= 1.0:
		last_seen = h.global_position
		alert(last_seen, h)
		if master and master.alive:
			master.hear(last_seen, true, h)


func _chase(delta: float) -> void:
	if foe == null or not foe.alive:
		foe = game.hero
		if not foe.alive:
			_change(Mood.POST)
			return
	if not _shouted and _react <= 0.0:
		_shouted = true
		game.pass_word(self, last_seen, foe)
	if _react > 0.0:
		want = Vector3.ZERO
		return
	var d := foe.global_position.distance_to(global_position)
	if d > 1.35:
		walk_to(foe.global_position, 7.2, delta, 1.1)
	else:
		want = Vector3.ZERO
		_yaw = lerp_angle(_yaw, yaw_of(foe.global_position - global_position), 1.0 - exp(-12.0 * delta))
		if cool <= 0.0:
			cool = 0.95
			Sfx.at("bite", global_position, 0.0)
			(figure as DogFigure).snap()
			if not (foe is Hero and (foe as Hero).slip > 0.0):
				foe.take_hit(34.0, global_position, self)
	last_seen = foe.global_position


func take_hit(damage: float, from: Vector3, by: Person) -> void:
	if not alive:
		return
	hp -= damage
	hurt.emit(self, from)
	Sfx.at("bark", global_position, 0.0)
	if hp <= 0.0:
		_fall(from, by)
	else:
		alert(from, by)

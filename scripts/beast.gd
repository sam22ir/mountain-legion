class_name Beast
extends Person
## Game: a hare, a partridge, a wild boar (wild.gd sets them down). It hears whoever walks upright long before it sees him. The hare and the
## bird are gone at once; a boar that is hurt or cornered comes at him.

enum Mood { GRAZE, ALERT, FLEE, CHARGE }

const KINDS := {
	"hare": {"hp": 30.0, "tall": 0.40, "wide": 0.16, "fast": 8.4, "hear": 15.0, "meat": 1},
	"boar": {"hp": 190.0, "tall": 0.90, "wide": 0.28, "fast": 6.4, "hear": 15.0, "meat": 3},
	"partridge": {"hp": 12.0, "tall": 0.38, "wide": 0.14, "fast": 11.0, "hear": 11.0, "meat": 1},
}
const TUSKS := 30.0

var kind := "hare"
var mood := Mood.GRAZE
## 0..1: how sure it is that somebody is there.
var fear := 0.0
## The others of its covey: one goes up, all go up.
var flock: Array = []
var flying := false
var home := Vector3.ZERO
var _t := 0.0
var _ear := 0.0
var _to := Vector3.INF
var _turn_t := 0.0
var _away := Vector3.ZERO
var _hit := 0.0
var _stuck := 0.0
var _ran := 0.0


func _ready() -> void:
	side = Side.OTHER
	add_to_group("shootable")
	hp = KINDS[kind].hp
	max_hp = hp
	_ear = randf() * 0.25
	_t = randf_range(1.0, 4.0)


func _body(_who: String) -> Figure:
	return BeastFigure.new(kind)


func setup(g: Game, person: String, at: Vector3, yaw: float) -> void:
	super(g, person, at, yaw)
	var c := _shape.shape as CapsuleShape3D
	c.radius = KINDS[kind].wide
	c.height = maxf(float(KINDS[kind].tall), c.radius * 2.0 + 0.02)
	_shape.position.y = c.height * 0.5 + 0.02
	collision_layer = 0
	home = global_position


func tall() -> float:
	return KINDS[kind].tall


func eye() -> Vector3:
	return global_position + Vector3(0, tall() * 0.9, 0)


func chest() -> Vector3:
	return global_position + Vector3(0, tall() * 0.62, 0)


func near_miss(_by: Person) -> void:
	fear = 1.0


func stumble(_from: Vector3, _by: Person) -> float:
	return 0.0


func take_hit(damage: float, from: Vector3, by: Person) -> void:
	if not alive:
		return
	hp -= damage
	hurt.emit(self, from)
	if hp <= 0.0:
		_fall(from, by)
		return
	fear = 1.0
	if kind == "boar":
		Sfx.at("grunt", global_position, 2.0)
		if by is Hero and mood != Mood.CHARGE and global_position.distance_to(by.global_position) < 24.0:
			_change(Mood.CHARGE)


func _steps(delta: float) -> void:
	if flying or speed_flat() < 1.0:
		return
	step_len += speed_flat() * delta
	if step_len > 1.5:
		step_len = 0.0
		if kind == "boar":
			Sfx.at("hoof", global_position, -12.0)


func _change(m: Mood) -> void:
	if m == mood:
		return
	mood = m
	_t = 0.0
	_to = Vector3.INF
	var f := figure as BeastFigure
	f.graze = 1.0 if m == Mood.GRAZE else 0.0
	match m:
		Mood.ALERT:
			want = Vector3.ZERO
			_t = randf_range(0.9, 1.7)
		Mood.FLEE:
			_away = ((global_position - game.hero.global_position) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6))
			_turn_t = randf_range(0.5, 1.0)
			if kind == "partridge":
				flying = true
				f.fly()
				Sfx.at("wings", global_position, 2.0)
				velocity = Vector3.ZERO
				for o: Variant in flock:
					if is_instance_valid(o) and o != self and o.alive and o.mood != Mood.FLEE:
						o._startle(randf_range(0.05, 0.5))
			elif kind == "boar":
				Sfx.at("grunt", global_position, 0.0)
		Mood.CHARGE:
			_hit = 0.0
			Sfx.at("grunt", global_position, 4.0)


func _startle(after: float) -> void:
	get_tree().create_timer(after, false).timeout.connect(func() -> void:
		if alive:
			_change(Mood.FLEE))


## How far off it notices this one: a man who runs is heard, a man who creeps hardly.
func _reach(p: Person) -> float:
	var k: float = KINDS[kind].hear
	var v := p.speed_flat()
	var r := k * (1.55 if v > 4.0 else (1.05 if v > 0.5 else 0.72))
	if p.ducked():
		r = k * (0.52 if v > 0.5 else 0.34)
	if p.concealed():
		r *= 0.6
	if p.seated:
		r = k * 2.0
	# His friends know how to walk; they count for less.
	return r * (1.0 if p is Hero else 0.45) * (game as Land).wild.hush()


func _listen(dt: float) -> void:
	var most := 0.0
	for p in game.people:
		if p == self or p is Beast or not p.alive:
			continue
		var d := p.global_position.distance_to(global_position)
		if d > 26.0:
			continue
		var r := _reach(p)
		if d < r:
			most = maxf(most, lerpf(3.2, 0.55, d / r))
	if most > 0.0:
		fear = minf(fear + most * dt, 1.0)
	else:
		fear = maxf(fear - dt * 0.22, 0.0)


func think(delta: float) -> void:
	_ear -= delta
	if _ear <= 0.0:
		_ear = 0.2
		if mood != Mood.FLEE:
			_listen(0.2)
	_t -= delta
	match mood:
		Mood.GRAZE:
			if fear >= 1.0:
				_change(Mood.FLEE)
			elif fear > 0.25:
				_change(Mood.ALERT)
			else:
				_feed(delta)
		Mood.ALERT:
			want = Vector3.ZERO
			if fear >= 1.0:
				_change(Mood.CHARGE if kind == "boar" and game.hero.alive and global_position.distance_to(game.hero.global_position) < 5.0 else Mood.FLEE)
			elif _t <= 0.0 and fear < 0.2:
				_change(Mood.GRAZE)
		Mood.FLEE:
			_run(delta)
		Mood.CHARGE:
			_charge(delta)


func _feed(delta: float) -> void:
	if _to == Vector3.INF:
		want = Vector3.ZERO
		if _t <= 0.0:
			_t = randf_range(2.5, 7.0)
			var p := home + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			if game.data.is_free(p) and not game.data.wet_at(p):
				_to = p
		return
	var o := (_to - global_position) * Vector3(1, 0, 1)
	_stuck = _stuck + delta if speed_flat() < 0.2 else 0.0
	if o.length() < 0.6 or _stuck > 1.2:
		_to = Vector3.INF
		_stuck = 0.0
		return
	want = o.normalized() * (1.1 if kind != "hare" else 1.7)


func _run(delta: float) -> void:
	_turn_t -= delta
	var h := game.hero.global_position
	if _turn_t <= 0.0:
		_turn_t = randf_range(0.45, 1.1) if kind == "hare" else randf_range(1.0, 2.2)
		var from := ((global_position - h) * Vector3(1, 0, 1)).normalized()
		_away = from.rotated(Vector3.UP, randf_range(-0.95, 0.95) if kind == "hare" else randf_range(-0.4, 0.4))
	_ran += delta
	_stuck = _stuck + delta if speed_flat() < 1.0 and not flying else 0.0
	if _stuck > 0.5:
		# Against a rock: any way but this one.
		_stuck = 0.0
		_turn_t = 0.9
		_away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if not flying:
		for a: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2]:
			var d := _away.rotated(Vector3.UP, a)
			var p := global_position + d * 2.2
			if game.data.is_free(p) and not game.data.wet_at(p):
				_away = d
				break
	want = _away * float(KINDS[kind].fast)


func _charge(delta: float) -> void:
	var h := game.hero
	_hit += delta
	var o := (h.global_position - global_position) * Vector3(1, 0, 1)
	if not h.alive or _hit > 6.0 or o.length() > 30.0 or h.seated:
		_change(Mood.FLEE)
		return
	if _hit < 0.45:
		# It paws the ground: the moment to step aside.
		want = Vector3.ZERO
		_yaw = lerp_angle(_yaw, yaw_of(o), 1.0 - exp(-10.0 * delta))
		return
	# Once it runs it does not turn well.
	var now := Vector3(velocity.x, 0, velocity.z)
	var d := o.normalized() if now.length() < 2.0 else now.normalized().slerp(o.normalized(), clampf(delta * 1.9, 0.0, 1.0))
	want = d.normalized() * 7.6
	if o.length() < 1.15:
		if h.slip <= 0.0:
			h.take_hit(TUSKS, global_position, self)
			if h.alive:
				h.velocity += d * 6.0
			Sfx.at("flesh", h.global_position, 0.0)
		_change(Mood.FLEE)
		_away = d
		_turn_t = 2.0
	elif now.length() > 3.0 and d.dot(o.normalized()) < -0.2:
		# Past him: it has had enough.
		_change(Mood.FLEE)


func _physics_process(delta: float) -> void:
	if not flying:
		super(delta)
		return
	if not alive:
		return
	think(delta)
	var v := Vector3(velocity.x, 0, velocity.z).move_toward(want, 16.0 * delta)
	_t += delta * 2.0
	# Up with a clatter, then away low over the field.
	var high := global_position.y - game.data.height(global_position.x, global_position.z)
	velocity = Vector3(v.x, clampf(3.4 - high * 1.15, -2.0, 4.0), v.z)
	global_position += velocity * delta
	if v.length() > 0.5:
		_yaw = yaw_of(v)
	figure.rotation.y = _yaw
	figure.velocity = Vector2(0, -v.length())


## Out of his reach and out of the picture.
func gone() -> bool:
	var d := global_position.distance_to(game.hero.global_position)
	return mood == Mood.FLEE and (d > 32.0 or _ran > 7.0 and d > 15.0) and not game.in_view(chest(), 1.1) or d > 84.0

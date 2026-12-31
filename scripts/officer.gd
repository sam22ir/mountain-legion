class_name Officer
extends Soldier
## An officer with a name (officers.gd says where he is and what became of him). Each of the three fights in his own way, and each knows when
## it is time to go. One who gets away comes back.

## Life, the part of it at which he leaves, gun, how much a hit counts.
const HABITS := {
	"hound": {"hp": 220.0, "leaves": 0.55, "gun": "smg", "armour": 1.0},
	"eye": {"hp": 170.0, "leaves": 0.60, "gun": "scoped", "armour": 1.0},
	"wall": {"hp": 420.0, "leaves": 0.30, "gun": "lmg", "armour": 0.50},
}
## Seconds the light flashes in his glass before he fires.
const GLINT := 1.5
const RUNS := 5.0
## So far from the hero and out of the picture, he is gone.
const GONE := 52.0

var habit := "hound"
var called := ""
var rank := 0
## He has had enough and runs for it.
var leaving := false
## 0..1: how soon the marksman fires. The picture shows it.
var glint := 0.0
var _whistle_t := 24.0
var _nest := Vector3.INF
var _nest_t := 0.0
var _out := 0.0
var _way := Vector3.INF
var _way_t := 0.0
var _vest := 1.0


func set_up(what: String, name_: String, level_: int) -> void:
	habit = what
	called = name_
	rank = level_
	var k: Dictionary = HABITS[what]
	be("officer")
	hp = float(k.hp) * (1.0 + 0.22 * rank)
	max_hp = hp
	_vest = k.armour
	bombs = 2 + rank if what == "wall" else 0
	wary = true
	if what != "hound":
		# Only the hunter whistles for others.
		whistle = 0.0
	pace = 1.5


## One of his rounds is not the end, whatever he shoots with.
func _power() -> float:
	return {"eye": 56.0 + 6.0 * rank, "wall": 21.0 + 2.0 * rank}.get(habit, 30.0 + 2.0 * rank)


func doubt(_k: float) -> void:
	pass


## What a round does depends on where it comes from: the heavy man wears his steel in front, and has to look down when he loads.
func guarded(from: Vector3) -> bool:
	if _vest >= 1.0 or reloading > 0.0 or leaving:
		return false
	var to := ((from - global_position) * Vector3(1, 0, 1)).normalized()
	return Vector3(-sin(aim_yaw if aiming else _yaw), 0, -cos(aim_yaw if aiming else _yaw)).dot(to) > 0.25


func take_hit(damage: float, from: Vector3, by: Person) -> void:
	armour = _vest if guarded(from) else 1.0
	if armour < 1.0:
		Sfx.at("steel", global_position + Vector3.UP, 0.0)
		(game as Land).officers.steel()
	glint = 0.0
	super(damage, from, by)
	if alive and habit == "wall":
		# He only shakes himself.
		_react = minf(_react, 0.2)
		cool = minf(cool, 0.35)
		_duck = 0.0
	if alive and not leaving and hp < max_hp * float(HABITS[habit].leaves):
		leave_field()


func leave_field() -> void:
	leaving = true
	glint = 0.0
	whistle = 0.0
	aiming = false
	low = false
	_react = 0.0
	(game as Land).officers.leaves(self)


func think(delta: float) -> void:
	if leaving and not _held:
		_go_away(delta)
		return
	if _held:
		want = Vector3.ZERO
		return
	super(delta)
	if mood != Mood.FIGHT:
		glint = 0.0


func _go_away(delta: float) -> void:
	aiming = false
	low = false
	_think -= delta
	_react = maxf(_react - delta, 0.0)
	var h := game.hero.global_position
	var d := Vector2(h.x - global_position.x, h.z - global_position.z).length()
	_way_t -= delta
	if _way_t <= 0.0 or _way == Vector3.INF or _way.distance_to(global_position) < 2.0:
		_way_t = 3.0
		_way = _away_from(h)
	if _react > 0.0:
		want = Vector3.ZERO
	else:
		walk_to(_way, RUNS, delta, 1.2)
	_out = _out + delta if d > GONE and not game.in_view(chest(), 1.05) else 0.0
	if _out > 1.0:
		_out = -1000.0
		(game as Land).officers.escaped.call_deferred(self)


## Where the way leads farthest from the hero.
func _away_from(h: Vector3) -> Vector3:
	var best := global_position
	var score := -INF
	var away := ((global_position - h) * Vector3(1, 0, 1)).normalized()
	for a: float in [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4]:
		for r: float in [22.0, 13.0]:
			var p := global_position + away.rotated(Vector3.UP, a) * r
			if not game.data.is_free(p) or game.data.wet_at(p):
				continue
			var w := game.data.path(global_position, p)
			if w.is_empty():
				continue
			var k := Vector2(p.x - h.x, p.z - h.z).length() - w.size() * 0.12
			if k > score:
				score = k
				best = p
	return best


func _do_fight(delta: float) -> void:
	if habit == "eye":
		_shoot_from_afar(delta)
		return
	if habit == "wall":
		_walk_on(delta)
		return
	# He keeps behind his dogs and calls for more men, again and again, until somebody stops him.
	_whistle_t -= delta
	if _whistle_t <= 0.0 and whistle <= 0.0 and lost < 3.0:
		_whistle_t = 30.0 - 4.0 * rank
		whistle = 3.4
	super(delta)


func _forget(delta: float) -> bool:
	if foe == null or not foe.alive:
		super._do_fight(delta)
		return true
	if not _saw:
		lost += delta
	if not _shouted and _react <= 0.0:
		_shouted = true
		game.pass_word(self, last_seen, foe)
	if lost > 12.0:
		if foe == game.hero:
			game.seek(last_seen, 12.0)
		_change(Mood.SEARCH)
		return true
	if in_mag <= 0 and reloading <= 0.0:
		spare = maxi(spare, 75)
		reload()
	return false


func _turn_to(at: Vector3, delta: float, quick: float) -> float:
	var to := at - eye()
	aiming = true
	aim_yaw = lerp_angle(aim_yaw, yaw_of(to), 1.0 - exp(-quick * delta))
	aim_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.6)
	return Vector2(to.x, to.z).length()


## One place, one shot, another place. The light in his glass gives him away in time: move, and he misses.
func _shoot_from_afar(delta: float) -> void:
	if _forget(delta):
		return
	_nest_t -= delta
	var d := _turn_to(foe.chest() if _saw else last_seen + Vector3(0, 0.9, 0), delta, 8.0)
	if _react > 0.0:
		want = Vector3.ZERO
		glint = 0.0
		return
	if foe is Hero and shown <= 0.0 and d > 9.0 or lost > 4.0:
		glint = 0.0
		low = false
		aiming = false
		walk_to(last_seen, 3.6, delta, 8.0)
		return
	if _nest == Vector3.INF or _nest_t <= 0.0:
		_nest = _next_nest()
		_nest_t = 9.0
	if _nest.distance_to(global_position) > 1.4 and d > 4.0 and glint <= 0.0 and _nest_t > 4.0:
		low = false
		aiming = d < 9.0
		walk_to(_nest, 4.6, delta, 1.0)
		return
	want = Vector3.ZERO
	low = d > 7.0
	if d < 7.0 and _nest_t > 1.0:
		_nest_t = 0.0
	if not _saw or cool > 0.0 or reloading > 0.0 or busy > 0.0 or foe is Hero and not game.may_fire(self, foe) or figure.hold._aim < 0.8:
		glint = maxf(glint - delta * 0.6, 0.0)
		return
	if glint == 0.0:
		Sfx.at("glint", global_position, 2.0)
	glint += delta / (GLINT - 0.12 * rank)
	if glint < 1.0:
		return
	glint = 0.0
	focus = 1.0
	var miss := foe.speed_flat() * 1.5 + (1.0 if foe.ducked() else 0.0) + (7.0 if foe is Hero and (foe as Hero).slip > 0.0 else 0.0)
	if shoot_at(foe.chest() + Vector3(0, 0.05, 0), miss):
		cool = 1.6
		_nest = Vector3.INF


## Somewhere else at a good distance, with a free line, not across the hero's feet.
func _next_nest() -> Vector3:
	var best := global_position
	var score := -INF
	var from := last_seen
	for i in 12:
		var a := randf() * TAU
		var p := from + Vector3(cos(a), 0, sin(a)) * randf_range(13.0, 19.0)
		if not game.data.is_free(p) or game.data.wet_at(p):
			continue
		p = game.data.on_ground(p)
		var far := p.distance_to(global_position)
		if far < 5.0 or far > 24.0 or not game.ray(p + Vector3(0, 1.1, 0), from + Vector3(0, 1.1, 0), 1).is_empty():
			continue
		var side_ := absf(angle_difference(yaw_of(p - from), yaw_of(global_position - from)))
		var k := -far * 0.5 - absf(side_ - 0.8) * 5.0 + (3.0 if game.plain(p + Vector3.UP) else -6.0)
		if k > score:
			score = k
			best = p
	return best


## Straight at him, without hurry, firing all the way. His back is open, and so is he while he loads.
func _walk_on(delta: float) -> void:
	if _forget(delta):
		return
	low = false
	var d := _turn_to(foe.chest() if _saw else last_seen + Vector3(0, 0.9, 0), delta, 2.1 + 0.3 * rank)
	if bombs > 0:
		_bomb(d, delta)
		if busy > 0.0:
			want = Vector3.ZERO
			return
	if _react > 0.0 or reloading > 0.0:
		want = Vector3.ZERO
		return
	if d > (6.0 if _saw else 1.5):
		walk_to(last_seen, (1.7 + 0.15 * rank) if shown > 0.0 or not foe is Hero else 3.4, delta, 1.2)
	else:
		want = Vector3.ZERO
	_fire(d, delta)

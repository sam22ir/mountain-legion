class_name Comrade
extends Person
## One of ours. Follows, holds a place, and opens fire when it is time. Never dies by a stray round:
## he goes down on a knee and gets up again.

var fighting := false
var leader: Person = null
var offset := Vector3(-1.4, 0, 1.6)
var hold_at := Vector3.INF
var look_at_yaw := 0.0
var foe: Person = null
var gentle := false
## Holds his fire until the shooting has begun or he is told whom to take.
var quiet := false
var prey: Person = null
## Not one shot, whatever happens, until he is told otherwise.
var hold_fire := false
## 0..1: he shoots faster than well, to keep heads down.
var eager := 0.0
## What he was sent to do from the map: "", "wait", "watch" or "attack"; told: he has said that he is there.
var errand := ""
var told := false
## Someone who can be lost: when he goes down, he must be helped up before his time runs out.
var frail := false
## Seconds left while he lies there; below zero he is on his feet.
var bleed := -1.0
## He cannot run faster than this.
var legs := 5.9
## Bullets are flying: he keeps his head down.
var cower := false
var _down := 0.0
var _think := 0.0
var _peek := 0.0
var _far := 0.0
var _shots := 0


## Smaller for one who knows his gun.
func steady() -> float:
	return 1.0


func _ready() -> void:
	side = Side.REBEL


## True once he may be shot at; false for the unarmed.
func join(on: bool) -> void:
	fighting = on
	if on:
		add_to_group("shootable")
	elif is_in_group("shootable"):
		remove_from_group("shootable")


func near_miss(_by: Person) -> void:
	low = true
	_peek = 1.0


func take_hit(damage: float, _from: Vector3, _by: Person) -> void:
	if frail:
		if bleed >= 0.0:
			return
		hp -= damage * 0.42 * game.level("hurt")
		figure.play_upper(["hit_chest", "hit_l", "hit_r"].pick_random(), 1.4)
		Sfx.at("pain", global_position, -3.0)
		if hp <= 0.0:
			_go_down()
		return
	hp -= damage * 0.25
	figure.play_upper(["hit_chest", "hit_l", "hit_r"].pick_random(), 1.4)
	if hp <= 0.0:
		hp = max_hp
		_down = 6.0


func _go_down() -> void:
	hp = 0.0
	bleed = BLEEDS
	join(false)
	figure.stay("tired")
	want = Vector3.ZERO
	game.on_down(self)


const BLEEDS := 30.0


func help_up(back := 55.0) -> void:
	bleed = -1.0
	hp = back
	figure.stay("")


func think(delta: float) -> void:
	_think -= delta
	if bleed >= 0.0:
		bleed -= delta
		want = Vector3.ZERO
		low = true
		aiming = false
		if bleed < 0.0:
			game.on_bled(self)
		return
	if _down > 0.0:
		_down -= delta
		low = true
		aiming = false
		want = Vector3.ZERO
		return
	if prey and (not is_instance_valid(prey) or not prey.alive):
		prey = null
	if prey and gun != "" and not hold_fire:
		foe = prey
		if prey is Soldier and prey._duck > 0.25 and prey.global_position.distance_to(global_position) > 6.0 and _flank(delta):
			return
		if game.seen(eye(), prey) and prey.global_position.distance_to(global_position) < 21.0:
			_fight(delta)
		else:
			low = false
			aiming = false
			walk_to(prey.global_position, 3.6, delta, 3.0)
		return
	var lag := leader.global_position.distance_to(global_position) if leader and hold_at == Vector3.INF else 0.0
	if fighting and gun != "" and not hold_fire and (not quiet or game._heat > 0.05) and lag < 13.0:
		if _think <= 0.0:
			_think = 0.25
			_pick()
		if foe:
			_fight(delta)
			return
	aiming = false
	if hold_at != Vector3.INF:
		var far := hold_at.distance_to(global_position)
		if walk_to(hold_at, minf(4.2, legs) if far > 6.0 else 1.6, delta, 0.5):
			_yaw = lerp_angle(_yaw, look_at_yaw, 1.0 - exp(-4.0 * delta))
			low = fighting or cower
		else:
			low = false
	elif leader:
		var back := Basis(Vector3.UP, leader._yaw) * offset
		var spot := leader.global_position + back
		if not game.data.is_free(spot):
			spot = leader.global_position
		var d := spot.distance_to(global_position)
		_far = 1.0 if d > 2.2 else (0.0 if d < 0.9 else _far)
		# Two men never stand in one place: each goes on to his own.
		if d > 0.4 and _far < 0.5 and spot != leader.global_position and game.people.any(func(p: Person) -> bool: return p != self and p.alive and p is Comrade and p.global_position.distance_squared_to(global_position) < 0.36):
			_far = 1.0
		if _far > 0.5:
			walk_to(spot, clampf(d * 1.2, 1.6, legs) if not leader.low else 2.0, delta, 0.8)
		else:
			want = Vector3.ZERO
		low = leader.low or cower
	else:
		want = Vector3.ZERO


## His man keeps his head down because somebody shoots at him: this is the moment to get round his side.
func _flank(delta: float) -> bool:
	var to := (prey.global_position - game.hero.global_position) * Vector3(1, 0, 1)
	if to.length() < 5.0:
		return false
	var side_ := to.normalized().cross(Vector3.UP) * 6.5
	if side_.dot(global_position - prey.global_position) < 0.0:
		side_ = -side_
	var there := prey.global_position + side_
	if not game.data.is_free(there) or there.distance_to(global_position) < 1.5:
		return false
	low = false
	aiming = false
	walk_to(there, 4.6, delta, 1.2)
	return true


func _pick() -> void:
	foe = null
	var best := 30.0
	for p in game.people:
		if not p.alive or p is Beast or p.side == side and not (p is Stranger and p.bond == "foe" and p.foe == game.hero):
			continue
		var d := p.global_position.distance_to(global_position)
		if d < best and game.seen(eye() if not low else global_position + Vector3(0, 1.6, 0), p):
			best = d
			foe = p


func _fight(delta: float) -> void:
	want = Vector3.ZERO
	var to := foe.chest() - eye()
	aiming = true
	aim_yaw = lerp_angle(aim_yaw, yaw_of(to), 1.0 - exp(-7.0 * delta))
	aim_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.6)
	_peek -= delta
	if _peek <= 0.0:
		low = not low
		_peek = (randf_range(0.8, 1.5) if low else randf_range(1.4, 2.4)) * (1.0 if eager <= 0.0 else (0.4 if low else 1.8))
	if in_mag <= 0 and reloading <= 0.0:
		spare = 30
		reload()
		low = true
		_peek = 2.5
	if low or cool > 0.0 or figure.hold._aim < 0.85:
		return
	focus = 0.8
	# He leaves the hero work to do.
	if shoot_at(foe.chest(), 4.5 * steady() * lerpf(1.0, 1.35, eager)):
		_shots += 1
		if gun in ["smg", "lmg"]:
			# Short bursts.
			if _shots >= (9 if gun == "lmg" else 5):
				_shots = 0
				cool += randf_range(0.6, 1.3) * steady() * lerpf(1.0, 0.45, eager)
		else:
			cool += randf_range(0.5, 1.4) * steady() * lerpf(1.0, 0.4, eager)

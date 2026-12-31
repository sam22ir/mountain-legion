class_name Stranger
extends Comrade
## Somebody else who lives in the open land and carries all he owns. He may help, he may lie, he may shoot. For now the
## game plays him; a second player will stand in the same place and come through the same doors: hear_words(), his pack, his side.

enum Temper { KIND, WARY, KILLER }

var id := 0
var land: Land:
	get:
		return game as Land
var called := ""
## So many cigarettes win a careful man over.
const SMOKES := 4
## What he can do better than others: "", "medic", "scout" or "gunner".
var trade := ""
var temper := Temper.KIND
## "new", "calm" (they let each other be), "ally", "foe", "beaten" (gave up).
var bond := "new"
## What the hero has done for him, or to him.
var trust := 0
var bag := Bag.make(12)
## The road he follows: points, and where he is on it.
var trail := PackedVector2Array()
var trail_i := 0
## What stands over his head for a while.
var words := ""
var words_t := 0.0
## Seconds he has been plainly in the picture, as with soldiers.
var shown := 0.0
var met := false
## A killer who smiles: seconds until he shows what he is.
var mask := -1.0
## The place he holds or has come to take. Whoever has none walks the roads.
var post := Vector3.INF
var lost := 0.0
var last_seen := Vector3.INF
var _watch := 0.0
var _warned := 0.0
var _cover := Vector3.INF
var _cover_t := 0.0
var _saw := false
var _react := 0.0
var _rest := 0.0
var _burst := 0
var _hold_t := 0.0
var _duck := 0.0
var _flee := 0.0
## From where he runs; INF: from the hero.
var _from := Vector3.INF
## He has heard a shot: seconds he minds it, and where it was.
var _shot_t := 0.0
var _shot_at := Vector3.ZERO


func _ready() -> void:
	side = Side.OTHER
	fighting = true
	add_to_group("shootable")
	_think = randf() * 0.2


func say(key: String) -> void:
	words = Tr.t(key)
	words_t = 4.0
	land.speak(self, key)


func steady() -> float:
	return 0.55 if trade == "gunner" else 1.0


func aimed_at() -> bool:
	return game.hero.alive and game.hero.aiming and game.hero.target == self


# ---------------------------------------------------------------- what the hero says to him

func hear_words(key: String) -> void:
	if bleed >= 0.0 or not alive:
		return
	if has_meta("lying"):
		land.roadside.asked(self, key)
		return
	if has_meta("hidden"):
		return
	var h := game.hero
	met = true
	_watch = 0.0
	if bond == "foe":
		# Words are late now. Only one who is losing listens.
		if key in ["p_hands", "p_drop"] and hp < 45.0 and temper != Temper.KILLER:
			_give_up()
		elif key == "p_calm" and temper != Temper.KILLER and trust > -3 and randf() < 0.35:
			_calm("r_calm")
		return
	match key:
		"p_calm":
			if temper == Temper.KILLER:
				if mask < 0.0:
					mask = randf_range(5.0, 12.0)
				_calm("r_lie")
			else:
				_calm("r_calm")
		"p_ally":
			if bond == "ally":
				say("r_yes")
			elif bond == "beaten":
				say("r_no")
			elif temper == Temper.KILLER:
				mask = randf_range(4.0, 9.0)
				_calm("r_lie")
			elif not land.men.room():
				say("r_many")
			elif temper == Temper.KIND or trust >= 1 or land.front.fame >= Front.FAME_JOIN:
				# The careful ones come too once they have heard of him.
				join_hero()
				say("r_join")
			elif trust > -2 and land.pack.count("cigarettes") >= SMOKES:
				# A few cigarettes say more than many words.
				land.pack.take("cigarettes", SMOKES)
				game.hud.toast("- " + Items.label("cigarettes", SMOKES))
				trust = maxi(trust, 0) + 1
				join_hero()
				say("r_smoke")
			else:
				_calm("r_prove")
				game.hint("h_smoke")
		"p_hands":
			if bond == "ally":
				say("r_joke")
			elif aimed_at() and temper != Temper.KILLER:
				trust -= 1
				_give_up()
			elif temper == Temper.KILLER or randf() < 0.4:
				turn_on(h)
			else:
				say("r_no")
		"p_drop":
			if bond == "beaten":
				say("r_take")
				land.spill(self)
				_flee = 14.0
			elif bond != "ally" and aimed_at() and temper == Temper.KIND:
				_give_up()
			else:
				say("r_no")
		"p_follow":
			if bond == "ally":
				game.call_back(self)
				say("r_yes")
			else:
				say("r_no")
		"p_stay":
			if bond == "ally":
				game.call_off(self)
				hold_at = game.data.on_ground(global_position)
				look_at_yaw = h._yaw
				say("r_yes")
			else:
				_calm("r_calm")
		"p_food":
			_share()
		"p_help":
			if bond == "ally":
				game.call_back(self)
				say("r_yes")
			elif temper == Temper.KIND:
				var f: Person = _nearest_army()
				if f:
					foe = f
				say("r_yes")
			else:
				say("r_no")
		"p_army":
			trust += 1
			say("r_thanks")
		"p_bye":
			say("r_bye")
			if bond != "ally":
				bond = "calm"
				_rest = 0.0


func _calm(answer: String) -> void:
	bond = "calm"
	aiming = false
	foe = null
	_rest = 2.5
	say(answer)


func _share() -> void:
	if bond in ["foe", "beaten"] or (temper != Temper.KIND and trust < 1 and bond != "ally"):
		say("r_no")
		return
	for s: Array in bag.slots:
		if int(Items.of(s[0], "food")) > 0:
			var what: String = s[0]
			if land.pack.add(what, 1) == 0:
				bag.take(what, 1)
				say("r_eat")
				game.hud.toast("+ " + Items.label(what))
				Sfx.ui("take")
			return
	say("r_none")


func _give_up() -> void:
	bond = "beaten"
	foe = null
	aiming = false
	want = Vector3.ZERO
	figure.stay("tired")
	if gun != "":
		land.lay(gun, 1, global_position + forward() * 0.9, in_mag)
		arm("")
	_rest = 16.0
	say("r_beaten")


func join_hero() -> void:
	bond = "ally"
	side = Side.REBEL
	leader = game.hero
	hold_at = Vector3.INF
	frail = true
	foe = null
	aiming = false
	mask = -1.0
	quiet = true
	legs = 6.0
	hold_fire = land.men != null and land.men.calm
	# The first place at his side that nobody has: men come and go.
	var taken: Array = land.team().filter(func(c: Comrade) -> bool: return c != self).map(func(c: Comrade) -> Vector3: return c.offset)
	offset = Men.PLACES[-1]
	for at: Vector3 in Men.PLACES:
		if not at in taken:
			offset = at
			break
	land.on_joined(self)


func turn_on(p: Person) -> void:
	if bond == "ally" or bleed >= 0.0 or gun == "":
		_flee = 10.0
		return
	if bond == "foe" and foe == p:
		return
	bond = "foe" if p == game.hero else bond
	foe = p
	last_seen = p.global_position
	lost = 0.0
	mask = -1.0
	_react = randf_range(0.5, 1.1)
	figure.stay("")
	if p == game.hero:
		land.on_betrayed(self)


func near_miss(by: Person) -> void:
	_duck = maxf(_duck, 0.8)
	if by == game.hero and bond != "ally":
		_wronged(by)
	elif by and by.side == Side.ARMY and foe == null:
		foe = by


func _wronged(by: Person) -> void:
	trust -= 3
	if temper == Temper.KIND and hp > 60.0 and randf() < 0.5:
		_flee = 12.0
		say("r_stop")
	else:
		turn_on(by)


func take_hit(damage: float, from: Vector3, by: Person) -> void:
	if not alive:
		return
	if bond == "ally":
		super(damage, from, by)
		return
	hp -= damage * armour
	hurt.emit(self, from)
	if hp <= 0.0:
		_fall(from, by)
		return
	Sfx.at("pain", global_position, -4.0)
	figure.play_upper(["hit_chest", "hit_l", "hit_r"].pick_random(), 1.4)
	var t := stumble(from, by)
	_react = maxf(_react, t)
	cool = maxf(cool, t + 0.25)
	if by == game.hero:
		_wronged(by)
	elif by:
		foe = by
		last_seen = by.global_position


## A blow with the gun.
func dazed(from: Vector3) -> void:
	velocity += ((global_position - from) * Vector3(1, 0, 1)).normalized() * 3.0
	_react = maxf(_react, 1.15)
	cool = maxf(cool, 1.3)


## Shots. Whoever has no part in it gets down and looks where they came from; a gentle man who is close runs, a killer comes to see.
func hear_shot(at: Vector3, by: Person) -> void:
	if not alive or by == self or bleed >= 0.0 or foe != null or bond in ["ally", "beaten"] or _flee > 0.0 or by is Stranger and by.bond == bond and post != Vector3.INF:
		return
	var d := at.distance_to(global_position)
	_shot_at = at
	if temper == Temper.KIND and d < 20.0 and _shot_t <= 0.0:
		_flee = 4.5
		_from = at
		return
	_shot_t = maxf(_shot_t, randf_range(4.0, 6.5))


func _heed(delta: float) -> void:
	_shot_t -= delta
	var to := _shot_at - global_position
	var d := Vector2(to.x, to.z).length()
	aim_yaw = lerp_angle(aim_yaw, yaw_of(to), 1.0 - exp(-6.0 * delta))
	aim_pitch = 0.0
	aiming = gun != "" and temper != Temper.KIND
	if temper == Temper.KILLER and d > 17.0 and gun != "":
		low = false
		walk_to(_shot_at, 2.2, delta, 15.0)
		return
	low = true
	want = Vector3.ZERO
	if not aiming:
		_yaw = lerp_angle(_yaw, yaw_of(to), 1.0 - exp(-5.0 * delta))


# ---------------------------------------------------------------- what he does by himself

func _nearest_army() -> Person:
	var best := 27.0
	var out: Person = null
	for p in game.people:
		if p.alive and p.side == Side.ARMY:
			var d := p.global_position.distance_to(global_position)
			if d < best and game.seen(eye(), p):
				best = d
				out = p
	return out


func think(delta: float) -> void:
	words_t = maxf(words_t - delta, 0.0)
	if has_meta("lying") or has_meta("hidden"):
		# Beside a road (Roadside): he stays as he is until something happens.
		want = Vector3.ZERO
		low = has_meta("hidden")
		aiming = false
		return
	if bond == "ally":
		if not land.men.leads(self, delta):
			super(delta)
		return
	_think -= delta
	_react = maxf(_react - delta, 0.0)
	_duck = maxf(_duck - delta, 0.0)
	_flee = maxf(_flee - delta, 0.0)
	var h := game.hero
	var to := h.global_position - global_position
	var d := Vector2(to.x, to.z).length()
	if bond == "beaten":
		want = Vector3.ZERO
		_rest -= delta
		if _flee > 0.0 or _rest <= 0.0:
			figure.stay("")
			_run(delta)
		return
	if _flee > 0.0:
		_run(delta)
		return
	if _think <= 0.0:
		_think = 0.2
		_saw = false
		if foe and (not is_instance_valid(foe) or not foe.alive):
			foe = null
			if bond == "foe" and h.alive:
				foe = h
		if foe == null or (foe == h and randf() < 0.1):
			var a := _nearest_army()
			if a:
				foe = a
				last_seen = a.global_position
		if foe == null and bond == "foe" and gun != "" and _finds(h, to, d):
			# He had lost him, not forgiven him.
			foe = h
			lost = 0.0
			_react = randf_range(0.5, 1.1)
			figure.stay("")
		if foe:
			_saw = foe.global_position.distance_to(global_position) < 34.0 and not (foe.concealed() and d > 6.0) and game.seen(eye(), foe)
			if _saw:
				last_seen = foe.global_position
				lost = 0.0
	if mask > 0.0:
		mask -= delta
		# He waits for a turned back, but not for ever.
		var back := h.forward().dot(-Vector3(to.x, 0, to.z).normalized()) < 0.0
		if mask <= 0.0 and h.alive:
			if back or d < 9.0 or randf() < 0.02:
				turn_on(h)
			else:
				mask = 0.4
		if d < 22.0:
			# He stays about, as friendly as can be.
			_rest = maxf(_rest, 0.3)
	if foe:
		if gun == "":
			_flee = 8.0
			return
		_war(delta)
		return
	aiming = false
	low = false
	if d < 27.0 and h.alive and not met and game.plain(chest()) and absf(wrapf(yaw_of(to) - _yaw, -PI, PI)) < 1.9 and not h.concealed() and game.seen(eye(), h):
		_meet()
	if _shot_t > 0.0:
		_heed(delta)
		return
	if met and bond == "new" and d < 32.0 and h.alive:
		_stand_and_look(to, d, delta)
		return
	if _rest > 0.0:
		_rest -= delta
		want = Vector3.ZERO
		_yaw = lerp_angle(_yaw, yaw_of(to), 1.0 - exp(-4.0 * delta))
		return
	if post != Vector3.INF:
		_stand_guard(delta)
		return
	_travel(delta)


## An enemy he had lost comes into sight again.
func _finds(h: Hero, to: Vector3, d: float) -> bool:
	if not h.alive or h.concealed() and d > 6.0:
		return false
	var far := 27.0
	if h.exposed <= 0.0 and not land._lit(h.global_position):
		far *= lerpf(1.0, 0.46, land.land.gloom)
	return d < far and (d < 4.0 or absf(wrapf(yaw_of(to) - _yaw, -PI, PI)) < 1.9) and game.seen(eye(), h)


func on_the_way() -> bool:
	return post != Vector3.INF and post.distance_to(global_position) > 3.0


func _stand_guard(delta: float) -> void:
	if walk_to(post, 2.6 if post.distance_to(global_position) > 12.0 else 1.5, delta, 1.0):
		_yaw += sin(game.stats.time * 0.6 + id) * delta * 0.7


func _meet() -> void:
	met = true
	_watch = 0.0
	if land.ruse.on:
		# To him that is a man of the army.
		say("r_uniform")
		game.hint("h_uniform_folk")
		if temper == Temper.KIND or gun == "":
			_flee = 9.0
			_from = game.hero.global_position
			met = false
		else:
			turn_on(game.hero)
		return
	match temper:
		Temper.KIND: say("r_hello")
		Temper.WARY: say("r_who")
		_:
			if randf() < 0.45:
				turn_on(game.hero)
			else:
				say("r_hello")
				mask = randf_range(6.0, 13.0)
				bond = "calm"
				_rest = 7.0
	game.hint("h_phrase")


## He waits to hear what the other wants.
func _stand_and_look(to: Vector3, d: float, delta: float) -> void:
	_watch += delta
	want = Vector3.ZERO
	var wary := temper == Temper.WARY
	aiming = gun != "" and (wary and d < 20.0 or aimed_at())
	aim_yaw = lerp_angle(aim_yaw, yaw_of(to), 1.0 - exp(-7.0 * delta))
	aim_pitch = 0.0
	if not aiming:
		_yaw = lerp_angle(_yaw, yaw_of(to), 1.0 - exp(-5.0 * delta))
	if wary and d < 6.0:
		_warned += delta
		if _warned > 0.2 and _warned - delta <= 0.2:
			say("r_back")
		if _warned > 3.6:
			turn_on(game.hero)
	if aimed_at() and _watch > 5.0 and wary:
		turn_on(game.hero)
	if _watch > 11.0:
		bond = "calm"


func _travel(delta: float) -> void:
	if trail.is_empty():
		land.new_trail(self)
		want = Vector3.ZERO
		return
	var p := trail[trail_i]
	var at := Vector3(p.x + (id % 3 - 1) * 1.2, 0, p.y)
	if walk_to(at, 1.55, delta, 2.2) or _path.is_empty():
		_far += delta if _path.is_empty() else 0.0
		if not _path.is_empty() or _far > 1.2:
			_far = 0.0
			trail_i += 1
			if trail_i >= trail.size():
				trail = PackedVector2Array()
				trail_i = 0


func _run(delta: float) -> void:
	aiming = false
	low = false
	foe = null
	var away := global_position - (_from if _from != Vector3.INF else game.hero.global_position)
	away.y = 0
	var at := global_position + away.normalized() * 12.0
	if not game.data.is_free(at):
		at = global_position + away.normalized().rotated(Vector3.UP, 1.1) * 12.0
	walk_to(at, 5.4, delta, 1.0)
	if _flee <= 0.05:
		_from = Vector3.INF
		bond = "calm" if bond != "beaten" else "beaten"


func _war(delta: float) -> void:
	lost = 0.0 if _saw else lost + delta
	if lost > 11.0:
		foe = null
		if bond == "foe":
			met = true
		return
	var to := last_seen + Vector3(0, 1.1, 0) - eye()
	var d := Vector2(to.x, to.z).length()
	aiming = true
	aim_yaw = lerp_angle(aim_yaw, yaw_of(to), 1.0 - exp(-7.0 * delta))
	aim_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.6)
	if in_mag <= 0 and reloading <= 0.0:
		spare = maxi(spare, 30)
		reload()
	if _react > 0.0:
		want = Vector3.ZERO
		return
	if temper != Temper.KILLER and hp < 32.0:
		_flee = 14.0
		return
	# As with soldiers: he does not shoot from where the hero cannot see him.
	if (foe == game.hero and d > 4.5 and shown <= 0.0) or (d > 28.0 and not (_saw and _hold_t > 0.0)):
		low = false
		aiming = false
		walk_to(last_seen, 4.2, delta, 7.0)
		# No way there: he shoots from where he is.
		_hold_t = 4.0 if _path.is_empty() else 0.0
		return
	_hold_t = maxf(_hold_t - delta, 0.0)
	if lost > 3.0:
		low = false
		walk_to(last_seen, 2.8, delta, 1.5)
		return
	_cover_t -= delta
	if _cover_t <= 0.0:
		_cover = game.find_cover(self, last_seen)
		if _cover != Vector3.INF and _cover.distance_to(last_seen) > 24.0:
			# Too far off to hit anyone from.
			_cover = Vector3.INF
		_cover_t = randf_range(5.0, 9.0)
	var there := _cover != Vector3.INF and Vector2(_cover.x - global_position.x, _cover.z - global_position.z).length() < 0.7
	if _cover != Vector3.INF and not there:
		low = false
		aiming = d < 12.0
		walk_to(_cover, 4.2 if not aiming else 2.8, delta, 0.6)
	else:
		want = Vector3.ZERO
		_peek -= delta
		if _peek <= 0.0:
			_peek = randf_range(1.1, 2.0) if low else randf_range(1.0, 2.0)
			low = not low if there or d > 9.0 else false
		if _duck > 0.0 or reloading > 0.0:
			low = there or d > 9.0
	if low or not _saw or cool > 0.0 or reloading > 0.0 or busy > 0.0 or figure.hold._aim < 0.85:
		return
	if absf(wrapf(aim_yaw - yaw_of(foe.global_position - global_position), -PI, PI)) > 0.12:
		return
	if foe == game.hero and (shown < 0.4 or not game.plain(chest()) or not game.turn_to_fire(self)):
		return
	focus = 0.75
	if shoot_at(foe.chest(), game.level("miss") + d * 0.12 + foe.speed_flat() * 0.8 + (1.6 if foe.ducked() else 0.0)):
		if gun == "smg":
			_burst += 1
			if _burst >= 5:
				_burst = 0
				cool = randf_range(0.8, 1.4)
		else:
			cool += randf_range(0.35, 1.0)


func keep() -> Dictionary:
	return {"id": id, "called": called, "who": who, "temper": temper, "bond": bond if bond != "beaten" else "calm", "trust": trust, "trade": trade, "bag": bag.keep(), "gun": gun, "hp": hp, "met": met, "at": global_position, "trail": trail, "trail_i": trail_i, "stay": hold_at if bond == "ally" else Vector3.INF}

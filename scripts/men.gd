class_name Men
extends Node
## Those who walk with the hero in the open land: how many follow him, what each can do better than the others, and the orders they
## understand. Where they come from: people of the roads (Stranger), the cells of the fort (Sites), volunteers of the free villages (here).

const ORDERS := ["o_attack", "o_cover", "o_quiet", "o_follow", "o_stay"]
## What the hero must be known for until a fourth and a fifth man follow him.
const FAME := [3, 7]
const FEWEST := 3
## Hours until a village has another volunteer.
const NEXT := 40.0
## What the men of each village are good at. The others: whatever the dice say.
const FROM := {"cross": "medic", "high": "scout", "east": "gunner"}
const NAMES := ["Tewfik", "Said", "Ali", "Hacene", "Boualem", "Kaci", "Arezki", "Lounes", "Mustapha", "Farid", "Nadir", "Slim", "Hakim", "Younes", "Rezki", "Dahmane"]
const FACES := ["farmer", "drifter_a", "drifter_c", "drifter_b"]
## Places round the hero when they walk behind him.
const PLACES := [Vector3(-1.5, 0, 1.6), Vector3(1.5, 0, 1.8), Vector3(0.1, 0, 2.9), Vector3(-2.2, 0, 3.6), Vector3(2.1, 0, 3.8)]
## Worse to better, to know whether the gun in his pack is a better one.
const GUNS := ["", "pistol", "silent", "rifle", "scoped", "smg", "lmg"]
const COVER_FOR := 24.0
const EYES := 48.0
const HEAL := 35.0
const HEAL_REST := 15.0

var g: Land
## "", "attack" (they creep up and wait for his shot), "cover".
var plan := ""
var calm := false
## man -> whom he takes, where he goes.
var _marks := {}
var _spots := {}
var _left := 0.0
var _treat := {}
var _rest := 0.0
var _look := 0.0
var _told := {}
var _most := 0


func most() -> int:
	var n := FEWEST
	for f: int in FAME:
		n += 1 if g.front.fame >= f else 0
	return n


func count() -> int:
	return g.team().size() + g.away().size()


func room() -> bool:
	return count() < most()


## Somebody joins who was not on the roads: an entry of the crowd with a number from 100 on.
func enlist(who: Dictionary, at: Vector3, ally: bool, gun := "") -> Stranger:
	var id := 100
	for q in g.crowd:
		id = maxi(id, int(q.id) + 1)
	var q := {"id": id, "called": who.called, "who": who.who, "temper": Stranger.Temper.KIND, "bond": "ally" if ally else "calm", "trust": 4, "trade": who.trade, "bag": Bag.make(12, [["rags", 1]]).keep(), "gun": gun, "hp": 100.0 if gun != "" else 70.0, "met": true,
		"at": at, "trail": PackedVector2Array(), "trail_i": 0, "stay": Vector3.INF}
	g.crowd.append(q)
	g._silent = true
	q["man"] = g._stranger(q)
	g._silent = false
	return q.man


static func icon(trade: String) -> String:
	return {"medic": "medic", "scout": "eye", "gunner": "load"}.get(trade, "aim")


# ---------------------------------------------------------------- volunteers

func volunteer(z: String) -> Dictionary:
	var st: Dictionary = g.states[z]
	if st.own != "free":
		return {}
	if st.has("vol"):
		return st.vol
	if g.clock < float(st.get("vol_at", 0.0)):
		return {}
	var names := NAMES.duplicate()
	for q in g.crowd:
		names.erase(q.called)
	for o: String in g.states:
		if g.states[o].has("vol"):
			names.erase(g.states[o].vol.called)
	st["vol"] = {"called": names[g._rng.randi() % names.size()], "who": FACES[g._rng.randi() % FACES.size()], "trade": FROM.get(z, ["", "medic", "scout", "gunner"][g._rng.randi() % 4])}
	return st.vol


func at_hand(h: Vector3) -> Dictionary:
	if g.hunted():
		return {}
	for z: String in g._folk:
		var all: Array = g._folk[z]
		# The last who came out of the houses; the others have their own wishes (Front).
		if all.is_empty() or not is_instance_valid(all[-1]) or all[-1] == null or all[-1].global_position.distance_to(h) > 2.3:
			continue
		if all.any(func(c: Variant) -> bool: return is_instance_valid(c) and c != all[-1] and c.global_position.distance_to(h) < all[-1].global_position.distance_to(h)):
			return {}
		var v := volunteer(z)
		if v.is_empty():
			return {}
		if not room():
			g.hint("h_full")
			return {}
		return {"key": "do_recruit", "icon": icon(v.trade), "text": "%s, %s" % [v.called, Tr.t("trade_" + v.trade)], "do": recruit.bind(z)}
	return {}


func recruit(z: String) -> void:
	var v := volunteer(z)
	var all: Array = g._folk.get(z, [])
	if v.is_empty() or all.is_empty() or not room():
		return
	var at: Vector3 = all[-1].global_position
	g._put_away(all[-1])
	all.pop_back()
	g.states[z].erase("vol")
	g.states[z]["vol_at"] = g.clock + NEXT
	var s := enlist(v, at, true, "rifle" if g.front.arms(z) > 0 else "")
	s.say("r_join")
	g.hero.figure.play_upper("interact", 1.4)
	Sfx.ui("freed")
	g.hud.toast(Tr.t("joined") % v.called)
	g.hint("h_trade_" + v.trade if v.trade != "" else "h_orders_all")
	if s.gun == "":
		get_tree().create_timer(8.0, false).timeout.connect(func() -> void: g.hint("h_unarmed"))
	g.stats["recruits"] = int(g.stats.get("recruits", 0)) + 1
	g._save()


# ---------------------------------------------------------------- orders

func order(what: String) -> void:
	var team := g.team()
	if team.is_empty() and g.away().is_empty():
		Sfx.ui("dry")
		return
	Sfx.ui("tap")
	match what:
		"o_follow":
			_stop()
			for c in team:
				g.call_back(c)
			for q in g.away():
				g.call_back_far(q)
			g.hud.toast(Tr.t("ord_follow"))
		"o_stay":
			_stop()
			for c in team:
				g.call_off(c)
				c.hold_at = g.data.on_ground(c.global_position)
				c.look_at_yaw = g.hero._yaw
			g.hud.toast(Tr.t("ord_stay"))
		"o_quiet":
			calm = not calm
			for c in team:
				c.hold_fire = calm
				if calm:
					c.prey = null
			if calm:
				_stop()
			g.hud.toast(Tr.t("ord_quiet" if calm else "ord_free"))
		"o_attack":
			_attack(team)
		"o_cover":
			_cover(team)
	if team.size():
		(team[0] as Stranger).say("r_yes")


func _stop() -> void:
	if plan == "cover":
		for c in g.team():
			c.eager = 0.0
			c.hold_at = Vector3.INF
	plan = ""
	_marks.clear()
	_spots.clear()


## Enemies worth a bullet, the nearest to the hero first.
func enemies(far := 42.0) -> Array[Person]:
	var out: Array[Person] = []
	var h := g.hero.global_position
	for p in g.people:
		if p.alive and (p.side == Person.Side.ARMY or p is Stranger and p.bond == "foe") and p.global_position.distance_to(h) < far and not (p is Soldier and p.yielded):
			out.append(p)
	out.sort_custom(func(a: Person, b: Person) -> bool: return a.global_position.distance_squared_to(h) < b.global_position.distance_squared_to(h))
	return out


## Each takes another man, creeps to where he can hit him, and waits for the hero's shot.
func _attack(team: Array[Comrade]) -> void:
	_stop()
	var foes := enemies()
	var armed := team.filter(func(c: Comrade) -> bool: return c.gun != "" and c.bleed < 0.0)
	if foes.is_empty() or armed.is_empty():
		g.hud.toast(Tr.t("ord_nobody" if foes.is_empty() else "ord_unarmed"))
		return
	calm = false
	plan = "attack"
	_left = 40.0
	# The one he looks at is his own, unless there is only that one.
	var mine := g.hero.mark
	if foes.size() > 1 and mine != null:
		foes.erase(mine)
	var h := g.hero.global_position
	for i in armed.size():
		var c: Comrade = armed[i]
		var f := foes[i % foes.size()]
		g.call_off(c)
		c.hold_fire = false
		c.quiet = true
		c.hold_at = Vector3.INF
		_marks[c] = f
		var from := (h - f.global_position) * Vector3(1, 0, 1)
		var side := [0.55, -0.55, 0.95, -0.95, 0.2][i % 5] as float
		var spot := f.global_position + from.normalized().rotated(Vector3.UP, side) * clampf(from.length(), 9.0, 17.0)
		_spots[c] = g.open_spot(spot)
	var war := foes.any(func(f: Person) -> bool: return f is Soldier and f.mood == Soldier.Mood.FIGHT)
	if war:
		go()
	else:
		g.hud.toast(Tr.t("ord_attack") % armed.size())
		g.hint("h_attack")


## Now. The hero has fired, or somebody over there has noticed.
func go() -> void:
	if plan != "attack":
		return
	plan = ""
	for c: Comrade in _marks:
		if is_instance_valid(c) and c.alive:
			c.quiet = false
			if is_instance_valid(_marks[c]) and _marks[c].alive:
				c.prey = _marks[c]
	_marks.clear()
	_spots.clear()
	g.hud.toast(Tr.t("ord_go"))


## They get behind something and shoot fast at whoever shows himself, while the hero moves.
func _cover(team: Array[Comrade]) -> void:
	_stop()
	var armed := team.filter(func(c: Comrade) -> bool: return c.gun != "" and c.bleed < 0.0)
	if armed.is_empty():
		g.hud.toast(Tr.t("ord_unarmed"))
		return
	calm = false
	plan = "cover"
	_left = COVER_FOR
	var foes := enemies()
	var threat := foes[0].global_position if foes.size() else g.hero.global_position + g.hero.forward() * 20.0
	for c: Comrade in armed:
		g.call_off(c)
		c.hold_fire = false
		c.quiet = false
		c.eager = 1.0
		c.foe = null
		var at := g.find_cover(c, threat)
		c.hold_at = at if at != Vector3.INF and at.distance_to(c.global_position) < 11.0 else g.data.on_ground(c.global_position)
		c.look_at_yaw = Person.yaw_of(threat - c.global_position)
	g.hud.toast(Tr.t("ord_cover"))


## The hero has fired.
func shot() -> void:
	if plan == "attack":
		go()


# ---------------------------------------------------------------- every moment

func tick(dt: float) -> void:
	var team := g.team()
	_grow()
	_folk_names()
	if plan != "":
		_left -= dt
		if plan == "attack":
			for c: Variant in _marks.keys():
				if not is_instance_valid(c) or not c.alive or c.bleed >= 0.0:
					_marks.erase(c)
					continue
				if not is_instance_valid(_marks[c]) or not _marks[c].alive:
					go()
					return
				if _marks[c] is Soldier and _marks[c].mood == Soldier.Mood.FIGHT:
					go()
					return
		if _left <= 0.0 or team.is_empty() or plan == "cover" and team.all(func(c: Comrade) -> bool: return c.global_position.distance_to(g.hero.global_position) > 46.0):
			var was := plan
			for c in team:
				c.quiet = true
			_stop()
			if was == "cover":
				g.hud.toast(Tr.t("ord_follow"))
	_rest = maxf(_rest - dt, 0.0)
	_look -= dt
	if _look <= 0.0:
		_look = 1.0
		_scouts(team)
		_better_guns(team)


func _grow() -> void:
	var n := most()
	if _most and n > _most:
		g.glass.banner(Tr.t("more_men"), Tr.t("more_men_sub") % n)
	_most = n


func _folk_names() -> void:
	for z: String in g._folk:
		var all: Array = g._folk[z]
		if all.size() and is_instance_valid(all[-1]) and all[-1] is Comrade:
			var v := volunteer(z)
			for c: Variant in all:
				if is_instance_valid(c) and c.has_meta("called") and (c != all[-1] or v.is_empty()):
					c.remove_meta("called")
			if v.size():
				all[-1].set_meta("called", "%s, %s" % [v.called, Tr.t("trade_" + v.trade)])


## A scout sees what the hero does not: it is on the picture and on the small map.
func _scouts(team: Array[Comrade]) -> void:
	for c in team:
		var s := c as Stranger
		if s.trade != "scout" or s.bleed >= 0.0:
			continue
		var n := 0
		var first: Soldier = null
		for p in g.people:
			if p is Soldier and p.alive and not (p is Dog) and p.global_position.distance_to(s.global_position) < EYES * lerpf(1.0, 0.6, g.land.gloom) and g.seen(s.eye() + Vector3(0, 0.8, 0), p):
				if not g.scout.has(p):
					n += 1
					first = p
				g.scout.mark(p)
		if n and first.global_position.distance_to(g.hero.global_position) > 18.0 and g.clock - float(_told.get(s.id, -9.0)) > 0.4:
			_told[s.id] = g.clock
			s.words = Tr.t("r_seen") % n
			s.words_t = 3.5


func _better_guns(team: Array[Comrade]) -> void:
	for c in team:
		var s := c as Stranger
		if s.bleed >= 0.0 or s.seated or s.foe != null or s.reloading > 0.0:
			continue
		var best := ""
		for w: String in GUNS:
			if w != "" and s.bag.count(w) > 0 and rank(w, s) > rank(s.gun, s) and rank(w, s) > rank(best, s):
				best = w
		if best == "" and s.gun == "":
			for b in g.bodies:
				if String(b.gun) != "" and b.at.distance_to(s.global_position) < 5.0:
					best = b.gun
					b.gun = ""
					if is_instance_valid(b.who) and is_instance_valid(b.who.fallen_gun):
						b.who.fallen_gun.visible = false
					break
			if best != "":
				give(s, best)
			continue
		if best != "":
			s.bag.take(best, 1)
			if s.gun != "":
				s.bag.add(s.gun, 1)
			give(s, best)


## The machine gun is for a gunner; in other hands it is only heavy.
static func rank(w: String, s: Stranger) -> int:
	return 3 if w == "lmg" and s.trade != "gunner" else GUNS.find(w)


func give(s: Stranger, w: String) -> void:
	s.arm(w, -1, 60)
	s.figure.play_upper("interact", 1.4)
	Sfx.at("bolt", s.global_position + Vector3.UP, -4.0)
	g.hud.toast(Tr.t("armed_himself") % [s.called, Items.label(w)])


## True while a man does what his plan or his trade asks: then he does nothing else.
func leads(s: Stranger, delta: float) -> bool:
	if s.bleed >= 0.0 or s.seated:
		return false
	if s.trade == "medic" and _heals(s, delta):
		return true
	if plan == "attack" and _marks.has(s) and is_instance_valid(_marks[s]):
		var f: Person = _marks[s]
		var at: Vector3 = _spots[s]
		var d := Vector2(at.x - s.global_position.x, at.z - s.global_position.z).length()
		if d > 1.4 and not s.has_meta("there"):
			s.aiming = false
			s.low = f.global_position.distance_to(s.global_position) < 26.0
			s.walk_to(at, 2.3 if s.low else 4.4, delta, 1.0)
			if s._path.is_empty():
				s.set_meta("there", true)
		else:
			s.want = Vector3.ZERO
			s.low = true
			s.aiming = true
			var to := f.chest() - s.eye()
			s.aim_yaw = lerp_angle(s.aim_yaw, Person.yaw_of(to), 1.0 - exp(-7.0 * delta))
			s.aim_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.6)
		return true
	if s.has_meta("there"):
		s.remove_meta("there")
	return false


# ---------------------------------------------------------------- the medic

func _patient(m: Stranger) -> Person:
	for c in g.team():
		if c != m and c.bleed >= 0.0 and c.global_position.distance_to(m.global_position) < 30.0:
			return c
	if _rest > 0.0 or g._heat > 0.25 or rags(m) == 0:
		return null
	var h := g.hero
	if h.alive and g.riding == null and (h.hp < h.max_hp - 30.0 or g.bleeding) and h.global_position.distance_to(m.global_position) < 12.0:
		return h
	for c in g.team():
		if c.bleed < 0.0 and c.hp < 60.0 and c.global_position.distance_to(m.global_position) < 12.0:
			return c
	return null


func rags(m: Stranger) -> int:
	return m.bag.count("rags") + g.pack.count("rags")


func _heals(m: Stranger, delta: float) -> bool:
	var p := _patient(m)
	if p == null:
		if _treat.erase(m):
			m.figure.stop_actions()
		return false
	m.aiming = false
	if p.global_position.distance_to(m.global_position) > 1.5:
		_treat.erase(m)
		m.low = false
		m.walk_to(p.global_position, m.legs, delta, 1.1)
		return true
	m.want = Vector3.ZERO
	m._yaw = lerp_angle(m._yaw, Person.yaw_of(p.global_position - m.global_position), 1.0 - exp(-8.0 * delta))
	if not _treat.has(m):
		_treat[m] = 2.6
		m.figure.play_full("kneel_work", 1.0)
		Sfx.at("bandage", m.global_position, -3.0)
	_treat[m] -= delta
	if _treat[m] > 0.0:
		return true
	_treat.erase(m)
	m.figure.stop_actions()
	if p is Comrade and p.bleed >= 0.0:
		p.help_up(60.0)
		(p as Comrade).join(true)
		g.hud.toast(Tr.t("medic_up") % [m.called, g.called(p)])
		return true
	if m.bag.take("rags", 1) == 0:
		g.pack.take("rags", 1)
		g._even(true)
	_rest = HEAL_REST
	p.hp = minf(p.hp + HEAL, p.max_hp)
	if p == g.hero:
		g.bleeding = false
		g.hud.toast(Tr.t("medic_did") % m.called)
	return true


## For the glass: [name, picture of his trade, how well he is 0..1, seconds left when he is down or -1, waits, far away].
func list() -> Array:
	var out := []
	for c in g.team():
		var s := c as Stranger
		out.append([s.called, icon(s.trade), clampf(s.hp / s.max_hp, 0.0, 1.0), ceili(s.bleed) if s.bleed >= 0.0 else -1, s.hold_at != Vector3.INF or plan == "attack" and _marks.has(s), false, s.gun == ""])
	for q in g.away():
		out.append([q.called, icon(q.get("trade", "")), clampf(float(q.hp) / 100.0, 0.0, 1.0), -1, true, true, q.gun == ""])
	return out

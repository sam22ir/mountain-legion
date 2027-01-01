class_name Land
extends Game
## The open land: a square kilometre with an army in it, other people who may be friends or not, hunger, thirst, cold, and a camp
## that has to stay hidden. Village by village it can be freed; whoever falls loses what he carried.
## One player for now. What a second one will do goes through the same calls: say_phrase(), pack, team(), spill().

const FILE := "user://land.dat"
const PHRASES := ["p_calm", "p_ally", "p_hands", "p_drop", "p_follow", "p_stay", "p_food", "p_help", "p_army", "p_bye"]
const NAMES := ["Rabah", "Slimane", "Amar", "Tahar", "Belkacem", "Kamel", "Djamel", "Hocine", "Mokhtar", "Nacer", "Brahim", "Aissa", "Salem", "Omar", "Larbi", "Ferhat"]
const FACES := ["drifter_a", "drifter_b", "drifter_c", "farmer", "drifter_a", "drifter_c"]
const CROWD := 14
## Who stands on each spot of a place, by its kind.
const POSTS := {
	"village": [["soldier", "rifle"], ["sergeant", "smg"], ["soldier", "rifle"], ["soldier", "rifle"], ["grenadier", "rifle"], ["officer", "smg"], ["soldier", "rifle"]],
	"post": [["soldier", "rifle"], ["sergeant", "smg"], ["soldier", "rifle"]],
	"town": [["soldier", "rifle"], ["soldier", "rifle"], ["sergeant", "smg"], ["soldier", "rifle"], ["grenadier", "rifle"], ["officer", "smg"], ["soldier", "rifle"], ["gunner", "lmg"]],
	"fort": [["soldier", "rifle"], ["soldier", "rifle"], ["gunner", "lmg"], ["soldier", "smg"], ["sergeant", "smg"], ["soldier", "rifle"], ["grenadier", "rifle"], ["officer", "smg"], ["soldier", "rifle"], ["soldier", "rifle"]],
	"quarry": [["soldier", "rifle"], ["sergeant", "smg"], ["soldier", "rifle"], ["soldier", "rifle"], ["soldier", "smg"]],
	"base": [["gunner", "lmg"], ["soldier", "rifle"], ["officer", "smg"], ["soldier", "smg"], ["grenadier", "rifle"], ["soldier", "rifle"], ["sergeant", "smg"], ["soldier", "rifle"]],
}
const TOWERS := {"base": [Vector3(268, 4.42, -271), Vector3(130, 4.42, -274), Vector3(390, 4.42, -274), Vector3(130, 4.42, -346), Vector3(390, 4.42, -346)], "fort": [Vector3(10, 4.42, -327)]}
## Kinds of places the army holds at the beginning.
const HELD := ["village", "town", "base", "post", "fort", "quarry"]
## The night is short and the day is long: seconds for one hour.
const DAY_HOUR := 88.0
const NIGHT_HOUR := 38.0
## So many of another band hold a place they took.
const BAND := 3
## Seconds the attackers must stand at the flag, with the hero away from it, to take the place.
const TAKE := 40.0
## The army watches so many roads at a time, each choice for so many hours.
const WATCHED := 3
const WATCH_FOR := 48.0
const PLACE_NAMES := ["harbour", "west", "cross", "east", "high", "town", "base", "fort", "quarry", "mill", "cave", "light", "fall"]

var glass: LandHud
var land: LandStage
var ground: LandData
## Hours since he came here.
var clock := 8.0
var pack := Bag.make(12)
var worn := {}
## Guns he has made better at the workbench: which -> 1 or 2.
var fine := {}
## What can be looked through under the open sky, by squares of 16 m.
var outside := {}
var food := 80.0
var water := 80.0
var warm := 100.0
var states := {}
## {at, yaw, chest: Bag}, or empty.
var camp := {}
var rides: Array[Ride] = []
var riding: Ride = null
var crowd: Array[Dictionary] = []
var piles: Array[Dictionary] = []
var drops: Array[Dictionary] = []
## Found once and gone until the shelves fill again: id to the day it was taken.
var emptied := {}
## An attack on its way: {zone, by, left, on}.
var war := {}
## The phrase over the hero's own head.
var words := ""
var words_t := 0.0
var place := ""
## The region he is in, as he last heard its name, and how long he has been in another.
var _part := -1
var _part_t := 0.0
var killer := ""
var _seen_spare := 0
var _seen_gun := ""
var _seen_nades := 0
var _seen_rags := 0
var _spots: Array[Dictionary] = []
var _queue: Array[Callable] = []
var _queue_t := 0.0
var _tick := 0.0
var _slow := 0.0
var _save_t := 45.0
var _fire_node: Node3D
var _fire_sound: AudioStreamPlayer3D
var _camp_nodes: Array[Node] = []
var _parked: Array[Dictionary] = []
var _patrol_t := 70.0
var _meet_t := 75.0
var _rng := RandomNumberGenerator.new()
var _blood_t := 0.0
var _flags := {}
var _wells := []
## Street lamps, and the few real lights that go to the nearest of them.
var _lamps: Array[Vector3] = []
var _bulbs: Array[OmniLight3D] = []
var _wet_t := 0.0
var _last_day := 0
var _folk := {}
var _starting := true
var convoy: Convoy
var market: Market
var camping: Camp
var search: Search
var front: Front
var weather: Weather
## The stolen uniform, what lies hidden in the ground, and the binoculars.
var ruse: Ruse
var traps: Traps
var scout: Scout
var sites: Sites
var men: Men
## The three officers with a name, and what waits beside the roads.
var officers: Officers
var roadside: Roadside
## Game to shoot, a fire to cook on, and the fish at the piers.
var wild: Wild
var kitchen: Kitchen
var fishing: Fishing
## Woodpiles and crates that can be broken up, and the one at hand: {at, id, n}.
var _woods: Array[Dictionary] = []
var _wood := {}
## One small thing nobody finds on him: [what, how many], or empty.
var pocket: Array = []
## What a smuggler told him of: a buried chest, as one of the piles; and how many hold a place, until when.
var stash := {}
var spies := {}
## The place he is told to free next.
var aim_zone := ""
var _silent := false


static func read() -> Dictionary:
	return Keep.read(FILE)


# ---------------------------------------------------------------- the beginning

func start(s: Stage, h: Hud, saved: Dictionary) -> void:
	land = s as LandStage
	ground = s.data as LandData
	chapter = 0
	glass = h as LandHud
	_rng.randomize()
	super(s, h, saved)


func _films() -> Cine:
	return Cine.new()


func _fires() -> void:
	pass


func _besides(_saved: Dictionary) -> void:
	pass


func _supply_list() -> void:
	_supplies = []


## The shape of the land changes now and then. An older save is set down on the new one: what lay on a spot that is rock now moves aside.
const SHAPE := 3


func _onto(p: Vector3, wide := 0, up := 0.0) -> Vector3:
	var c := ground.cell(p)
	for r in 60:
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var q := (c + Vector2i(x, y)).clamp(Vector2i(4, 4), ground.size - Vector2i(5, 5))
				var here := Vector3(ground.origin.x + q.x, 0, ground.origin.y + q.y) if r > 0 else Vector3(p.x, 0, p.z)
				var y0 := data.height(here.x, here.z)
				var good := true
				for a in range(-wide, wide + 1):
					for b in range(-wide, wide + 1):
						var w := (q + Vector2i(a, b)).clamp(Vector2i.ZERO, ground.size - Vector2i.ONE)
						if ground.blocked[w.y * ground.size.x + w.x] != 0 or absf(data.height(here.x + a, here.z + b) - y0) > 1.2:
							good = false
							break
					if not good:
						break
				if good:
					return data.on_ground(here) + Vector3(0, up, 0)
	return data.on_ground(p) + Vector3(0, up, 0)


func _reshape(saved: Dictionary) -> void:
	if saved.is_empty() or int(saved.get("shape", 1)) >= SHAPE:
		return
	if saved.has("at"):
		saved["at"] = _onto(saved.at)
	if saved.has("camp"):
		saved.camp["at"] = _onto(saved.camp.at, 3)
	for q: Dictionary in saved.get("piles", []):
		q["at"] = _onto(q.at)
	for q: Dictionary in saved.get("rides", []):
		if not q.get("gone", false):
			q["at"] = _onto(q.at, 1, 0.3)
	for q: Dictionary in saved.get("crowd", []):
		if q.get("at") is Vector3:
			q["at"] = _onto(q.at)
	for q: Dictionary in saved.get("traps", []):
		q["at"] = _onto(q.at)
	saved["shape"] = SHAPE


func _people(saved: Dictionary) -> void:
	_reshape(saved)
	if saved.get("won", false):
		saved = Front.renew(saved)
		stats = saved.stats
	clock = saved.get("clock", 8.0)
	_last_day = int(clock / 24.0)
	emptied = saved.get("emptied", {})
	states = saved.get("states", {})
	for z: String in ground.zones:
		if not states.has(z):
			states[z] = {"own": "army" if ground.zones[z].kind in HELD else "none", "dead": {}, "gift": -9}
	ruse = Ruse.new()
	ruse.g = self
	add_child(ruse)
	traps = Traps.new()
	traps.g = self
	add_child(traps)
	scout = Scout.new()
	scout.g = self
	add_child(scout)
	weather = Weather.new()
	weather.g = self
	weather.seed_ = int(saved.get("sky", _rng.randi() % 100000))
	add_child(weather)
	_wells = _all_of("well") + _all_of("fountain")
	for t: Array in _all_of("street_lamp"):
		_lamps.append(Vector3(t[1], t[2] + 3.4, t[3]))
	for i in 4:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.38)
		l.omni_range = 9.5
		l.omni_attenuation = 1.2
		l.visible = false
		add_child(l)
		_bulbs.append(l)
	for t: Array in _all_of("flag"):
		var z := ground.zone_at(Vector3(t[1], 0, t[3]), 4.0)
		if z != "":
			_flags[z] = Vector3(t[1], t[2], t[3])
	men = Men.new()
	men.g = self
	add_child(men)
	front = Front.new()
	front.g = self
	add_child(front)
	front.back(saved.get("front", {}))
	officers = Officers.new()
	officers.g = self
	add_child(officers)
	officers.back(saved.get("officers", {}))
	roadside = Roadside.new()
	roadside.g = self
	add_child(roadside)
	roadside.back(saved.get("roadside", {}))
	wild = Wild.new()
	wild.g = self
	add_child(wild)
	kitchen = Kitchen.new()
	kitchen.g = self
	add_child(kitchen)
	kitchen.back(saved.get("kitchen", {}))
	fishing = Fishing.new()
	fishing.g = self
	add_child(fishing)
	fishing.back(saved.get("fishing", {}))
	fishing.find()
	for z: String in _flags:
		_banner(z)
	for w: String in ["woodpile", "crate_wood"]:
		for t: Array in _all_of(w):
			_woods.append({"at": Vector3(t[1], t[2], t[3]), "id": "wood_%d_%d" % [t[1], t[3]], "n": 4 if w == "woodpile" else 2})
	search = Search.new()
	search.g = self
	add_child(search)
	search.back(saved.get("stores", {}))
	for id: String in search.stores:
		land.opened[id] = true
	search.unlocked = saved.get("unlocked", {})
	search.seen_locks = saved.get("seen_locks", {})
	for t: Array in ground.outdoor:
		var info: Dictionary = Boxes.OUTSIDE[t[0]]
		var o := Vector3(t[1], t[2], t[3])
		var k := Vector2i(floori(o.x / 16.0), floori(o.z / 16.0))
		if not outside.has(k):
			outside[k] = []
		outside[k].append({"id": "o_%d_%d" % [roundi(o.x), roundi(o.z)], "what": t[0], "table": info.table, "at": o, "front": o, "top": o + Vector3(0, info.top, 0), "turn": deg_to_rad(t[4]), "half": Vector2(t[5], t[6]), "parts": [], "open": false})
	camping = Camp.new()
	camping.g = self
	add_child(camping)
	land.set_hour(clock)
	if saved.has("camp"):
		var c: Dictionary = saved.camp
		camp = {"at": c.at, "yaw": c.yaw, "chest": Bag.back(c.chest), "built": c.get("built", []), "guards": c.get("guards", [])}
	for q: Dictionary in saved.get("piles", []):
		piles.append({"at": q.at, "bag": Bag.back(q.bag), "t": q.t, "mine": q.get("mine", false), "stash": q.get("stash", false), "buried": q.get("buried", false)})
		if q.get("stash", false):
			stash = piles[-1]
	var wake: String = saved.get("wake", "")
	var renewed: bool = saved.get("renewed", false)
	var fresh: bool = (wake != "" or not saved.has("at")) and not renewed
	var at: Vector3 = saved.get("at", _beach())
	if (wake == "camp" or renewed) and camp.size():
		at = camp.at + Basis(Vector3.UP, camp.yaw) * Vector3(0, 0, 2.2)
	elif wake == "den" and saved.get("sites", {}).has("den"):
		at = data.on_ground(Vector3(ground.zones.cave.at[0], 0, float(ground.zones.cave.at[1]) + 2.0))
	elif wake != "" and _flags.has(wake):
		at = _flags[wake] + Vector3(1.5, 0, 2.0)
	elif fresh:
		at = _beach()
	land.settle(at)
	# People are set down by how high above the ground they stand, not above the sea.
	_make_hero({}, Vector3(at.x, clampf(at.y - data.height(at.x, at.z), 0.0, 3.0), at.z), 0.0)
	hero.guns = {}
	hero.grenades = 0
	hero.bandages = 0
	pack.room = 12
	if fresh:
		var first := not saved.has("clock")
		pack = Bag.make(12, [["bread", 1], ["flask", 1], ["rags", 2]])
		if camp.is_empty():
			pack.add("tent", 1)
		if first:
			pack.add("rounds", 12)
			hero.give("rifle", 0)
			hero.in_mag = 5
		else:
			# Never again with empty hands: an old revolver somebody left him.
			pack.add("rounds_smg", 12)
			hero.give("pistol", 0)
			hero.in_mag = 6
		# The deep pouch counts here too.
		pack.add("rags", int(Gear.of("pouch", [0, 1, 1])))
		if Gear.step("pouch"):
			pack.add("grenade", int(Gear.of("pouch", [0, 1, 2])))
		food = 80.0
		water = 80.0
		warm = 100.0
	else:
		pack = Bag.back(saved.pack)
		worn = saved.get("worn", {})
		ruse.back(saved.get("guise", {}))
		fine = saved.get("fine", {})
		food = saved.food
		water = saved.water
		warm = saved.warm
		bleeding = saved.get("bleeding", false)
		hero.hp = saved.hp
		for k: String in saved.guns:
			hero.guns[k] = {"mag": saved.guns[k], "spare": 0}
		if hero.guns.size():
			hero.equip(saved.gun if hero.guns.has(saved.gun) else hero.guns.keys()[0])
	_even(true)
	if saved.has("rides"):
		_parked.assign(saved.rides)
	else:
		for v: Array in ground.vehicles:
			var k: String = v[0]
			_parked.append({"kind": k, "at": data.on_ground(Vector3(v[1], 0, v[2])) + Vector3(0, 0.3, 0), "yaw": _rng.randf() * TAU, "fuel": float(Ride.KINDS[k].tank) * _rng.randf_range(0.25, 0.7)})
	for i in _parked.size():
		_parked[i]["id"] = i
	for q: Dictionary in saved.get("crowd", []):
		crowd.append(q)
	while crowd.size() < CROWD:
		crowd.append(_newcomer(crowd.size(), at))
	pocket = saved.get("pocket", [])
	spies = saved.get("spies", {})
	_make_spots()
	if camp.size():
		_raise_camp()
	for q in piles:
		_show_pile(q)
	traps.back(saved.get("traps", []))
	sites = Sites.new()
	sites.g = self
	add_child(sites)
	sites.back(saved.get("sites", {}))
	convoy = Convoy.new()
	convoy.g = self
	add_child(convoy)
	convoy.back(saved.get("convoy", {}))
	# Now, not in the middle of the day it first sets out: it takes a moment.
	convoy._net()
	market = Market.new()
	market.g = self
	add_child(market)
	market.back(saved.get("market", []))
	var w: Dictionary = saved.get("war", {})
	if w.size() and _flags.has(w.zone) and states[w.zone].own == "free":
		# If they were already there, they come again: a moment to get ready.
		war = {"zone": w.zone, "by": w.by, "left": maxf(w.left, 15.0), "on": false}
		if w.get("last", false):
			war["last"] = true
			war["wave"] = w.get("wave", 0)
			war.left = maxf(w.left, 40.0)
	if saved.get("riding", -1) >= 0 and not fresh:
		_wheels(true)
		for r in rides:
			if r.id == saved.riding:
				_get_on(r)


func _beach() -> Vector3:
	var c := ground.nearest_free(ground.cell(Vector3(ground.marks.camp.x, 0, ground.marks.camp.y))) if ground.inside(ground.cell(Vector3(ground.marks.camp.x, 0, ground.marks.camp.y))) else ground.cell(Vector3(ground.marks.camp.x, 0, ground.marks.camp.y))
	return data.on_ground(Vector3(ground.origin.x + c.x, 0, ground.origin.y + c.y))


func _all_of(what: String) -> Array:
	var out := []
	for k: String in ground.things:
		for t: Array in ground.things[k]:
			if t[0] == what:
				out.append(t)
	return out


func _begin(_n: int, _fresh := false) -> void:
	step = 1
	_goal_now()
	_starting = false
	await _wait(1.5)
	if front.season > 1 and int(clock / 24.0) == int(front.began / 24.0) and clock - front.began < 1.0:
		glass.banner(Tr.t("season") % front.season, Tr.t("season_sub"))
		await _wait(6.0)
	hint("h_land")
	await _wait(9.0)
	hint("h_chart")
	await _wait(9.0)
	if camp.is_empty():
		hint("h_tent")
	await _wait(9.0)
	hint("h_phrase")
	if market._new:
		await _wait(10.0)
		hint("h_friend")


func _goal_now() -> void:
	goal_at = Vector3.INF
	if war.get("last", false):
		hud.set_goal(Tr.t("g_last") % [int(war.wave) + 1, Front.WAVES.size(), int(maxf(war.left, 0.0)) / 60, int(maxf(war.left, 0.0)) % 60] if not war.on else (Tr.t("g_taking") % [Tr.t("z_base"), ceili(TAKE - war.held)] if war.held > 1.0 else Tr.t("g_last_on") % [int(war.wave) + 1, Front.WAVES.size()]))
		goal_at = _flags.base
		return
	if war.size():
		hud.set_goal(Tr.t("g_war") % [Tr.t("z_" + war.zone), int(maxf(war.left, 0.0)) / 60, int(maxf(war.left, 0.0)) % 60] if not war.on else (Tr.t("g_taking") % [Tr.t("z_" + war.zone), ceili(TAKE - war.held)] if war.held > 1.0 else Tr.t("g_hold") % Tr.t("z_" + war.zone)))
		goal_at = _flags[war.zone]
		return
	# The nearest place that is not free yet; no arrow, only its name: finding it is the game.
	var best := INF
	var who := ""
	for z: String in _flags:
		if states[z].own != "free":
			var d: float = _flags[z].distance_to(hero.global_position)
			if d < best:
				best = d
				who = z
	aim_zone = who
	hud.set_goal(Tr.t("g_free") % Tr.t("z_" + who) if who != "" else Tr.t("g_all_free"))
	if who != "" and best < 70.0 and _left_in(who) == 0:
		goal_at = _flags[who]
		hud.set_goal("g_flag")


func side_line() -> String:
	if convoy and convoy.active():
		return convoy.words()
	if sites and sites.side_line() != "":
		return sites.side_line()
	if front and front.side_line() != "":
		return front.side_line()
	var n := 0
	for z: String in _flags:
		n += 1 if states[z].own == "free" else 0
	return Tr.t("free_count") % [n, _flags.size()]


# ---------------------------------------------------------------- the army's places

func _make_spots() -> void:
	for z: String in ground.zones:
		var q: Dictionary = ground.zones[z]
		if not POSTS.has(q.kind):
			continue
		var n := 0
		for p: Array in q.spots:
			_spots.append({"zone": z, "i": n, "at": Vector3(p[0], 0, p[1]), "man": null, "dog": null})
			n += 1
		if TOWERS.has(z):
			for t: Vector3 in TOWERS[z]:
				_spots.append({"zone": z, "i": n, "at": t, "man": null, "dog": null, "tower": true})
				n += 1
		if _flags.has(z):
			# For those a convoy brings.
			for k in Convoy.MOST:
				_spots.append({"zone": z, "i": n + k, "at": open_spot(_flags[z] + Vector3(7.0, 0, 0).rotated(Vector3.UP, k * 2.1 + 0.6)) * Vector3(1, 0, 1), "man": null, "dog": null, "extra": k})


func _left_in(z: String) -> int:
	var n := 0
	for s in _spots:
		if s.zone == z and _manned(s) and not states[z].dead.has(s.i):
			n += 1
	return n


## The army fills every spot of a place, another band only the first few.
func _manned(s: Dictionary) -> bool:
	var own: String = states[s.zone].own
	if own == "army":
		if s.zone == "base" and not s.has("tower") and not s.has("extra") and front.thin(int(s.i)):
			return false
		return not s.has("extra") or int(s.extra) < int(states[s.zone].get("extra", 0))
	return own == "other" and int(s.i) < BAND


## Men stand up in the places the hero comes near, and are put away again when he is far.
func _garrisons() -> void:
	var h := hero.global_position
	for s in _spots:
		var st: Dictionary = states[s.zone]
		var d := Vector2(h.x - s.at.x, h.z - s.at.z).length()
		if scout.on:
			d = minf(d, Vector2(scout.at.x - s.at.x, scout.at.z - s.at.z).length() + 8.0)
		var man: Variant = s.man
		if man != null and is_instance_valid(man):
			if d > 84.0 * minf(wider(), 1.4) and far_from_eye(man.global_position) > 70.0 * minf(wider(), 1.5) and not marked(man) and not (man.mood == Soldier.Mood.FIGHT if man is Soldier else man.foe != null):
				_put_away(man)
				if s.dog and is_instance_valid(s.dog):
					_put_away(s.dog)
				s.man = null
				s.dog = null
		elif _manned(s) and not st.dead.has(s.i) and d < (56.0 if not _starting else 50.0) * minf(wider(), 1.6) and (d > 30.0 * (2.5 if wider() > 1.0 else 1.0) or _starting or not in_view(data.on_ground(s.at) + Vector3.UP, 1.1)):
			s.man = false
			_queue.append(_stand_up.bind(s))


func _stand_up(s: Dictionary) -> void:
	if s.man is Object and is_instance_valid(s.man):
		return
	if not _manned(s):
		# The place has changed hands while he was waiting for his turn.
		s.man = null
		return
	var z: Dictionary = ground.zones[s.zone]
	if states[s.zone].own == "other":
		# Another band holds it: three of them, and they do not talk.
		var o := _stranger({"id": 900 + s.i, "called": NAMES[(s.i * 5 + s.zone.length()) % NAMES.size()], "who": FACES[s.i % FACES.size()], "temper": Stranger.Temper.KILLER, "bond": "foe", "trust": -5, "bag": [12, [["rounds", 10], ["rags", 1]]], "gun": "smg" if s.i == 0 else "rifle", "hp": 100.0, "met": true, "at": data.on_ground(s.at), "trail": PackedVector2Array(), "trail_i": 0, "stay": Vector3.INF})
		o.set_meta("spot", [s.zone, s.i])
		o.post = data.on_ground(s.at)
		s.man = o
		return
	var kinds: Array = POSTS[z.kind]
	var k: Array = kinds[int(s.i) % kinds.size()]
	if s.zone == "harbour":
		# The first place anyone finds: young men, bored.
		k = ["soldier", "rifle"]
	var look := _rng.randf() * TAU
	if s.has("tower"):
		var t := _soldier(s.at, [], look)
		t.fixed = true
		t.id = "%s|%d" % [s.zone, s.i]
		s.man = t
		return
	var pts: Array[Vector3] = []
	if k[0] != "gunner" and _rng.randf() < 0.75:
		pts.append(s.at)
		for q: Array in z.spots:
			var p := Vector3(q[0], 0, q[1])
			var d := p.distance_to(s.at)
			if d > 5.0 and d < 30.0 and pts.size() < 3 and _rng.randf() < 0.6:
				pts.append(p)
	var chief := officers.at_post(s.zone, s.i)
	var m: Soldier = officers.make(chief, s.at, pts, look) if chief != "" else _soldier(s.at, pts, look, k[1], k[0], _rng.randf_range(3.0, 7.0))
	m.id = "%s|%d" % [s.zone, s.i]
	m.squad = ""
	s.man = m
	if chief == "hound" or (z.kind == "fort" and s.i == 5) or (z.kind == "base" and int(s.i) % 6 == 5) or (z.kind == "town" and s.i == 11) or (s.zone in ["high", "east"] and s.i == 2) or (s.zone in ["west", "cross"] and s.i == 2 and front.level("night") > 0) or (s.zone in ["west", "cross", "high", "east"] and s.i == 5 and front.level("night") > 1):
		s.dog = _dog(m)


## Leaves the world without dying. Nobody may go on thinking of him.
func _put_away(p: Person) -> void:
	people.erase(p)
	for q in people:
		if q is Soldier:
			if q.foe == p:
				q.foe = null
			if q.dog == p:
				q.dog = null
		elif q is Comrade:
			if q.foe == p:
				q.foe = null
			if q.prey == p:
				q.prey = null
	if hero.mark == p:
		hero.mark = null
	if hero.target == p:
		hero.target = null
	if hero.locked == p:
		hero._lock(null)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.visible = false
	# A round of his may still be flying.
	get_tree().create_timer(4.0).timeout.connect(p.queue_free)


## Sooner or later the army fills its ranks again, unless the place is free.
func _refill() -> void:
	for z: String in states:
		if states[z].own != "army":
			continue
		var c: Array = ground.zones[z].at
		if Vector2(c[0] - hero.global_position.x, c[1] - hero.global_position.z).length() < float(ground.zones[z].r) + 90.0:
			continue
		for i: Variant in states[z].dead.keys():
			if clock - float(states[z].dead[i]) > 30.0:
				states[z].dead.erase(i)


## Three men on the road who did not expect anyone. Neither did you.
## The roads on which the army sends its men again and again. They change every two days; an officer's map shows them.
func watched() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = weather.seed_ * 131 + int(clock / WATCH_FOR)
	var all: Array = ground.roads.keys()
	var out := []
	while out.size() < WATCHED:
		out.append(all.pop_at(r.randi() % all.size()))
	return out


func watch_until() -> float:
	return (floorf(clock / WATCH_FOR) + 1.0) * WATCH_FOR


func _road_patrol() -> void:
	if hero.global_position.distance_to(Vector3(ground.marks.camp.x, hero.global_position.y, ground.marks.camp.y)) < 90.0 and clock < 14.0:
		return
	for r: String in ground.roads:
		var line: PackedVector2Array = ground.roads[r]
		var h := Vector2(hero.global_position.x, hero.global_position.z)
		var near := -1
		var best := 34.0
		for i in line.size():
			var d := line[i].distance_to(h)
			if d < best:
				best = d
				near = i
		if near < 0:
			continue
		var way := 1 if near + 16 < line.size() else -1
		var from := near + way * 15
		if from < 0 or from >= line.size():
			continue
		var z := ground.zone_at(Vector3(line[from].x, 0, line[from].y), 6.0)
		if z != "" and states[z].own == "free":
			continue
		if r in watched():
			_patrol_t *= 0.65
		elif _rng.randf() < 0.5:
			return
		var pts: Array[Vector3] = []
		for i in range(0, 34, 4):
			var j := from - way * i
			if j >= 0 and j < line.size():
				pts.append(Vector3(line[j].x, 0, line[j].y))
		if pts.size() < 2:
			continue
		for i in 3:
			_queue.append(func() -> void:
				var a := pts[0] + Vector3(i * 1.4 - 1.4, 0, (i % 2) * 1.6)
				var c := ground.nearest_free(ground.cell(a))
				var own: Array[Vector3] = []
				for q in pts:
					own.append(q + Vector3((i - 1) * 1.1, 0, (i % 2) * 1.0))
				var s := _soldier(Vector3(data.origin.x + c.x, 0, data.origin.y + c.y), own, 0.0, "smg" if i == 1 else "rifle", "sergeant" if i == 1 else "soldier", 1.0)
				s.squad = "road"
				s.pace = 1.55)
		return


# ---------------------------------------------------------------- freeing a place

func _banner(z: String) -> void:
	var own: String = states[z].own
	land.banner(_flags[z], {"free": "flag_free", "other": "flag_other"}.get(own, "flag"))


func _raise_flag(z: String) -> void:
	hero.busy = 3.6
	hero.figure.play_full("interact", 0.36)
	Sfx.at("flag", hero.global_position + Vector3.UP * 2.0, 0.0)
	await _wait(3.4)
	if not hero.alive or over:
		return
	states[z] = {"own": "free", "dead": {}, "gift": -9}
	spies.erase(z)
	chart.happened("freed", _flags[z], z)
	chart.told_by(z)
	if war.get("zone", "") == z:
		war = {}
	_banner(z)
	_worth("land_" + z if front.season == 1 else "land_%s_%d" % [z, front.season], 2 if z in ["town", "base"] else 1)
	front.fame += 1
	Sfx.ui("freed")
	glass.banner(Tr.t("freed") % Tr.t("z_" + z), Tr.t("freed_sub"))
	noise(hero.global_position, 60.0, hero, true)
	_goal_now()
	_save()
	sites.rumour()
	if front.ripe() and war.is_empty():
		await _wait(5.0)
		if hero.alive and not over and war.is_empty():
			front.call_last()


## One attack at a time: a warning first, then time to get there.
func _wars(delta: float) -> void:
	if war.is_empty():
		return
	war.left -= delta
	var at: Vector3 = _flags[war.zone]
	var d := at.distance_to(hero.global_position)
	if war.on:
		var left := 0
		var there := false
		for m: Variant in war.men:
			if is_instance_valid(m) and m.alive and people.has(m):
				left += 1
				there = there or m.global_position.distance_to(at) < 9.0
		war.held = war.held + delta if there and d > 9.0 else maxf(war.held - delta, 0.0)
		if left == 0 and _queue.is_empty() and war.get("last", false):
			if not front.next_wave():
				front.win()
		elif left == 0 and _queue.is_empty():
			glass.banner(Tr.t("held") % Tr.t("z_" + war.zone), "")
			chart.happened("held", at, war.zone)
			_worth("held_%s_%d" % [war.zone, int(clock / 24.0)], 1)
			war = {}
			_save()
		elif d > 110.0 or war.left < -420.0 or war.held >= TAKE:
			_fall_of(war.zone, war.by)
		return
	if war.left > 0.0:
		return
	if d > 75.0:
		if war.get("last", false) or _rng.randf() < (front.falls(war.zone) if war.by == "army" else 0.68):
			_fall_of(war.zone, war.by)
		else:
			hud.toast(Tr.t("held") % Tr.t("z_" + war.zone))
			war = {}
		return
	war.on = true
	war["men"] = []
	war["held"] = 0.0
	glass.banner(Tr.t("they_come"), Tr.t("z_" + war.zone))
	Sfx.ui("spotted")
	# They come from the side away from the hero, out of the picture.
	var from := (at - hero.global_position) * Vector3(1, 0, 1)
	from = (from.normalized() if from.length() > 3.0 else Vector3(0, 0, -1)) * 46.0
	if war.get("last", false):
		var men := front.wave()
		if int(war.wave) == 0 or front.allies.is_empty():
			front.call_allies()
		for i in men.size():
			# Two sides at once from the second wave on.
			var turn := (i - 2) * 0.13 + (2.0 if int(war.wave) > 0 and i % 2 else 0.0)
			_queue.append(_attacker.bind("base", "army", at + from.rotated(Vector3.UP, turn), at, i, men[i]))
		return
	for i in 5 if war.by == "army" else 3:
		_queue.append(_attacker.bind(war.zone, war.by, at + from.rotated(Vector3.UP, (i - 2) * 0.13), at, i))


func _attacker(z: String, by: String, from: Vector3, to: Vector3, i: int, man := []) -> void:
	if war.get("zone", "") != z:
		return
	var c := ground.nearest_free(ground.cell(from))
	var p := Vector3(data.origin.x + c.x, 0, data.origin.y + c.y)
	if by == "army":
		# One place to go to, and there he stays.
		var s := _soldier(p * Vector3(1, 0, 1), [to + Vector3(i * 1.5 - 3.0, 0, 2.0)] as Array[Vector3], 0.0, man[1] if man else ["rifle", "smg", "rifle", "rifle", "rifle"][i], man[0] if man else ["soldier", "sergeant", "grenadier", "soldier", "soldier"][i], 9.0)
		s.squad = "war"
		s.pace = 2.6
		s.wary = true
		war.men.append(s)
		if man:
			# In the last battle they know very well where he is.
			s.alert(hero.global_position, hero)
	else:
		var o := _stranger({"id": 950 + i, "called": NAMES[(i * 7 + 3) % NAMES.size()], "who": FACES[i], "temper": Stranger.Temper.KILLER, "bond": "foe", "trust": -5, "bag": [12, [["rounds", 14], ["rags", 2]]], "gun": "smg" if i == 1 else "rifle", "hp": 100.0, "met": true, "at": data.on_ground(p), "trail": PackedVector2Array(), "trail_i": 0, "stay": Vector3.INF})
		o.foe = hero
		o.last_seen = to
		o.post = data.on_ground(to + Vector3(i * 1.8 - 1.8, 0, 2.0))
		war.men.append(o)


func _fall_of(z: String, by: String) -> void:
	states[z] = {"own": by, "dead": {}, "gift": -9}
	chart.happened("lost", _flags[z], z)
	for m: Variant in war.get("men", []):
		if is_instance_valid(m) and m is Stranger and m.alive and people.has(m):
			# Those who took it are those who hold it.
			for s in _spots:
				if s.zone == z and _manned(s) and not (s.man is Object and is_instance_valid(s.man)):
					s.man = m
					m.set_meta("spot", [z, s.i])
					break
	if war.get("last", false):
		front.send_home()
	war = {}
	_leave(z)
	_banner(z)
	glass.banner(Tr.t("lost_place") % Tr.t("z_" + z), Tr.t("lost_army" if by == "army" else "lost_other"))
	Sfx.ui("spotted")
	_goal_now()
	_save()


## Its people hide in their houses again.
func _leave(z: String) -> void:
	for c: Variant in _folk.get(z, []):
		if is_instance_valid(c):
			_put_away(c)
	_folk.erase(z)


func _hourly() -> void:
	_refill()
	front.hourly()
	if war.is_empty() and front.ripe():
		# The army comes back for its airfield until one side has had enough.
		if _rng.randf() < 0.5:
			front.call_last()
		return
	if war.is_empty():
		for z: String in _flags:
			if states[z].own == "free" and _rng.randf() < front.anger():
				war = {"zone": z, "by": "army" if _rng.randf() < 0.65 else "other", "left": 170.0, "on": false}
				glass.banner(Tr.t("marching" if war.by == "army" else "marching_other") % Tr.t("z_" + z), Tr.t("marching_sub"))
				Sfx.ui("spotted")
				break
	var day := int(clock / 24.0)
	if day > _last_day:
		_last_day = day
		camping.morning()
		front.morning()
		_robbed()


## The land is wide: when nobody has come by for a while, somebody's way leads past the hero.
func _send_someone() -> void:
	var h := hero.global_position
	if _heat > 0.1 or talking or land.home.size():
		_meet_t = 20.0
		return
	for p in people:
		if p is Stranger and p.alive and p.bond != "ally":
			_meet_t = 60.0
			return
	var free := crowd.filter(func(q: Dictionary) -> bool: return q.get("gone", -1.0) < 0.0 and q.bond in ["new", "calm"] and not (q.get("man") is Object))
	if free.is_empty():
		return
	for i in 10:
		var a := _rng.randf() * TAU
		var c := ground.cell(h + Vector3(cos(a), 0, sin(a)) * 56.0)
		if not ground.inside(c) or ground.blocked[c.y * ground.size.x + c.x] == 1:
			continue
		var from := data.on_ground(Vector3(data.origin.x + c.x, 0, data.origin.y + c.y))
		var way := data.path(from, h)
		if way.size() < 2 or way.size() > 30:
			continue
		var q: Dictionary = free[_rng.randi() % free.size()]
		var trail := PackedVector2Array()
		for p in way:
			trail.append(Vector2(p.x, p.z))
		q.at = from
		q.trail = trail
		q.trail_i = 0
		return
	_meet_t = 15.0


## A camp close to a road or a village is found sooner than one deep in the woods.
func _robbed() -> void:
	if camp.is_empty() or camp.chest.empty() or hero.global_position.distance_to(camp.at) < 40.0:
		return
	var near := INF
	for r: String in ground.roads:
		for p: Vector2 in ground.roads[r]:
			near = minf(near, Vector2(camp.at.x, camp.at.z).distance_to(p))
	if _rng.randf() > clampf(0.55 - near / 160.0, 0.04, 0.55):
		return
	if _rng.randf() > camping.risk():
		if camping.guards().size():
			hud.toast(Tr.t("c_drove_off"))
		return
	var thief: Dictionary = crowd[_rng.randi() % crowd.size()]
	var his := Bag.back(thief.bag)
	his.room += 8
	for s: Array in camp.chest.slots.duplicate(true):
		if _rng.randf() < 0.5:
			var left := his.add(s[0], s[1])
			camp.chest.take(s[0], s[1] - left)
	thief.bag = his.keep()
	thief["thief"] = true
	glass.banner(Tr.t("robbed"), Tr.t("robbed_sub"))


# ---------------------------------------------------------------- other people

func _newcomer(i: int, away: Vector3) -> Dictionary:
	var names: PackedVector2Array
	var at := Vector2.ZERO
	for n in 12:
		var roads := ground.roads.keys()
		names = ground.roads[roads[_rng.randi() % roads.size()]]
		at = names[_rng.randi() % names.size()]
		if at.distance_to(Vector2(away.x, away.z)) > 130.0:
			break
	var b := Bag.make(12)
	for n in _rng.randi_range(2, 5):
		var q := Loot.one(["bedroom", "kitchen", "shop", "medical", "hall"][_rng.randi() % 5], 1, _rng) if _rng.randf() < 0.75 else []
		if q.size():
			b.add(q[0], q[1])
	b.add("rounds", _rng.randi_range(6, 16))
	var luck := _rng.randf()
	return {"id": i, "trade": ["", "medic", "", "scout", "", "gunner", ""][_rng.randi() % 7], "called": NAMES[(i * 3 + _rng.randi() % 3) % NAMES.size()], "who": FACES[i % FACES.size()], "temper": [0, 1, 2, 0, 1, 1, 2, 0, 1, 0, 2, 1, 0, 1][i % 14], "bond": "new", "trust": 0, "bag": b.keep(),
		"gun": "rifle" if luck < 0.7 else ("smg" if luck < 0.85 else ""), "hp": 100.0, "met": false, "at": data.on_ground(Vector3(at.x, 0, at.y)), "trail": PackedVector2Array(), "trail_i": 0, "stay": Vector3.INF}


func _stranger(q: Dictionary) -> Stranger:
	var s := Stranger.new()
	s.id = q.id
	s.called = q.called
	s.temper = q.temper
	var c := ground.nearest_free(ground.cell(q.at))
	_add(s, q.who, Vector3(data.origin.x + c.x, 0, data.origin.y + c.y), _rng.randf() * TAU)
	s.bond = q.bond
	s.trust = q.trust
	s.bag = Bag.back(q.bag)
	s.met = q.met
	s.trade = q.get("trade", "")
	s.hp = q.hp
	s.trail = q.trail
	s.trail_i = q.trail_i
	s.max_hp = 100.0
	if q.gun != "":
		s.arm(q.gun, -1, 40)
	if q.bond == "ally":
		s.join_hero()
		s.hold_at = q.stay
	elif q.bond == "foe":
		s.foe = hero
		s.last_seen = q.at
	return s


## Everyone walks his road, also where nobody sees him. Near the hero they become people.
func _walkers(dt: float) -> void:
	var h := hero.global_position
	if crowd.any(func(q: Dictionary) -> bool: return q.has("done")):
		crowd = crowd.filter(func(q: Dictionary) -> bool: return not q.has("done"))
	for q in crowd:
		var s: Variant = q.get("man")
		if s != null and is_instance_valid(s) and people.has(s):
			if s.bond == "ally":
				_errand(q, s)
			elif s.global_position.distance_to(h) > 96.0:
				_off_the_glass(q, s)
			continue
		if q.get("gone", -1.0) >= 0.0:
			if clock > q.gone:
				if int(q.id) >= 100:
					# One from the cells: nobody takes his place on the roads.
					q["done"] = true
					continue
				var n := _newcomer(q.id, h)
				q.clear()
				q.merge(n)
			continue
		q["man"] = null
		if q.bond == "ally" and q.has("errand"):
			_errand_far(q, dt)
			continue
		if q.trail.is_empty():
			var t := _road_from(Vector2(q.at.x, q.at.z))
			q.trail = t
			q.trail_i = 0
		else:
			var go := 1.5 * dt
			while go > 0.0 and q.trail_i < q.trail.size():
				var to: Vector2 = q.trail[q.trail_i]
				var p := Vector2(q.at.x, q.at.z)
				var d := p.distance_to(to)
				if d <= go:
					go -= d
					q.trail_i += 1
					p = to
				else:
					p += (to - p) / d * go
					go = 0.0
				q.at = data.on_ground(Vector3(p.x, 0, p.y))
			if q.trail_i >= q.trail.size():
				q.trail = PackedVector2Array()
		var d := Vector2(q.at.x - h.x, q.at.z - h.z).length()
		if d < 62.0 and d > 30.0 and q.bond != "ally":
			q["man"] = false
			_queue.append(func() -> void:
				if not (q.get("man") is Object):
					q["man"] = _stranger(q))
		elif q.bond == "ally":
			q["man"] = false
			q.at = h + Vector3(1.5, 0, 1.5)
			_queue.append(func() -> void:
				if not (q.get("man") is Object):
					q["man"] = _stranger(q))


## He goes on without being seen: from here on only the map knows where he is.
func _off_the_glass(q: Dictionary, s: Stranger) -> void:
	var k: Dictionary = s.keep()
	_put_away(s)
	q.merge(k, true)
	q["man"] = null
	if companion == s:
		companion = team()[0] if team().size() else null


## A friend with something to do, while he is near. Whoever has far to go leaves the picture and walks on as a number.
func _errand(q: Dictionary, s: Stranger) -> void:
	if s.errand == "":
		q.erase("errand")
	var d := s.global_position.distance_to(hero.global_position)
	if s.bleed >= 0.0 or s.foe != null or s.seated:
		return
	if d > 96.0:
		if not q.has("errand"):
			q["errand"] = {"what": "back"} if s.hold_at == Vector3.INF else {"what": "wait", "to": s.hold_at, "there": true}
		_off_the_glass(q, s)
	elif q.has("errand") and q.errand.has("to") and d > 34.0 and Vector2(q.errand.to.x - hero.global_position.x, q.errand.to.z - hero.global_position.z).length() > 62.0 and not in_view(s.chest(), 1.15):
		_off_the_glass(q, s)


const SCOUT_PACE := 2.9
func _errand_far(q: Dictionary, dt: float) -> void:
	var e: Dictionary = q.errand
	var h := hero.global_position
	var back: bool = e.what == "back"
	var to: Vector3 = h if back else e.to
	var way := Vector2(to.x - q.at.x, to.z - q.at.z)
	var near := Vector2(q.at.x - h.x, q.at.z - h.z).length()
	if near < (46.0 if back else 52.0) and (back or way.length() < 60.0):
		q["stay"] = Vector3.INF if back else to
		var what: String = "" if back else e.what
		var told: bool = e.get("there", false)
		if back:
			q.erase("errand")
		q["man"] = false
		_queue.append(func() -> void:
			if not (q.get("man") is Object):
				_silent = true
				q["man"] = _stranger(q)
				_silent = false
				q.man.errand = what
				q.man.told = told)
		return
	if e.get("there", false):
		if e.what == "watch" and int(clock) != int(e.get("hour", -1)):
			e["hour"] = int(clock)
			chart.watch_from(e.to)
		return
	var step_ := minf(SCOUT_PACE * dt, way.length())
	var p := Vector2(q.at.x, q.at.z) + way.normalized() * step_
	q.at = data.on_ground(Vector3(p.x, 0, p.y))
	if back or way.length() > 3.0:
		return
	e["there"] = true
	e["hour"] = int(clock)
	Sfx.ui("paper")
	if e.what == "watch":
		var n := chart.watch_from(e.to)
		hud.toast(Tr.t("m_sees") % [q.called, n] if n else Tr.t("m_sees_none") % q.called)
	else:
		hud.toast(Tr.t("m_in_place") % q.called)


## Friends who are too far off to be drawn: their entries in the crowd.
func away() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q in crowd:
		if q.get("bond", "") == "ally" and q.has("errand") and not (q.get("man") is Object and is_instance_valid(q.man)):
			out.append(q)
	return out


func _entry(c: Comrade) -> Dictionary:
	for q in crowd:
		if q.get("man") is Object and q.man == c:
			return q
	return {}


## In the open land a friend goes as far as he is told; only for an attack the hero has to be near.
func may_send(c: Comrade, at: Vector3, what: String) -> String:
	var no := super(c, at, what)
	if no != "m_no_leash":
		return no
	return "m_no_far" if what == "attack" and at.distance_to(hero.global_position) > 72.0 else ""


func send(c: Comrade, at: Vector3, what: String) -> void:
	at = data.on_ground(at)
	var to := (at - hero.global_position) * Vector3(1, 0, 1)
	# Ways are known only round the hero: the first leg ends there.
	super(c, at if to.length() < 62.0 else hero.global_position + to.normalized() * 54.0, what)
	var q := _entry(c)
	if q.size():
		q["errand"] = {"what": what, "to": c.hold_at if to.length() < 62.0 else at}
		if to.length() >= 62.0:
			# He says it when he is really there.
			c.told = true


func call_back(c: Comrade) -> void:
	super(c)
	var q := _entry(c)
	q.erase("errand")


## He holds the map in front of him: he stands still, and nobody else does.
func reads(on: bool) -> void:
	glass.reading = on
	if on:
		glass._let_go()
	if hero.alive and riding == null:
		hero.figure.stay("look" if on else "")


func call_back_far(q: Dictionary) -> void:
	q["errand"] = {"what": "back"}
	Sfx.ui("tap")


func called(c: Comrade) -> String:
	return (c as Stranger).called if c is Stranger else super(c)


func _look_out(c: Comrade) -> int:
	return chart.watch_from(c.global_position)


func _road_from(p: Vector2) -> PackedVector2Array:
	var near := []
	for r: String in ground.roads:
		var line: PackedVector2Array = ground.roads[r]
		var best := INF
		var at := 0
		for i in line.size():
			var d := line[i].distance_to(p)
			if d < best:
				best = d
				at = i
		near.append([best, r, at])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var pick: Array = near[0]
	if near[1][0] < 30.0 and _rng.randf() < 0.6:
		pick = near[1]
	var line: PackedVector2Array = ground.roads[pick[1]]
	var out := PackedVector2Array()
	var up: bool = _rng.randf() < 0.5
	if pick[2] < 6:
		up = true
	elif pick[2] > line.size() - 7:
		up = false
	var i: int = pick[2]
	while i >= 0 and i < line.size():
		out.append(line[i])
		i += 3 if up else -3
	return out


func new_trail(s: Stranger) -> void:
	s.trail = _road_from(Vector2(s.global_position.x, s.global_position.z))
	s.trail_i = 0


## Those who walk with the hero.
func team() -> Array[Comrade]:
	var out: Array[Comrade] = []
	for p in people:
		if p is Stranger and p.alive and p.bond == "ally":
			out.append(p)
	return out


func followers() -> Array[Comrade]:
	return team()


func order(what: String) -> void:
	if what == "go":
		var out := away()
		if out.size() and not holding():
			for q in out:
				call_back_far(q)
			hud.toast(Tr.t("ord_follow"))
			return
		super(what)
		for q in out:
			call_back_far(q)
		return
	if hero._good(hero.mark):
		for c in team():
			c.prey = hero.mark
		Sfx.ui("tap")
		hud.toast(Tr.t("ord_hit"))


func on_joined(s: Stranger) -> void:
	companion = s
	for q in crowd:
		if q.get("man") is Object and q.man == s:
			q.bond = "ally"
	if not _starting and not _silent:
		hud.toast(Tr.t("joined") % s.called)
		hint("h_orders")
		get_tree().create_timer(9.0, false).timeout.connect(func() -> void: hint("h_scout"))


func on_betrayed(s: Stranger) -> void:
	stats.seen += 1
	Sfx.ui("spotted")
	hud.toast(Tr.t("turned") % s.called)


func ward() -> Comrade:
	for c in team():
		if c.bleed >= 0.0:
			return c
	return null


## All of them are on the glass: LandHud._men().
func ward_sign() -> Array:
	return []


func on_down(c: Comrade) -> void:
	hud.toast(Tr.t("mate_down") % (c as Stranger).called)
	Sfx.ui("spotted")


func on_bled(c: Comrade) -> void:
	c.hp = 0.0
	c._fall(c.global_position + c.forward(), null)


func _raise(c: Comrade) -> void:
	hero.low = true
	hero.busy = 2.2
	hero.figure.play_full("kneel_work", 0.9)
	await _wait(2.0)
	if not hero.alive or not is_instance_valid(c) or not c.alive:
		return
	hero.figure.stop_actions()
	c.help_up()
	(c as Stranger).trust += 2
	(c as Stranger).join(true)
	(c as Stranger).say("r_thanks")


## One of the ready phrases. Everyone near enough hears it, soldiers too.
func say_phrase(who: Person, key: String) -> void:
	if who == hero:
		words = Tr.t(key)
		words_t = 3.4
	speak(who, key)
	noise(who.global_position, 13.0, who, false)
	var all: Array[Stranger] = []
	for p in people:
		if p is Stranger and p.alive and p.global_position.distance_to(who.global_position) < 30.0:
			all.append(p)
	all.sort_custom(func(a: Stranger, b: Stranger) -> bool: return a.global_position.distance_squared_to(who.global_position) < b.global_position.distance_squared_to(who.global_position))
	if key in ["p_ally", "p_food", "p_drop"]:
		# Meant for one: him he aims at, or the nearest who fits.
		all = all.filter(func(s: Stranger) -> bool: return key != "p_ally" or s.bond != "ally")
		for s in all:
			if s.aimed_at():
				all = [s]
				break
		all = all.slice(0, 1)
	var n := 0
	for s in all:
		get_tree().create_timer(0.7 + n * 0.6, false).timeout.connect(func() -> void:
			if is_instance_valid(s) and s.alive:
				s.hear_words(key))
		n += 1


func speak(who: Person, key: String) -> void:
	Sfx.voice_at(key, who.global_position + Vector3(0, 1.6, 0), 2.0 if who == hero else 0.0)
	if who.busy <= 0.0 and who != hero:
		who.figure.play_upper("talk", 1.1)


# ---------------------------------------------------------------- things

func _even(first := false) -> void:
	var feed: String = Items.FEEDS.get(hero.gun, "")
	if feed != "":
		if hero.gun != _seen_gun or first:
			hero.spare = pack.count(feed)
		elif hero.spare != _seen_spare:
			pack.hold(feed, hero.spare)
			hero.spare = pack.count(feed)
		else:
			hero.spare = pack.count(feed)
		_seen_spare = hero.spare
	_seen_gun = hero.gun
	# What he throws or ties round his arm comes out of the pack too.
	if not first and hero.grenades < _seen_nades:
		pack.take("grenade", _seen_nades - hero.grenades)
	if not first and hero.bandages < _seen_rags:
		pack.take("rags", _seen_rags - hero.bandages)
	hero.grenades = pack.count("grenade")
	hero.bandages = pack.count("rags")
	_seen_nades = hero.grenades
	_seen_rags = hero.bandages
	if chart and pack.count("army_map") > 0:
		# Copied onto his own at once: it takes no place in the pack.
		pack.take("army_map", 9)
		chart.capture()


## Things on the shelves of the houses near the hero.
func _shelves() -> void:
	var h := hero.global_position
	for i in range(drops.size() - 1, -1, -1):
		var d := drops[i]
		if d.at.distance_to(h) > 46.0:
			if is_instance_valid(d.node):
				d.node.queue_free()
			drops.remove_at(i)
	for home in land.homes:
		if home.get("looked", false) and home.at.distance_to(h) > 60.0:
			# What still lies there is laid out again when he comes back.
			home["looked"] = false
	for home in land.homes:
		if home.at.distance_to(h) > 30.0 or home.get("looked", false):
			continue
		home["looked"] = true
		for b: Dictionary in home.boxes:
			if b.open and search.fresh(b.id):
				land.close_box(b)
		var info: Dictionary = ground.buildings[home.name]
		var turn := Basis(Vector3.UP, deg_to_rad(home.deg))
		for i in info.loot.size():
			# Little lies in the open: one thing on a table or a shelf, and not in every house.
			var l: Array = info.loot[i]
			var id := "%s_%d" % [home.id, i]
			if emptied.has(id):
				if clock - float(emptied[id]) < Loot.REFILL:
					continue
				emptied.erase(id)
			var r := RandomNumberGenerator.new()
			r.seed = hash(id) + int(clock / Loot.REFILL) * 7919 + weather.seed_
			if r.randf() > 0.55:
				continue
			var q := Loot.one(l[2], search.tier(home.at), r)
			if q.is_empty() or q[0] in ["coat", "coat_thick", "boots", "tent", "wood", "rifle", "army_map", "crowbar", "gun_parts", "uniform", "scoped", "tripwire", "road_mine"]:
				continue
			_drop(q[0], q[1], home.at + turn * Vector3(l[0], l[3], l[1]), id, r.randf() * TAU, {"pistol": 4, "silent": 6, "scoped": 5}.get(q[0], 12))


func _drop(what: String, n: int, at: Vector3, id: String, yaw: float, mag := 0) -> Dictionary:
	var node := Items.model(what)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = at
	node.rotation = Vector3(0, yaw, PI * 0.5 if Items.GUNS.has(what) else 0.0)
	if Items.GUNS.has(what):
		node.position.y += 0.05
	node.reset_physics_interpolation()
	var d := {"what": what, "n": n, "at": at, "id": id, "node": node, "mag": mag}
	drops.append(d)
	return d


## Puts something on the ground for whoever wants it.
func lay(what: String, n: int, at: Vector3, mag := 0) -> void:
	_drop(what, n, data.on_ground(at) + Vector3(0, 0.04, 0) if absf(data.height(at.x, at.z) - at.y) > 1.5 or not land.home.size() else Vector3(at.x, hero.global_position.y + 0.04, at.z), "", randf() * TAU, mag)


func _show_pile(q: Dictionary) -> void:
	var m := MeshInstance3D.new()
	var under: bool = q.get("buried", false)
	# A buried box is a patch of turned earth with stones round it; dug out, it is a chest.
	m.mesh = LandStage.mesh_of("mound" if under else ("chest" if q.get("stash", false) else "bag"))
	add_child(m)
	m.global_position = q.at
	m.rotation.y = q.at.x
	m.scale = Vector3.ONE * (1.0 if under or q.get("stash", false) else 1.15)
	m.reset_physics_interpolation()
	q["node"] = m


func leave_pile(at: Vector3, b: Bag, mine := false) -> Dictionary:
	var q := {"at": at, "bag": b, "t": 0.0, "mine": mine}
	piles.append(q)
	_show_pile(q)
	return q


## A stranger gives up what he carries.
func spill(s: Stranger) -> void:
	leave_pile(data.on_ground(s.global_position + s.forward() * 0.8), s.bag)
	s.bag = Bag.make(12)


## Something becomes his: a gun he has none of goes over his shoulder, a coat on his back, the rest into the pack. Returns how much had no room.
func gain(what: String, n: int, mag := -1) -> int:
	if Items.GUNS.has(what) and not hero.guns.has(what):
		var most := int(Person.GUNS[what].mag)
		hero.give(what, 0)
		hero.in_mag = mini(mag, most) if mag >= 0 else _rng.randi_range(0, most / 2)
		_even(true)
		return n - 1
	if what == "big_bag" and pack.room < 20:
		pack.room = 20
		hud.toast(Tr.t("got_bag"))
		return n - 1
	if what in Items.WEAR and put_on(what):
		return n - 1
	var left := pack.add(what, n)
	_even(true)
	return left


## What he has not looked into yet, in the room he is in or close by outside: [where a small sign hangs over it, whether it is locked].
func boxes_near() -> Array:
	var out := []
	if riding:
		return out
	var h := hero.global_position
	var inside := land.home.size() > 0
	for b: Dictionary in (land.home.boxes if inside else outside_near(h)):
		if b != search.now and search.fresh(b.id) and (b.at.distance_to(h) < 7.5 if inside else Search.gap(b, h) < 4.5):
			out.append([b.top, search.locked(b)])
	return out


## How a house stands, for the map: how many places in it, how many he has been through, what he left, how many are locked.
func house_state(q: Array) -> Dictionary:
	var out := {"all": 0, "done": 0, "left": [], "locks": 0, "t": 0.0}
	var n := 0
	for s: Array in ground.buildings[q[0]].stuff:
		var id := "%d_%d_b%d" % [q[1], q[3], n]
		n += 1
		if s.size() < 6:
			continue
		out.all += 1
		if search.fresh(id):
			if search.seen_locks.has(id) and not search.unlocked.has(id):
				out.locks += 1
			continue
		out.done += 1
		out.t = maxf(out.t, search.stores[id].t)
		for w: Array in search.stores[id].bag.slots:
			out.left.append(w)
	return out


## Out of the ground with it.
func _dig(q: Dictionary) -> void:
	hero.busy = 3.6
	hero.low = true
	hero.figure.play_full("kneel_work", 0.7)
	for i in 3:
		Sfx.at("dig", q.at, -1.0)
		noise(q.at, 8.0, hero, false)
		await _wait(1.1)
		if not hero.alive or over:
			return
	hero.figure.stop_actions()
	q["buried"] = false
	if is_instance_valid(q.node):
		q.node.queue_free()
	_show_pile(q)
	Sfx.at("open_wood", q.at, 0.0)
	fx.puff("dust", q.at + Vector3(0, 0.2, 0))
	stats["dug"] = int(stats.get("dug", 0)) + 1
	glass.open_bag()


func _pick_up(d: Dictionary) -> void:
	if not is_instance_valid(d.node):
		drops.erase(d)
		return
	var left := gain(d.what, d.n, int(d.mag))
	if left == d.n:
		hud.toast(Tr.t("full"))
		Sfx.ui("dry")
		return
	hud.toast("+ " + Items.label(d.what, d.n - left))
	Sfx.ui("take")
	hero.figure.play_upper("interact", 1.8)
	d.n = left
	if left <= 0:
		if d.id != "":
			emptied[d.id] = clock
		d.node.queue_free()
		drops.erase(d)


## Coat, boots, knife: on him, not in the pack. A better coat goes over the old one, which he then carries.
func put_on(what: String) -> bool:
	if worn.has(what) or what == "coat" and worn.has("coat_thick"):
		return false
	if what == "coat_thick" and worn.has("coat"):
		if pack.slots.size() >= pack.room:
			return false
		worn.erase("coat")
		pack.add("coat", 1)
	worn[what] = true
	Sfx.at("cloth", hero.global_position, -2.0)
	hud.toast(Tr.t("got_" + what))
	hint("h_long_knife" if what == "knife" else "h_" + what)
	return true


func shelter() -> float:
	return 0.80 if worn.has("coat_thick") else 1.0


func stride() -> float:
	return 1.07 if worn.has("boots") else 1.0


func step_noise(p: Person, loud: float) -> float:
	return super(p, loud) * (0.70 if p == hero and worn.has("boots") else 1.0)


func has_blade() -> bool:
	return worn.has("knife")


func tuned(gun: String) -> int:
	return int(fine.get(gun, 0))


## A charge on a locked box: open for certain, and nobody asleep for a hundred metres.
func blow_box(b: Dictionary) -> void:
	if hero.busy > 0.0 or front._busy:
		return
	front._busy = true
	hero.low = true
	hero.busy = 1.7
	hero.figure.play_full("kneel_work", 1.0)
	await _wait(1.6)
	if not hero.alive or over or pack.take("charge", 1) == 0:
		front._busy = false
		return
	hero.figure.stop_actions()
	_even(true)
	Sfx.ui("lock")
	hud.toast(Tr.t("fuse") % int(Front.FUSE))
	var note := {"at": b.front, "left": Front.FUSE, "reach": 5.2, "foe": true}
	nades.append(note)
	await _wait(Front.FUSE)
	nades.erase(note)
	front._busy = false
	if over:
		return
	blast(b.at + Vector3(0, 0.6, 0), 5.2, hero)
	noise(b.at, Boxes.WAYS.charge[1], hero, true)
	search._open_up(b)


## What stands under the open sky round here.
func outside_near(h: Vector3) -> Array:
	var out := []
	var k := Vector2i(floori(h.x / 16.0), floori(h.z / 16.0))
	for x in range(-1, 2):
		for z in range(-1, 2):
			out.append_array(outside.get(k + Vector2i(x, z), []))
	return out


## What a thing does when it is used: true if it did something.
func use(what: String) -> bool:
	if hero.busy > 0.0 or not hero.alive:
		return false
	var info: Dictionary = Items.LIST[what]
	if info.has("food") or what == "flask":
		if pack.take(what, 1) == 0:
			return false
		food = clampf(food + float(info.get("food", 0)), 0.0, 100.0)
		water = clampf(water + float(info.get("water", 0)), 0.0, 100.0)
		if what == "flask":
			pack.add("flask_empty", 1)
		hero.busy = 1.0
		hero.figure.play_upper("interact", 1.2)
		Sfx.at("drink" if what == "flask" else "eat", hero.global_position + Vector3.UP, -2.0)
		kitchen.eaten(what)
		return true
	match what:
		"rags":
			hero.bandage()
			_even()
			return true
		"medkit":
			if hero.hp > 95.0 and not bleeding:
				return false
			pack.take(what, 1)
			bleeding = false
			hero.busy = 2.6
			hero.figure.play_upper("bandage", 0.6)
			Sfx.at("bandage", hero.global_position, -3.0)
			hero.hp = minf(hero.hp + float(info.heal), hero.max_hp)
			return true
		"tent":
			return _place_camp()
		"uniform":
			return ruse.change()
		"tripwire", "road_mine":
			return traps.lay(what)
		"bait":
			return wild.lay_bait()
		"binoculars":
			scout.toggle()
			return scout.on
		"coat", "coat_thick", "boots", "knife":
			if worn.has(what) or what == "coat" and worn.has("coat_thick"):
				hud.toast(Tr.t("has_one"))
				return false
			pack.take(what, 1)
			return put_on(what)
		"letter":
			if stash.size() and not stash.bag.empty():
				hud.toast(Tr.t("letter_wait"))
				return false
			pack.take(what, 1)
			Sfx.ui("paper")
			hide_stash("letter_told")
			return true
		"big_bag":
			if pack.room >= 20:
				return false
			pack.take(what, 1)
			pack.room = 20
			return true
		"fuel":
			var r: Ride = riding if riding else _near_ride(true)
			if r == null or Ride.KINDS[r.kind].tank <= 0.0:
				hud.toast(Tr.t("no_tank"))
				return false
			pack.take(what, 1)
			r.fuel = minf(r.fuel + float(info.litres), Ride.KINDS[r.kind].tank)
			Sfx.at("pour", r.global_position, 0.0)
			hud.toast(Tr.t("fuel_in") % [r.fuel, Ride.KINDS[r.kind].tank])
			return true
		"rifle", "pistol", "smg", "lmg", "scoped", "silent":
			if hero.guns.has(what):
				if hero.gun != what:
					hero.equip(what)
					_even(true)
				return true
			pack.take(what, 1)
			hero.give(what, 0)
			_even(true)
			return true
		"flask_empty":
			if _water_near():
				_drink()
				return true
			hud.toast(Tr.t("find_water"))
	return false


## The gun in the hands is not in the pack, but it can be laid down or put away like the rest.
func put_down_gun(what: String, to: Bag = null) -> bool:
	if not hero.guns.has(what) or hero.busy > 0.0:
		return false
	var mag: int = hero.in_mag if hero.gun == what else hero.guns[what].mag
	if to:
		if to.add(what, 1) > 0:
			return false
		var over_ := pack.add(Items.FEEDS[what], mag)
		if over_ > 0:
			# No room left in the pack for what was in the gun.
			lay(Items.FEEDS[what], over_, hero.global_position + hero.forward() * 0.7)
	else:
		lay(what, 1, hero.global_position + hero.forward() * 0.7, mag)
	hero.guns.erase(what)
	if hero.gun == what:
		hero.gun = ""
		if hero.guns.size():
			hero.equip(hero.guns.keys()[0])
		else:
			hero.arm("")
	_even(true)
	return true


## What the right side of the pack screen shows: the thing with a lid that is nearest. [name, Bag, whose]
func near_box() -> Array:
	var h := hero.global_position
	if riding:
		return [Tr.t(riding.name_key()), riding.trunk]
	for q in piles:
		if q.at.distance_to(h) < 2.4 and not q.get("buried", false):
			return [Tr.t("box_mine" if q.mine else "box_pile"), q.bag]
	if camp.size() and _chest_at().distance_to(h) < 2.6:
		return [Tr.t("box_chest"), camp.chest]
	if sites.den.size() and sites.den_chest().distance_to(h) < 2.6:
		return [Tr.t("box_den"), sites.den.chest]
	var box := search.near(h, 0.5)
	if box.size() and not search.fresh(box.id):
		return [Tr.t("s_" + box.what), search.stores[box.id].bag]
	var r := _near_ride()
	if r and not _taken(r):
		return [Tr.t(r.name_key()), r.trunk]
	for c in team():
		if c.global_position.distance_to(h) < 2.6:
			return [(c as Stranger).called, (c as Stranger).bag]
	return []


func _water_near() -> bool:
	var h := hero.global_position
	if ground.wet_at(h):
		return h.z < 400.0
	for t: Array in _wells:
		if absf(t[1] - h.x) < 4.0 and Vector2(t[1] - h.x, t[3] - h.z).length() < (2.6 if t[0] == "well" else 3.4):
			return true
	return false


func _drink() -> void:
	hero.busy = 1.6
	hero.figure.play_full("kneel_work", 1.0)
	Sfx.at("drink", hero.global_position + Vector3.UP, 0.0)
	water = 100.0
	var n := pack.take("flask_empty", 9)
	if n:
		pack.add("flask", n)
		hud.toast(Tr.t("filled") % n)
	await _wait(1.5)
	if hero.alive:
		hero.figure.stop_actions()


# ---------------------------------------------------------------- the camp

func _chest_at() -> Vector3:
	return data.on_ground(camp.at + Basis(Vector3.UP, camp.yaw) * Vector3(-2.3, 0, 0.6))


func _hearth() -> Vector3:
	return data.on_ground(camp.at + Basis(Vector3.UP, camp.yaw) * Vector3(0.2, 0, 3.4))


func _place_camp() -> bool:
	var at := data.on_ground(hero.global_position + hero.forward() * 2.6)
	if camp.size():
		hud.toast(Tr.t("camp_there"))
		return false
	if ground.zone_at(at, 14.0) != "" or ground.road_at(at) or land.home.size():
		hud.toast(Tr.t("camp_seen"))
		return false
	for x in range(-2, 3):
		for z in range(-2, 4):
			var p := at + Vector3(x, 0, z)
			if not data.is_free(p) or absf(data.height(p.x, p.z) - at.y) > 1.3:
				hud.toast(Tr.t("camp_room"))
				return false
	pack.take("tent", 1)
	camp = {"at": at, "yaw": hero._yaw + PI, "chest": Bag.make(Camp.STORE), "built": [], "guards": []}
	_raise_camp()
	Sfx.at("cloth", at, 2.0)
	glass.banner(Tr.t("camp_up"), Tr.t("camp_up_sub"))
	_save()
	return true


func _raise_camp() -> void:
	var turn := Basis(Vector3.UP, camp.yaw)
	for q: Array in [["tent_camp", camp.at, 0.0], ["chest", _chest_at(), 1.2], ["fire_pit", _hearth(), 0.0]]:
		var m := MeshInstance3D.new()
		m.mesh = LandStage.mesh_of(q[0])
		add_child(m)
		m.global_position = q[1]
		m.global_basis = turn * Basis(Vector3.UP, q[2])
		m.reset_physics_interpolation()
		_camp_nodes.append(m)
		if q[0] == "tent_camp":
			camping.raise_all()
		if q[0] != "fire_pit":
			var b := StaticBody3D.new()
			b.collision_mask = 0
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.6, 1.4, 3.0) if q[0] == "tent_camp" else Vector3(0.9, 0.7, 0.5)
			cs.shape = box
			cs.position.y = box.size.y * 0.5
			b.add_child(cs)
			m.add_child(b)
	_fire_node = Node3D.new()
	add_child(_fire_node)
	_camp_nodes.append(_fire_node)
	fx.fire(_hearth() + Vector3(0, 0.15, 0), _fire_node)
	_fire_sound = Sfx.place("fire", _fire_node, _hearth() + Vector3(0, 0.4, 0), -4.0, 22.0)


func _strike_camp() -> void:
	if not camp.chest.empty():
		hud.toast(Tr.t("camp_empty_first"))
		return
	if pack.add("tent", 1) > 0:
		hud.toast(Tr.t("full"))
		return
	for n in _camp_nodes:
		n.queue_free()
	_camp_nodes.clear()
	camping.strike()
	camp = {}
	Sfx.at("cloth", hero.global_position, 2.0)


func _sleep() -> void:
	for p in people:
		if p.alive and p.side != hero.side and not p is Beast and p.global_position.distance_to(hero.global_position) < 45.0:
			hud.toast(Tr.t("no_sleep"))
			return
	talking = true
	glass.blink(1.0)
	await _wait(1.1)
	var h := fposmod(clock, 24.0)
	clock += (30.4 if h > 6.4 else 6.4) - h
	land.set_hour(clock)
	# An empty stomach or an open wound heals nobody, and sleep is no meal.
	if food > 0.0 and water > 0.0 and not bleeding:
		hero.hp = minf(hero.hp + 45.0, hero.max_hp)
	food = maxf(food - 14.0, minf(food, 5.0))
	water = maxf(water - 18.0, minf(water, 5.0))
	warm = 100.0
	for q in crowd:
		q.at = q.at if q.get("man") else data.on_ground(Vector3(_newcomer(0, hero.global_position).at))
	await _wait(0.5)
	glass.blink(0.0)
	talking = false
	if convoy.active() and convoy.truck == null:
		# While he slept it got where it was going.
		convoy.arrive()
	hud.toast(Tr.t("woke"))
	_hourly()
	_save()


# ---------------------------------------------------------------- wheels and hooves

func _near_ride(engine := false) -> Ride:
	var best := 3.2
	var out: Ride = null
	for r in rides:
		if engine and Ride.KINDS[r.kind].tank <= 0.0:
			continue
		var o := (r.global_position - hero.global_position) * Vector3(1, 0, 1)
		var l := Basis(Vector3.UP, -r.yaw) * o
		var s: Vector3 = Ride.KINDS[r.kind].size * 0.5
		var d := Vector2(maxf(absf(l.x) - s.x, 0.0), maxf(absf(l.z) - s.z, 0.0)).length()
		if d < 1.7 and d < best:
			best = d
			out = r
	return out


## They stand where they were left. Only those near the hero are in the world.
func _wheels(all := false) -> void:
	var h := hero.global_position
	for q in _parked:
		if q.has("gone") or q.has("convoy"):
			continue
		var r: Variant = q.get("node")
		if q.has("loan") and not q.has("seen") and clock - float(q.loan) > 30.0 and q.at.distance_to(h) > 120.0 and (r == null or not is_instance_valid(r)):
			# What is left of a convoy is fetched away some day.
			var id: int = q.id
			q.clear()
			q.merge({"id": id, "gone": true, "at": Vector3.ZERO, "kind": "jeep"})
			continue
		if r != null and is_instance_valid(r):
			if r.global_position.distance_to(h) > 105.0 and r != riding:
				q.merge(r.keep(), true)
				rides.erase(r)
				r.queue_free()
				q.erase("node")
		elif q.at.distance_to(h) < 82.0:
			var n := Ride.make(self, q.kind, q.id, q)
			add_child(n)
			n.reset_physics_interpolation()
			rides.append(n)
			q["node"] = n
			if not all:
				return


## Soldiers sit in it.
func _taken(r: Ride) -> bool:
	return r.driven() and r.riders[0].side == Person.Side.ARMY


## A free place in the list of what can be ridden.
func free_slot() -> int:
	for q in _parked:
		if q.has("gone"):
			return q.id
	_parked.append({"id": _parked.size(), "gone": true, "at": Vector3.ZERO, "kind": "jeep"})
	return _parked.size() - 1


## Open ground near a place, also where the window of known ways does not reach.
func open_spot(p: Vector3) -> Vector3:
	var c := ground.cell(p)
	for r in 12:
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var q := (c + Vector2i(x, y)).clamp(Vector2i.ZERO, ground.size - Vector2i.ONE)
				if ground.blocked[q.y * ground.size.x + q.x] == 0:
					return data.on_ground(Vector3(ground.origin.x + q.x, 0, ground.origin.y + q.y))
	return data.on_ground(p)


func _get_on(r: Ride) -> void:
	if riding or hero.busy > 0.0 and not _starting:
		return
	let_down()
	hero.low = false
	hero._lock(null)
	riding = r
	_parked[r.id]["seen"] = true
	r.climb(hero)
	if Ride.KINDS[r.kind].tank > 0.0 and r.fuel <= 0.0:
		hud.toast(Tr.t("no_fuel"))
	hint("h_ride")


func _get_off() -> void:
	if riding == null or absf(riding.speed) > 5.0:
		return
	var r := riding
	riding = null
	for p in r.riders.duplicate():
		r.leave(p)
	hero._yaw = r.yaw


func _drive(delta: float) -> void:
	hero.aiming = false
	hero.aim_stick = Vector2.ZERO
	riding.drive(hero.stick if hero.busy <= 0.0 else Vector2.ZERO, delta)
	hero.busy = maxf(hero.busy - delta, 0.0)
	hero.exposed = maxf(hero.exposed - delta, 0.0)
	hero._calm += delta
	hero.hidden = false
	hero.mark = null
	# Friends who are close climb in.
	if absf(riding.speed) < 7.0:
		for c in team():
			if c.is_physics_processing() and c.hold_at == Vector3.INF and c.bleed < 0.0 and riding.has_seat() and c.global_position.distance_to(riding.global_position) < 4.2:
				riding.climb(c)


# ---------------------------------------------------------------- every moment

func _physics_process(delta: float) -> void:
	super(delta)
	if hero == null or over:
		return
	land.follow(hero.global_position + (hero.velocity if riding == null else riding.velocity) * 0.8, delta, hero.global_position.lerp(scout.at, 0.55 if not scout.top else 1.0) if scout.on else Vector3.INF)
	ruse.tick(delta)
	scout.tick(delta)
	if riding:
		_drive(delta)
	_queue_t -= delta
	if _queue_t <= 0.0 and _queue.size():
		# Making a man takes a phone a moment: one at a time.
		_queue_t = 0.12
		var f: Callable = _queue.pop_front()
		if f.is_valid():
			f.call()
	var h0 := int(clock)
	var hour := fposmod(clock, 24.0)
	clock += delta / (DAY_HOUR if hour > 6.0 and hour < 19.5 else NIGHT_HOUR)
	if int(clock) != h0:
		_hourly()
	_even()
	_wars(delta)
	convoy.tick(delta)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_live(0.5)
	_slow -= delta
	if _slow <= 0.0:
		_slow = 1.0
		_walkers(1.0)
		_wheels()
		_clean(1.0)
		market.tick()
		_goal_now()
	words_t = maxf(words_t - delta, 0.0)
	_save_t -= delta
	if _save_t <= 0.0 and _heat < 0.1:
		_save_t = 45.0
		_save()


func _story(_delta: float) -> void:
	pass


## The lamps of the port burn at night.
func _light_lamps() -> void:
	var on := smoothstep(0.35, 0.7, land.gloom)
	if on > 0.0:
		var h := hero.global_position
		var near := _lamps.filter(func(p: Vector3) -> bool: return absf(p.x - h.x) < 34.0 and absf(p.z - h.z) < 34.0)
		near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(h) < b.distance_squared_to(h))
		for i in _bulbs.size():
			_bulbs[i].visible = i < near.size()
			if i < near.size():
				_bulbs[i].global_position = near[i]
				_bulbs[i].light_energy = 2.6 * on
	elif _bulbs[0].visible:
		for l in _bulbs:
			l.visible = false


func _lit(p: Vector3) -> bool:
	if camp.size() and _hearth().distance_to(p) < 5.0:
		return true
	if land.home.get("name", "") == "cave" and sites.by_fire(p):
		return true
	for l in _bulbs:
		if l.visible and Vector2(l.global_position.x - p.x, l.global_position.z - p.z).length() < 6.0:
			return true
	return false


func light_sign() -> int:
	if land.gloom < 0.5:
		return -1
	return 1 if hero.exposed > 0.0 or _lit(hero.global_position) else 0


## Hunger, thirst, cold and blood.
## Should a gap between rocks ever hold him: he has pushed three ways for some seconds and stands where he stood. Then he is out.
var _held_at := Vector3.INF
var _held_t := 0.0
var _held_ways := 0


func _unstick(dt: float) -> void:
	var p := hero.global_position
	if riding or not hero.alive or p.distance_to(_held_at) > 1.0:
		_held_at = p
		_held_t = 0.0
		_held_ways = 0
		return
	if hero.stick.length() < 0.5 or hero.busy > 0.0:
		return
	_held_t += dt
	_held_ways |= 1 << (int(roundf(hero.stick.angle() / TAU * 8.0)) & 7)
	var n := 0
	for i in 8:
		n += _held_ways >> i & 1
	if _held_t < 5.0 or n < 3:
		return
	_held_t = 0.0
	for r: float in [2.0, 3.0, 4.0, 5.5]:
		for i in 12:
			var q := data.on_ground(p + Vector3(r, 0, 0).rotated(Vector3.UP, i * TAU / 12.0))
			if data.is_free(q) and absf(q.y - p.y) < r and ray(p + Vector3(0, 1.7, 0), q + Vector3(0, 1.2, 0), 1).is_empty() and ray(q + Vector3(0, 9.0, 0), q + Vector3(0, 0.4, 0), 1).is_empty():
				hero.global_position = q + Vector3(0, 0.1, 0)
				hero.reset_physics_interpolation()
				return


func _live(dt: float) -> void:
	_unstick(dt)
	land.breathe(hero.global_position, dt)
	land.set_hour(clock)
	weather.tick(dt)
	front.tick()
	Sfx.dark(land.gloom > 0.55)
	_light_lamps()
	_garrisons()
	_shelves()
	camping.tick()
	sites.tick(dt)
	men.tick(dt)
	officers.tick(dt)
	roadside.tick(dt)
	wild.tick(dt)
	_wood = {}
	for w in _woods:
		if absf(w.at.x - hero.global_position.x) < 2.6 and Vector2(w.at.x - hero.global_position.x, w.at.z - hero.global_position.z).length() < 2.3 and not emptied.has(w.id):
			_wood = w
	_villagers()
	var run := hero.speed_flat() > 5.0 and riding == null
	food = maxf(food - dt * 100.0 / 2300.0 * (1.5 if run else 1.0) * (0.5 if kitchen.has("full") else 1.0), 0.0)
	water = maxf(water - dt * 100.0 / 1650.0 * (1.7 if run else 1.0), 0.0)
	var goal := 100.0
	var h := hero.global_position
	var by_fire: bool = camp.size() and _hearth().distance_to(h) < 6.0 or sites.by_fire(h)
	if not by_fire:
		goal = lerpf(100.0, 84.0 if worn.has("coat_thick") else (62.0 if worn.has("coat") else 6.0), land.gloom)
		if land.home.size() or (riding and riding.kind in ["jeep", "truck"]):
			goal = maxf(goal, 72.0)
		elif weather.raining() > 0.5:
			goal = minf(goal, 70.0 if worn.has("coat_thick") else (58.0 if worn.has("coat") else 30.0))
		if ground.wet_at(h):
			goal = minf(goal, 45.0 if land.gloom < 0.5 else 0.0)
		if kitchen.has("warm"):
			# A hot meal inside him.
			goal = maxf(goal, 78.0)
	warm = move_toward(warm, goal, dt * (3.0 if goal > warm else 0.55))
	hero.tired = food <= 0.0 or water <= 0.0 or warm < 12.0
	var lose := 0.0
	if food <= 0.0:
		lose += 0.30
	if water <= 0.0:
		lose += 0.45
	if warm < 12.0:
		lose += 0.35
	if bleeding:
		lose += 0.85
		_blood_t -= dt
		if _blood_t <= 0.0:
			_blood_t = 1.5
			if riding == null:
				fx.stain(hero.global_position, 0.35)
	if lose > 0.0 and hero.alive:
		hero.hp -= lose * dt * lerpf(0.7, 1.15, Quality.hard * 0.5)
		hero._calm = 0.0
		if hero.hp <= 0.0:
			killer = Tr.t("k_blood" if bleeding else ("k_thirst" if water <= 0.0 else ("k_hunger" if food <= 0.0 else "k_cold")))
			hero.hp = 0.0
			if riding:
				_get_off_dead()
			hero._fall(hero.global_position + hero.forward(), null)
	elif food > 45.0 and water > 45.0 and warm > 40.0 and hero._calm > (4.0 if kitchen.has("mend") else 8.0) and hero.hp < hero.max_hp:
		hero.hp = minf(hero.hp + (1.6 if kitchen.has("mend") else 0.5) * dt, hero.max_hp)
	for w: Array in [["food", food, "h_food"], ["water", water, "h_water"], ["warm", warm, "h_cold"]]:
		if w[1] < 26.0:
			hint(w[2])
	if bleeding:
		hint("h_bleed")
	var z := ground.zone_at(h, 6.0)
	if z != place:
		place = z
		if z in PLACE_NAMES:
			glass.place_name(Tr.t("z_" + z), Tr.t("own_" + states[z].own) if ground.zones[z].kind in HELD else Tr.t("z_%s_sub" % z))
			if states[z].own == "army":
				_patrol_t = maxf(_patrol_t, 60.0)
	# Another kind of land, once he is well inside it: its name, and nothing more.
	var part := ground.region_at(h)
	_part_t = _part_t + dt if part != _part and z == "" else 0.0
	if _part < 0:
		_part = part
	elif _part_t > 5.0 and glass._where_t <= 0.0:
		_part = part
		_part_t = 0.0
		if not fought():
			glass.place_name(Tr.t("r_" + LandData.REGIONS[part]), "")
	_meet_t -= dt
	if _meet_t <= 0.0:
		_meet_t = _rng.randf_range(120.0, 230.0)
		_send_someone()
	if z == "" and riding == null and _heat < 0.05 and war.is_empty():
		_patrol_t -= dt
		if _patrol_t <= 0.0:
			_patrol_t = _rng.randf_range(170.0, 320.0)
			_road_patrol()


## In a free place two people come out of their houses, three once it has guns for them.
func _villagers() -> void:
	for z: String in _flags:
		var near: bool = _flags[z].distance_to(hero.global_position) < 58.0 and states[z].own == "free"
		var have: Array = _folk.get(z, [])
		if near and have.is_empty():
			_folk[z] = [null]
			_queue.append(func() -> void:
				var out := []
				if states[z].own != "free":
					_folk.erase(z)
					return
				for i in maxi(2, front.arms(z)):
					out.append(front.villager(z, i))
				_folk[z] = out)
		elif not near and have.size() and have[0] != null:
			for c: Variant in have:
				if is_instance_valid(c):
					_put_away(c)
			_folk.erase(z)


func struck(by: Person) -> void:
	if by is Stranger:
		killer = (by as Stranger).called
	elif by is Soldier:
		killer = Tr.t("k_army")
	elif by is Beast:
		killer = Tr.t("k_boar")
	else:
		killer = ""


func on_hurt(damage: float, _by: Person) -> void:
	if not bleeding and hero.alive and randf() < clampf(damage / 170.0, 0.12, 0.5):
		bleeding = true
		hud.toast(Tr.t("bleeding"))
	chart.warm(hero.global_position, 0.10)
	if riding and hero.hp <= 0.0:
		_get_off_dead()


func _get_off_dead() -> void:
	var r := riding
	riding = null
	for p in r.riders.duplicate():
		r.leave(p)


func _clean(dt: float) -> void:
	var h := hero.global_position
	for i in range(piles.size() - 1, -1, -1):
		var q := piles[i]
		if q.get("stash", false) and not q.bag.empty():
			continue
		q.t += dt
		if q.get("stash", false):
			stash = {}
		if (q.bag.empty() and q.at.distance_to(h) > 3.0) or q.t > (1500.0 if q.mine else 600.0):
			if is_instance_valid(q.node):
				q.node.queue_free()
			piles.remove_at(i)
	for i in range(bodies.size() - 1, -1, -1):
		var b := bodies[i]
		b["age"] = b.get("age", 0.0) + dt
		if b.age > 150.0 and b.at.distance_to(h) > 40.0 or b.at.distance_to(h) > 140.0:
			if is_instance_valid(b.who):
				if is_instance_valid(b.who.fallen_gun):
					b.who.fallen_gun.queue_free()
				b.who.queue_free()
			bodies.remove_at(i)
	# Men of a patrol who have lost their way are gone when nobody looks.
	for p in people.duplicate():
		if p.global_position.distance_to(h) < 105.0 or not p.alive or war.get("men", []).has(p):
			continue
		if p is Soldier and p.squad in ["road", "war", "help"] or p is Stranger and p.id >= 950 and not p.has_meta("spot"):
			_put_away(p)
	for id: String in emptied.keys():
		if clock - float(emptied[id]) > Loot.REFILL + 1.0:
			emptied.erase(id)


# ---------------------------------------------------------------- what lies at hand

func marks_near() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h := hero.global_position
	for d in drops:
		if d.at.distance_to(h) < 7.0 and absf(d.at.y - h.y) < 1.8:
			out.append(d.at + Vector3(0, 0.55, 0))
	for q in piles:
		if q.at.distance_to(h) < 12.0 and not q.bag.empty():
			out.append(q.at + Vector3(0, 0.9, 0))
	return out


func _story_action(h: Vector3) -> Dictionary:
	if riding:
		return {"key": "do_off", "do": _get_off} if absf(riding.speed) < 5.0 else {}
	var c := ward()
	if c and c.global_position.distance_to(h) < 2.2:
		return {"key": "do_raise", "do": _raise.bind(c)}
	var best := 1.75
	var out := {}
	for d in drops:
		var k: float = d.at.distance_to(h)
		if k < best and absf(d.at.y - h.y) < 1.6:
			best = k
			out = {"key": "do_take", "text": Items.label(d.what, d.n), "do": _pick_up.bind(d)}
	if out.size():
		return out
	var bare := ruse.spare(h) if not hunted() else {}
	if bare.size():
		return {"key": "do_strip", "do": ruse.strip.bind(bare)}
	var trap := traps.near(h)
	if trap.size() and not hunted():
		return {"key": "do_trap", "do": traps.lift.bind(trap)}
	var hurt := roadside.at_hand(h)
	if hurt.is_empty():
		hurt = wild.at_hand(h)
	if hurt.is_empty():
		hurt = fishing.at_hand(h)
	if hurt.size():
		return hurt
	for q in piles:
		if q.get("buried", false):
			if q.at.distance_to(h) < 2.0:
				return {"key": "do_dig", "icon": "dig", "do": _dig.bind(q)}
			continue
		if q.at.distance_to(h) < 2.0 and not q.bag.empty():
			return {"key": "do_search", "do": func() -> void: glass.open_bag()}
	var here := sites.at_hand(h)
	if here.size():
		return here
	if kitchen.at_fire():
		return {"key": "do_cook", "icon": "cook", "do": func() -> void: glass.open_cook()}
	var box := search.near(h)
	var into := {}
	if box.size() and not search.opened() and (search.fresh(box.id) or not search.stores[box.id].bag.empty()):
		into = {"key": "do_search", "icon": "lock" if search.locked(box) else Boxes.about(box).icon, "text": Tr.t("s_" + box.what), "do": search.open.bind(box)}
		if not box.has("half") or box.what == "hollow":
			return into
	if camp.size():
		if _chest_at().distance_to(h) < 1.7:
			return {"key": "do_open", "do": func() -> void: glass.open_bag()}
		if camp.at.distance_to(h) < 2.6 and land.gloom > 0.35:
			return {"key": "do_sleep", "do": _sleep}
		if camp.at.distance_to(h) < 2.6 or _hearth().distance_to(h) < 2.2 or camping.built("bench") and camping.place("bench").distance_to(h) < 1.8:
			return {"key": "do_camp", "do": func() -> void: glass.open_camp()}
	if not hunted() and market.near(h).size():
		return {"key": "do_trade", "do": func() -> void: glass.open_trade(market.near(hero.global_position))}
	here = men.at_hand(h)
	if here.is_empty():
		here = front.at_hand(h)
	if here.size():
		return here
	var r := _near_ride()
	if r and not r.driven():
		if r.broken:
			return {"key": "do_repair", "icon": "gear", "text": Items.label("scrap", Roadside.PARTS), "do": roadside.repair.bind(r)}
		return {"key": "do_ride", "icon": r.kind, "text": Tr.t(r.name_key()), "do": _get_on.bind(r)}
	for z: String in _flags:
		if _flags[z].distance_to(h) < 2.6:
			if states[z].own != "free" and _left_in(z) == 0 and not (war.get("zone", "") == z and war.on):
				return {"key": "do_flag", "do": _raise_flag.bind(z)}
			if states[z].own == "free" and int(clock / 24.0) > int(states[z].gift):
				return {"key": "do_supply", "do": _gift.bind(z)}
	var thirsty := _water_near() and (water < 60.0 or pack.count("flask_empty") > 0)
	if into.size() and not thirsty:
		# Under the open sky everything else comes first.
		return into
	if _wood.size():
		return {"key": "do_wood", "do": _break_up.bind(_wood)}
	if _water_near() and (water < 88.0 or pack.count("flask_empty") > 0):
		return {"key": "do_drink", "do": _drink}
	return {}


## Once a day a free village shares what it has.
func _gift(z: String) -> void:
	states[z].gift = int(clock / 24.0)
	var b := Bag.make(6, [["bread", 3], ["can", 1], ["rags", 2], ["rounds", 15]])
	if z in ["town", "base"]:
		b.add("medkit", 1)
		b.add("fuel", 1)
	leave_pile(data.on_ground(hero.global_position + hero.forward() * 0.8), b)
	Sfx.ui("take")
	hud.toast(Tr.t("gift"))
	market.tell()


func act() -> void:
	super()
	_find_action()


## Boards and logs for the camp.
func _break_up(w: Dictionary) -> void:
	hero.busy = 1.9
	hero.figure.play_full("kneel_work", 1.2)
	Sfx.at("step_wood", w.at, 2.0)
	await _wait(0.9)
	Sfx.at("step_wood", w.at, 3.0)
	await _wait(0.9)
	if not hero.alive:
		return
	hero.figure.stop_actions()
	var left := pack.add("wood", w.n)
	if left == w.n:
		hud.toast(Tr.t("full"))
		return
	emptied[w.id] = clock
	_wood = {}
	hud.toast("+ " + Items.label("wood", w.n - left))
	Sfx.ui("take")
	hint("h_wood")


# ---------------------------------------------------------------- rules that differ here

func _covers(at: Vector3) -> Array:
	return ground.cover_near(at)


func wet(at: Vector3) -> bool:
	return ground.wet_at(at)


func _wooden(at: Vector3) -> bool:
	return absf(ground.height(at.x, at.z) - ground.ground(at.x, at.z)) > 0.4


func reach(base: float, p: Person, by: Soldier) -> float:
	var g := land.gloom
	base *= weather.dim() * front.eyes(g)
	if g <= 0.0:
		return base
	var k := 0.46
	if p == null:
		k = 0.5
	elif (p == hero and hero.exposed > 0.0) or _lit(p.global_position):
		k = 1.0
	elif by.mood == Soldier.Mood.FIGHT:
		k = 0.62
	return base * lerpf(1.0, k, g)


func _eye() -> Array:
	if scout.on:
		return [scout.at - hero.global_position, 15.0 if not scout.top else 22.0, true]
	if riding:
		var v := riding.velocity * Vector3(1, 0, 1)
		return [v * 0.55, lerpf(19.0, 30.0, clampf(v.length() / 13.0, 0.0, 1.0))]
	if land.home.size() and _aim_hold <= 0.0 and _heat < 0.3:
		return [Vector3.ZERO, 14.0]
	return []


func far_from_eye(at: Vector3) -> float:
	var d := at.distance_to(hero.global_position)
	return minf(d, at.distance_to(scout.at)) if scout.on else d


func _open_at() -> Array:
	return [scout.at, 2.6] if scout.on else super()


func looking_far() -> bool:
	return scout.on


func marked(p: Person) -> bool:
	return scout.has(p)


func guise(s: Soldier, p: Person, d: float) -> float:
	return ruse.look(s, d) if p == hero else 1.0


func guise_sign() -> Array:
	return ruse.sign_()


func deed() -> void:
	ruse.deed()


func on_spotted(s: Soldier) -> void:
	super(s)
	if s.foe == hero:
		ruse.spotted()


func alarm(by: Soldier) -> void:
	whistled = false
	super(by)
	whistled = false
	if not front.wired():
		# Nobody at the other end of the line.
		hint("h_wire")
		return
	# Three more from the next street, if there is room for them.
	var n := 0
	for p in people:
		if p is Soldier and p.alive:
			n += 1
	if n > 9:
		return
	for i in 2:
		_queue.append(func() -> void:
			var a := by.global_position + (by.global_position - hero.global_position).normalized() * 30.0 if is_instance_valid(by) else hero.global_position + Vector3(40, 0, 0)
			var c := ground.nearest_free(ground.cell(a + Vector3(i * 1.5, 0, i)))
			var s := _soldier(Vector3(data.origin.x + c.x, 0, data.origin.y + c.y), [], 0.0, "rifle")
			s.squad = "help"
			s.alert(hero.global_position, hero))


func fought() -> bool:
	if super():
		return true
	for p in people:
		if p is Stranger and p.alive and p.bond == "foe" and p.foe == hero:
			return true
	return false


func _is_foe(p: Person) -> bool:
	return super(p) or p is Stranger and p.alive and p.bond == "foe" and p.bleed < 0.0


## Strangers hear a shot as well as any soldier.
func noise(at: Vector3, radius: float, by: Person, loud: bool) -> void:
	if loud and by == hero and men:
		men.shot()
		roadside.shot(at)
	radius *= weather.hush(loud)
	if not loud:
		radius *= sites.hush(at)
	super(at, radius, by, loud)
	if loud and radius >= 20.0:
		for p in people:
			if p is Stranger and p != by and p.global_position.distance_to(at) < radius and not (by and by.seated):
				p.hear_shot(at, by)


func _watch(delta: float) -> void:
	super(delta)
	for p in people:
		if p is Stranger and p.alive:
			_show(p, delta)


func _on_died(p: Person) -> void:
	if p is Beast:
		wild.fell(p)
		return
	fx.stain(p.global_position + p.forward() * -0.2)
	Sfx.at("death", p.global_position, -4.0)
	get_tree().create_timer(0.55, false).timeout.connect(func() -> void:
		if is_instance_valid(p):
			Sfx.at("fall", p.global_position, -5.0))
	var at := data.on_ground(p.global_position + p.forward() * 0.5)
	if land.home.size() and p.global_position.distance_to(hero.global_position) < 8.0:
		at.y = p.global_position.y
	if p == hero:
		_fell(at)
		return
	stats.kills += 1
	var b := {"at": p.global_position, "gun": "", "ammo": "rifle", "rounds": 0, "who": p, "bomb": false}
	if p is Soldier and not (p is Dog) and p.has_meta("clean"):
		b["clean"] = true
	bodies.append(b)
	people.erase(p)
	chart.strike(p)
	if p is Stranger:
		var s: Stranger = p
		if s.gun != "":
			s.bag.room += 1
			s.bag.add(s.gun, 1)
		leave_pile(at, s.bag)
		if s.has_meta("spot"):
			var m: Array = s.get_meta("spot")
			states[m[0]].dead[m[1]] = clock
			if states[m[0]].own == "other" and _left_in(m[0]) == 0:
				glass.banner(Tr.t("cleared") % Tr.t("z_" + m[0]), Tr.t("cleared_sub"))
				_goal_now()
		for q in crowd:
			if q.get("man") is Object and q.man == s:
				q["man"] = null
				q["gone"] = clock + _rng.randf_range(12.0, 30.0)
		companion = team()[0] if team().size() else null
		return
	if p is Soldier:
		front.note_kill(p)
		if p is Officer:
			officers.fell(p)
		_out_of_it(p)
		if p.kind == "officer":
			p.whistle = -1.0
			for q in people:
				if q is Soldier and q.alive and not (q is Dog) and q.global_position.distance_to(p.global_position) < 26.0:
					q.waver(randf_range(1.6, 3.2))
		if p is Dog:
			return
		_shock(p.global_position)
		leave_pile(at, _carried(p))


## One man fewer in his place.
func _out_of_it(p: Soldier) -> void:
	if not p.id.contains("|"):
		return
	var z: String = p.id.get_slice("|", 0)
	var dead: Dictionary = states[z].dead
	dead[int(p.id.get_slice("|", 1))] = clock
	if z in _flags and _left_in(z) == 0:
		glass.banner(Tr.t("cleared") % Tr.t("z_" + z), Tr.t("cleared_sub"))
		_goal_now()


## He gave up: his gun and pack are the hero's, and he talks.
func on_yield(s: Soldier) -> void:
	Sfx.at("huh", s.global_position, -2.0)
	hud.toast(Tr.t("yields"))
	hint("h_ask")
	stats["spared"] = int(stats.get("spared", 0)) + 1
	chart.strike(s)
	_out_of_it(s)
	leave_pile(data.on_ground(s.global_position + s.forward() * 0.9), _carried(s))
	bodies.append({"at": s.global_position, "gun": "", "ammo": "rifle", "rounds": 0, "who": s, "bomb": false, "tied": true})
	people.erase(s)


## The others here, and one thing more.
func tell() -> void:
	told_t = 90.0
	if _rng.randf() < 0.6 and officers.tell():
		return
	var z := chart.unknown(hero.global_position, ["village", "post", "town", "base", "fort", "quarry"])
	if z != "":
		chart.report(z)
	var news := market.news()
	if "men" in news:
		spy()
	elif "convoy" in news:
		hear_of_convoy()
	elif "stash" in news:
		hide_stash()
	else:
		hud.toast(Tr.t("told_men"))


func tucked_away(at: Vector3) -> bool:
	return super(at) or land.home.size() > 0


## What a soldier has on him.
func _carried(p: Soldier) -> Bag:
	var b := Bag.make(8)
	b.add("smg" if p.gun == "smg" else "rifle", 1)
	b.add("rounds_smg" if p.gun == "smg" else "rounds", int((_rng.randi_range(12, 30) if p.gun == "smg" else _rng.randi_range(4, 11)) * Gear.of("pouch", [1.0, 1.5, 2.0])))
	if p.kind == "officer":
		b.add("army_map", 1)
		b.add("keys", 1)
	elif p.who == "sergeant" and p.id.begins_with("fort|"):
		# He has the cells.
		b.add("keys", 1)
	if p.kind == "officer":
		if _rng.randf() < 0.45:
			b.add("binoculars", 1)
	if p is Officer:
		b.room = 14
		officers.carried(p, b)
	if p.kind == "grenadier" and p.bombs > 0:
		b.add("grenade", mini(p.bombs, 2))
	for q: Array in [["bread", 0.28], ["can", 0.22], ["rags", 0.34], ["flask", 0.16], ["cigarettes", 0.30], ["medkit", 0.05]]:
		if _rng.randf() < q[1]:
			b.add(q[0], 1)
	return b


# ---------------------------------------------------------------- what smugglers know, and the pocket

func hear_of_convoy() -> void:
	if not convoy.active() and not convoy.plan(Convoy.EARLY):
		return
	convoy.known = true
	convoy.announce()


## The same from an officer's map, without a word.
func map_of_convoy() -> void:
	if convoy.active() or convoy.plan(Convoy.EARLY):
		convoy.known = true


## A chest somebody buried and never came back for: off the road, where a man can walk to it.
func hide_stash(word := "stash_told") -> void:
	var h := Vector2(hero.global_position.x, hero.global_position.z)
	var at := Vector3.INF
	for n in 60:
		var line: PackedVector2Array = ground.roads.values()[_rng.randi() % ground.roads.size()]
		var i := _rng.randi_range(3, line.size() - 4)
		var d := line[i].distance_to(h)
		if d < 110.0 or d > 420.0 and n < 40:
			continue
		var side := (line[i + 1] - line[i - 1]).orthogonal().normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
		# Step by step away from the road: every step must be open ground.
		var far := _rng.randi_range(16, 34)
		var good := true
		for k in range(1, far + 1):
			var p := line[i] + side * k
			var c := ground.cell(Vector3(p.x, 0, p.y))
			good = good and ground.blocked[c.y * ground.size.x + c.x] == 0 and not ground.wet_at(data.on_ground(Vector3(p.x, 0, p.y)))
		var end := line[i] + side * far
		if good and ground.zone_at(Vector3(end.x, 0, end.y), 12.0) == "":
			at = data.on_ground(Vector3(end.x, 0, end.y))
			break
	if at == Vector3.INF:
		at = open_spot(Vector3(ground.zones.ruin1.at[0] + 9.0, 0, ground.zones.ruin1.at[1]))
	var b := Bag.make(12, [["rounds", _rng.randi_range(20, 40)], ["medkit", 1], ["can", 2], ["fuel", 1], ["grenade", _rng.randi_range(1, 3)]])
	b.add("gold", _rng.randi_range(1, 3))
	var best: String = ["smg", "big_bag", "coat_thick", "gun_parts", "boots", "scoped", "silent"][_rng.randi() % 7]
	b.add(best, 1)
	if best == "silent":
		b.add("rounds_smg", 18)
	var q := {"at": at, "bag": b, "t": 0.0, "mine": false, "stash": true, "buried": true}
	piles.append(q)
	_show_pile(q)
	stash = q
	hud.toast(Tr.t(word))


## How many hold the nearest place he does not know about.
func spy() -> void:
	var best := INF
	var who := ""
	for z: String in _flags:
		var d: float = _flags[z].distance_to(hero.global_position)
		if states[z].own == "army" and not spied(z) and d < best:
			best = d
			who = z
	if who == "":
		return
	spies[who] = clock + 48.0
	hud.toast(Tr.t("spy_told") % [Tr.t("z_" + who), chart.report(who)])


func spied(z: String) -> bool:
	return float(spies.get(z, -1.0)) > clock


## A soldier is after him. That others fight somewhere does not disturb a trade.
func hunted() -> bool:
	for p in people:
		if p is Soldier and p.alive and p.mood == Soldier.Mood.FIGHT and p.foe == hero:
			return true
	return false


## Into the hidden pocket goes one small thing; what was in it comes out.
func hide_away(what: String) -> bool:
	if not Items.SMALL.has(what) or not take_out():
		return false
	var n := pack.take(what, Items.SMALL[what])
	if n:
		pocket = [what, n]
	_even(true)
	return n > 0


func take_out() -> bool:
	if pocket.is_empty():
		return true
	var trial := Bag.back(pack.keep())
	if trial.add(pocket[0], pocket[1]) > 0:
		hud.toast(Tr.t("full"))
		return false
	pack.add(pocket[0], pocket[1])
	pocket = []
	_even(true)
	return true


## The hero is down. Whoever killed him takes it all; if it was the army, it lies where he fell.
func _fell(at: Vector3) -> void:
	# The pocket stays shut: whoever searches him does not find it.
	var b := Bag.make(40)
	pack.pour(b)
	for g: String in hero.guns:
		b.add(g, 1)
	if hero.gun != "" and not hero.guns.has(hero.gun):
		b.add(hero.gun, 1)
	for w: String in worn:
		b.add(w, 1)
	if pack.room > 12:
		b.add("big_bag", 1)
	worn = {}
	fine = {}
	scout.put_away()
	pack = Bag.make(12)
	var thief: Stranger = null
	for p in people:
		if p is Stranger and p.alive and p.bond == "foe" and p.called == killer:
			thief = p
	if thief:
		thief.bag.room += 30
		b.pour(thief.bag)
		for q in crowd:
			if q.get("man") is Object and q.man == thief:
				q["thief"] = true
	else:
		leave_pile(at, b, true)
	stats["thief"] = thief.called if thief else ""
	stats["killer"] = killer
	stats["falls"] = int(stats.get("falls", 0)) + 1
	chart.happened("fell", at)
	chart.warm(at, 0.4)
	_store(true)
	_lost("fell")


# ---------------------------------------------------------------- keeping it

func _save() -> void:
	if _starting or not hero.alive or over:
		return
	_store(false)


func _soldier(at: Vector3, points: Array[Vector3], look: float, gun := "rifle", who := "soldier", wait := 3.0) -> Soldier:
	var s := super(at, points, look, gun, who, wait)
	front.school(s)
	return s


func _store(dead: bool, won := false) -> void:
	var who := []
	for q in crowd:
		var k := q.duplicate()
		if q.get("man") is Object and is_instance_valid(q.man):
			k.merge(q.man.keep(), true)
		k.erase("man")
		if dead and k.get("bond", "") == "ally":
			# Without him they go their own way.
			k.bond = "calm"
			k.trust = 2
			k.erase("errand")
		who.append(k)
	var wheels := []
	for q in _parked:
		if q.has("convoy"):
			wheels.append({"id": q.id, "gone": true, "at": Vector3.ZERO, "kind": q.kind})
			continue
		var k := q.duplicate()
		if q.get("node") is Object and is_instance_valid(q.node):
			k.merge(q.node.keep(), true)
		k.erase("node")
		wheels.append(k)
	var heaps := []
	for q in piles:
		heaps.append({"at": q.at, "bag": q.bag.keep(), "t": q.t, "mine": q.mine, "stash": q.get("stash", false), "buried": q.get("buried", false)})
	var guns := {}
	for g: String in hero.guns:
		guns[g] = hero.in_mag if g == hero.gun else int(hero.guns[g].mag)
	var d := {"mode": "land", "shape": SHAPE, "clock": clock, "states": states, "crowd": who, "rides": wheels, "piles": heaps, "emptied": emptied, "stats": stats,
		"pack": pack.keep(), "worn": worn, "fine": fine, "food": food, "water": water, "warm": warm, "bleeding": bleeding, "hp": hero.hp, "guns": guns, "gun": hero.gun, "riding": riding.id if riding else -1, "dead": dead}
	if not dead:
		d["at"] = hero.global_position if riding == null else riding.global_position
	if camp.size():
		d["camp"] = {"at": camp.at, "yaw": camp.yaw, "chest": camp.chest.keep(), "built": camp.get("built", []), "guards": camp.get("guards", [])}
	d["convoy"] = convoy.keep()
	d["guise"] = ruse.keep()
	d["traps"] = traps.keep()
	d["market"] = market.keep()
	d["pocket"] = pocket
	d["sites"] = sites.keep()
	d["spies"] = spies
	d["front"] = front.keep()
	d["officers"] = officers.keep()
	d["roadside"] = roadside.keep()
	d["kitchen"] = kitchen.keep()
	d["fishing"] = fishing.keep()
	d["stores"] = search.keep()
	d["unlocked"] = search.unlocked
	d["seen_locks"] = search.seen_locks
	d["sky"] = weather.seed_
	d["chart"] = chart.keep()
	if won:
		d["won"] = true
	if war.size():
		d["war"] = {"zone": war.zone, "by": war.by, "left": war.left}
		if war.get("last", false):
			d.war["last"] = true
			d.war["wave"] = war.wave
	Keep.write(FILE, d)


## Where he can wake up again: the camp, every free place, the shore.
static func beds(saved: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if saved.has("camp"):
		out.append("camp")
	if saved.get("sites", {}).has("den"):
		out.append("den")
	for z: String in PLACE_NAMES:
		if saved.get("states", {}).get(z, {}).get("own", "") == "free":
			out.append(z)
	out.append("shore")
	return out


func _warm_more(at: Vector3) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for f: String in ["drifter_a", "drifter_b", "drifter_c", "mourad_army", "hound", "eye", "wall"]:
		var b: Node3D = load("res://art/people/%s.glb" % f).instantiate()
		out.append(b)
		Figure.dress(b.find_children("*", "MeshInstance3D", true, false)[0])
	for w: String in Items.LIST:
		out.append(Items.model(w))
	for w: String in Boxes.ALL:
		for n: String in [Boxes.model(w)] + Boxes.ALL[w].parts.map(func(q: Array) -> String: return w + "__" + q[0]):
			var m := MeshInstance3D.new()
			m.mesh = LandStage.mesh_of(n)
			out.append(m)
	for w: String in ["bag", "chest", "tent_camp", "jeep", "truck", "motorbike", "fire_pit", "crate_wood", "crate_ammo", "sack_bag", "lantern", "trap_wire", "trap_mine", "jail_door", "mill_wheel"]:
		var m := MeshInstance3D.new()
		m.mesh = LandStage.mesh_of(w)
		out.append(m)
	for w: String in Beast.KINDS:
		var f := BeastFigure.new(w)
		out.append(f)
		if f.wings:
			f.wings.visible = true
	# What rain and a blown-up mast are drawn with.
	var drop := MeshInstance3D.new()
	drop.mesh = weather._drops.mesh
	out.append(drop)
	var black := MeshInstance3D.new()
	black.mesh = LandStage.mesh_of("fuel")
	black.material_override = load("res://world/mat/charred.tres")
	out.append(black)
	for n in out:
		add_child(n)
		n.global_position = at + Vector3(randf_range(-4, 4), 0, randf_range(-3, 3))
	return out

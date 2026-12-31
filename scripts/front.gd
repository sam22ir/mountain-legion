class_name Front
extends Node
## The war as a whole: what the army lives on and what happens when it is blown up, what it learns from the way the hero fights, the
## villages that arm themselves and ask for help, the last battle for the airfield, and the season after it.

## What can be blown up, and which thing of the land it is. Its zone must still be the army's.
const TARGETS := {
	"mast": {"thing": "mast", "zone": "base", "near": Vector2(236, -304), "reach": 2.6},
	"fuel_base": {"thing": "fuel", "zone": "base", "near": Vector2(244, -284), "reach": 2.8},
	"fuel_town": {"thing": "fuel", "zone": "town", "near": Vector2(118, 290), "reach": 2.8},
	"plane_a": {"thing": "plane", "zone": "base", "near": Vector2(156, -308), "reach": 6.2},
	"plane_b": {"thing": "plane", "zone": "base", "near": Vector2(352, -334), "reach": 6.2},
}
## Hours until the army has put one of them up again.
const REBUILD := 72.0
const NADES := 3
const FUSE := 7.0
## Men the airfield loses for each free village and each plane, and how many never leave it.
const PER_VILLAGE := 2
const PER_PLANE := 3
const LESS := 15
## Free villages without which the last battle does not begin.
const NEED := 4
## The last battle, wave after wave: [who, gun].
const WAVES := [
	[["soldier", "rifle"], ["sergeant", "smg"], ["soldier", "rifle"], ["soldier", "rifle"], ["soldier", "smg"]],
	[["soldier", "rifle"], ["sergeant", "smg"], ["grenadier", "rifle"], ["soldier", "smg"], ["soldier", "rifle"], ["sergeant", "smg"], ["soldier", "rifle"]],
	[["officer", "smg"], ["grenadier", "rifle"], ["sergeant", "smg"], ["soldier", "rifle"], ["sergeant", "smg"], ["grenadier", "rifle"], ["soldier", "smg"], ["soldier", "rifle"], ["soldier", "rifle"]],
]
const REST := 14.0
## How often the hero must do the same until the army has learnt it, and learnt it well. A quarter is forgotten every day.
const LESSONS := {"far": [10.0, 24.0], "night": [10.0, 24.0], "knife": [7.0, 16.0], "road": [2.0, 4.0]}
const FAR_KILL := 21.0
const ARMS := 3
## What a village may ask for: the thing, and how many.
const WANTS := {"medicine": ["medkit", 1], "food": ["can", 4], "wood": ["wood", 6]}
const HUNT := 5
const FAME_JOIN := 3

var g: Land
var season := 1
var began := 0.0
## Which targets are down, since when.
var broken := {}
var learnt := {"far": 0.0, "night": 0.0, "knife": 0.0, "road": 0.0}
var told := {}
var jobs := {}
var fame := 0
var allies: Array[Comrade] = []
var _at := {}
var _smoke := {}
var _busy := false


func back(d: Dictionary) -> void:
	season = d.get("season", 1)
	began = d.get("began", 0.0 if g.clock < 24.0 else g.clock)
	broken = d.get("broken", {})
	learnt.merge(d.get("learnt", {}), true)
	told = d.get("told", {})
	jobs = d.get("jobs", {})
	fame = d.get("fame", 0)
	for k: String in TARGETS:
		var best := 9.0
		for t: Array in g._all_of(TARGETS[k].thing):
			var far := Vector2(t[1], t[3]).distance_to(TARGETS[k].near)
			if far < best:
				best = far
				_at[k] = Vector3(t[1], t[2], t[3])
		if broken.has(k):
			g.land.wreck(_at[k], true)


func keep() -> Dictionary:
	return {"season": season, "began": began, "broken": broken, "learnt": learnt, "told": told, "jobs": jobs, "fame": fame}


## The save of a season that was won becomes the first morning of the next. The camp, the chest, the pack and the friends stay his.
static func renew(saved: Dictionary) -> Dictionary:
	var k := saved.duplicate(true)
	var f: Dictionary = k.get("front", {})
	var day := float(int(float(k.clock) / 24.0) + 1) * 24.0 + 8.0
	var half := {}
	for w: String in f.get("learnt", {}):
		half[w] = float(f.learnt[w]) * 0.5
	k["front"] = {"season": int(f.get("season", 1)) + 1, "began": day, "learnt": half, "fame": f.get("fame", 0)}
	k.clock = day
	for w: String in ["states", "spies", "emptied", "war", "convoy", "wake", "won", "at", "officers"]:
		k.erase(w)
	k["crowd"] = k.get("crowd", []).filter(func(q: Dictionary) -> bool: return q.bond == "ally")
	var n := 0
	for q: Dictionary in k.crowd:
		q["id"] = n
		q.erase("errand")
		n += 1
	k["riding"] = -1
	k["chart"] = Chart.renew(k.get("chart", {}))
	k["hp"] = 100.0
	k["bleeding"] = false
	k["food"] = maxf(k.food, 70.0)
	k["water"] = maxf(k.water, 70.0)
	k["warm"] = 100.0
	k["stats"] = {"time": 0.0, "kills": 0, "seen": 0, "letters": []}
	k["renewed"] = true
	return k


# ---------------------------------------------------------------- what the army lives on

func at(k: String) -> Vector3:
	return _at.get(k, Vector3.INF)


## It stands and it is theirs.
func works(k: String) -> bool:
	return _at.has(k) and not broken.has(k) and g.states[TARGETS[k].zone].own == "army"


## Somebody answers when a post calls for help.
func wired() -> bool:
	return works("mast")


## A convoy can start here.
func fuelled(z: String) -> bool:
	return works("fuel_" + z)


## Whether any convoy can still set out.
func rolling() -> bool:
	var depots := ["base", "town"].filter(func(z: String) -> bool: return g.states[z].own == "army")
	return depots.is_empty() or depots.any(fuelled)


func free_villages() -> int:
	var n := 0
	for z: String in g._flags:
		n += 1 if z != "base" and g.states[z].own == "free" else 0
	return n


## How many men the airfield had to send away.
func less() -> int:
	return mini(free_villages() * PER_VILLAGE + (PER_PLANE if broken.has("plane_a") else 0) + (PER_PLANE if broken.has("plane_b") else 0), LESS)


## This spot of the airfield stands empty.
func thin(i: int) -> bool:
	return (i * 7) % 18 < less()


func charges() -> bool:
	return g.pack.count("charge") > 0 or g.hero.grenades + g.pack.count("grenade") >= NADES


## What he can do here: blow something up, or help the people of a free village.
func at_hand(h: Vector3) -> Dictionary:
	if not _busy:
		for k: String in TARGETS:
			if works(k) and Vector2(_at[k].x - h.x, _at[k].z - h.z).length() < TARGETS[k].reach and not g.hero.low:
				if charges():
					return {"key": "do_blow", "icon": "charge", "do": blow.bind(k)}
				g.hint("h_target")
	for z: String in g._folk:
		if g.states[z].own != "free":
			continue
		for c: Variant in g._folk[z]:
			if is_instance_valid(c) and c.global_position.distance_to(h) < 2.3:
				return _with(z)
	return {}


func blow(k: String) -> void:
	var hero := g.hero
	_busy = true
	hero.low = true
	hero.busy = 1.7
	hero.figure.play_full("kneel_work", 1.0)
	await g._wait(1.6)
	if not hero.alive or g.over:
		_busy = false
		return
	hero.figure.stop_actions()
	if g.pack.take("charge", 1) == 0:
		var left := NADES - g.pack.take("grenade", NADES)
		hero.grenades = maxi(hero.grenades - left, 0)
	g._even(true)
	Sfx.ui("lock")
	g.hud.toast(Tr.t("fuse") % int(FUSE))
	var spot := g.data.on_ground(hero.global_position + hero.forward() * 0.6)
	var note := {"at": spot, "left": FUSE, "reach": 7.5, "foe": true}
	g.nades.append(note)
	await g._wait(FUSE)
	g.nades.erase(note)
	_busy = false
	if g.over:
		return
	fall(k)


## It is gone, and the army feels it.
func fall(k: String) -> void:
	var p: Vector3 = _at[k]
	broken[k] = g.clock
	g.blast(p + Vector3(0, 0.6, 0), 7.5, g.hero)
	g.noise(p, 90.0, g.hero, true)
	g.land.wreck(p, true)
	if TARGETS[k].thing != "mast":
		for i in 2:
			get_tree().create_timer(0.35 + i * 0.5, false).timeout.connect(func() -> void:
				g.fx.blast(p + Vector3(1.6 - i * 3.0, 0.4, 1.0 - i * 1.7))
				Sfx.at("blast", p, 3.0))
	else:
		Sfx.at("mast", p, 3.0)
		for w: String in learnt:
			# What was reported about him never arrives.
			learnt[w] = float(learnt[w]) * 0.4
			told.erase(w)
	g.glass.banner(Tr.t("t_%s_down" % TARGETS[k].thing), Tr.t("t_%s_sub" % TARGETS[k].thing))
	g._worth("blow_%s_%d" % [k, season], 2)
	fame += 1
	g.chart.happened("blown", p, k)
	g.stats["blown"] = int(g.stats.get("blown", 0)) + 1
	g._save()


func _smoking() -> void:
	for k: String in _at:
		var here: bool = broken.has(k) and _at[k].distance_to(g.hero.global_position) < 75.0
		if here and not _smoke.has(k):
			_smoke[k] = g.fx.smoulder(_at[k] + Vector3(0, 0.6, 0), 1.0)
		elif not here and _smoke.has(k):
			_smoke[k].queue_free()
			_smoke.erase(k)


func _repairs() -> void:
	for k: String in broken.keys():
		if g.clock - float(broken[k]) > REBUILD and g.states[TARGETS[k].zone].own == "army" and _at[k].distance_to(g.hero.global_position) > 130.0:
			broken.erase(k)
			g.land.wreck(_at[k], false)
			g.hud.toast(Tr.t("t_%s_up" % TARGETS[k].thing))


# ---------------------------------------------------------------- what it learns

func level(what: String) -> int:
	var n := 0
	for need: float in LESSONS[what]:
		n += 1 if float(learnt[what]) >= need else 0
	# Every season it comes back a little wiser about the two oldest tricks.
	return clampi(maxi(n, season - 1 if what in ["far", "night"] else 0), 0, 2)


func note(what: String, n := 1.0) -> void:
	learnt[what] = float(learnt[what]) + n
	var l := level(what)
	if l > int(told.get(what, 0)):
		told[what] = l
		g.glass.banner(Tr.t("army_learnt"), Tr.t("l_" + what))
		Sfx.ui("spotted")


## One of theirs is dead. How it was done is what the others will talk about.
func note_kill(s: Soldier) -> void:
	for z: String in jobs:
		var j: Dictionary = jobs[z]
		if j.what == "hunt" and j.state == "on" and int(j.got) < HUNT:
			j.got = int(j.got) + 1
			if int(j.got) == HUNT:
				g.hud.toast(Tr.t("job_ready") % Tr.t("z_" + z))
	if s.hurt_by != g.hero:
		return
	if s._held:
		note("knife")
	elif s.global_position.distance_to(g.hero.global_position) > FAR_KILL:
		note("far")
	if g.land.gloom > 0.5:
		note("night")


## What a new man has been told before he was sent out.
func school(s: Soldier) -> void:
	var k := level("knife")
	if k and g._rng.randf() < 0.45 * k:
		s.wary = true


## How much farther they see.
func eyes(night: float) -> float:
	return 1.0 + 0.10 * level("far") + 0.10 * level("night") * night


# ---------------------------------------------------------------- the villages

func arms(z: String) -> int:
	return int(g.states[z].get("arms", 0))


## The army's or a band's chance to take a village while the hero is elsewhere.
func falls(z: String) -> float:
	return clampf(0.68 - 0.2 * arms(z), 0.08, 1.0)


func gun_to_spare() -> String:
	for w: String in ["rifle", "smg"]:
		if g.pack.count(w) > 0:
			return w
	return ""


func arm(z: String) -> void:
	var w := gun_to_spare()
	if w == "" or arms(z) >= ARMS:
		return
	g.pack.take(w, 1)
	g._even(true)
	g.states[z]["arms"] = arms(z) + 1
	fame += 1
	g.hero.figure.play_upper("interact", 1.6)
	Sfx.ui("take")
	var men: Array = g._folk.get(z, [])
	var i := arms(z) - 1
	if i < men.size() and is_instance_valid(men[i]):
		hand(men[i], w)
	elif men.size():
		men.append(villager(z, i))
	g.hud.toast(Tr.t("armed") % [Tr.t("z_" + z), arms(z), ARMS])
	g.hint("h_arms")
	g._save()


func hand(c: Comrade, w := "rifle") -> void:
	c.arm(w, -1, 60)
	c.join(true)


func villager(z: String, i: int) -> Comrade:
	var all: Array = g.ground.zones[z].spots
	var p: Array = all[(i + 1) % all.size()]
	var c: Comrade = g._add(Comrade.new(), ["farmer", "yanis", "drifter_a"][i % 3], Vector3(p[0], 0, p[1]), g._rng.randf() * TAU)
	c.hold_at = c.global_position
	c.look_at_yaw = g._rng.randf() * TAU
	if i < arms(z):
		hand(c)
	return c


# ---------------------------------------------------------------- what they ask of him

func job(z: String) -> Dictionary:
	var day := int(g.clock / 24.0)
	var j: Dictionary = jobs.get(z, {})
	if j.is_empty() or int(j.day) < day and j.state != "on":
		var kinds: Array = WANTS.keys() + ["hunt"]
		var others := g._flags.keys().filter(func(o: String) -> bool: return o != z and g.states[o].own == "free")
		if others.size():
			kinds.append_array(["letter", "letter"])
		j = {"what": kinds[g._rng.randi() % kinds.size()], "day": day, "state": "open", "got": 0}
		if j.what == "letter":
			j["to"] = others[g._rng.randi() % others.size()]
		jobs[z] = j
	return j


func words(z: String) -> String:
	var j: Dictionary = jobs[z]
	match j.what:
		"hunt":
			return Tr.t("job_hunt") % [Tr.t("z_" + z), int(j.got), HUNT]
		"letter":
			return Tr.t("job_letter") % [Tr.t("z_" + z), Tr.t("z_" + j.to)]
	return Tr.t("job_" + j.what) % [Tr.t("z_" + z), mini(g.pack.count(WANTS[j.what][0]), WANTS[j.what][1]), WANTS[j.what][1]]


func ready(z: String) -> bool:
	var j: Dictionary = jobs.get(z, {})
	if j.get("state", "") != "on":
		return false
	if j.what == "hunt":
		return int(j.got) >= HUNT
	return WANTS.has(j.what) and g.pack.count(WANTS[j.what][0]) >= int(WANTS[j.what][1])


## With one of the people of this village.
func _with(z: String) -> Dictionary:
	for from: String in jobs:
		if jobs[from].what == "letter" and jobs[from].state == "on" and jobs[from].to == z:
			return {"key": "do_letter", "icon": "job", "do": finish.bind(from)}
	if ready(z):
		return {"key": "do_give", "icon": "job", "do": finish.bind(z)}
	if arms(z) < ARMS and gun_to_spare() != "":
		return {"key": "do_arm", "icon": "guard", "do": arm.bind(z)}
	if job(z).state == "open":
		return {"key": "do_help", "icon": "talk", "do": take.bind(z)}
	return {}


func take(z: String) -> void:
	jobs[z].state = "on"
	jobs[z].got = 0
	Sfx.ui("paper")
	g.glass.banner(Tr.t("job_new"), words(z))
	g.hint("h_job")


func finish(z: String) -> void:
	var j: Dictionary = jobs[z]
	if WANTS.has(j.what):
		if g.pack.take(WANTS[j.what][0], WANTS[j.what][1]) < int(WANTS[j.what][1]):
			return
		g._even(true)
	j.state = "done"
	fame += 1
	g.stats["jobs"] = int(g.stats.get("jobs", 0)) + 1
	g.hero.figure.play_upper("interact", 1.6)
	var pay := Bag.make(6)
	var r := g._rng
	match r.randi() % 4:
		0: pay.add("rounds", r.randi_range(20, 30))
		1: pay.add("rounds_smg", r.randi_range(40, 64))
		2: pay.add("grenade", r.randi_range(1, 2))
		3: pay.add("scrap", r.randi_range(3, 5))
	pay.add("charge" if r.randf() < 0.35 else ("dates" if j.what == "food" else "bread"), 1)
	if j.what != "medicine" and r.randf() < 0.3:
		pay.add("medkit", 1)
	g.leave_pile(g.data.on_ground(g.hero.global_position + g.hero.forward() * 0.8), pay)
	Sfx.ui("freed")
	g.glass.banner(Tr.t("job_done"), Tr.t("job_done_sub"))
	g._worth("job_%s_%d" % [z, j.day], 1)
	g.spy()
	g._save()


## The one he is on, for the glass.
func side_line() -> String:
	for z: String in jobs:
		if jobs[z].state == "on":
			return words(z)
	return ""


# ---------------------------------------------------------------- the last battle

## The airfield is his and enough villages are free: the army throws in what it has left.
func ripe() -> bool:
	return g.states.base.own == "free" and free_villages() >= NEED


func call_last() -> void:
	if g.war.get("last", false) or not ripe():
		return
	var far: bool = g._flags.base.distance_to(g.hero.global_position) > 90.0
	g.war = {"zone": "base", "by": "army", "left": 280.0 if far else 95.0, "on": false, "last": true, "wave": 0}
	g.glass.banner(Tr.t("last"), Tr.t("last_sub"))
	Sfx.ui("spotted")
	g._goal_now()
	g._save()


## The men of this wave. Without fuel some of them never arrive, without a radio no officer leads them.
func wave() -> Array:
	var out: Array = WAVES[clampi(int(g.war.get("wave", 0)), 0, WAVES.size() - 1)].duplicate(true)
	if broken.has("fuel_base"):
		out.pop_back()
	if broken.has("fuel_town"):
		out.pop_back()
	if broken.has("mast") and out[0][0] == "officer":
		out[0] = ["soldier", "rifle"]
	return out


## One man from every village that has guns, four at most, and one from those that have none.
func call_allies() -> void:
	send_home()
	var n := 1
	for z: String in g._flags:
		n += 1 if z != "base" and g.states[z].own == "free" and arms(z) > 0 else 0
	for i in mini(n, 4):
		g._queue.append(func() -> void:
			if not g.war.get("last", false):
				return
			var p := g.open_spot(g._flags.base + Vector3(5.5, 0, 0).rotated(Vector3.UP, i * TAU / 4.0 + 0.5))
			var c: Comrade = g._add(Comrade.new(), ["farmer", "drifter_a", "yanis", "drifter_c"][i], p * Vector3(1, 0, 1), i * TAU / 4.0)
			c.hold_at = c.global_position
			c.look_at_yaw = c._yaw
			hand(c, "smg" if i == 3 else "rifle")
			allies.append(c))


func send_home() -> void:
	for c in allies:
		if is_instance_valid(c):
			g._put_away(c)
	allies.clear()


## A wave is beaten. True while there are more to come.
func next_wave() -> bool:
	g.war.wave = int(g.war.wave) + 1
	if int(g.war.wave) >= WAVES.size():
		return false
	g.war.on = false
	g.war.left = REST
	g.glass.banner(Tr.t("last_wave") % [int(g.war.wave) + 1, WAVES.size()], Tr.t("last_rest"))
	g.hero.hp = minf(g.hero.hp + 25.0, g.hero.max_hp)
	g._save()
	return true


## Every flag in the land is his.
func win() -> void:
	g.war = {}
	g.over = true
	for z: String in g._flags:
		if g.states[z].own != "free":
			g.states[z] = {"own": "free", "dead": {}, "gift": -9}
			g._banner(z)
	g.hero.stick = Vector2.ZERO
	g._worth("season_%d" % season, 6)
	g.stats["season"] = season
	g.stats["days"] = maxi(int((g.clock - began) / 24.0), 0) + 1
	g.stats["shots"] = g.hero.shots + int(g.stats.get("shots", 0))
	g._store(false, true)
	Sfx.tension(0.0)
	Sfx.ui("freed")
	g.glass.banner(Tr.t("won_land"), Tr.t("won_land_sub"))
	await g._wait(5.0)
	g.finished.emit(true, g.stats)


# ---------------------------------------------------------------- as time goes by

func tick() -> void:
	_smoking()
	for z: String in g._folk:
		for c: Variant in g._folk[z]:
			if is_instance_valid(c) and not c.fighting:
				c.cower = g.war.get("on", false) and g.war.zone == z


func hourly() -> void:
	_repairs()


func morning() -> void:
	for w: String in learnt:
		learnt[w] = float(learnt[w]) * 0.75
		told[w] = mini(int(told.get(w, 0)), level(w))


## How likely an attack on a free place is, each hour.
func anger() -> float:
	return 0.045 * (1.0 if wired() else 0.4) * (1.0 + 0.2 * (season - 1))


## For the map: [text, how it is meant], good news 1, bad news -1, plain 0.
func lines() -> Array:
	var out := []
	if season > 1:
		out.append([Tr.t("season") % season, 0])
	if g.states.base.own == "army":
		out.append([Tr.t("f_base") % g._left_in("base"), 1 if less() else 0])
	var need := NEED - free_villages()
	if need > 0:
		out.append([Tr.t("f_need") % need, 0])
	for k: String in ["mast", "fuel_base", "fuel_town", "plane_a", "plane_b"]:
		if broken.has(k):
			out.append([Tr.t("f_down") % [Tr.t("t_" + TARGETS[k].thing), maxi(int(REBUILD - g.clock + float(broken[k])), 0)], 1])
	if TARGETS.keys().any(works):
		out.append([Tr.t("f_stars"), 0])
	out.append_array(g.officers.lines())
	for w: String in LESSONS:
		if level(w):
			out.append([Tr.t("l_" + w), -1])
	for z: String in jobs:
		if jobs[z].state == "on":
			out.append([words(z), 0])
	return out

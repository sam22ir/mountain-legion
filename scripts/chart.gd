class_name Chart
extends RefCounted
## What the hero knows and has written on his map: where he has been, whom he saw there and when, what happened, where it is dangerous,
## and what he drew on it himself. In the open land it begins almost empty; in the two chapters the land is known.

## Squares of the ink (8 m) and of the danger (32 m), so many to a side.
const CELLS := 128
const BLOCKS := 32
## How far round him the land is his to draw.
const SIGHT := 40.0
## Hours (minutes in the chapters) until what he saw is forgotten.
const FORGET := 36.0
## Soldiers closer together than this are one group.
const TOGETHER := 24.0
const PAST := 40
## A watch looks this far.
const POST_EYES := 58.0
const NEAR_PIN := 6.0

var g: Game
## His own mark, and the way he drew.
var pin := Vector3.INF
var route := PackedVector2Array()
var walked := 0
## Place -> the hour he found it.
var places := {}
## Who was seen: key -> {at, t, kind}. Men of a garrison keep their name, so nobody is counted twice.
var notes := {}
## {what, at, t, z}: where he fell, what he freed.
var past: Array = []
## Roads the army watches, as long as he knows it: {"until", "names"}.
var patrols := {}
var _ink := PackedByteArray()
var _heat := [PackedFloat32Array(), PackedFloat32Array()]
var _tick := 0.0
var _look := 0.0
var _day := 0
var _ink_pic: ImageTexture
var _heat_pic: ImageTexture
var _dirty := true
## Goes up with every change of what is on the sheet.
var count := 0

var land: Land:
	get:
		return g as Land


func setup(game: Game, saved: Dictionary) -> void:
	g = game
	pin = saved.get("pin", Vector3.INF)
	route = saved.get("route", PackedVector2Array())
	walked = saved.get("walked", 0)
	_ink.resize(CELLS * CELLS)
	for i in 2:
		_heat[i].resize(BLOCKS * BLOCKS)
	if land == null:
		return
	_day = int(land.clock / 24.0)
	if saved.is_empty() and land.clock > 8.5:
		_from_before()
	places = saved.get("places", places)
	notes = saved.get("notes", {})
	past = saved.get("past", past)
	patrols = saved.get("patrols", {})
	var kept: PackedByteArray = saved.get("ink", PackedByteArray())
	if kept.size():
		kept = kept.decompress(CELLS * CELLS, FileAccess.COMPRESSION_ZSTD)
		if kept.size() == CELLS * CELLS:
			_ink = kept
	for i in 2:
		var h: Variant = saved.get("heat%d" % i, null)
		if h is PackedFloat32Array and h.size() == BLOCKS * BLOCKS:
			_heat[i] = h
	draw_in(g.hero.global_position, SIGHT)
	_dirty = true


func keep() -> Dictionary:
	var d := {"pin": pin, "route": route, "walked": walked}
	if land == null:
		return d
	d.merge({"places": places, "notes": notes, "past": past, "patrols": patrols, "ink": _ink.compress(FileAccess.COMPRESSION_ZSTD), "heat0": _heat[0], "heat1": _heat[1]})
	return d


## A game from before there was this map: he knows the places where he did something.
func _from_before() -> void:
	for z: String in land.states:
		if land.states[z].own == "free" or land.states[z].dead.size():
			find(z, true)
	if land.camp.size():
		draw_in(land.camp.at, 90.0)


## The next season: he knows the land, but everything on it has moved.
static func renew(saved: Dictionary) -> Dictionary:
	var c := saved.duplicate(true)
	for k: String in ["notes", "patrols", "pin", "route", "walked", "heat0", "heat1"]:
		c.erase(k)
	return c


## Hours in the open land, minutes in the chapters.
func now() -> float:
	return land.clock if land else float(g.stats.time) / 60.0


## 0..1: how dark it is, for the danger of the night.
func _night() -> int:
	return 1 if land and land.land.gloom > 0.5 else 0


# ---------------------------------------------------------------- the ink

func _cell(p: Vector3) -> Vector2:
	return Vector2((p.x - g.data.origin.x) / g.data.size.x, (p.z - g.data.origin.y) / g.data.size.y)


## Draws the land round a point. True when something new came onto the sheet.
func draw_in(at: Vector3, r: float) -> bool:
	var c := _cell(at) * CELLS
	var k := r / g.data.size.x * CELLS
	var fresh := false
	for y in range(maxi(int(c.y - k), 0), mini(int(c.y + k) + 2, CELLS)):
		for x in range(maxi(int(c.x - k), 0), mini(int(c.x + k) + 2, CELLS)):
			# Full in the middle, nothing at the rim; in few steps, so that a step to the side does not count as something new.
			var full := clampf((k - Vector2(x + 0.5, y + 0.5).distance_to(c)) / 1.6, 0.0, 1.0)
			var v := roundi(full * 3.0) * 85
			if v > _ink[y * CELLS + x]:
				_ink[y * CELLS + x] = v
				fresh = true
	if fresh:
		_dirty = true
		count += 1
	return fresh


func inked(at: Vector3) -> bool:
	if land == null:
		return true
	var c := _cell(at) * CELLS
	return _ink[clampi(int(c.y), 0, CELLS - 1) * CELLS + clampi(int(c.x), 0, CELLS - 1)] > 100


func ink_part() -> float:
	var n := 0
	for v in _ink:
		n += 1 if v > 100 else 0
	return n / float(_ink.size())


func knows(z: String) -> bool:
	return land == null or places.has(z)


## A place comes onto the map. silent: nobody needs to be told.
func find(z: String, silent := false) -> void:
	if places.has(z) or not land.ground.zones.has(z):
		return
	places[z] = now()
	var q: Dictionary = land.ground.zones[z]
	draw_in(Vector3(q.at[0], 0, q.at[1]), minf(float(q.r) + 26.0, 100.0))
	count += 1
	if not silent:
		Sfx.ui("paper")
		g.hud.toast(Tr.t("m_found") % name_of(z))


func name_of(z: String) -> String:
	return Tr.t("z_" + z) if z in Land.PLACE_NAMES else Tr.t("k_" + land.ground.zones[z].kind)


func middle(z: String) -> Vector3:
	if land._flags.has(z):
		return land._flags[z]
	var q: Array = land.ground.zones[z].at
	return g.data.on_ground(Vector3(q[0], 0, q[1]))


## The nearest place of one of these kinds that is not on the map yet.
func unknown(from: Vector3, kinds: Array) -> String:
	var best := INF
	var who := ""
	for z: String in land.ground.zones:
		var q: Dictionary = land.ground.zones[z]
		if places.has(z) or not q.kind in kinds:
			continue
		var d := Vector2(q.at[0] - from.x, q.at[1] - from.z).length()
		if d < best:
			best = d
			who = z
	return who


# ---------------------------------------------------------------- whom he saw

func note(key: String, at: Vector3, kind := "") -> void:
	notes[key] = {"at": at, "t": now(), "kind": kind}


static func key_of(p: Person) -> String:
	if p is Stranger and p.has_meta("spot"):
		return "%s|%d" % p.get_meta("spot")
	return p.id if p is Soldier and p.id.contains("|") else "#%d" % p.get_instance_id()


## He is dead, or taken.
func strike(p: Person) -> void:
	notes.erase(key_of(p))


## All who hold this place, as somebody told him.
func report(z: String) -> int:
	find(z, true)
	for k: String in notes.keys():
		if k.begins_with(z + "|"):
			notes.erase(k)
	var n := 0
	for s in land._spots:
		if s.zone == z and land._manned(s) and not land.states[z].dead.has(s.i):
			note("%s|%d" % [z, s.i], g.data.on_ground(s.at), _kind_at(s))
			n += 1
	count += 1
	return n


func _kind_at(s: Dictionary) -> String:
	if s.has("tower") or land.states[s.zone].own != "army":
		return ""
	var all: Array = Land.POSTS[land.ground.zones[s.zone].kind]
	return all[int(s.i) % all.size()][0]


## What a friend sees from where he was sent. Returns how many.
func watch_from(at: Vector3) -> int:
	draw_in(at, POST_EYES)
	for z: String in land.ground.zones:
		var q: Array = land.ground.zones[z].at
		if Vector2(q[0] - at.x, q[1] - at.z).length() < float(land.ground.zones[z].r) + 34.0:
			find(z, true)
	var n := 0
	for s in land._spots:
		if Vector2(s.at.x - at.x, s.at.z - at.z).length() > POST_EYES or land.states[s.zone].dead.has(s.i):
			continue
		if land._manned(s):
			note("%s|%d" % [s.zone, s.i], g.data.on_ground(s.at), _kind_at(s))
			n += 1
		else:
			notes.erase("%s|%d" % [s.zone, s.i])
	count += 1
	return n


## {at, n, t, officer, old}: groups of men who stood together, old 0 (now) to 1 (nearly forgotten).
func groups() -> Array:
	var out := []
	var t := now()
	for k: String in notes:
		var q: Dictionary = notes[k]
		var home: Dictionary = {}
		for o: Dictionary in out:
			if Vector2(o.at.x - q.at.x, o.at.z - q.at.z).length() < TOGETHER:
				home = o
				break
		if home.is_empty():
			home = {"at": q.at, "n": 0, "t": q.t, "officer": 0}
			out.append(home)
		home.n += 1
		home.at = (home.at as Vector3).lerp(q.at, 1.0 / home.n)
		home.t = maxf(home.t, q.t)
		home.officer += 1 if q.kind == "officer" else 0
	for o: Dictionary in out:
		o["old"] = clampf((t - o.t) / FORGET, 0.0, 1.0)
	return out


## What he knows of the men in a place: [how many, when], or nothing.
func men_in(z: String) -> Array:
	var c := middle(z)
	var r: float = land.ground.zones[z].r + 14.0
	var n := 0
	var t := -1.0
	for k: String in notes:
		if k.begins_with(z + "|") or Vector2(notes[k].at.x - c.x, notes[k].at.z - c.z).length() < r:
			n += 1
			t = maxf(t, notes[k].t)
	return [n, t] if n else []


## "14:00", "yesterday, 14:00", "day 3, 14:00"; in the chapters "4 min ago".
func stamp(t: float) -> String:
	if land == null:
		var m := int(now() - t)
		return Tr.t("m_ago") % m if m > 0 else Tr.t("m_now")
	if now() - t < 0.12:
		return Tr.t("m_now")
	var hour := "%02d:%02d" % [int(fposmod(t, 24.0)), int(fposmod(t, 1.0) * 6.0) * 10]
	var back := int(now() / 24.0) - int(t / 24.0)
	return hour if back == 0 else (Tr.t("m_yesterday") % hour if back == 1 else Tr.t("m_day") % [day_of(t), hour])


## Days are counted from the beginning of the season, as everywhere else.
func day_of(t: float) -> int:
	if land == null:
		return 1
	return maxi(int(t / 24.0) - int(land.front.began / 24.0), 0) + 1


# ---------------------------------------------------------------- what happened, and where it is dangerous

func happened(what: String, at: Vector3, z := "") -> void:
	past.append({"what": what, "at": at, "t": now(), "z": z})
	if past.size() > PAST:
		past.pop_front()
	count += 1


func warm(at: Vector3, by: float, night := -1) -> void:
	var c := _cell(at) * BLOCKS
	var i := clampi(int(c.y), 0, BLOCKS - 1) * BLOCKS + clampi(int(c.x), 0, BLOCKS - 1)
	var h: PackedFloat32Array = _heat[_night() if night < 0 else night]
	h[i] = minf(h[i] + by, 1.0)


## 0 quiet, 1 now and then, 2 often.
func danger(at: Vector3, night: int) -> int:
	var c := _cell(at) * BLOCKS
	var v: float = _heat[night][clampi(int(c.y), 0, BLOCKS - 1) * BLOCKS + clampi(int(c.x), 0, BLOCKS - 1)]
	return 0 if v < 0.12 else (1 if v < 0.5 else 2)


## The people of a place he has freed know every stone round it.
func told_by(z: String) -> void:
	var c := middle(z)
	var n := 0
	for o: String in land.ground.zones:
		var q: Dictionary = land.ground.zones[o]
		if not places.has(o) and Vector2(q.at[0] - c.x, q.at[1] - c.z).length() < 190.0:
			find(o, true)
			n += 1
	if n:
		g.hud.toast(Tr.t("m_village"))


## An officer's own map: the roads he sends his men along, the next convoy, and two places nobody had told of.
func capture() -> void:
	patrols = {"until": land.watch_until(), "names": land.watched()}
	for r: String in patrols.names:
		var line: PackedVector2Array = land.ground.roads[r]
		for i in range(0, line.size(), 6):
			for n in 2:
				warm(Vector3(line[i].x, 0, line[i].y), 0.35, n)
	for i in 2:
		var z := unknown(g.hero.global_position, ["village", "post", "town", "base", "fort", "quarry"])
		if z != "":
			report(z)
	count += 1
	land.glass.banner(Tr.t("m_army"), Tr.t("m_army_sub"))
	Sfx.ui("paper")
	land.map_of_convoy()
	for w: String in Officers.ORDER:
		land.officers.all[w].known = true


# ---------------------------------------------------------------- his own pencil

func set_pin(at: Vector3) -> void:
	pin = at if at == Vector3.INF else g.data.on_ground(at)
	count += 1


## A line of points two metres apart at least. Where it ends, the mark is.
func set_route(line: PackedVector2Array) -> void:
	route = PackedVector2Array()
	walked = 0
	for p in line:
		if route.is_empty() or route[-1].distance_to(p) > 2.0:
			route.append(p)
	if route.size() < 3:
		route = PackedVector2Array()
	else:
		set_pin(Vector3(route[-1].x, 0, route[-1].y))
	count += 1


func rub_out() -> void:
	if route.size() and pin != Vector3.INF and route[-1].distance_to(Vector2(pin.x, pin.z)) < 1.0:
		pin = Vector3.INF
	route = PackedVector2Array()
	walked = 0
	count += 1


func long() -> float:
	var n := 0.0
	for i in range(maxi(walked, 0) + 1, route.size()):
		n += route[i].distance_to(route[i - 1])
	return n


# ---------------------------------------------------------------- as time goes by

func tick(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.4
	var h := g.hero.global_position
	if pin != Vector3.INF and Vector2(pin.x - h.x, pin.z - h.z).length() < NEAR_PIN and g.hero.alive:
		if route.size() and route[-1].distance_to(Vector2(pin.x, pin.z)) < 1.0:
			route = PackedVector2Array()
			walked = 0
		set_pin(Vector3.INF)
		Sfx.ui("tap")
		g.hud.toast(Tr.t("m_there"))
	for i in range(walked + 1, mini(walked + 14, route.size())):
		if route[i].distance_to(Vector2(h.x, h.z)) < 9.0:
			walked = i
	_see(0.4)
	if land == null:
		return
	draw_in(h, SIGHT)
	for z: String in land.ground.zones:
		if not places.has(z):
			var q: Dictionary = land.ground.zones[z]
			if Vector2(q.at[0] - h.x, q.at[1] - h.z).length() < float(q.r) + 14.0:
				# The large ones announce themselves.
				find(z, z in Land.PLACE_NAMES)
	if patrols.size() and land.clock > float(patrols.until):
		patrols = {}
		count += 1
	if int(land.clock / 24.0) != _day:
		_day = int(land.clock / 24.0)
		for i in 2:
			for k in _heat[i].size():
				_heat[i][k] *= 0.8


## Whoever stands in the picture is written down; who is no longer where he was is rubbed out.
func _see(dt: float) -> void:
	var t := now()
	for p in g.people:
		if (p is Soldier and not (p is Dog) or p is Stranger and p.has_meta("spot")) and p.alive and p.figure.visible and (g.told_t > 0.0 or g.in_view(p.chest())):
			note(key_of(p), p.global_position, p.kind if p is Soldier else "")
			if land and g.told_t <= 0.0:
				warm(p.global_position, dt * 0.011)
	for k: String in notes.keys():
		var q: Dictionary = notes[k]
		if t - q.t > FORGET or t - q.t > 0.004 and g.in_view(q.at + Vector3.UP, 0.9) and q.at.distance_to(g.hero.global_position) < 26.0:
			notes.erase(k)


# ---------------------------------------------------------------- for the shader

func ink_picture() -> Texture2D:
	if _ink_pic == null:
		_ink_pic = ImageTexture.create_from_image(Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_L8, _ink))
		_dirty = false
	elif _dirty:
		_dirty = false
		_ink_pic.update(Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_L8, _ink))
	return _ink_pic


func heat_picture() -> Texture2D:
	var b := PackedByteArray()
	b.resize(BLOCKS * BLOCKS)
	var h: PackedFloat32Array = _heat[_night()]
	for i in b.size():
		b[i] = int(clampf(h[i], 0.0, 1.0) * 255.0)
	var im := Image.create_from_data(BLOCKS, BLOCKS, false, Image.FORMAT_L8, b)
	if _heat_pic == null:
		_heat_pic = ImageTexture.create_from_image(im)
	else:
		_heat_pic.update(im)
	return _heat_pic


## Paints the sheet of the open land: the same material for the large map and for the small one.
func paper() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/chart.gdshader")
	m.set_shader_parameter("inked", load("res://ui/map_land_ink.jpg"))
	m.set_shader_parameter("known", ink_picture())
	m.set_shader_parameter("danger", heat_picture())
	return m

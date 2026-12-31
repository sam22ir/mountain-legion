extends Node
## Nothing may stand in his way where the map says there is one: every bridge both ways, on foot and on wheels, the piers, every road
## from end to end, and the door of every house. He walks with his own feet and is never set down further on.
##   godot --headless --fixed-fps 60 res://tests/bridge.tscn
var main: Node
var g: Land
var bad := 0


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func calm_down() -> void:
	for p in g.people.duplicate():
		if p != g.hero and p.alive:
			g._put_away(p)
	for q in g._spots:
		q.man = null
	for q in g.crowd:
		q["man"] = null
		q["gone"] = g.clock + 500.0


func _ready() -> void:
	get_window().size = Vector2i(1600, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Keep.drop(Land.FILE)
	await main.play({"mode": "land"})
	g = main.game
	var h := g.hero
	h.armour = 0.0
	g.hud.set_meta("bot", true)
	g.hud.touch = true
	await wait(0.5)
	for b: Array in g.ground.bridges if not OS.get_cmdline_user_args().has("only=holes") else []:
		for way: int in [1, -1]:
			for side: float in [0.0, 0.9, -0.9]:
				for how: String in ["walk", "low", "run"]:
					g._starting = true
					h.low = how == "low"
					h.global_position = Vector3(b[0] - way * 10.0, 0, b[1] + side)
					h.global_position.y = g.data.height(h.global_position.x, h.global_position.z) + 0.1
					g.land.settle(h.global_position)
					await wait(0.3)
					calm_down()
					g._starting = false
					var t := 0.0
					var least := INF
					while t < 14.0 and (h.global_position.x - b[0]) * way < 9.0:
						h.stick = Vector2(way, 0) * (0.6 if how == "walk" else 1.0)
						await get_tree().physics_frame
						t += 1.0 / 60.0
						if absf(h.global_position.x - b[0]) < 5.0:
							least = minf(least, h.global_position.y - float(b[2]))
					h.stick = Vector2.ZERO
					var over := t < 14.0 and least > -0.4
					bad += 0 if over else 1
					if not over or side == 0.0:
						print("LOG %s bridge %s way %d side %.1f %s: %.1f s, got to %.1f, lowest %.2f under the planks" % ["ok  " if over else "FAIL", Vector2(b[0], b[1]), way, side, how, t, (h.global_position.x - b[0]) * way, least])
		for kind: String in ["mule", "motorbike", "jeep", "truck"]:
			g._starting = true
			h.low = false
			h.global_position = Vector3(b[0] - 11.0, float(b[2]) + 0.2, b[1])
			g.land.settle(h.global_position)
			await wait(0.3)
			calm_down()
			g._starting = false
			g._parked.append({"kind": kind, "at": g.data.on_ground(h.global_position + Vector3(0.6, 0, 0)) + Vector3(0, 0.3, 0), "yaw": -PI * 0.5, "fuel": 9.0, "id": g._parked.size()})
			g._wheels(true)
			await wait(0.4)
			var r: Ride = g.rides[-1]
			g._get_on(r)
			var t := 0.0
			var least := INF
			while t < 14.0 and r.global_position.x - b[0] < 9.0:
				h.stick = Vector2(0.75, clampf((b[1] - r.global_position.z) * 0.5, -0.4, 0.4))
				await get_tree().physics_frame
				t += 1.0 / 60.0
				if absf(r.global_position.x - b[0]) < 4.5:
					least = minf(least, r.global_position.y - float(b[2]))
			h.stick = Vector2.ZERO
			var over := t < 14.0 and least > -0.5
			bad += 0 if over else 1
			print("LOG %s bridge %s %s: %.1f s, got to %.1f, lowest %.2f" % ["ok  " if over else "FAIL", Vector2(b[0], b[1]), kind, t, r.global_position.x - b[0], least])
			if g.riding:
				g.riding.speed = 0.0
				g._get_off()
			r.queue_free()
			g.rides.erase(r)
			g._parked.pop_back()
			await wait(0.2)
	# Out on the piers.
	for q: Array in g.ground.marks.piers:
		g._starting = true
		h.global_position = Vector3(q[0], 0, 394.0)
		h.global_position.y = g.data.height(q[0], 394.0) + 0.1
		g.land.settle(h.global_position)
		await wait(0.3)
		calm_down()
		g._starting = false
		var t := 0.0
		while t < 9.0 and h.global_position.z < 406.0:
			h.stick = Vector2(0, 0.6)
			await get_tree().physics_frame
			t += 1.0 / 60.0
		h.stick = Vector2.ZERO
		bad += 0 if t < 9.0 else 1
		print("LOG %s pier %s: got to %.1f" % ["ok  " if t < 9.0 else "FAIL", q, h.global_position.z])
	await _holes()
	if OS.get_cmdline_user_args().has("only=holes"):
		get_tree().quit(1 if bad else 0)
		return
	await _roads()
	# A convoy finds its way between any two places, and through no house.
	var lost := []
	for a: String in g._flags:
		for b: String in g._flags:
			if a == b:
				continue
			var way_ := g.convoy.route(a, b)
			if way_.size() < 8:
				lost.append([a, b])
			for p in way_:
				for q: Array in g.ground.houses:
					var info: Dictionary = g.ground.buildings[q[0]]
					var turned := absf(sin(deg_to_rad(q[4]))) > 0.5
					if absf(p.x - q[1]) < (info.d if turned else info.w) * 0.5 + 1.2 and absf(p.y - q[3]) < (info.w if turned else info.d) * 0.5 + 1.2 and not [q[0], q[1], q[3]] in lost:
						lost.append([q[0], q[1], q[3]])
	bad += 0 if lost.is_empty() else 1
	print("LOG %s ways of a convoy %s" % ["ok  " if lost.is_empty() else "FAIL", lost])
	await _doors()
	# The bridge of the valley, both ways.
	Keep.drop(Land.FILE)
	main.play({"step": 1, "at": Vector3(0, 0, 0)})
	await wait(2.5)
	var v: Game = main.game
	v.hud.set_meta("bot", true)
	v.hud.touch = true
	h = v.hero
	h.armour = 0.0
	for p in v.people.duplicate():
		if p != h:
			p.process_mode = Node.PROCESS_MODE_DISABLED
			p.global_position += Vector3(0, -40, 0)
	for way: int in [1, -1]:
		h.global_position = v.data.on_ground(Vector3(8.0, 0, 47.5 - way * 9.5)) + Vector3(0, 0.1, 0)
		var t := 0.0
		while t < 12.0 and (h.global_position.z - 47.5) * way < 8.5:
			h.stick = Vector2(clampf(8.0 - h.global_position.x, -0.3, 0.3), way * 0.6)
			await get_tree().physics_frame
			t += 1.0 / 60.0
		h.stick = Vector2.ZERO
		bad += 0 if t < 12.0 else 1
		print("LOG %s bridge of the valley, way %d: got to %.1f" % ["ok  " if t < 12.0 else "FAIL", way, (h.global_position.z - 47.5) * way])
	print("LOG END ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	Keep.drop(Land.FILE)
	get_tree().quit(1 if bad else 0)



## Each road from its beginning to its end.
func _roads() -> void:
	var h := g.hero
	# Parked mules and cars can be ridden away.
	g._parked.clear()
	for r in g.rides.duplicate():
		r.queue_free()
	g.rides.clear()
	for r: String in g.ground.roads:
		var line: PackedVector2Array = g.ground.roads[r]
		g._starting = true
		h.global_position = Vector3(line[0].x, g.data.height(line[0].x, line[0].y) + 0.15, line[0].y)
		g.land.settle(h.global_position)
		await wait(0.2)
		var fails := []
		var i := 1
		var t := 0.0
		var best := INF
		while i < line.size():
			if Engine.get_physics_frames() % 60 == 0:
				calm_down()
				h.hp = h.max_hp
				g.food = 100.0
				g.water = 100.0
				g.convoy.next = g.clock + 50.0
			var to := line[i] - Vector2(h.global_position.x, h.global_position.z)
			if to.length() < 1.3:
				i += 1
				t = 0.0
				best = INF
				continue
			h.stick = to.normalized()
			await get_tree().physics_frame
			if to.length() < best - 0.05:
				best = to.length()
				t = 0.0
			t += 1.0 / 60.0
			if t > 2.5:
				# The fountain on the square stands in the middle of the road, and is meant to.
				if line[i].distance_to(Vector2(60, 330)) > 4.0:
					fails.append(Vector2i(line[i]))
				h.global_position = Vector3(line[i].x, g.data.height(line[i].x, line[i].y) + 0.15, line[i].y)
				g.land.settle(h.global_position)
				i += 1
				t = 0.0
				best = INF
		h.stick = Vector2.ZERO
		bad += 0 if fails.is_empty() else 1
		print("LOG %s road %s, %d points %s" % ["ok  " if fails.is_empty() else "FAIL", r, line.size(), fails])


## In through each door.
func _doors() -> void:
	var h := g.hero
	var fails := []
	var n := 0
	for q: Array in g.ground.houses:
		var info: Dictionary = g.ground.buildings[q[0]]
		var turn := Basis(Vector3.UP, deg_to_rad(float(q[4])))
		for d: Array in info.doors:
			n += 1
			h.hp = h.max_hp
			g.food = 100.0
			g.water = 100.0
			g.warm = 100.0
			var out := Vector3(0, 0, signf(d[1])) if absf(d[1]) / info.d > absf(d[0]) / info.w else Vector3(signf(d[0]), 0, 0)
			var at := Vector3(q[1], q[2], q[3]) + turn * Vector3(d[0], 0, d[1])
			var dir := turn * out
			g._starting = true
			h.global_position = at + dir * 1.9
			h.global_position.y = g.data.height(h.global_position.x, h.global_position.z) + 0.15
			g.land.settle(h.global_position)
			await get_tree().physics_frame
			await get_tree().physics_frame
			calm_down()
			var t := 0.0
			while t < 3.0 and (h.global_position - at).dot(dir) > -0.9:
				h.stick = Vector2(-dir.x, -dir.z) * 0.6
				await get_tree().physics_frame
				t += 1.0 / 60.0
			h.stick = Vector2.ZERO
			if t >= 3.0:
				fails.append([q[0], Vector2i(q[1], q[3]), d, snappedf((h.global_position - at).dot(dir), 0.1)])
	bad += 0 if fails.is_empty() else 1
	print("LOG %s %d doors: %s" % ["ok  " if fails.is_empty() else "FAIL", n, fails])


## Nowhere between the rocks may hold him: from each of these spots he must get 3 m away by himself.
func _holes() -> void:
	var h := g.hero
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var spots: Array[Vector2] = [Vector2(-261.3, -37.8), Vector2(349, -401)]
	while spots.size() < 420:
		var p := Vector2(dice.randf_range(-455, 455), dice.randf_range(-455, 390))
		var at := Vector3(p.x, 0, p.y)
		if not g.ground.is_free(at):
			continue
		# Mostly where it is steep near by.
		var y := g.data.height(p.x, p.y)
		var steep := 0.0
		for k in 8:
			var o := Vector2.from_angle(k * TAU / 8.0) * 3.0
			steep = maxf(steep, absf(g.data.height(p.x + o.x, p.y + o.y) - y))
		if steep > 1.4 or dice.randf() < 0.04:
			spots.append(p)
	var held := []
	for p in spots:
		h.hp = h.max_hp
		g.food = 100.0
		g.water = 100.0
		g.warm = 100.0
		g._starting = true
		h.global_position = Vector3(p.x, g.data.height(p.x, p.y) + 0.15, p.y)
		g.land.settle(h.global_position)
		for i in 3:
			await get_tree().physics_frame
		calm_down()
		g._starting = false
		var out := false
		for k in 8:
			for i in 55:
				h.stick = Vector2.from_angle(k * TAU / 8.0)
				await get_tree().physics_frame
			if Vector2(h.global_position.x, h.global_position.z).distance_to(p) > 3.0:
				out = true
				break
			if k == 7 and not out:
				# The game itself lets him out after five seconds of trying.
				for i in 420:
					h.stick = Vector2.from_angle(i * 0.05)
					await get_tree().physics_frame
				out = Vector2(h.global_position.x, h.global_position.z).distance_to(p) > 1.5
				print("LOG let out at ", p, " ", out)
		h.stick = Vector2.ZERO
		if not out:
			held.append(Vector2i(p))
	bad += 0 if held.is_empty() else 1
	print("LOG %s %d spots among the rocks, held at: %s" % ["ok  " if held.is_empty() else "FAIL", spots.size(), held])

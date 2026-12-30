extends Node
## How the hero feels, in numbers: feet, turns, eyes, shots, walls. Each line says what was wanted.
##   godot --headless --fixed-fps 60 res://tests/feel.tscn [-- feet eyes shots walls stumble]
## With a window and "film" it photographs him from the side, out=<folder>.
const DT := 1.0 / 60.0
var main: Node
var g: Land
var h: Hero
var hud: Hud
var home := Vector3.ZERO
var bad := 0


func ok(what: String, yes: bool, more: Variant = "") -> void:
	print("LOG %s  %s  %s" % ["ok  " if yes else "FAIL", what, more])
	bad += 0 if yes else 1


func fr(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame


## What a thumb does: v in rings.
func push(v: Vector2) -> void:
	hud._left = 0
	hud._left_at = Vector2(200, 560)
	hud._left_now = hud._left_at + v * Hud.RING


func point(v: Vector2) -> void:
	hud._right = 1
	hud._right_at = Vector2(1350, 560)
	hud._right_now = hud._right_at + v * Hud.RING


func tap() -> void:
	hud._fire = 2
	hud._fire_name = "fire"
	hud._fire_at = Vector2(1100, 520)
	hud._fire_now = hud._fire_at
	hud._pull()


func reset(at := Vector3.INF) -> void:
	hud._left = -1
	hud._right = -1
	hud._fire = -1
	hud._aim_keep = 0.0
	hud._due = 0.0
	h.low = false
	h.busy = 0.0
	h.hp = 100.0
	g.bleeding = false
	h.reloading = 0.0
	h.cool = 0.0
	h._roll = 0.0
	h._roll_wait = 0.0
	h._vault = -1.0
	if h.gun != "":
		h.in_mag = Person.GUNS[h.gun].mag
	h.velocity = Vector3.ZERO
	h.global_position = home if at == Vector3.INF else g.data.on_ground(at) + Vector3(0, 0.05, 0)
	h._yaw = 0.0
	h.figure.stop_actions()
	g.food = 90.0
	g.water = 90.0
	g.warm = 90.0
	await fr(40)


func clear() -> void:
	for p in g.people.duplicate():
		if p != h:
			g._put_away(p)
	for b in g.bodies:
		if is_instance_valid(b.who):
			b.who.visible = false
			get_tree().create_timer(3.0).timeout.connect(b.who.queue_free)
	g.bodies.clear()
	h.mark = null
	h.target = null
	h.locked = null


## A man who stands where he is put.
func dummy(off: Vector3, who := "soldier") -> Soldier:
	var s := g._soldier(Vector3(home.x + off.x, 0, home.z + off.z), [] as Array[Vector3], PI, "rifle", who)
	s._held = true
	s.squad = "dummy"
	return s


func arm(gun: String) -> void:
	g.pack.room = 20
	g.pack.slots = [["rounds", 40], ["rounds", 40], ["rounds_smg", 96], ["rounds_smg", 96]]
	if not h.guns.has(gun):
		h.give(gun, 0)
	h.equip(gun)
	g._even(true)


func _ready() -> void:
	seed(3)
	get_window().size = Vector2i(1600, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Keep.drop(Land.FILE)
	await main.play({"mode": "land"})
	g = main.game
	h = g.hero
	hud = g.hud
	hud.touch = true
	await get_tree().create_timer(1.0).timeout
	h.armour = 0.0
	Quality.aim = "lock"
	# The runway: level, open and long.
	home = g.data.on_ground(Vector3(148, 0, -335)) + Vector3(0, 0.05, 0)
	g._spots.clear()
	for q in g.crowd:
		q["gone"] = 9e9
	g._patrol_t = 9e9
	g._meet_t = 9e9
	g.convoy.next = 9e9
	g.market.all.clear()
	h.global_position = home
	g.land.settle(home)
	clear()
	await fr(30)
	var todo := OS.get_cmdline_user_args()
	for n in (["feet", "eyes", "shots", "walls", "stumble"] if todo.is_empty() else Array(todo)):
		if not n.contains("="):
			await call(n)
	print("LOG END ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(1 if bad else 0)


## The planted foot, the sound of the steps, and the speeds between a walk and a run.
func feet() -> void:
	arm("rifle")
	var row := []
	for p: float in [0.3, 0.5, 0.6, 0.7, 0.8, 1.0, 1.4]:
		await reset()
		push(Vector2(0, -p))
		await fr(60)
		row.append(snappedf(h.speed_flat(), 0.1))
	ok("speeds between walking and running", row[2] > 1.75 and row[3] > row[2] + 0.4 and row[4] > row[3] + 0.4 and row[5] > 4.2 and row[6] > 6.0, row)
	for c: Array in [["walk", Vector2(0, -0.4), Vector2.ZERO, false, 0.16], ["jog", Vector2(0, -0.7), Vector2.ZERO, false, 0.16], ["run", Vector2(0, -1), Vector2.ZERO, false, 0.16], ["sprint", Vector2(0, -1.4), Vector2.ZERO, false, 0.24], ["creep", Vector2(0, -1), Vector2.ZERO, true, 0.45],
			["aim ahead", Vector2(0, -1), Vector2(0, -0.9), false, 0.2], ["aim back", Vector2(0, 1), Vector2(0, -0.9), false, 0.2], ["aim aside", Vector2(1, 0), Vector2(0, -0.9), false, 0.28], ["aim slant", Vector2(0.7, -0.7), Vector2(0, -0.9), false, 0.2], ["low, aside", Vector2(1, 0), Vector2(0, -0.9), true, 0.36]]:
		await reset(home - Vector3(c[1].x, 0, c[1].y) * 9.0)
		h.low = c[3]
		if c[2] != Vector2.ZERO:
			point(c[2])
		push(c[1])
		await fr(45)
		var way := {"ball_l": [], "ball_r": []}
		var heard := 0
		var last := h._step_side
		var was := h.figure.plants
		for i in 120:
			await get_tree().process_frame
			for f: String in way:
				way[f].append(h.figure.bone_position(f))
			if h._step_side != last:
				heard += 1
				last = h._step_side
		var slide := 0.0
		var n := 0
		for f: String in way:
			var a: Array = way[f]
			var lo := INF
			var hi := -INF
			for p: Vector3 in a:
				lo = minf(lo, p.y)
				hi = maxf(hi, p.y)
			for i in range(1, a.size()):
				if a[i].y < lo + (hi - lo) * 0.12:
					slide += Vector2(a[i].x - a[i - 1].x, a[i].z - a[i - 1].z).length() / DT
					n += 1
		var part := slide / maxi(n, 1) / maxf(h.speed_flat(), 0.1)
		ok("%s: the planted foot stays, the steps are heard" % c[0], part < c[4] and absi(heard - (h.figure.plants - was)) <= 1, "%.1f m/s, slides %d%%, %.1f steps a second, heard %.1f" % [h.speed_flat(), roundi(part * 100.0), (h.figure.plants - was) / 2.0, heard / 2.0])


## How far ahead the player sees, how far the gun reaches, and who sees whom first.
func eyes() -> void:
	arm("rifle")
	for c: Array in [["run", 1.0, [9.0, 6.5, 11.5]], ["sprint", 1.4, [10.5, 9.0, 13.5]]]:
		var got := []
		for d: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0)]:
			await reset(home - Vector3(d.x, 0, d.y) * 5.0)
			push(d * float(c[1]))
			await fr(100)
			var far := 0.0
			while far < 60.0 and g.in_view(h.global_position + Vector3(d.x, 0, d.y) * far + Vector3(0, 1, 0), 0.95):
				far += 0.25
			got.append(far)
		ok("%s: metres seen ahead, up, down and aside" % c[0], got[0] >= c[2][0] and got[1] >= c[2][1] and got[2] >= c[2][2], got)
	var reach := []
	for d: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0)]:
		var best := 0
		for m in range(12, 31, 2):
			await reset()
			clear()
			g.settle_camera()
			var s := dummy(Vector3(d.x, 0, d.y) * m + Vector3(d.y, 0, d.x) * 1.5)
			s.hp = 9999.0
			point(d * 0.9)
			var held := false
			for i in 120:
				await fr()
				held = held or h.locked == s
			if held:
				best = m
		reach.append(best)
	ok("the gun finds a man up, down and aside", reach[0] >= 20 and reach[1] >= 18 and reach[2] >= 24, reach)
	var late := []
	for m: float in [18.0, 22.0, 26.0]:
		await reset()
		clear()
		var s := dummy(Vector3(0, 0, -m))
		s._held = false
		var t := 0.0
		while s.mood != Soldier.Mood.FIGHT and t < 9.0:
			s._yaw = PI
			s.mood = Soldier.Mood.POST if s.mood != Soldier.Mood.FIGHT else s.mood
			await fr()
			t += DT
		late.append(snappedf(t, 0.1))
	ok("a soldier outside the picture needs longer to be sure", late[0] > 1.7 and late[2] > 3.0, late)
	clear()


## The body comes round before the shot; a runner can be missed; the eye is pushed back.
func shots() -> void:
	arm("rifle")
	for off: Vector3 in [Vector3(0, 0, -9), Vector3(7, 0, 1), Vector3(1, 0, 5), Vector3(-6, 0, 5)]:
		await reset()
		clear()
		var s := dummy(off)
		s.hp = 9999.0
		await fr(25)
		var n := 0
		var a := h.shots
		var kick := 0.0
		tap()
		while h.shots == a and n < 90:
			await fr()
			n += 1
		var gone := rad_to_deg((-h.figure.hold.gun_transform().basis.z * Vector3(1, 0, 1)).angle_to((s.chest() - h.figure.hold.muzzle_position()) * Vector3(1, 0, 1)))
		for i in 12:
			await fr()
			kick = maxf(kick, g._push.length())
		ok("a tap at a man at %s" % off, n * DT < 0.42 and gone < 28.0 and kick > 0.12, "shot after %.2f s, barrel %d degrees off, eye pushed %.2f m" % [n * DT, roundi(gone), kick])
	for gun: String in ["rifle", "smg", "lmg"]:
		arm(gun)
		var row := []
		for m: float in [8.0, 15.0]:
			for v: float in [0.0, 4.2]:
				await reset()
				clear()
				var s := dummy(Vector3(-3, 0, -m))
				s.hp = 99999.0
				s.max_hp = 99999.0
				var way := 1.0
				var from := 0
				var hits := 0
				var was := s.hp
				tap()
				for i in (3600 if gun == "rifle" else 1300):
					if h.in_mag < 2:
						h.in_mag = Person.GUNS[gun].mag
					s.set_physics_process(false)
					s.velocity = Vector3(v * way, 0, 0)
					s.global_position.x += v * way * DT
					if absf(s.global_position.x - home.x) > 4.0:
						way = -signf(s.global_position.x - home.x)
					if i == 120:
						from = h.shots
						hits = 0
					await fr()
					if s.hp < was:
						hits += maxi(roundi((was - s.hp) / float({"rifle": 100.0, "smg": 52.0, "lmg": 60.0}[gun])), 1)
						was = s.hp
				row.append(roundi(100.0 * hits / maxi(h.shots - from, 1)))
		ok("%s, of a hundred rounds: 8 m still, 8 m running, 15 m still, 15 m running" % gun, row[0] > 85 and row[3] < 88 and row[3] > 30 and row[3] < row[2], row)
	arm("rifle")
	clear()


func walls() -> void:
	var tried := 0
	var went := 0
	var worst := ""
	for what: String in ["bags_a", "wall_a", "wall_b"]:
		var n := 0
		for k: String in g.ground.things:
			for t: Array in g.ground.things[k]:
				if t[0] != what or n >= 6:
					continue
				var side := Basis(Vector3.UP, deg_to_rad(t[4])) * Vector3(0, 0, 1)
				var from := Vector3(t[1], 0, t[3]) + side * 3.0
				var to := Vector3(t[1], 0, t[3]) - side * 2.0
				var clear_ := true
				for i in range(-2, 4):
					var p := Vector3(t[1], 0, t[3]) + side * float(i)
					if i != 0:
						var c := g.ground.cell(p)
						clear_ = clear_ and g.ground.blocked[c.y * g.ground.size.x + c.x] == 0
				if not clear_ or absf(g.data.height(from.x, from.z) - g.data.height(to.x, to.z)) > 0.7:
					continue
				n += 1
				tried += 1
				g.land.settle(from)
				clear()
				await reset(from)
				g.land.settle(from)
				await fr(5)
				push(Vector2(-side.x, -side.z))
				var t0 := 0.0
				var over := false
				while t0 < 2.2 and not over:
					await fr()
					t0 += DT
					over = (h.global_position - Vector3(t[1], 0, t[3])).dot(side) < -0.7
				hud._left = -1
				await fr(45)
				var safe := absf(h.global_position.y - g.data.height(h.global_position.x, h.global_position.z)) < 0.4 and g.data.is_free(h.global_position)
				if over and safe:
					went += 1
				else:
					worst = "%s at %d,%d over=%s safe=%s" % [what, t[1], t[3], over, safe]
	ok("he goes over sandbags and low walls", tried >= 4 and went >= tried - 1, "%d of %d %s" % [went, tried, worst])
	# A house is not a low wall.
	var bad_ := 0
	for q: Dictionary in g.land.homes.slice(0, 6):
		var r: Rect2 = q.rect
		var p := Vector3(r.position.x + r.size.x * 0.3, 0, r.position.y - 0.9)
		if g.data.is_free(p):
			await reset(p)
			push(Vector2(0, 1))
			await fr(40)
			bad_ += 1 if h._vault >= 0.0 else 0
	ok("and not through houses", bad_ == 0, bad_)
	g.land.settle(home)


func stumble() -> void:
	for gun: String in ["rifle", "smg"]:
		arm(gun)
		await reset()
		clear()
		var s := dummy(Vector3(0, 0, -10), "sergeant")
		s.hp = 900.0
		await fr(20)
		s._held = false
		s.alert(h.global_position, h)
		s.shown = 1.0
		await fr(90)
		var at := s.global_position
		s.take_hit(20.0, h.global_position, h)
		var wait_ := s._react
		await fr(20)
		ok("a hit from the %s throws him off" % gun, wait_ >= (0.7 if gun == "rifle" else 0.3) and s.cool > 0.2 and at.distance_to(s.global_position) > 0.02, [snappedf(wait_, 0.01), snappedf(at.distance_to(s.global_position), 0.01)])
	clear()


func film() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	var c := Camera3D.new()
	add_child(c)
	c.fov = 26.0
	hud.visible = false
	arm("rifle")
	for q: Array in [["run", Vector2(1, 0), Vector2.ZERO], ["sprint", Vector2(1.4, 0), Vector2.ZERO], ["aside", Vector2(1, 0), Vector2(0, -0.9)], ["turn", Vector2(1.4, 0), Vector2.ZERO], ["vault", Vector2.ZERO, Vector2.ZERO]]:
		RenderingServer.render_loop_enabled = false
		await reset(home + Vector3(-6, 0, 0))
		if q[2] != Vector2.ZERO:
			point(q[2])
		push(q[1])
		await fr(50)
		var mid := h.global_position + Vector3(1.1, 0.9, 0)
		if q[0] == "turn":
			push(Vector2(-1.4, 0))
		elif q[0] == "vault":
			var w := MeshInstance3D.new()
			w.mesh = LandStage.mesh_of("wall_a")
			g.add_child(w)
			w.global_position = home + Vector3(0, -0.05, 0)
			w.rotation.y = PI * 0.5
			h.global_position = home + Vector3(-0.75, 0, 0)
			h._yaw = -PI * 0.5
			await fr(3)
			mid = home + Vector3(0.2, 0.9, 0)
			h.vault(home + Vector3(1.35, 0, 0))
		c.make_current()
		c.global_position = mid + Vector3(0, 0.7, 6.4)
		c.look_at(mid)
		RenderingServer.render_loop_enabled = true
		for i in 8:
			await fr(4 if q[0] != "turn" else 3)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/feel_%s_%d.jpg" % [out, q[0], i], 0.9)

extends Node
## Measures the rules instead of guessing about them.
##   godot --headless --fixed-fps 60 res://tests/audit.tscn
var main: Node
var g: Game
var h: Hero

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func start(step: int, at: Vector3, extra := {}) -> void:
	var s := {"step": step, "at": at, "guns": {"rifle": {"mag": 5, "spare": 300}}, "gun": "rifle", "grenades": 2, "bandages": 3, "hp": 100.0}
	s.merge(extra, true)
	await main.play(s)
	g = main.game
	h = g.hero
	g.hud.set_meta("bot", true)
	g.hud.touch = true
	if not extra.has("radio"):
		# The game wakes the hero at a safe distance; a test wants him where it said.
		h.global_position = g.data.on_ground(at) + Vector3(0, 0.1, 0)
		g._cam_at = h.global_position
	await ticks(5)

func clear() -> void:
	for p in g.people.duplicate():
		if p != h:
			g.people.erase(p)
			p.queue_free()
	g._patrol.clear()
	g._guards.clear()
	await ticks(2)

## An open flat place with clear sight round it.
func flat(r: float) -> Vector3:
	return Vector3(31, 0, -58)

func man(at: Vector3, gun := "rifle", who := "soldier") -> Soldier:
	var s := g._soldier(at, [], 0.0, gun, who)
	return s

func _ready() -> void:
	seed(11)
	# Never touch what a player has earned.
	Gear.set_block_signals(true)
	Gear.points = 0
	Gear.have = {}
	Gear.claimed = {}
	Quality.aim = "lock"
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var only := OS.get_cmdline_user_args()
	if only.size():
		for n in only:
			await call(n)
		get_tree().quit()
		return
	await accuracy()
	await dying()
	await sight()
	await bush()
	await wall()
	await reload_save()
	await calm()
	await ambush()
	await flood()
	await rolling()
	await off_screen()
	await kinds()
	await sides()
	await gear()
	await hard()
	get_tree().quit()

func accuracy() -> void:
	for gun: String in ["rifle", "smg"]:
		for d: float in [8.0, 15.0, 25.0]:
			for wait: String in ["at once", "steady"]:
				await start(5, Vector3(31, 0, -46), {"guns": {gun: {"mag": Person.GUNS[gun].mag, "spare": 900}}, "gun": gun})
				await clear()
				var hit := 0
				var shots := 0
				for t in 24:
					var s := man(Vector3(31, 0, -46 - d))
					s.set_physics_process(false)
					s.max_hp = 1e6
					s.hp = 1e6
					h.focus = 0.0
					h.aim_stick = Vector2(0, -1)
					h.steer = true
					h.in_mag = Person.GUNS[gun].mag
					h.cool = 0.0
					h.aiming = false
					await ticks(22 if wait == "at once" else 100)
					var before := h.shots
					h.trigger = true
					for k in 90:
						await get_tree().physics_frame
						if h.shots > before:
							break
					h.trigger = false
					await ticks(16)
					shots += h.shots - before
					if s.hp < 1e6:
						hit += 1
					h.aim_stick = Vector2.ZERO
					g.people.erase(s)
					s.queue_free()
					await ticks(25)
				print("LOG accuracy %s %2.0f m %-8s hit %d of %d tries (%d rounds)" % [gun, d, wait, hit, 24, shots])

func dying() -> void:
	for n: int in [1, 2, 4, 8]:
		for run: String in ["stands", "runs", "crouches"]:
			var total := 0.0
			var alive := 0
			for t in 6:
				await start(5, Vector3(31, 0, -58))
				await clear()
				for i in n:
					var a := TAU * i / n + 0.4
					var s := man(Vector3(31, 0, -58) + Vector3(cos(a), 0, sin(a)) * 13.0)
					s.alert(h.global_position, h)
				var time := 0.0
				var base := h.global_position
				while h.alive and time < 40.0:
					await get_tree().physics_frame
					time += 1.0 / 60.0
					h.low = run == "crouches"
					h.stick = Vector2.from_angle(time * 0.9) if run == "runs" else Vector2.ZERO
				total += time
				if h.alive:
					alive += 1
			print("LOG dying %d men, hero %s: %.1f s on average%s" % [n, run, total / 6.0, ("  (%d of 6 lived 40 s)" % alive) if alive else ""])

func sight() -> void:
	for low: bool in [false, true]:
		for d: float in [6.0, 10.0, 15.0, 20.0, 26.0]:
			await start(5, Vector3(31, 0, -46))
			await clear()
			var s := man(Vector3(31, 0, -46 - d))
			s.look_yaw_now(Person.yaw_of(h.global_position - s.global_position))
			s.fixed = false
			var time := 0.0
			h.low = low
			while s.mood != Soldier.Mood.FIGHT and time < 20.0:
				await get_tree().physics_frame
				time += 1.0 / 60.0
			print("LOG sight %s at %2.0f m, he looks at you: %s" % ["crouched" if low else "standing", d, "%.1f s" % time if time < 20.0 else "never"])

func bush() -> void:
	# Sit in a bush and shoot a squad of six, 13 m off: can they ever find you?
	for hide: bool in [true, false]:
		for t in 5:
			await start(5, Vector3(-60, 0, 48))
			await clear()
			var tries := 0
			var spots: Array[Vector3] = []
			while spots.size() < 6 and tries < 60:
				var v: Vector3 = g.data.hides[(t * 37 + tries * 11) % g.data.hides.size()]
				tries += 1
				var p := g.data.on_ground(Vector3(v.x, 0, v.y))
				if not g.data.is_free(p):
					continue
				h.global_position = p + Vector3(0, 0.1, 0)
				spots.clear()
				for a in 24:
					var q := g.data.on_ground(p + Vector3(cos(a * TAU / 24), 0, sin(a * TAU / 24)) * 13.0)
					if spots.size() < 6 and g.data.is_free(q) and g.ray(p + Vector3(0, 0.95, 0), q + Vector3(0, 1.2, 0), 1).is_empty():
						spots.append(q)
			for q in spots:
				man(q)
			var time := 0.0
			while time < 60.0 and h.alive and g.people.size() > 1:
				await get_tree().physics_frame
				time += 1.0 / 60.0
				h.low = hide
				h.spare = 50
				var foe: Person = null
				for p in g.people:
					if p != h and p.alive and g.seen(h.eye(), p) and (foe == null or p.global_position.distance_to(h.global_position) < foe.global_position.distance_to(h.global_position)):
						foe = p
				h.steer = true
				if foe:
					var d := foe.global_position - h.global_position
					h.aim_stick = Vector2(d.x, d.z).normalized()
				h.trigger = foe != null and h.focus > 0.8
			print("LOG bush %s: %d of %d dead after %.0f s, hero %s hp %.0f, spotted %d" % ["crouched and hidden" if hide else "standing in the open", spots.size() + 1 - g.people.size(), spots.size(), time, "alive" if h.alive else "DEAD", h.hp, g.stats.seen])

func wall() -> void:
	# Crouched right behind a low wall, a man 14 m away on the other side.
	for low: bool in [true, false]:
		await start(5, Vector3(30.5, 0, -51.8))
		await clear()
		var hit := 0
		for t in 12:
			var s := man(Vector3(30.5, 0, -66.0))
			s.set_physics_process(false)
			s.hp = 1e6
			h.low = low
			h.steer = true
			h.aim_stick = Vector2(0, -1)
			h.in_mag = 5
			await ticks(95)
			var before := h.shots
			h.trigger = true
			for k in 60:
				await get_tree().physics_frame
				if h.shots > before:
					break
			h.trigger = false
			await ticks(20)
			if s.hp < 1e6:
				hit += 1
			g.people.erase(s)
			s.queue_free()
			await ticks(3)
		print("LOG wall: shooting over sandbags %s, %d of 12 rounds arrive, target locked=%s" % ["crouched" if low else "standing", hit, h.locked != null])

func reload_save() -> void:
	# Dying after the radio is blown: where do you wake up, and next to whom?
	await start(5, Vector3(20, 0, -76), {"radio": true})
	var near := 0
	var all := 0
	for p in g.people:
		if p is Soldier:
			all += 1
			if p.global_position.distance_to(h.global_position) < 20.0:
				near += 1
	print("LOG save after the radio: %d soldiers alive again, %d within 20 m of where you wake" % [all, near])
	await ticks(600)
	print("LOG   ten seconds later, doing nothing: hp %.0f alive=%s" % [h.hp, h.alive])
	await start(7, Vector3(20, 0, -76), {"radio": true, "brother": true})
	await ticks(900)
	all = 0
	for p in g.people:
		if p is Soldier:
			all += 1
	print("LOG save in the escape: %d soldiers hunt you after 15 s (first time: 4)" % all)

func calm() -> void:
	await start(5, Vector3(31, 0, -46))
	await clear()
	var a := man(Vector3(31, 0, -60))
	var b := man(Vector3(34, 0, -62))
	b.look_yaw_now(PI)
	await ticks(5)
	a.take_hit(999, h.global_position, h)
	h.global_position = g.data.on_ground(Vector3(-60, 0, 40)) + Vector3(0, 0.2, 0)
	b.set_physics_process(true)
	b.alert(Vector3(31, 0, -46), h)
	b.foe = null
	var time := 0.0
	while time < 120.0:
		await get_tree().physics_frame
		b.set_physics_process(true)
		time += 1.0 / 60.0
		if b.mood == Soldier.Mood.POST:
			break
	print("LOG calm: his friend is dead beside him, back to a normal guard after %.0f s" % time)

func ambush() -> void:
	# The ambush with a hero who does nothing: how much do the comrades do?
	for t in 4:
		await start(3, Vector3(-14.5, 0, 16.4))
		await ticks(300)
		var time := 0.0
		h.low = true
		h.armour = 0.0
		while g.step == 3 and time < 60.0:
			await get_tree().physics_frame
			time += 1.0 / 60.0
			for p in g._patrol:
				if p.global_position.distance_to(h.global_position) < 15.0 and g.step == 3:
					p.alert(g.lakhdar.global_position, g.lakhdar)
		var fight := 0.0
		while g.step == 4 and fight < 90.0:
			await get_tree().physics_frame
			fight += 1.0 / 60.0
		var left := 0
		for p in g._patrol:
			if p.alive:
				left += 1
		print("LOG ambush without the hero: %d of 6 dead after %.0f s" % [6 - left, fight])

func flood() -> void:
	await start(5, Vector3(31, 0, -46), {"guns": {"rifle": {"mag": 5, "spare": 10}}})
	var n := 0
	for p in g.people:
		if p is Soldier:
			n += 1
	print("LOG ammo: the garrison has %d men; one round each kills %d%%, each body gives 6 rounds: %d rounds to pick up" % [n, 90, n * 6])

## Hits on the hero from men the screen does not show, in a fight at the outpost with eight of them.
func off_screen() -> void:
	var hits := 0
	var off := 0
	for t in 6:
		await start(5, [Vector3(31, 0, -46), Vector3(20, 0, -60), Vector3(44, 0, -60)][t % 3])
		var c := {"h": 0, "o": 0}
		h.armour = 0.02
		h.hurt.connect(func(_p, _f) -> void:
			c.h += 1
			var who: Person = null
			var last := -1.0
			for k in g._volleys:
				if is_instance_valid(k) and g._volleys[k] > last:
					last = g._volleys[k]
					who = k
			if who and not g.on_screen(who, 1.05):
				c.o += 1)
		for p in g.people:
			if p is Soldier:
				p.alert(h.global_position, h)
		for i in 1500:
			await get_tree().physics_frame
			h.stick = Vector2.from_angle(i * 0.01) * 0.5 if i % 300 > 150 else Vector2.ZERO
		hits += c.h
		off += c.o
	print("LOG off screen: %d hits, %d of them from men who cannot be seen" % [hits, off])

func kinds() -> void:
	# The dog and a man lying in a bush.
	for d: float in [4.0, 7.0, 12.0]:
		await start(5, Vector3(-16, 0, 18))
		await clear()
		var b := g.data.hides[0]
		for v in g.data.hides:
			if Vector2(v.x + 16, v.y - 18).length() < Vector2(b.x + 16, b.y - 18).length():
				b = v
		h.global_position = g.data.on_ground(Vector3(b.x, 0, b.y)) + Vector3(0, 0.1, 0)
		h.low = true
		await ticks(5)
		var dog := g._dog(man(h.global_position + Vector3(d + 1.0, 0, 8.0)))
		dog.master.set_physics_process(false)
		dog.global_position = g.data.on_ground(h.global_position + Vector3(d, 0, 0)) + Vector3(0, 0.1, 0)
		dog.master.global_position = dog.global_position + Vector3(0.5, 0, 0.5)
		var time := 0.0
		while dog.mood != Soldier.Mood.FIGHT and time < 20.0:
			await get_tree().physics_frame
			time += 1.0 / 60.0
		var bites := h.hp
		await ticks(240)
		print("LOG   dog is %.1f m away, sniff %.2f mood %d" % [dog.global_position.distance_to(h.global_position), dog._sniff, dog.mood])
		print("LOG dog %2.0f m from a man in a bush (hidden=%s): finds him after %s, then bites %.0f in 4 s" % [d, h.hidden, "%.1f s" % time if time < 20.0 else "never", bites - h.hp])
	# Walking into the machine gun, and round it.
	for way: String in ["front", "side"]:
		var total := 0.0
		var got := 0
		for t in 6:
			await start(5, Vector3(30.5, 0, -40) if way == "front" else Vector3(44, 0, -54.4))
			await clear()
			var s := man(Vector3(30.5, 0, -54.4), "lmg", "gunner")
			s.look_yaw_now(PI)
			s.id = ""
			if way == "front":
				s.alert(h.global_position, h)
			var time := 0.0
			while h.alive and s.alive and time < 25.0:
				await get_tree().physics_frame
				time += 1.0 / 60.0
				var to := s.global_position - h.global_position
				h.low = way == "side"
				h.stick = Vector2(to.x, to.z).normalized() if to.length() > 1.5 else Vector2.ZERO
				if not g.action.is_empty() and g.action.has("who"):
					g.act()
			total += time
			got += 0 if s.alive else 1
		print("LOG machine gun from the %s: got to him %d of 6 times, %.1f s" % [way, got, total / 6.0])
	# A camper behind a wall against a grenadier.
	var thrown := 0
	var time2 := 0.0
	await start(5, Vector3(30.5, 0, -51.8))
	await clear()
	h.armour = 0.01
	var gr := man(Vector3(30.5, 0, -65.0), "rifle", "grenadier")
	gr.alert(h.global_position, h)
	h.low = true
	while gr.bombs > 0 and time2 < 60.0:
		await get_tree().physics_frame
		time2 += 1.0 / 60.0
		h.low = true
	print("LOG grenadier: %d grenades at a man behind sandbags in %.0f s" % [3 - gr.bombs, time2])
	# The whistle.
	for kill: bool in [false, true]:
		await start(5, Vector3(37, 0, -48))
		var of: Soldier = null
		for p in g.people:
			if p is Soldier and p.kind == "officer":
				of = p
		h.armour = 0.0
		of.alert(h.global_position, h)
		await ticks(90)
		if kill:
			of.take_hit(999, h.global_position, h)
		await ticks(240)
		var hot := 0
		for p in g.people:
			if p is Soldier and p.mood == Soldier.Mood.FIGHT:
				hot += 1
		print("LOG officer %s: whistle blown=%s, %d men fighting" % ["shot in time" if kill else "left alone", g.whistled, hot])
	# Orders.
	await start(5, Vector3(-6, 0, -50), {"along": true})
	await ticks(60)
	var c := g.companion
	var foe: Soldier = null
	for p in g.people:
		if p is Soldier and not (p is Dog) and (foe == null or p.global_position.distance_to(h.global_position) < foe.global_position.distance_to(h.global_position)):
			foe = p
	print("LOG comrade came along, %.1f m from the hero, silent=%s" % [c.global_position.distance_to(h.global_position), c.quiet])
	g.order("go")
	var stay := c.global_position
	h.global_position = g.data.on_ground(Vector3(-16, 0, -44)) + Vector3(0, 0.1, 0)
	await ticks(180)
	print("LOG hold: moved %.1f m while the hero walked away" % c.global_position.distance_to(stay))
	g.order("go")
	await ticks(300)
	print("LOG follow: %.1f m from the hero again" % c.global_position.distance_to(h.global_position))
	h.mark = foe
	g.order("hit")
	var time3 := 0.0
	while foe.alive and time3 < 40.0:
		await get_tree().physics_frame
		time3 += 1.0 / 60.0
	print("LOG attack: his man is %s after %.0f s" % ["dead" if not foe.alive else "still alive", time3])

## Each side mission done the way a player would, by force; and the farm left alone.
func sides() -> void:
	for k: String in ["truck", "prisoner", "farm"]:
		for help: bool in ([true, false] if k == "farm" else [true]):
			await start(1, g.data.on_ground(Vector3(-15, 0, 80)) if g else Vector3(-15, 0, 80))
			var m: Dictionary = g.side.all[k]
			var c := g.data.nearest_free(g.data.cell(m.at + Vector3(-14 if k != "farm" else 9, 0, 9)))
			h.global_position = Vector3(g.data.origin.x + c.x, 0, g.data.origin.y + c.y)
			h.global_position = g.data.on_ground(h.global_position) + Vector3(0, 0.1, 0)
			h.armour = 0.0
			h.spare = 500
			var before := [h.grenades, h.bandages, Gear.points]
			await ticks(60)
			var men: int = g.side._men(k)
			print("LOG side %s: state=%d, %d men, line: %s" % [k, m.state, men, g.side.line()])
			var time := 0.0
			while m.state == Side.OPEN and time < 150.0:
				await get_tree().physics_frame
				time += 1.0 / 60.0
				if not help and fmod(time, 20.0) < 0.02:
					for s in m.men:
						print("LOG   raider %s mood=%d want=%.1f beat=%s phys=%s" % [s.global_position.round(), s.mood, s.want.length(), s.beat, s.is_physics_processing()])
				if not help:
					h.global_position = g.data.on_ground(m.at + Vector3(14, 0, 42)) + Vector3(0, 0.1, 0)
					continue
				if k == "truck" and int(time) == 2 and m.men.size() and g.side._charge < 0.0 and h.busy <= 0.0:
					h.global_position = g.data.on_ground(Side.TRUCK + Vector3(0, 0, -4.0)) + Vector3(0, 0.1, 0)
					await ticks(3)
					print("LOG   offered at the truck: ", g.action.get("key", "nothing"))
					g.act()
					await ticks(100)
					h.global_position = g.data.on_ground(Side.TRUCK + Vector3(-22, 0, -6)) + Vector3(0, 0.1, 0)
				if k == "prisoner" and int(time) == 2 and h.busy <= 0.0:
					h.global_position = g.side._farmer.global_position + Vector3(1.2, 0.1, 0.6)
					await ticks(3)
					print("LOG   offered at the farmer: ", g.action.get("key", "nothing"))
					g.act()
					await ticks(90)
				if k == "farm" and fmod(time, 1.0) < 0.02:
					for s in m.men:
						if is_instance_valid(s) and s.alive:
							s.take_hit(999, h.global_position, h)
							break
			await ticks(30)
			print("LOG   %s after %.0f s: state=%d (2 done, 3 lost) burnt=%.0f%% grenades +%d bandages +%d supplies +%d guns=%s" % [k, time, m.state, g.side.burnt * 100, h.grenades - before[0], h.bandages - before[1], Gear.points - before[2], h.guns.keys()])
	# Everything saved comes back.
	var v: Dictionary = main._saved()
	print("LOG saved side states: ", v.get("side", {}))

## What the gear does, step by step.
func gear() -> void:
	Gear.points = 99
	for n: String in Gear.LIST:
		for st in 3:
			Gear.have = {n: st}
			await start(5, Vector3(31, 0, -46))
			match n:
				"steady": print("LOG gear steady %d: focus takes %.2f s" % [st, Person.GUNS.rifle.focus * h.nerve()])
				"bolt": print("LOG gear bolt %d: %.2f s between shots, reload %.2f s" % [st, Person.GUNS.rifle.cycle * h.pace_of("bolt"), Person.GUNS.rifle.reload * h.pace_of("load")])
				"coat": print("LOG gear coat %d: a rifle hit takes %.0f of 100" % [st, 100.0 * h.armour])
				"steps": print("LOG gear steps %d: running is heard at %.1f m" % [st, g.step_noise(h, 4.3)])
				"medic":
					await clear()
					h.hp = 10.0
					h.bandage()
					await ticks(160)
					print("LOG gear medic %d: a bandage heals %.0f" % [st, h.hp - 10.0])
				"pouch": print("LOG gear pouch %d: starts with %d grenades, %d bandages" % [st, h.grenades, h.bandages])
	Gear.have = {}

## The same fight on the three levels.
func hard() -> void:
	for lv in 3:
		Quality.hard = lv
		var total := 0.0
		for t in 16:
			await start(5, Vector3(31, 0, -58))
			await clear()
			for i in 4:
				var a := TAU * i / 4 + 0.4
				var s := man(Vector3(31, 0, -58) + Vector3(cos(a), 0, sin(a)) * 13.0)
				s.alert(h.global_position, h)
			var time := 0.0
			while h.alive and time < 60.0:
				await get_tree().physics_frame
				time += 1.0 / 60.0
				h.stick = Vector2.from_angle(time * 0.9) * 0.9
			total += time
		print("LOG level %d: four men, hero runs about: lives %.1f s" % [lv, total / 16.0])
	Quality.hard = 1

func again() -> void:
	for t in 8:
		await start(5, Vector3(44, 0, -54.4))
		await clear()
		var s := man(Vector3(30.5, 0, -54.4), "lmg", "gunner")
		s.look_yaw_now(PI)
		var time := 0.0
		var when := -1.0
		while h.alive and s.alive and time < 25.0:
			await get_tree().physics_frame
			time += 1.0 / 60.0
			var to := s.global_position - h.global_position
			h.low = true
			h.stick = Vector2(to.x, to.z).normalized() if to.length() > 1.5 else Vector2.ZERO
			if when < 0.0 and s.mood != Soldier.Mood.POST:
				when = to.length()
			if not g.action.is_empty() and g.action.has("who"):
				g.act()
		print("LOG gunner try %d: %s after %.1f s, hero alive=%s at %s, noticed at %.1f m (yaw %.1f)" % [t, "dead" if not s.alive else "alive", time, h.alive, h.global_position.round(), when, s._yaw])
	for t in 8:
		await start(5, [Vector3(-6, 0, -50), Vector3(20, 0, -28), Vector3(62, 0, -60), Vector3(44, 0, -30)][t % 4], {"along": true})
		h.armour = 0.0
		g.meziane.global_position = h.global_position + Vector3(1, 0.1, 1)
		await ticks(30)
		var foe: Soldier = null
		for p in g.people:
			if p is Soldier and not (p is Dog) and (foe == null or p.global_position.distance_to(h.global_position) < foe.global_position.distance_to(h.global_position)):
				foe = p
		var d := foe.global_position.distance_to(h.global_position)
		h.mark = foe
		g.order("hit")
		var time := 0.0
		while foe.alive and time < 40.0:
			await get_tree().physics_frame
			time += 1.0 / 60.0
		var c := g.meziane
		print("LOG attack try %d from %.0f m: %s after %.0f s; he is %.1f m from him, low=%s down=%.1f sees=%s mag=%d want=%.1f fixed=%s" % [t, d, "dead" if not foe.alive else "ALIVE", time, c.global_position.distance_to(foe.global_position), c.low, c._down, g.seen(c.eye(), foe), c.in_mag, c.want.length(), foe.fixed])
	# The dead stay dead.
	await start(5, Vector3(31, 0, -46))
	h.armour = 0.0
	var n := 0
	for p in g.people.duplicate():
		if p is Soldier and p.id != "" and n < 6:
			p.take_hit(9999, h.global_position, h)
			n += 1
	await ticks(30)
	g._save()
	await main.play(main._saved())
	g = main.game
	var left := 0
	for p in g.people:
		if p is Soldier and p.id != "":
			left += 1
	print("LOG killed %d, saved, loaded: %d of the outpost are there" % [n, left])

func rolling() -> void:
	for roll: bool in [false, true]:
		var total := 0.0
		for t in 14:
			await start(5, Vector3(31, 0, -58))
			await clear()
			for i in 4:
				var a := TAU * i / 4 + 0.4
				var s := man(Vector3(31, 0, -58) + Vector3(cos(a), 0, sin(a)) * 13.0)
				s.alert(h.global_position, h)
			var time := 0.0
			while h.alive and time < 40.0:
				await get_tree().physics_frame
				time += 1.0 / 60.0
				h.stick = Vector2.from_angle(time * 0.9)
				h.sprint = true
				if roll and h.busy <= 0.0:
					h.roll()
			total += time
		print("LOG four men, hero sprints%s: lives %.1f s" % [" and rolls without end" if roll else "", total / 14.0])

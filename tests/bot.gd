extends Node
## Plays the chapter by itself, through the same controls a thumb uses.
##   godot --headless --fixed-fps 60 res://tests/bot.tscn -- [step=N] [god] [shots=folder] [until=seconds] [quiet]
## Prints LOG lines; the last one says whether the chapter could be finished.

var main: Node
var g: Game
var h: Hero
var opts := {}
var path := PackedVector3Array()
var pi := 0
var replan := 0.0
var t := 0.0
var last_step := -99
var stuck := 0.0
var prev := Vector3.ZERO
var shot_i := 0
var next_shot := 2.0
var side := 1.0
var ended := false
var _kept: Soldier
var _kept_t := 0.0
var _shut := 0.0
var way := 0
const WEST := [Vector3(-24, 0, -14), Vector3(-22, 0, -40), Vector3(-10, 0, -60), Vector3(2, 0, -70), Vector3(10, 0, -70), Vector3(20, 0, -77)]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	seed(int(opts.get("seed", "7")))
	if DisplayServer.get_name() == "headless":
		# Without this the picture is square and shows less to the sides than a phone.
		get_window().size = Vector2i(1600, 720)
	Engine.max_physics_steps_per_frame = 4
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	var saved := {"chapter": 2} if opts.has("two") else {}
	if opts.has("step"):
		var s := int(opts.step)
		saved = {"step": s, "guns": {"rifle": {"mag": 5, "spare": 25}}, "gun": "rifle", "grenades": 2, "bandages": 3, "hp": 100.0, "chapter": 2 if opts.has("two") else 1}
		if opts.has("at"):
			var xy: PackedStringArray = opts.at.split(",")
			saved["at"] = Vector3(xy[0].to_float(), 0, xy[1].to_float())
	await main.play(saved)
	g = main.game
	h = g.hero
	g.hud.set_meta("bot", true)
	g.hud.touch = true
	if opts.has("god"):
		h.armour = 0.05
	if opts.has("god") and g.ward():
		g.ward().legs = 5.9
	g.finished.connect(func(won: bool, stats: Dictionary) -> void:
		print("LOG END won=", won, " time=%.0f" % stats.time, " kills=", stats.kills, " shots=", stats.shots, " seen=", stats.seen, " t=%.0f" % t)
		print("LOG picture ", _count)
		ended = true
		RenderingServer.render_loop_enabled = true
		await get_tree().create_timer(1.0).timeout
		_snap("end")
		await get_tree().process_frame
		get_tree().quit(0 if won else 2))


func _snap(tag: String) -> void:
	if opts.has("shots"):
		get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [opts.shots, shot_i, tag])
		shot_i += 1
		print("LOG drawn t=%.0f calls=%d tris=%dk" % [t, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


## Who shoots at whom across the rim of the picture. Both "unseen" numbers must stay 0.
var _mags := {}
var _count := {"hero": 0, "hero_unseen": 0, "at_hero": 0, "at_hero_unseen": 0, "at_hero_rim": 0, "stall": 0.0}
func _tally() -> void:
	var open := false
	for p in g.people:
		var was: int = _mags.get(p, p.in_mag)
		_mags[p] = p.in_mag
		if p is Soldier and p.alive and p.mood == Soldier.Mood.FIGHT and p.foe == h and p.lost < 1.0:
			open = true
		if p.in_mag != was - 1:
			continue
		if p == h and h.target:
			_count.hero += 1
			if not g.on_screen(h.target, 1.0):
				_count.hero_unseen += 1
		elif p is Soldier and p.foe == h:
			_count.at_hero += 1
			if not g.on_screen(p, 1.0):
				_count.at_hero_unseen += 1
			elif not g.on_screen(p, 0.8):
				_count.at_hero_rim += 1
	if open:
		_count.stall += get_physics_process_delta_time()


func _go(to: Vector3, delta: float, push := 1.0) -> void:
	replan -= delta
	if replan <= 0.0 or pi >= path.size():
		path = g.data.path(h.global_position, to)
		pi = 0
		replan = 1.2
	while pi < path.size() and Vector2(path[pi].x - h.global_position.x, path[pi].z - h.global_position.z).length() < 0.6:
		pi += 1
	if pi < path.size():
		var d := path[pi] - h.global_position
		h.stick = Vector2(d.x, d.z).normalized() * push
	else:
		h.stick = Vector2.ZERO


func _physics_process(delta: float) -> void:
	if g == null or h == null or ended:
		return
	t += delta
	_tally()
	if opts.has("why") and fmod(t, 5.0) < delta and h.target is Soldier:
		var w := h.target as Soldier
		print("LOG him at=%s on=%s mood=%d want=%.1f v=%.1f low=%s cover=%s lost=%.1f saw=%s react=%.1f duck=%.1f gun=%s path=%d/%d cool=%.1f reload=%.1f mag=%d hp=%.0f" % [w.global_position, g.on_screen(w), w.mood, w.want.length(), w.speed_flat(), w.low, w._cover, w.lost, w._saw, w._react, w._duck, w.gun, w._path_i, w._path.size(), w.cool, w.reloading, w.in_mag, w.hp])
	if opts.has("why") and fmod(t, 5.0) < delta:
		if g.ward():
			var y := g.ward()
			print("LOG ward at=%s d=%.0f hp=%.0f bleed=%.0f want=%.1f v=%.1f low=%s hold=%s path=%d/%d heat=%.2f hard=%s" % [y.global_position.round(), y.global_position.distance_to(h.global_position), y.hp, y.bleed, y.want.length(), y.speed_flat(), y.low, y.hold_at != Vector3.INF, y._path_i, y._path.size(), g._heat, y.is_physics_processing()])
		print("LOG why t=%.0f at=%s low=%s over=%s tgt=%s mark=%s aim=%s trig=%s mag=%d/%d focus=%.1f kept=%s goal=%s busy=%.1f shots=%d" % [t, h.global_position.round(), h.low, h.over, h.target.kind + str(h.target.global_position.round()) if h.target else "-", h.mark != null, h.aiming, h.trigger, h.in_mag, h.spare, h.focus, _kept.global_position.round() if is_instance_valid(_kept) and _kept_t > 0.0 else "-", g.goal_at.round(), h.busy, h.shots])
	if t > float(opts.get("until", "900")):
		print("LOG TIMEOUT step=", g.step, " at=", h.global_position, " hp=", h.hp)
		for p in g._patrol:
			print("LOG patrol ", p.global_position.round(), " mood=", p.mood, " beat=", p._beat_i, " want=", p.want.length(), " alive=", p.alive)
		ended = true
		get_tree().quit(3)
		return
	if g.step != last_step:
		last_step = g.step
		print("LOG t=%.0f step=%d at=(%.0f,%.0f) hp=%.0f rounds=%d/%d alive=%d fps=%d" % [t, g.step, h.global_position.x, h.global_position.z, h.hp, h.in_mag, h.spare, g.people.size(), Engine.get_frames_per_second()])
	h.stick = Vector2.ZERO
	h.aim_stick = Vector2.ZERO
	h.trigger = false
	h.sprint = false
	if g.talking:
		if fmod(t, 0.5) < delta and not opts.has("listen"):
			g.skip_line()
		return
	if opts.has("log") and g.action.has("who"):
		print("LOG knife chance t=%.1f" % t)
	if not h.alive:
		return
	if opts.has("god") and h.gun != "":
		h.spare = maxi(h.spare, 10)
	# Nearest soldier in sight.
	var foe: Soldier = null
	var best := 27.0
	for p in g.people:
		if p is Soldier and p.alive:
			var d := p.global_position.distance_to(h.global_position)
			# Right under the tower nobody can shoot at anybody.
			if p.fixed and p.global_position.y > h.global_position.y + 3.0 and (d < 9.0 or _shut > 1.5):
				continue
			if d < best and g.seen(h.global_position + Vector3(0, 1.5, 0), p):
				best = d
				foe = p
	# Eyes do not blink a man away.
	if foe:
		_kept = foe
		_kept_t = 0.7
	elif _kept_t > 0.0 and is_instance_valid(_kept) and _kept.alive:
		_kept_t -= delta
		foe = _kept
		best = foe.global_position.distance_to(h.global_position)
	if g.action.get("key", "") in ["do_raise", "do_cut"]:
		g.act()
		return
	if not g.action.is_empty() and (foe == null or g.action.has("who") or best > 14.0 or foe.mood != Soldier.Mood.FIGHT):
		g.act()
		return
	var hold: bool = g.chapter == 1 and g.step == 3 and g._patrol.size() > 0 and (foe == null or best > 18.5) and h.global_position.distance_to(Game.WAIT_SPOT) < 6.0
	if hold:
		h.low = true
		return
	if foe and h.gun != "" and (h.in_mag + h.spare) > 0:
		var to := foe.global_position - h.global_position
		var dir := Vector2(to.x, to.z).normalized()
		if opts.has("quiet") and foe.mood != Soldier.Mood.FIGHT and (best < 7.0 and not foe.fixed or best > 7.0 and g.step >= 5):
			h.low = true
			if best < 7.0:
				_go(foe.global_position - foe.forward() * 1.1, delta)
				return
			foe = null
	if foe and h.gun != "" and (h.in_mag + h.spare) > 0:
		var to := foe.global_position - h.global_position
		var dir := Vector2(to.x, to.z).normalized()
		h.aim_stick = dir
		h.steer = true
		# Out of the picture, or a rock before the barrel: nobody stands there waiting. Closer.
		_shut = _shut + delta if h.target == null or not h.over and not g.ray(h.figure.hold.muzzle_position(), h.aim_point, 1).is_empty() else maxf(_shut - delta, 0.0)
		if _shut > 1.0:
			_go(foe.global_position, delta)
			_shut = minf(_shut, 2.0)
		h.low = best > 7.0 and h.cool > 0.2
		h.trigger = h.target != null and (h.focus > 0.6 or h.gun == "smg")
		if h.hp < 50.0 and h.bandages > 0 and h.busy <= 0.0:
			h.bandage()
		if h.in_mag == 0:
			h.reload()
		if h.grenades > 0 and best > 8.0 and best < 15.0 and h.aiming and fmod(t, 6.0) < 0.02:
			h.throw_grenade()
		return
	h.low = opts.has("quiet") and g.chapter == 2 and g.step in [1, 2, 4] and h.global_position.z < 97.0
	if h.hp < 60.0 and h.bandages > 0 and h.busy <= 0.0:
		h.bandage()
		return
	if h.in_mag < 3 and h.can_reload():
		h.reload()
	var to := g.goal_at
	if g.chapter == 2:
		to = _ward_first(to)
		if to == Vector3.ZERO:
			return
	if to == Vector3.INF:
		for p in g.people:
			if p is Soldier and p.alive and (to == Vector3.INF or p.global_position.distance_to(h.global_position) < to.distance_to(h.global_position)):
				to = p.global_position
	if opts.has("quiet") and g.chapter == 1 and g.step == 5 and not g.radio_done and way < WEST.size():
		# Round the west side, low, through the gap in the wire.
		to = g.data.on_ground(WEST[way])
		if Vector2(to.x - h.global_position.x, to.z - h.global_position.z).length() < 1.5:
			way += 1
		h.low = h.global_position.z < -34.0
	if opts.has("log") and g._charge_t >= 0.0 and fmod(g._charge_t, 1.0) < delta:
		print("LOG charge t=%.1f left=%.0f" % [t, g._charge_t])
	if g._charge_t >= 0.0:
		to = Vector3(20, 0, -76)
	if to != Vector3.INF:
		_go(to, delta)
		h.sprint = foe == null and g.step != 1 and not h.low
	if h.global_position.distance_to(prev) < 0.4 * delta * 4.0:
		stuck += delta
		if stuck > 1.5:
			h.stick = h.stick.rotated(1.6 * side)
			if stuck > 2.4:
				stuck = 0.0
				side = -side
	else:
		stuck = 0.0
	prev = h.global_position


## Chapter two: help him up, wait for him, stand by the hut, take the ledge when it should be quiet.
const LEDGE := [Vector3(37, 0, -29), Vector3(46, 0, -41), Vector3(42, 0, -53), Vector3(29, 0, -65), Vector3(13, 0, -72), Vector3(1, 0, -78)]
func _ward_first(to: Vector3) -> Vector3:
	var y := g.yanis
	if y.bleed >= 0.0:
		return y.global_position
	if g.step == 3:
		return Vector3(20, 0, -11.5) if h.global_position.distance_to(g.data.on_ground(Vector3(20, 0, -11.5))) > 2.0 else Vector3.ZERO
	if y.global_position.distance_to(h.global_position) > 16.0:
		return Vector3.ZERO
	if g.step == 5 and h.global_position.distance_to(g.goal_at) < 1.5:
		return Vector3.ZERO
	if opts.has("quiet") and g.step == 4 and way < LEDGE.size():
		if Vector2(LEDGE[way].x - h.global_position.x, LEDGE[way].z - h.global_position.z).length() < 2.0:
			way += 1
			return Vector3.ZERO
		return g.data.on_ground(LEDGE[way])
	return to


func _process(_delta: float) -> void:
	if opts.has("cam") and g and t > float(opts.cam) and t < float(opts.cam) + 1.0:
		print("LOG cam %.3f x=%.3f z=%.3f y=%.3f hero=%.3f shake=%.2f aim=%s look=%.2f dist=%.2f" % [t, g.camera.global_position.x, g.camera.global_position.z, g.camera.global_position.y, h.global_position.x, g._shake, h.aiming, g._look.x, g._dist])
	if opts.has("from") and g:
		# For films: nothing is drawn until the part that is wanted.
		RenderingServer.render_loop_enabled = t > float(opts.from)
	if not opts.has("shots") or g == null or ended:
		return
	# Drawing is slow without a graphics card: only the frames just before a picture are drawn.
	# Needs --fixed-fps.
	RenderingServer.render_loop_enabled = t > next_shot - 0.12
	if t > next_shot:
		next_shot = t + float(opts.get("every", "6"))
		await RenderingServer.frame_post_draw
		_snap("t%03d" % int(t))

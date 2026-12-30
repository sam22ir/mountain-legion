extends "res://tests/audit.gd"
## The rules both the story and the open land share, each tried once or a few times. Says ok or FAIL.
##   godot --headless --fixed-fps 60 res://tests/rules.tscn [-- only=jump,butt]
var bad := 0


func ok(what: String, yes: bool, more: Variant = "") -> void:
	print("LOG %s  %s  %s" % ["ok  " if yes else "FAIL", what, more])
	if not yes:
		bad += 1


func _ready() -> void:
	seed(11)
	Gear.set_block_signals(true)
	Gear.points = 0
	Gear.have = {}
	Gear.claimed = {}
	Quality.aim = "lock"
	get_window().size = Vector2i(1600, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
	for n: String in ["jump", "butt"]:
		if only.is_empty() or n in only:
			await call("_" + n)
	print("LOG END ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(1 if bad else 0)


## Three men beyond the sandbags at the gate, and he runs to them to hide.
func _run_to_wall(men: int, roll := false) -> bool:
	await start(5, Vector3(30.5, 0, -49.0))
	await clear()
	h.armour = 0.0
	for i in men:
		man(Vector3(27 + i * 3.5, 0, -66.0)).alert(h.global_position, h)
	h.global_position = g.data.on_ground(Vector3(30.3, 0, -48.0)) + Vector3(0, 0.1, 0)
	await ticks(5)
	for i in 150:
		await get_tree().physics_frame
		h.stick = Vector2(0, -1)
		if roll and h.over_wall(Vector3(0, 0, -1), 1.2) != Vector3.INF:
			h.roll()
		if h._vault >= 0.0:
			return true
	return false


func _jump() -> void:
	ok("under fire he stops behind the wall", not await _run_to_wall(3))
	ok("the roll button still takes him over", await _run_to_wall(3, true))
	ok("in peace he goes over by himself", await _run_to_wall(0))


func _butt() -> void:
	await start(5, Vector3(31, 0, -46), {"guns": {"rifle": {"mag": 0, "spare": 0}}, "grenades": 0})
	await clear()
	h.armour = 0.0
	var a := man(Vector3(31, 0, -47.4))
	a.alert(h.global_position, h)
	await ticks(20)
	ok("a fighting man within reach can be struck", g.action.get("key", "") == "do_butt", g.action)
	var n := 0
	while a.alive and n < 9:
		h.global_position = a.global_position + (h.global_position - a.global_position).normalized() * 1.4
		h._yaw = Person.yaw_of(a.global_position - h.global_position)
		h.aim_stick = Vector2(a.global_position.x - h.global_position.x, a.global_position.z - h.global_position.z).normalized()
		h.trigger = true
		await ticks(12)
		h.trigger = false
		await ticks(42)
		n += 1
	h.aim_stick = Vector2.ZERO
	ok("the empty gun strikes when the trigger is pulled", not a.alive and n <= 5, [n, a.hp])
	var d := g._dog(man(Vector3(31, 0, -70)))
	d.global_position = h.global_position + Vector3(1.2, 0.05, 0)
	d.alert(h.global_position, h)
	await ticks(10)
	for i in 4:
		if d.alive:
			h.busy = 0.0
			h.butt(d)
			await ticks(40)
	ok("and a dog", not d.alive, d.hp)

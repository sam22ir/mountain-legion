extends Node
## How far the player sees when he points the gun each way, and whether the hero himself stays in the open part of the glass.
##   godot --headless --fixed-fps 60 --resolution 1600x720 res://tests/view.tscn

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_window().size = Vector2i(1600, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	await main.play({"step": 5, "guns": {"rifle": {"mag": 5, "spare": 25}}, "gun": "rifle", "grenades": 2, "bandages": 3, "hp": 100.0, "at": Vector3(-16, 0, 4)})
	var g: Game = main.game
	var h := g.hero
	g.hud.set_meta("bot", true)
	g.hud.touch = true
	for p in g.people.duplicate():
		if p is Soldier:
			p.queue_free()
			g.people.erase(p)
	await get_tree().create_timer(1.0, false).timeout
	print("LOG glass ", g.hud.size)
	for i in 17:
		var dir := Vector2.from_angle(TAU * i / 16.0) if i < 16 else Vector2.ZERO
		h.aim_stick = dir
		h.steer = true
		await get_tree().create_timer(1.6, false).timeout
		var plain := 0.0
		var seen := 0.0
		var look := dir if i < 16 else Vector2(0, -1)
		for k in range(4, 45):
			var at := g.data.on_ground(h.global_position + Vector3(look.x, 0, look.y) * k) + Vector3.UP
			if g.in_view(at):
				seen = k
			if g.plain(at):
				plain = k
		print("LOG %s aim %4d deg: sees %d m, plainly %d m, hero at %s %s dist=%.1f" % ["", i * 22, seen, plain, g.camera.unproject_position(h.chest()).round(), "COVERED" if g.hud.covered(g.camera.unproject_position(h.chest())) else "", g._dist])
	get_tree().quit()

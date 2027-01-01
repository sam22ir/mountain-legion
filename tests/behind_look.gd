extends Node
## Pictures of the view over the shoulder.  behind_look.tscn -- out=/tmp/b [land="name:x,z,yaw,pitch,hour/..."] [one="name:x,z,yaw,pitch/..."] [two=...] [do=aim|foes] [lang=ar]
var main: Node
var o := {"out": "/tmp/b", "lang": "en", "do": "", "view": "behind"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	Tr.lang = o.lang
	seed(4)
	Quality.view = o.view
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	for k: String in ["land", "one", "two"]:
		if o.has(k):
			await _tour(k, o[k])
	Quality.set_view("above")
	get_tree().quit()


func _tour(which: String, list: String) -> void:
	var g: Game
	for q in list.split("/"):
		var n := q.get_slice(":", 0)
		var v := q.get_slice(":", 1).split_floats(",")
		var at := Vector3(v[0], 0, v[1])
		if which == "land":
			Keep.drop(Land.FILE)
			await main.play({"mode": "land", "at": at, "clock": v[4] if v.size() > 4 else 10.0, "pack": [12, [["bread", 2], ["rounds", 22], ["binoculars", 1]]], "food": 72.0, "water": 60.0, "warm": 90.0, "hp": 86.0, "guns": {"rifle": 5, "smg": 30}, "gun": "rifle"})
		elif which == "one":
			await main.play({"step": 1, "at": at, "guns": {"rifle": {"mag": 5, "spare": 25}}, "gun": "rifle", "grenades": 2, "bandages": 1, "hp": 90.0})
		else:
			await main.play({"chapter": 2, "step": 1, "at": at, "guns": {"rifle": {"mag": 5, "spare": 25}}, "gun": "rifle", "grenades": 2, "bandages": 1, "hp": 90.0})
		g = main.game
		g.hud.touch = true
		g.hero.armour = 0.0
		g.hero._yaw = v[2]
		g.hero.figure.rotation.y = v[2]
		g.behind.yaw = v[2]
		g.behind.pitch = v[3]
		if o.do == "foes" or o.do == "aim":
			var f := Vector3(-sin(v[2]), 0, -cos(v[2]))
			for i in 3:
				var s := g._soldier(g.hero.global_position + f * (11.0 + i * 6.0) + f.cross(Vector3.UP) * (i * 3.0 - 2.0), [] as Array[Vector3], v[2] + 2.0, "rifle", "soldier")
				s.set_physics_process(false)
		await get_tree().create_timer(float(o.get("wait", "1.6"))).timeout
		g.behind.yaw = v[2]
		g.behind.pitch = v[3]
		if o.do == "aim":
			g.hud._do("aim")
		if o.has("run"):
			g.hud._left = 0
			g.hud._left_at = Vector2(150, 560)
			g.hud._left_now = Vector2(150, 480)
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [o.out, n], 0.88)
		print("LOG %s at %s cam %s back %.2f chunks %s draws %d tris %d" % [n, g.hero.global_position.snapped(Vector3.ONE * 0.1), g.camera.global_position.snapped(Vector3.ONE * 0.1), g.behind._back, str(g.stage._chunks.size()) if g is Land else "-",
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

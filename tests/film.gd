extends Node
## Plays one film scene and takes a picture every so often.
##   godot ... --fixed-fps 10 res://tests/film.tscn -- scene=tala out=/tmp/fl every=1.0 [lang=ar] [skip=3.5]
## All of them, skipped after a random time and played to the end, without pictures: scene=all

const START := {"tala": [0, Vector3(-27.5, 0, 97.5)], "rifle": [0, Vector3(-22, 0, 87)], "ridge": [2, Vector3(-41, 0, 27)], "ambush": [4, Vector3(-15, 0, 12)], "radio": [5, Vector3(36, 0, -62)],
	"camp": [0, Vector3(-46, 0, 101)], "hut": [3, Vector3(19, 0, -13)], "captain": [3, Vector3(19, 0, -13)], "dawn": [5, Vector3(-8, 0, -101)],
	"cell": [5, Vector3(21, 0, -79.4)], "ending": [7, Vector3(-52, 0, -62)]}
var o := {"scene": "tala", "out": "", "every": "1.0", "lang": "en"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Quality.watching = false
	Tr.set_lang(o.lang)
	var bad := 0
	const TWO := ["camp", "hut", "captain", "dawn"]
	for s: String in (START.keys() if o.scene == "all" else [o.scene]):
		var save := {"step": START[s][0], "at": START[s][1], "hp": 100.0, "grenades": 2, "bandages": 2, "gun": "rifle", "guns": {"rifle": {"mag": 5, "spare": 25}}, "brother": s == "ending", "radio": s == "ending", "chapter": 2 if s in TWO else 1}
		if s in ["tala", "rifle"]:
			save = {"step": -1, "at": START[s][1]}
		if s in TWO:
			save.step = 5 if s == "dawn" else -1
			if s == "dawn":
				save.at = Vector3(-8, 0, -101)
		await main.play(save)
		var g: Game = main.game
		g.step = -1
		g.hud.touch = true
		await get_tree().create_timer(0.3).timeout
		var tries: Array = [float(o.skip)] if o.has("skip") else ([INF, 0.0, randf_range(1, 5), randf_range(5, 12)] if o.scene == "all" else [INF])
		for stop: float in tries:
			var t := 0.0
			var n := 0
			var next := 0.0
			var done := [false]
			var run := func() -> void:
				if s == "radio":
					await g.film.radio(g.data.on_ground(Game.RADIO))
				else:
					await g.film.call(s)
				done[0] = true
			run.call()
			while not done[0] and t < 90.0:
				await get_tree().process_frame
				t += get_process_delta_time()
				if t > stop:
					g.film.skip()
				# Frames nobody looks at are not drawn.
				if o.out != "":
					get_viewport().disable_3d = t < next - 0.25
				if o.out != "" and t >= next:
					next += float(o.every)
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [o.out, s, n])
					n += 1
			for k in 30:
				await get_tree().process_frame
			var fine: bool = done[0] and not g.talking and not g.filming and (g.hud.visible or s in ["ending", "dawn"]) and g.camera.current and g.hero.visible and g.hero.process_mode == Node.PROCESS_MODE_INHERIT and g.film._made.is_empty()
			print("LOG ", "ok   " if fine else "FAIL ", s, " %.1f s" % t, " skipped at %.1f" % stop if stop < INF else "")
			bad += 0 if fine else 1
	print("LOG films ", "PASSED" if bad == 0 else "FAILED %d" % bad)
	get_tree().quit(bad)

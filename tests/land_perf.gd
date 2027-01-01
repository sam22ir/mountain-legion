extends Node
## What the open land costs to draw, at nine places of all regions, step by step of the picture's quality.
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver opengl3 --resolution 1600x720 --fixed-fps 60 res://tests/land_perf.tscn [-- level=2] [behind: over the shoulder, the dearest of four ways to look]
const SPOTS := {"forest": Vector2(-330, 60), "peak": Vector2(-360, -300), "high": Vector2(-280, -330), "river": Vector2(-150, 60), "farm": Vector2(0, 130), "dry": Vector2(250, -80), "town": Vector2(60, 300), "coast": Vector2(230, 390), "base": Vector2(260, -240)}


func _ready() -> void:
	seed(3)
	var level := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("level="):
			level = int(a.substr(6))
		if a == "behind":
			Quality.view = "behind"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	for n: String in SPOTS:
		var at: Vector2 = SPOTS[n]
		await main.play({"mode": "land", "at": Vector3(at.x, 0, at.y), "clock": 10.0, "pack": [12, []], "food": 72.0, "water": 41.0, "warm": 90.0, "hp": 86.0, "guns": {"rifle": 5}, "gun": "rifle"})
		var g: Land = main.game
		g.hud.touch = true
		g.hud.set_meta("bot", true)
		if level >= 0:
			Quality.step = level
			Quality._apply()
		RenderingServer.render_loop_enabled = false
		for i in 150:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		var all: Array[float] = []
		var calls := 0
		var tris := 0
		for i in 14:
			if Quality.view == "behind" and i % 3 == 0:
				g.behind.yaw = i / 3 * PI * 0.5
			var t := Time.get_ticks_usec()
			await get_tree().process_frame
			all.append((Time.get_ticks_usec() - t) / 1000.0)
			calls = maxi(calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		all.sort()
		print("LOG %-7s %.0f ms  calls %d  tris %dk  memory %d MB" % [n, all[all.size() / 2], calls, tris / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	get_tree().quit()

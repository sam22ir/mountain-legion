extends Node
## How long one frame takes, at the busiest places.
##   godot --headless --fixed-fps 60 res://tests/perf.tscn        work of the processor
##   xvfb-run ... godot --rendering-driver opengl3 --resolution 2400x1080 res://tests/perf.tscn -- draw   work of drawing
## Prints LOG lines: mean, the slowest 1 in 20, and the worst frame, in milliseconds.

const SPOTS := {
	"village": {"step": 1, "at": Vector3(-15, 0, 84)},
	"ridge": {"step": 3, "at": Vector3(-14.5, 0, 16.4)},
	"outpost": {"step": 5, "at": Vector3(28, 0, -58)},
}
var main: Node


func _ready() -> void:
	var draw := OS.get_cmdline_user_args().has("draw")
	var i_level := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("level="):
			i_level = int(a.substr(6))
	seed(3)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	for a in OS.get_cmdline_user_args():
		_off(a)
	for n: String in SPOTS:
		if OS.get_cmdline_user_args().has("one") and n != "village":
			continue
		seed(3)
		var s: Dictionary = SPOTS[n]
		await main.play({"step": s.step, "at": s.at, "guns": {"rifle": {"mag": 5, "spare": 900}}, "gun": "rifle", "grenades": 2, "bandages": 3, "hp": 100.0})
		var g: Game = main.game
		g.hud.touch = true
		g.hud.set_meta("bot", true)
		g.hero.armour = 0.0
		for i in 5:
			await get_tree().process_frame
		if draw and i_level >= 0:
			Quality.step = i_level
			Quality._apply()
		if n == "ridge":
			await g._send_patrol()
			for p in g._patrol:
				p.global_position = g.data.on_ground(p.global_position + Vector3(-34, 0, 0))
		var times: Array[float] = []
		var calls := 0
		var tris := 0
		var frames := (12 if OS.get_cmdline_user_args().has("quick") else 40) if draw else 900
		for i in frames:
			g.hero.stick = Vector2.from_angle(i * 0.02) * 0.9 if i % 200 > 100 else Vector2.ZERO
			g.hero.aim_stick = Vector2.from_angle(i * 0.03) if n != "village" else Vector2.ZERO
			g.hero.trigger = i % 90 > 60
			if n != "village" and i == 30:
				for p in g.people:
					if p is Soldier and p.global_position.distance_to(g.hero.global_position) < 40.0:
						p.alert(g.hero.global_position, g.hero)
			var t := Time.get_ticks_usec()
			await get_tree().process_frame
			times.append((Time.get_ticks_usec() - t) / 1000.0)
			calls = maxi(calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		times = times.slice(5)
		var worst := times.find(times.max())
		times.sort()
		var sum := 0.0
		for x in times:
			sum += x
		print("LOG %-8s mean %.2f  slow %.2f  worst %.2f (frame %d)  people %d  calls %d  tris %dk" % [n, sum / times.size(), times[int(times.size() * 0.95)], times[-1], worst + 5, g.people.size(), calls, tris / 1000])
	get_tree().quit()


## Turns one thing off, to see what it costs: no_sky, no_ground, no_grass, no_shadow, no_mist, no_lens.
func _off(a: String) -> void:
	var st: Stage = main.stage
	match a:
		"no_sky":
			st.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			st.env.ambient_light_color = Color(0.5, 0.6, 0.76)
			st.env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			st.env.sky = null
		"no_ground":
			st.get_node("Valley/Ground").visible = false
		"no_grass":
			st.get_node("Nature").visible = false
		"no_shadow":
			st.sun.shadow_enabled = false
		"no_mist":
			st.get_node("Valley/Mist").visible = false
		"no_grade":
			st.env.adjustment_enabled = false

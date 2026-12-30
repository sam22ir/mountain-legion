extends Node
## The same places photographed the same way, to compare one look with another.
##   xvfb-run ... godot --rendering-method mobile --resolution 2400x1080 res://tests/photo.tscn -- out=/tmp/new [level=1] [hud] [only=0,2]
const PLACES := [
	{"n": "village", "step": 1, "at": Vector3(-15, 0, 84), "yaw": -0.6},
	{"n": "outpost", "step": 5, "at": Vector3(30, 0, -58), "yaw": 2.2},
	{"n": "river", "step": 1, "at": Vector3(1, 0, 53), "yaw": -0.8},
	{"n": "woods", "step": 5, "at": Vector3(-44, 0, -66), "yaw": 0.9},
	{"n": "ridge", "step": 3, "at": Vector3(-14.5, 0, 17.4), "yaw": -0.5},
	{"n": "road", "step": 3, "at": Vector3(-4, 0, 5), "yaw": -0.5},
	{"n": "bridge", "step": 1, "at": Vector3(8, 0, 53.6), "yaw": 0.0},
	{"n": "fight", "step": 5, "at": Vector3(30, 0, -47), "yaw": 0.0, "fight": true},
]


const NIGHT := [
	{"n": "wood", "step": 1, "at": Vector3(-26, 0, 95), "yaw": -0.2},
	{"n": "line", "step": 1, "at": Vector3(-24, 0, 82), "yaw": 0.4},
	{"n": "stream", "step": 1, "at": Vector3(9, 0, 57), "yaw": -0.6},
	{"n": "ravine", "step": 2, "at": Vector3(29, 0, 30), "yaw": 0.0},
	{"n": "fall", "step": 2, "at": Vector3(30, 0, 17), "yaw": 0.5},
	{"n": "hut", "step": 3, "at": Vector3(19, 0, -12.5), "yaw": 3.0, "fight": true},
	{"n": "road", "step": 4, "at": Vector3(-27, 0, -41), "yaw": 0.0},
	{"n": "pass", "step": 4, "at": Vector3(-4, 0, -64), "yaw": 0.6},
	{"n": "ledge", "step": 4, "at": Vector3(43, 0, -48), "yaw": 0.6},
	{"n": "bridge", "step": 4, "at": Vector3(-8, 0, -90), "yaw": 0.0},
]


## Frames nobody looks at are not drawn; needs --fixed-fps. Vulkan does not like the loop stopped, so there only the 3D rests.
func _blind(on: bool) -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		RenderingServer.render_loop_enabled = not on
	else:
		get_viewport().disable_3d = on


func _ready() -> void:
	var o := {"out": "/tmp/new"}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	seed(4)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Quality.watching = false
	Quality.mode = "photo"
	Quality.step = int(o.get("level", "1"))
	Quality._apply()
	var places: Array = NIGHT if o.has("two") else PLACES
	for i in places.size():
		if o.has("only") and not str(i) in o.only.split(","):
			continue
		var p: Dictionary = places[i]
		seed(4)
		_blind(true)
		await main.play({"step": p.step, "at": p.at, "guns": {"rifle": {"mag": 5, "spare": 25}}, "gun": "rifle", "grenades": 2, "bandages": 3, "hp": 100.0, "chapter": 2 if o.has("two") else 1})
		var g: Game = main.game
		g.hud.touch = true
		g.hud.set_meta("bot", true)
		g.hud.visible = o.has("hud")
		var h := g.hero
		h.armour = 0.0
		h.global_position = g.data.on_ground(p.at) + Vector3(0, 0.1, 0)
		h._yaw = p.yaw
		if p.has("fight"):
			for s in g.people:
				if s is Soldier and not o.has("two") and s.global_position.distance_to(h.global_position) < 32.0:
					s.alert(h.global_position, h)
		for k in (560 if o.has("two") and p.has("fight") else 170):
			if p.has("fight"):
				h.aim_stick = Vector2(0, -1)
				h.steer = true
				h.trigger = k > 100 and not o.has("two")
			await get_tree().process_frame
		if p.has("fight"):
			g.fx.blast(g.data.on_ground(h.global_position + Vector3(6, 0, -5)))
			g.fx.muzzle(h.figure.hold.muzzle_position(), h.forward())
		_blind(false)
		for k in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [o.out, p.n])
	print("LOG photographed with ", RenderingServer.get_current_rendering_method(), " ", RenderingServer.get_video_adapter_name())
	get_tree().quit()

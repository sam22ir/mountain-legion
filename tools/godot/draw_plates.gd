extends Node
## The pictures of the two chapters and the open land on the menu, taken in the game itself.
##   VK_ICD_FILENAMES=... godot --rendering-method mobile --rendering-driver vulkan --resolution 1200x800 --fixed-fps 30 res://tools/godot/draw_plates.tscn -- [only=land]
## Then: python3 tools/make_plates.py
const SHOTS := {
	"one": {"play": {"chapter": 1, "step": 1, "at": Vector3(-17, 0, 86), "guns": {"rifle": {"mag": 5, "spare": 5}}, "gun": "rifle", "grenades": 0, "bandages": 0, "hp": 100.0}, "yaw": 0.7, "cam": Vector3(7, 4.2, 8), "look": Vector3(-3, 0.6, -5), "fov": 42.0},
	"two": {"play": {"chapter": 2, "step": 3, "at": Vector3(19, 0, -12.5), "guns": {"rifle": {"mag": 5, "spare": 5}}, "gun": "rifle", "grenades": 0, "bandages": 0, "hp": 100.0}, "yaw": 0.0, "cam": Vector3(5.5, 3.2, 7.5), "look": Vector3(0, 1.0, -3), "fov": 42.0},
	"land": {"play": {"mode": "land", "clock": 7.4, "at": Vector3(250, 0, -280), "guns": {"rifle": 5}, "gun": "rifle", "pack": [12, []], "food": 90.0, "water": 90.0, "warm": 90.0, "hp": 100.0}, "yaw": 0.5, "cam": Vector3(9, 5, 11), "look": Vector3(-3, 0.8, -6), "fov": 45.0},
}


func _ready() -> void:
	var o := {"only": ""}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	seed(4)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.open()
	Quality.watching = false
	Quality.mode = "photo"
	Quality.step = 0
	Quality._apply()
	for n: String in SHOTS:
		if o.only != "" and not n in o.only.split(","):
			continue
		var s: Dictionary = SHOTS[n].duplicate(true)
		for k: String in ["at", "cam", "look"]:
			if o.has(k):
				var v: PackedStringArray = o[k].split(",")
				var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
				if k == "at":
					s.play.at = p
				else:
					s[k] = p
		for k: String in ["yaw", "fov"]:
			if o.has(k):
				s[k] = float(o[k])
		if o.has("hour"):
			s.play.clock = float(o.hour)
		await main.play(s.play)
		var g: Game = main.game
		g.hud.visible = false
		if g is Land:
			g.weather.forced = int(o.get("sky", "0"))
		var h := g.hero
		h.armour = 0.0
		h.global_position = g.data.on_ground(s.play.at) + Vector3(0, 0.1, 0)
		h._yaw = s.yaw
		var c := Camera3D.new()
		c.fov = s.fov
		c.far = 400.0
		add_child(c)
		get_viewport().disable_3d = true
		for i in 60:
			await get_tree().physics_frame
		get_viewport().disable_3d = false
		var b := Basis(Vector3.UP, float(s.get("turn", 0.0)))
		c.global_position = h.global_position + b * s.cam
		c.look_at(h.global_position + b * s.look)
		c.make_current()
		for i in 12:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/plate_%s.png" % (n + str(o.get("tag", ""))))
		print("LOG plate ", n)
		c.queue_free()
	get_tree().quit()

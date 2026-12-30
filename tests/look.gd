extends Node
## Looks at a bare land from the game's own camera, without a game.  look.tscn -- world=mountain out=/tmp/m at=-46,100;8,56 [dist=17]
func _ready() -> void:
	var o := {"world": "mountain", "out": "/tmp/m", "at": "0,0", "dist": "17.5", "el": "54"}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	for dir: String in ["res://shaders/", "res://world/mat/"]:
		for f in ResourceLoader.list_directory(dir):
			if f.ends_with(".gdshader") or f.ends_with(".tres"):
				set_meta(f.replace(".", "_"), load(dir + f))
				await get_tree().process_frame
	var s := Stage.make(o.world)
	add_child(s)
	Quality.stage = s
	Quality.watching = false
	Quality.mode = "photo"
	Quality.step = 1
	Quality._apply()
	var c := Camera3D.new()
	c.fov = 34.0
	add_child(c)
	c.current = true
	var n := 0
	for t: String in o.at.split(";"):
		var q := t.split(",")
		var at := s.data.on_ground(Vector3(float(q[0]), 0, float(q[1]))) + Vector3(0, 0.7 + (float(q[2]) if q.size() > 2 else 0.0), -0.9)
		if s is LandStage:
			s.set_hour(float(q[3]) if q.size() > 3 else 10.0)
			var t0 := Time.get_ticks_msec()
			s.settle(at)
			print("LOG settled ", at.round(), " in ", Time.get_ticks_msec() - t0, " ms")
		RenderingServer.global_shader_parameter_set("hero_at", at - Vector3(0, 0.7, -0.9))
		var el := deg_to_rad(float(o.el))
		c.position = at + Vector3(0, sin(el), cos(el)) * float(o.dist)
		c.look_at(at)
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%d.jpg" % [o.out, n], 0.92)
		n += 1
	print("LOG looked ", n)
	get_tree().quit()

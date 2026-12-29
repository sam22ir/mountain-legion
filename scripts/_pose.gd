extends Node3D
func _ready():
	var st := Stage.make(); add_child(st)
	var spots := OS.get_environment("SPOTS").split(";")
	var who := ["idir","soldier","lakhdar","sergeant","meziane"]
	var c := Camera3D.new(); add_child(c); c.fov = 34.0; c.far = 160
	var figs := []
	for i in 5:
		var f := Figure.make(who[i]); add_child(f)
		var g = load("res://art/props/rifle.glb").instantiate(); f.skeleton.add_child(g); f.hold.gun = g
		f.hold.aim = float(i % 2); f.crouch = 1.0 if i == 3 else 0.0; f.velocity = Vector2(0, 4) if i == 2 else Vector2.ZERO
		figs.append(f)
	RenderingServer.render_loop_enabled = false
	for s in spots:
		var p := s.split(","); var at := st.data.on_ground(Vector3(p[0].to_float(), 0, p[1].to_float()))
		for i in 5:
			figs[i].position = st.data.on_ground(at + [Vector3.ZERO, Vector3(3, 0, -4), Vector3(-2.5, 0, 1), Vector3(-4, 0, -4), Vector3(2, 0, 2)][i]); figs[i].rotation.y = i * 1.1
		RenderingServer.global_shader_parameter_set("hero_at", at)
		var el := deg_to_rad(54.0); var dist: float = p[3].to_float() if p.size() > 3 else 17.0
		c.position = at + Vector3(0, sin(el), cos(el)) * dist; c.look_at(at + Vector3(0, .8, -1.5))
		for k in 25: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/shot_%s.png" % p[2])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()

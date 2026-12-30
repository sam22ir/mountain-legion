extends Node3D
func _ready():
	for d in ["res://shaders/","res://world/mat/"]:
		for f in ResourceLoader.list_directory(d):
			if f.ends_with(".gdshader") or f.ends_with(".tres"): set_meta(f.get_file().replace(".","_"), load(d+f)); await get_tree().process_frame
	for i in 8: await get_tree().process_frame
	var st := Stage.make(); add_child(st)
	var c := Camera3D.new(); add_child(c); c.fov = 34.0; c.far = 160
	var who := ["mourad","officer","gunner","soldier","meziane"]
	var guns := ["rifle","smg","lmg","rifle","rifle"]
	var at := st.data.on_ground(Vector3(31, 0, -58))
	for i in 5:
		var f := Figure.make(who[i]); add_child(f)
		if guns[i] != "":
			var g = load("res://art/props/%s.glb" % guns[i]).instantiate(); f.skeleton.add_child(g); f.hold.gun = g
			var G = Person.GUNS[guns[i]]; f.hold.left_grip = G.left; f.hold.right_grip = G.right; f.hold.butt = G.butt; f.hold.muzzle = G.muzzle
			f.hold.aim = 1.0
		f.position = st.data.on_ground(at + Vector3(-3 + i * 1.5, 0, 0)); f.rotation.y = PI + 0.4
	var d := DogFigure.new(); add_child(d); d.position = st.data.on_ground(at + Vector3(0.5, 0, 1.6)); d.rotation.y = PI * 0.6; d.velocity = Vector2(0, 5)
	RenderingServer.global_shader_parameter_set("hero_at", at)
	for v in [[54.0, 9.0], [25.0, 7.0]]:
		var el := deg_to_rad(v[0])
		c.position = at + Vector3(0, 0.8 + sin(el) * v[1], cos(el) * v[1]); c.look_at(at + Vector3(0, .8, 0))
		for k in 12: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/pose_%d.png" % int(v[0]))
	get_tree().quit()

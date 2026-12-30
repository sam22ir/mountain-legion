extends Node
## Takes the picture of everything that can be carried: ui/items/<name>.png. Needs a window.
##   godot tools/godot/draw_items.tscn [-- new]      (new: only those that have none)
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://ui/items")
	var v := SubViewport.new()
	v.size = Vector2i(512, 384)
	v.transparent_bg = true
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_8X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	v.add_child(c)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.8, 0.85, 0.95)
	e.environment.ambient_light_energy = 0.9
	v.add_child(e)
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.9, 0.7, 0)
	l.light_energy = 2.2
	v.add_child(l)
	RenderingServer.global_shader_parameter_set("hero_at", Vector3(0, -900, 0))
	for w: String in Items.LIST:
		if "new" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://ui/items/%s.png" % w):
			continue
		var m := Items.model(w)
		v.add_child(m)
		var gun := Items.GUNS.has(w)
		m.rotation = Vector3(0, PI * 0.5, 0) if gun else Vector3(0, 0.6, 0)
		if w in ["coat", "rags", "rounds", "tent"]:
			m.rotation.y = 0.3
		await get_tree().process_frame
		var box := m.global_transform * m.mesh.get_aabb()
		var el := 0.12 if gun else 0.62
		var dir := Vector3(0, sin(el), cos(el))
		c.position = box.get_center() + dir * 5.0
		c.look_at(box.get_center())
		c.size = maxf(box.size.y * cos(el) + box.size.z * sin(el), box.size.x * 0.76) * 1.12
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := v.get_texture().get_image()
		var used := img.get_used_rect().grow(6).intersection(Rect2i(0, 0, 512, 384))
		img = img.get_region(used)
		var k := 150.0 / maxf(img.get_height(), img.get_width() * (0.55 if gun else 1.0))
		img.resize(roundi(img.get_width() * k), roundi(img.get_height() * k), Image.INTERPOLATE_LANCZOS)
		img.save_png("res://ui/items/%s.png" % w)
		m.queue_free()
	print("LOG items drawn ", Items.LIST.size())
	get_tree().quit()

extends Node
## Photographs the valley from straight above for the map screen. Needs a window:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1326x1566 res://tools/godot/draw_map.tscn
func _ready() -> void:
	# "mountain" after -- draws the other land; by day, or there is nothing to see.
	var world := "mountain" if "mountain" in OS.get_cmdline_user_args() else "valley"
	var st := Stage.make(world)
	if world == "mountain":
		st.sun.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(52.0), 0)
		st.sun.light_energy = 2.3
		st.sun.light_color = Color(1.0, 0.90, 0.74)
		st.env.ambient_light_energy = 0.7
		st.env.ambient_light_color = Color(0.50, 0.465, 0.42)
		RenderingServer.global_shader_parameter_set("night", 0.0)
	add_child(st)
	var c := Camera3D.new()
	add_child(c)
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = st.data.size.y
	c.near = 1.0
	c.far = 300.0
	c.position = Vector3(st.data.origin.x + st.data.size.x * 0.5, 120.0, st.data.origin.y + st.data.size.y * 0.5)
	c.rotation.x = -PI * 0.5
	st.life.visible = false
	st.get_node("Valley/Mist").visible = false
	st.sun.directional_shadow_max_distance = 260.0
	for w in st.find_children("*", "WorldEnvironment", true, false):
		w.environment.fog_enabled = false
	for n in st.get_node("Nature").get_children():
		n.visibility_range_end = 0.0
	RenderingServer.global_shader_parameter_set("hero_at", Vector3(0, -1000, 0))
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/map_raw%s.png" % ("" if world == "valley" else "_mountain"))
	get_tree().quit()

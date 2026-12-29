extends Node3D
var figs=[]
func _ready():
	RenderingServer.set_debug_generate_wireframes(false)
	var env:=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color(.55,.6,.66); env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color(.7,.75,.85); env.environment.ambient_light_energy=.6; add_child(env)
	var sun:=DirectionalLight3D.new(); sun.rotation=Vector3(-.8,.7,0); sun.shadow_enabled=true; add_child(sun)
	var fl:=MeshInstance3D.new(); fl.mesh=PlaneMesh.new(); fl.mesh.size=Vector2(40,40); add_child(fl)
	var specs=[["idir","rifle",0,0,Vector2.ZERO,0],["idir","rifle",1,0,Vector2.ZERO,0],["soldier","rifle",1,.8,Vector2(0,1.2),0],["idir","rifle",0,0,Vector2(0,6.2),0],["idir","rifle",1,0,Vector2.ZERO,1],["soldier","smg",1,0,Vector2(-3,0),0],["lakhdar","rifle",1,-.7,Vector2(0,4),0],["idir","rifle",0,0,Vector2.ZERO,2]]
	var i=0
	for s in specs:
		var f:=Figure.make(s[0]); add_child(f); f.position=Vector3((i%4)*1.7-2.55,0,(i/4)*2.4-1.2); f.rotation.y=deg_to_rad(OS.get_environment("YAW").to_float())
		var g=load("res://art/props/%s.glb"%s[1]).instantiate(); f.skeleton.add_child(g); f.hold.gun=g
		if s[1]=="smg": f.hold.left_grip=Vector3(0,-.06,-.15); f.hold.butt=Vector3(0,0,.27)
		f.hold.aim=s[2]; f.hold.yaw=s[3]; f.velocity=s[4]; f.crouch=1.0 if s[5]==1 else 0.0
		if s[5]==2: f.hold.load=.4
		figs.append(f); i+=1
	var c:=Camera3D.new(); add_child(c); var el:=deg_to_rad(OS.get_environment("EL").to_float()); c.fov=30; c.position=Vector3(0,.9,0)+Vector3(0,sin(el),cos(el))*10.5; c.look_at(Vector3(0,.8,0))
	for k in 45: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT")); get_tree().quit()

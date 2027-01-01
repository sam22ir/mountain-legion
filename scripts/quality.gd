extends Node
## How finely the valley is drawn. On Auto it starts at a size most phones hold at 60 pictures
## a second, and goes a step lower when this one does not keep up. Words and buttons stay sharp.

## Lines the 3D picture is drawn with, edge smoothing, shadow size, soft shadow edges, how coarse far shapes may be.
## glow: light beyond the edge of fire. fine: the small touches (edge light on people, the darkened frame).
const STEPS := [
	{"lines": 1080, "msaa": Viewport.MSAA_4X, "shadow": 3072, "soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "lod": 1.0, "grass": 1.0, "glow": true, "fine": true},
	{"lines": 800, "msaa": Viewport.MSAA_2X, "shadow": 2048, "soft": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "lod": 2.0, "grass": 0.8, "glow": true, "fine": true},
	{"lines": 680, "msaa": Viewport.MSAA_2X, "shadow": 1536, "soft": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "lod": 2.5, "grass": 0.5, "glow": false, "fine": true},
	{"lines": 520, "msaa": Viewport.MSAA_DISABLED, "shadow": 1024, "soft": RenderingServer.SHADOW_QUALITY_HARD, "lod": 4.0, "grass": 0.25, "glow": false, "fine": false},
]
## "new" draws with Vulkan, "old" with OpenGL. Read by the engine before the game starts, so a change needs a restart.
const ENGINES := ["new", "old"]
const ENGINE_FILE := "user://picture.cfg"
const MODES := ["auto", "sharp", "fast"]
## "lock": the gun finds its man. "free": it points where the thumb points.
const AIMS := ["lock", "free"]

var mode := "auto"
var show_fps := false
## The small round map in the corner.
var mini := true
## The open land goes on while he reads his map.
var map_live := false
## What he does not want to see on it.
var map_off: Array = ["heat"]
## The phone trembles with the gun.
var shiver := true
var aim := "lock"
## "above": the tilted eye. "behind": over his shoulder (a test).
const VIEWS := ["above", "behind"]
var view := "above"
## How fast the thumb turns the eye over his shoulder.
const TURNS := [0.65, 1.0, 1.5]
var turn := 1.0
## 0 for the story, 1 for a fighter, 2 for a legend.
var hard := 1
var step := 1
## Set by the game while someone is really playing: only then the speed counts.
var watching := false
## How much of its strength fog and dust keep.
var veil := 1.0
var fps := 60.0
var _last := 0
var _spent := 0.0
var _frames := 0
var _slow := 0
var _before := 0.0
var _settled := false
## What the player asked for, and how many starts in a row never got as far as the title.
var engine := "new"
var _tries := 0
## He changed the engine just now: it needs a new start.
var asked := false
## The valley, once there is one.
var stage: Stage


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("mobile"):
		# A 120 Hz screen would only make the phone hot.
		Engine.max_fps = 60
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		mode = c.get_value("game", "picture", "auto")
		show_fps = c.get_value("game", "fps", false)
		mini = c.get_value("game", "mini", true)
		shiver = c.get_value("game", "shiver", true)
		map_live = c.get_value("game", "map_live", false)
		map_off = c.get_value("game", "map_off", ["heat"])
		aim = c.get_value("game", "aim", "lock")
		view = c.get_value("game", "view", "above")
		turn = c.get_value("game", "turn", 1.0)
		hard = clampi(c.get_value("game", "hard", 1), 0, 2)
		# Steps chosen before the textures were packed (0.2) say nothing any more: hence the new name.
		step = clampi(c.get_value("game", "picture_step_4", 1), 0, STEPS.size() - 1)
		engine = c.get_value("game", "engine", "new")
		_tries = c.get_value("game", "tries", 0)
	if OS.has_feature("mobile") and engine == "new":
		# Should the new way of drawing not work on some phone, the third start uses the old one by itself.
		_tries += 1
		if _tries > 2:
			set_engine("old")
		_save()
	get_viewport().size_changed.connect(_apply)
	set_mode(mode, false)
	# Vulkan mixes see-through things with real light, where a pale veil weighs about twice as much.
	veil = 0.42 if engine_now() == "new" else 1.0
	RenderingServer.global_shader_parameter_set("veil", veil)
	_measure()


func set_mode(m: String, keep := true) -> void:
	mode = m if MODES.has(m) else "auto"
	if mode == "sharp":
		step = 0
	elif mode == "fast":
		step = 3
	elif keep:
		step = 1
	_settled = false
	_before = 0.0
	_apply()
	if keep:
		_save()


## The title is on the screen: this phone can do it.
func started() -> void:
	if _tries > 0:
		_tries = 0
		_save()


func set_engine(e: String) -> void:
	engine = e
	asked = true
	_tries = 0
	if e == "old":
		var c := ConfigFile.new()
		c.set_value("rendering", "renderer/rendering_method", "gl_compatibility")
		c.set_value("rendering", "renderer/rendering_method.mobile", "gl_compatibility")
		c.save(ENGINE_FILE)
	elif FileAccess.file_exists(ENGINE_FILE):
		DirAccess.remove_absolute(ENGINE_FILE)
	_save()


func engine_now() -> String:
	return "old" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "new"


func set_fps(on: bool) -> void:
	show_fps = on
	_measure()
	_save()


func set_mini(on: bool) -> void:
	mini = on
	_save()


func set_map_live(on: bool) -> void:
	map_live = on
	_save()


func set_map_layer(what: String, on: bool) -> void:
	map_off.erase(what)
	if not on:
		map_off.append(what)
	_save()


func set_shiver(on: bool) -> void:
	shiver = on
	_save()
	buzz(40, 0.8)


## strength: 0 to 1.
func buzz(ms: int, strength: float) -> void:
	if shiver:
		Input.vibrate_handheld(ms, strength)


func set_aim(a: String) -> void:
	aim = a
	_save()


func set_view(v: String) -> void:
	view = v
	_save()


func set_turn(k: float) -> void:
	turn = k
	_save()


func set_hard(h: int) -> void:
	hard = h
	_save()


func _measure() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), show_fps)


## What a picture costs, for tracking down slowness: script and physics, then handing it to the graphics chip.
func report() -> String:
	var v := get_viewport().get_viewport_rid()
	return "%d fps  %d%%  %d+%d ms" % [roundi(fps), roundi(scale_now() * 100.0),
		roundi((Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0),
		roundi(RenderingServer.viewport_get_measured_render_time_cpu(v) + RenderingServer.get_frame_setup_time_cpu())]


func _save() -> void:
	var c := ConfigFile.new()
	c.load("user://settings.cfg")
	c.set_value("game", "picture", mode)
	c.set_value("game", "picture_step_4", step)
	c.set_value("game", "engine", engine)
	c.set_value("game", "tries", _tries)
	c.set_value("game", "aim", aim)
	c.set_value("game", "view", view)
	c.set_value("game", "turn", turn)
	c.set_value("game", "hard", hard)
	c.set_value("game", "fps", show_fps)
	c.set_value("game", "mini", mini)
	c.set_value("game", "shiver", shiver)
	c.set_value("game", "map_live", map_live)
	c.set_value("game", "map_off", map_off)
	c.save("user://settings.cfg")


func scale_now() -> float:
	var high := float(mini(DisplayServer.window_get_size().x, DisplayServer.window_get_size().y))
	return clampf(STEPS[step].lines / maxf(high, 1.0), 0.35, 1.0)


func _apply() -> void:
	var s: Dictionary = STEPS[step]
	var v := get_viewport()
	v.scaling_3d_scale = scale_now()
	v.msaa_3d = s.msaa
	v.mesh_lod_threshold = s.lod
	RenderingServer.directional_shadow_atlas_set_size(s.shadow, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(s.soft)
	if stage:
		stage.env.glow_enabled = s.glow
		stage.thin(s.grass)
	RenderingServer.global_shader_parameter_set("fine", 1.0 if s.fine else 0.0)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	if ms > 0.0 and ms < 1000.0:
		fps = lerpf(fps, 1000.0 / ms, 0.05)
	if mode != "auto" or not watching or get_tree().paused or _settled or not OS.has_feature("mobile"):
		_spent = 0.0
		_frames = 0
		_slow = 0
		return
	if ms > 250.0:
		return
	_spent += ms
	_frames += 1
	if ms > 20.0:
		_slow += 1
	if _spent < 2500.0:
		return
	var mean := _spent / _frames
	var bad := _slow > _frames * 0.2
	_spent = 0.0
	_frames = 0
	_slow = 0
	if _before > 0.0 and mean > _before * 0.95:
		# Fewer dots did not help, so dots are not the trouble: keep the better picture.
		step -= 1
		_settled = true
		_apply()
		_save()
		return
	_before = 0.0
	if bad and step < STEPS.size() - 1:
		_before = mean
		step += 1
		_apply()
		_save()

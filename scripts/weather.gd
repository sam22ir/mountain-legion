class_name Weather
extends Node
## Rain and mist over the open land. Both hide a man: rain drowns his steps, mist takes away their eyes. It is worked out from one
## number and the hour, so nothing but that number has to be kept.

enum { CLEAR, MIST, RAIN }

## Hours one kind of weather lasts.
const PART := 5.0
const DROPS := 420

var g: Land
var seed_ := 0
## What the tests and the camera ask for; below zero the sky decides.
var forced := -1
var kind := CLEAR
## 0 to 1: how far it has come in.
var k := 0.0
var _drops: CPUParticles3D
var _sound: AudioStreamPlayer
var _told := false
var _thick := -1.0


func _ready() -> void:
	_drops = CPUParticles3D.new()
	_drops.amount = DROPS
	_drops.lifetime = 0.62
	_drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drops.emission_box_extents = Vector3(15, 0.5, 12)
	_drops.direction = Vector3(-0.16, -1, 0.05)
	_drops.spread = 1.5
	_drops.gravity = Vector3.ZERO
	_drops.initial_velocity_min = 17.0
	_drops.initial_velocity_max = 21.0
	_drops.particle_flag_align_y = true
	_drops.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.028, 0.85)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rain.gdshader")
	q.material = m
	_drops.mesh = q
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.emitting = false
	_drops.visible = false
	add_child(_drops)
	_sound = AudioStreamPlayer.new()
	var st: AudioStreamOggVorbis = load("res://audio/rain.ogg")
	st.loop = true
	_sound.stream = st
	_sound.bus = &"Master"
	_sound.volume_db = -60.0
	add_child(_sound)


func sky(hour: float) -> int:
	if forced >= 0:
		return forced
	var part := int(floor(hour / PART))
	if part < 3:
		# The first morning is a clear one.
		return CLEAR
	var r := float(hash(Vector2i(seed_, part)) % 1000) / 1000.0
	return RAIN if r < 0.17 else (MIST if r < 0.32 else CLEAR)


## Twice a second.
func tick(dt: float) -> void:
	var want := sky(g.clock)
	if want != kind and k <= 0.0:
		kind = want
	k = move_toward(k, 1.0 if kind == want and kind != CLEAR else 0.0, dt / 14.0)
	if k > 0.4 and not _told and not g.talking:
		_told = true
		g.hint("h_rain" if kind == RAIN else "h_mist")
	if k <= 0.0:
		_told = false
	_paint()


## Moves with the picture, a little ahead of it.
func _process(_delta: float) -> void:
	if g == null or g.hero == null or not is_instance_valid(g.land) or kind != RAIN or k <= 0.02:
		if _drops.visible:
			_drops.visible = false
			_drops.emitting = false
		if _sound.playing:
			_sound.stop()
		return
	var inside: bool = g.land.home.size() > 0
	var h := g.hero.global_position
	_drops.visible = not inside
	_drops.emitting = true
	_drops.global_position = Vector3(h.x + 1.5, h.y + 11.0, h.z + 2.0)
	var db := lerpf(-34.0, -13.0, k) - (7.0 if inside else 0.0)
	if not _sound.playing:
		_sound.volume_db = db
		_sound.play()
	elif absf(db - _sound.volume_db) > 0.6:
		_sound.volume_db = db


func _paint() -> void:
	var e := g.land.env
	if _thick < 0.0 and not g.land.open:
		_thick = e.fog_density
	e.fog_density = lerpf(0.95 if g.land.open else _thick, 0.92 if kind == MIST else 0.72, k)
	if k <= 0.0:
		return
	var gloom := g.land.gloom
	var grey := Color(0.56, 0.60, 0.63).lerp(Color(0.05, 0.065, 0.09), gloom)
	if kind == MIST:
		e.fog_depth_begin = lerpf(e.fog_depth_begin, 8.0, k)
		e.fog_depth_end = lerpf(e.fog_depth_end, 35.0, k)
		e.fog_light_color = e.fog_light_color.lerp(grey.lightened(0.12 * (1.0 - gloom)), k)
		g.land.sun.light_energy *= lerpf(1.0, 0.36 + 0.5 * gloom, k)
		e.ambient_light_energy *= lerpf(1.0, 1.25, k)
		e.adjustment_saturation = lerpf(e.adjustment_saturation, 0.86, k)
	else:
		e.fog_depth_begin = lerpf(e.fog_depth_begin, 14.0, k)
		e.fog_depth_end = lerpf(e.fog_depth_end, 60.0, k)
		e.fog_light_color = e.fog_light_color.lerp(grey, k)
		e.ambient_light_color = e.ambient_light_color.lerp(Color(0.44, 0.50, 0.58).lerp(e.ambient_light_color, gloom), k)
		g.land.sun.light_energy *= lerpf(1.0, 0.22 + 0.62 * gloom, k)
		e.ambient_light_energy *= lerpf(1.0, 1.4 + 0.12 * gloom, k)
		e.adjustment_saturation = lerpf(e.adjustment_saturation, 0.74, k)


# ---------------------------------------------------------------- what it does

func raining() -> float:
	return k if kind == RAIN else 0.0


## How much of a sound is left.
func hush(loud: bool) -> float:
	return lerpf(1.0, 0.82 if loud else 0.5, raining())


## How far eyes reach.
func dim() -> float:
	return lerpf(1.0, 0.80 if kind == RAIN else 0.60, k)

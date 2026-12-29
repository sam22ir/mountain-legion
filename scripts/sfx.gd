extends Node
## Sounds in the world and on the screen. Sfx.at("rifle", where, louder_by)

const SETS := {"rifle": 3, "smg": 3, "far": 2, "step": 4, "step_wood": 2, "dirt": 2, "stone": 2, "flesh": 2}
const VOICES := 20

var on := true
var _streams := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _ui: AudioStreamPlayer
var _next := 0
var _calm: AudioStreamPlayer
var _hot: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _tension := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 16.0
		p.max_distance = 110.0
		p.max_db = 3.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.8
		add_child(p)
		_pool.append(p)
	_ui = AudioStreamPlayer.new()
	_ui.max_polyphony = 4
	add_child(_ui)
	_wind = _loop("wind", -14.0)
	_calm = _loop("music_calm", -80.0)
	_hot = _loop("music_fight", -80.0)
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		set_on(c.get_value("game", "sound", true), false)


func _loop(n: String, db: float) -> AudioStreamPlayer:
	var s: AudioStreamOggVorbis = load("res://audio/%s.ogg" % n)
	s.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.play()
	return p


func set_on(v: bool, keep := true) -> void:
	on = v
	AudioServer.set_bus_mute(0, not v)
	if keep:
		var c := ConfigFile.new()
		c.load("user://settings.cfg")
		c.set_value("game", "sound", v)
		c.save("user://settings.cfg")


func _stream(n: String) -> AudioStream:
	var f := n
	if SETS.has(n):
		f = "%s_%d" % [n, randi() % int(SETS[n])]
	if not _streams.has(f):
		_streams[f] = load("res://audio/%s.wav" % f)
	return _streams[f]


func at(n: String, where: Vector3, db := 0.0) -> void:
	var p := _pool[_next]
	for i in VOICES:
		var q := _pool[(_next + i) % VOICES]
		if not q.playing:
			p = q
			_next = (_next + i) % VOICES
			break
	_next = (_next + 1) % VOICES
	p.stream = _stream(n)
	p.global_position = where
	p.volume_db = db
	p.pitch_scale = randf_range(0.94, 1.06)
	p.play()


func ui(n: String) -> void:
	_ui.stream = _stream(n)
	_ui.volume_db = -5.0
	_ui.play()


## 0 is a quiet valley, 1 a fight.
func tension(k: float) -> void:
	_tension = k


func _process(delta: float) -> void:
	var s := 1.0 - exp(-1.6 * delta)
	_calm.volume_db = lerpf(_calm.volume_db, lerpf(-17.0, -26.0, _tension), s * 0.6)
	_hot.volume_db = lerpf(_hot.volume_db, linear_to_db(maxf(_tension * 0.36, 0.0001)), s)

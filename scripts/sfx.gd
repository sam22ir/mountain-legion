extends Node
## Sounds in the world and on the screen. Sfx.at("rifle", where, louder_by)

const SETS := {"rifle": 3, "pistol": 2, "smg": 3, "far": 2, "bolt": 2, "step": 6, "step_wood": 5, "bush": 4, "dirt": 3, "stone": 3, "whiz": 3, "flesh": 2, "cloth": 2, "fall": 2, "blast": 2,
	"shout": 4, "huh": 3, "pain": 3, "death": 4, "crow": 3, "goat": 3, "bark": 3, "mg": 2, "splash": 4, "hoof": 3, "open_wood": 2, "open_drawer": 2, "open_metal": 2, "rummage": 3, "pry": 2, "rubble": 2, "dig": 2, "silent": 2, "steel": 2, "grunt": 3}
const VOICES := 24

var on := true
var _streams := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _ui: AudioStreamPlayer
var _mark: AudioStreamPlayer
var _next := 0
var _calm: AudioStreamPlayer
var _night_calm: AudioStreamPlayer
var _crickets: AudioStreamPlayer
var _dark := false
var _hot: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _songbirds: AudioStreamPlayer
var _tension := 0.0
var _voice: AudioStreamPlayer
var _heart: AudioStreamPlayer
var _fear := 0.0
var _score: AudioStreamPlayer
var _filming := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Many shots at once must not crackle on a small speaker.
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.8
	AudioServer.add_bus_effect(0, lim)
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 16.0
		p.max_distance = 110.0
		p.max_db = 3.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.8
		add_child(p)
		_pool.append(p)
	# Read from the disk now, not in the middle of a fight.
	for n: String in SETS:
		for i in int(SETS[n]):
			_streams["%s_%d" % [n, i]] = load("res://audio/%s_%d.wav" % [n, i])
	for n: String in ["wings", "eagle", "guns_far", "whistle", "bite", "pebble", "rope", "rope_snap", "owl", "hit_mark", "kill_mark"]:
		_streams[n] = load("res://audio/%s.wav" % n)
	_ui = AudioStreamPlayer.new()
	_ui.max_polyphony = 4
	add_child(_ui)
	_mark = AudioStreamPlayer.new()
	_mark.max_polyphony = 3
	add_child(_mark)
	_voice = AudioStreamPlayer.new()
	_voice.volume_db = -2.5
	add_child(_voice)
	_score = AudioStreamPlayer.new()
	_score.stream = load("res://audio/music_film.ogg")
	add_child(_score)
	_heart = _loop("heart", -80.0)
	_wind = _loop("wind", -13.0)
	_songbirds = _loop("birds", -24.0)
	_calm = _loop("music_calm", -80.0)
	_hot = _loop("music_fight", -80.0)
	_night_calm = _loop("music_night", -80.0)
	_crickets = _loop("night", -60.0)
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
		_streams[f] = load("res://audio/%s.%s" % [f, "ogg" if f.begins_with("voice/") else "wav"])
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
	p.pitch_scale = randf_range(0.94, 1.06) if not n.begins_with("voice/") else 1.0
	p.play()


func ui(n: String) -> void:
	_ui.stream = _stream(n)
	_ui.volume_db = -5.0
	_ui.play()


## The small sound of a round that went home. It has a player of its own: nothing else may cut it off.
func mark(n: String) -> void:
	_mark.stream = _stream(n)
	_mark.volume_db = -7.0 if n == "hit_mark" else -4.0
	_mark.play()


## A sound that stays in one place and never ends: a fire, a generator.
func place(n: String, parent: Node3D, where: Vector3, db: float, reach: float) -> AudioStreamPlayer3D:
	var st: AudioStreamOggVorbis = load("res://audio/%s.ogg" % n)
	st.loop = true
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.volume_db = db
	p.unit_size = reach * 0.35
	p.max_distance = reach
	parent.add_child(p)
	p.global_position = where
	p.play(randf() * 3.0)
	return p


## Speaks a story line. Returns how long it lasts, 0 when there is no recording.
func say(key: String) -> float:
	var f := "res://audio/voice/%s.ogg" % key
	if not ResourceLoader.exists(f):
		return 0.0
	_voice.stream = load(f)
	_voice.play()
	return _voice.stream.get_length()


## Somebody says one of the ready phrases, where he stands.
func voice_at(key: String, where: Vector3, db := 0.0) -> void:
	var f := "res://audio/voice/%s.ogg" % key
	if not ResourceLoader.exists(f):
		return
	at("voice/" + key, where, db)


func hush() -> void:
	_voice.stop()


## The music of a film scene, from the beginning or from a certain second; the game's own steps back for it.
func film(on_now: bool, from := 0.0) -> void:
	_filming = on_now
	if on_now:
		_score.volume_db = -30.0
		_score.play(from)


## How close the hero is to falling, 0 to 1: his own heart is all he hears.
func fear(k: float) -> void:
	_fear = k


## Crickets instead of birds, and the night has its own music.
func dark(v: bool) -> void:
	_dark = v


## 0 is a quiet valley, 1 a fight.
func tension(k: float) -> void:
	_tension = k


## How loud each endless sound should be now. The player itself is only told when the ear would notice: Godot 4.7 has a rare
## race between its two threads there (seen once in a million changes), and eight players were told sixty times a second.
var _level := {}
func _turn(p: AudioStreamPlayer, to: float, k: float) -> void:
	var v := lerpf(_level.get(p, p.volume_db), to, k)
	_level[p] = v
	if absf(v - p.volume_db) > 0.3:
		p.volume_db = v


func _process(delta: float) -> void:
	var s := 1.0 - exp(-1.6 * delta)
	var under := -9.0 if _voice.playing else 0.0
	if _score.playing:
		_score.volume_db = move_toward(_score.volume_db, (-9.0 + under * 0.55) if _filming else -60.0, delta * (22.0 if _filming else 14.0))
		if _score.volume_db <= -59.0:
			_score.stop()
	if _filming:
		under = -40.0
	# Birds fall silent when shooting starts and are slow to sing again.
	_turn(_songbirds, lerpf(-15.0, -60.0, clampf(_tension * 2.0 + float(_dark), 0.0, 1.0)), s * (1.0 if _tension > 0.2 or _dark else 0.12))
	_turn(_crickets, lerpf(-14.0, -30.0, clampf(_tension * 2.0, 0.0, 1.0)) if _dark else -70.0, s * (1.0 if _tension > 0.2 or not _dark else 0.3))
	_turn(_night_calm, lerpf(-16.0, -28.0, _tension) + under if _dark else -70.0, s * 0.6)
	_turn(_calm, lerpf(-17.0, -26.0, _tension) + under if not _dark else -70.0, s * 0.6)
	_turn(_heart, linear_to_db(maxf(_fear * 0.7, 0.0001)), s)
	_turn(_hot, linear_to_db(maxf(_tension * 0.36, 0.0001)), s)

class_name Trader
extends Comrade
## A smuggler. He takes no side and has no use for money: a thing for a thing, or a thing for what he has seen on his way.

var called := ""
var words := ""
var words_t := 0.0
var _hello := false


func say(key: String) -> void:
	words = Tr.t(key)
	words_t = 4.5
	if busy <= 0.0:
		figure.play_upper("talk", 1.0)


func think(delta: float) -> void:
	words_t = maxf(words_t - delta, 0.0)
	want = Vector3.ZERO
	aiming = false
	# He keeps his head down while there is shooting.
	low = game._heat > 0.25
	var h := game.hero
	var to := h.global_position - global_position
	var d := Vector2(to.x, to.z).length()
	if d < 14.0 and not h.seated:
		_yaw = lerp_angle(_yaw, yaw_of(to), 1.0 - exp(-3.0 * delta))
		if not _hello and d < 9.0 and game._heat < 0.1:
			_hello = true
			say("s_hello")
	elif d > 30.0:
		_hello = false


func near_miss(_by: Person) -> void:
	pass

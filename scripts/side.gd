class_name Side
extends Node3D
## What can be done in the valley besides the story: a supply truck, a prisoner, a farm that is about to burn.

const FARM := Vector3(-78.0, 0, 36.0)
const TRUCK := Vector3(60.0, 0, 9.0)
const PRISON := Vector3(74.0, 0, 58.0)

enum { FAR, OPEN, DONE, LOST }

var game: Game
## One entry for each: where, its state, its men, and what it still needs.
var all := {
	"truck": {"at": TRUCK, "state": FAR, "men": [], "worth": 2},
	"prisoner": {"at": PRISON, "state": FAR, "men": [], "worth": 2},
	"farm": {"at": FARM, "state": FAR, "men": [], "worth": 2},
}
var burnt := 0.0
var _farmer: Comrade
var _truck: MeshInstance3D
var _charge := -1.0
var _t := 0.0


func setup(g: Game, saved: Dictionary) -> void:
	game = g
	for k: String in saved:
		if saved[k] == DONE:
			all[k].state = DONE
	var at := game.data.on_ground(TRUCK)
	_truck = MeshInstance3D.new()
	_truck.mesh = load("res://world/mesh/places_truck.res")
	var turn := deg_to_rad(82.0)
	add_child(_truck)
	_truck.global_transform = Transform3D(Basis(Vector3.UP, turn), at)
	var body := StaticBody3D.new()
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 2.5, 6.9)
	cs.shape = box
	cs.position.y = 1.25
	body.add_child(cs)
	_truck.add_child(body)
	var c := game.data.cell(at)
	for x in range(-3, 4):
		for z in range(-1, 2):
			game.data.grid.set_point_solid(c + Vector2i(x, z))
	if all.truck.state == DONE:
		_burn_truck()
	if all.prisoner.state != DONE:
		_farmer = game._add(Comrade.new(), "farmer", _seat(), 0.6) as Comrade
		_farmer.figure.stay("sit")
		_farmer.hold_at = _farmer.global_position


func _seat() -> Vector3:
	var c := game.data.nearest_free(game.data.cell(PRISON + Vector3(3.2, 0, 4.4)))
	return Vector3(game.data.origin.x + c.x, 0, game.data.origin.y + c.y)


func states() -> Dictionary:
	var out := {}
	for k: String in all:
		out[k] = all[k].state
	return out


func _physics_process(delta: float) -> void:
	if game == null or game.over or game.hero == null or game.hero.gun == "":
		return
	if _charge >= 0.0:
		_charge -= delta
		game.hud.countdown = maxf(_charge, 0.0)
		if _charge < 0.0:
			game.hud.countdown = -1.0
			_blow_truck()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var h := game.hero.global_position
	for k: String in all:
		var m: Dictionary = all[k]
		var d := Vector2(m.at.x - h.x, m.at.z - h.z).length()
		if m.state == FAR and d < 46.0 and game.step != 4 and not game.talking:
			m.state = OPEN
			_send(k)
			game.hud.toast(Tr.t("m_" + k))
			Sfx.ui("spotted")
		elif m.state == OPEN:
			_check(k, m, d)


func _men(k: String) -> int:
	var n := 0
	for s in all[k].men:
		if is_instance_valid(s) and s.alive:
			n += 1
	return n


func _place(k: String, off: Vector3, beat: Array[Vector3], look: float, gun := "rifle", who := "soldier") -> Soldier:
	var c := game.data.nearest_free(game.data.cell(all[k].at + off))
	var at := Vector3(game.data.origin.x + c.x, 0, game.data.origin.y + c.y)
	var s := game._soldier(at, beat, look, gun, who, 3.0)
	# Awake even when the hero is not near.
	s.squad = "side"
	all[k].men.append(s)
	return s


func _send(k: String) -> void:
	var a: Vector3 = all[k].at
	match k:
		"truck":
			_place(k, Vector3(-6.5, 0, -2.5), [a + Vector3(-6.5, 0, -3.5), a + Vector3(6.5, 0, -3.5)] as Array[Vector3], 0.0)
			await _breath()
			_place(k, Vector3(6.0, 0, 3.4), [a + Vector3(6.5, 0, 3.6), a + Vector3(-6.5, 0, 3.6)] as Array[Vector3], PI, "smg")
			await _breath()
			_place(k, Vector3(-7.0, 0, 2.6), [], PI * 0.5, "rifle", "grenadier")
			await _breath()
			_place(k, Vector3(7.5, 0, -1.0), [], -PI * 0.5)
		"prisoner":
			_place(k, Vector3(5.8, 0, 5.6), [], PI * 0.75)
			await _breath()
			var w := _place(k, Vector3(-6.0, 0, 5.0), [a + Vector3(-6.5, 0, 5.5), a + Vector3(-6.5, 0, -6.0), a + Vector3(6.5, 0, -6.0)] as Array[Vector3], 0.0, "smg")
			await _breath()
			all[k].men.append(game._dog(w))
			await _breath()
			_place(k, Vector3(0.0, 0, 7.0), [], PI)
		"farm":
			for i in 5:
				var s := _place(k, Vector3(16.0 + i * 1.5, 0, -14.0 + (i % 2) * 1.6), [a + Vector3(5.2 - i * 1.4, 0, 4.4 if i % 2 else -4.6)] as Array[Vector3], PI, "smg" if i == 2 else "rifle", "officer" if i == 0 else "soldier")
				s.pace = 2.4
				await _breath()


func _breath() -> void:
	await get_tree().create_timer(0.06, false).timeout


func _check(k: String, m: Dictionary, d: float) -> void:
	match k:
		"truck":
			if _men(k) == 0 and m.men.size() >= 4 and _charge < 0.0:
				_finish(k)
		"prisoner":
			pass
		"farm":
			var near := 0
			for s in m.men:
				if is_instance_valid(s) and s.alive and s.mood != Soldier.Mood.FIGHT and Vector2(s.global_position.x - FARM.x, s.global_position.z - FARM.z).length() < 8.5:
					near += 1
			burnt = minf(burnt + 0.25 * near / 220.0, 1.0)
			if near and randf() < 0.10:
				game.fx.puff("blast_smoke", game.data.on_ground(FARM) + Vector3(randf_range(-2, 2), 2.6, randf_range(-2, 2)))
			if _men(k) == 0 and m.men.size() >= 5:
				_finish(k)
			elif burnt >= 1.0:
				m.state = LOST
				game.hud.toast(Tr.t("m_farm_lost"))
				for i in 2:
					game.fx.smoulder(game.data.on_ground(FARM) + Vector3(i * 2.0 - 1.0, 2.6, 0))
				game.fx.fire(game.data.on_ground(FARM) + Vector3(0, 2.7, 0))
	if m.state == OPEN and d > 85.0 and k == "farm" and _men(k) == 5:
		burnt = minf(burnt + 0.002, 0.95)


func _finish(k: String) -> void:
	all[k].state = DONE
	var got := Gear.claim("side_" + k, all[k].worth)
	game.hud.toast(Tr.t("m_done") + ("  +%d" % got if got else ""))
	Sfx.ui("take")
	var h := game.hero
	match k:
		"truck":
			h.grenades += 2
			if h.guns.has("smg"):
				h.add_rounds("smg", 64)
			else:
				h.give("smg", 96)
			h.add_rounds("rifle", 10)
		"prisoner":
			h.bandages += 1
			h.add_rounds("rifle", 10)
		"farm":
			h.bandages += 2
			h.hp = h.max_hp
	game._save()


## The word for the button when the hero stands at something he can use here.
func action(h: Vector3) -> Dictionary:
	if all.truck.state == OPEN and _charge < 0.0 and Vector2(h.x - TRUCK.x, h.z - TRUCK.z).length() < 4.8:
		return {"key": "do_charge", "do": _set_charge}
	if _farmer and is_instance_valid(_farmer) and all.prisoner.state == OPEN and h.distance_to(_farmer.global_position) < 2.3:
		return {"key": "do_free", "do": _free}
	return {}


func _set_charge() -> void:
	game.hero.busy = 1.5
	game.hero.figure.play_full("kneel_work", 1.0)
	await get_tree().create_timer(1.4, false).timeout
	if game.hero.alive:
		game.hero.figure.stop_actions()
		_charge = 7.0
		Sfx.at("tick", _truck.global_position, 0.0)


func _blow_truck() -> void:
	game.blast(_truck.global_position + Vector3(0, 0.8, 0), 7.0, game.hero)
	game.noise(_truck.global_position, 70.0, game.hero, true)
	_burn_truck()
	if all.truck.state != DONE:
		_finish("truck")


func _burn_truck() -> void:
	_truck.material_override = load("res://world/mat/charred.tres")
	game.fx.smoulder(_truck.global_position + Vector3(0, 1.6, 0))
	game.fx.fire(_truck.global_position + Vector3(0, 1.5, 0))


func _free() -> void:
	game.hero.busy = 1.2
	game.hero.figure.play_full("interact", 0.8)
	await get_tree().create_timer(0.9, false).timeout
	if not game.hero.alive:
		return
	Sfx.at("lock", _farmer.global_position, -2.0)
	_farmer.figure.stay("")
	_farmer.hold_at = game.data.on_ground(PRISON + Vector3(-26, 0, -22))
	_finish("prisoner")
	# He knows the valley: every hidden cache is on the map from now on.
	game.known = true
	game.hud.toast(Tr.t("m_prisoner_tells"))


## What is still to do here, for the line under the goal.
func line() -> String:
	for k: String in all:
		var m: Dictionary = all[k]
		if m.state != OPEN or Vector2(m.at.x - game._cam_at.x, m.at.z - game._cam_at.z).length() > 60.0:
			continue
		match k:
			"truck": return Tr.t("m_truck_do") % _men(k)
			"prisoner": return Tr.t("m_prisoner_do")
			"farm": return Tr.t("m_farm_do") % [_men(k), roundi(burnt * 100.0)]
	return ""

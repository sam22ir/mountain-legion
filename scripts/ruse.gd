class_name Ruse
extends Node
## The uniform of the army on the hero's back. From far off a soldier sees a soldier; close by he sees a face he does not know.
## An officer knows his men, a dog does not look at clothes, and whoever runs, creeps, aims or drags a body about is no longer one of theirs.

## How near a man must be before he begins to wonder.
const NEAR := {"": 3.4, "sergeant": 6.0, "officer": 13.0}
## The same while the hero does something no soldier does here.
const ODD := 16.0
## Seconds they go on looking for a stranger in their own clothes after the last of them has lost him.
const AFTER := 80.0
const CHANGE := 2.4

var g: Land
var on := false
var blown := 0.0
## What gives him away at this moment: "", "run", "low", "gun", "body" or "loot".
var odd := ""
var _deed := 0.0
var _own: Array = []
var _mine: MeshInstance3D


func back(saved: Dictionary) -> void:
	blown = float(saved.get("blown", 0.0))
	if saved.get("on", false) and g.pack.count("uniform") > 0:
		dress(true)


func keep() -> Dictionary:
	return {"on": on, "blown": blown}


## Changing takes a moment, and nobody may be looking.
func change() -> bool:
	if g.riding or g.hero.busy > 0.0:
		return false
	if g.hunted() or watched():
		g.hud.toast(Tr.t("guise_watched"))
		return false
	g.hero.busy = CHANGE
	g.hero.figure.play_upper("interact", 0.7)
	Sfx.at("cloth", g.hero.global_position, 0.0)
	var to := not on
	get_tree().create_timer(CHANGE * 0.8, false).timeout.connect(func() -> void:
		if g.hero.alive and g.pack.count("uniform") > 0 and on != to:
			dress(to)
			Sfx.at("cloth", g.hero.global_position, -2.0)
			if to:
				g.hint("h_guise"))
	return true


func watched() -> bool:
	for p in g.people:
		if p is Soldier and p.alive and p.global_position.distance_to(g.hero.global_position) < 34.0 and p._sight(g.hero) > 0.0:
			return true
	return false


## The same bones, other clothes on them.
func dress(yes: bool) -> void:
	if yes == on:
		return
	on = yes
	var m := g.hero.figure.mesh
	if _own.is_empty():
		_own = [m.mesh, m.skin]
	if yes:
		if _mine == null:
			var b: Node3D = (load("res://art/people/mourad_army.glb") as PackedScene).instantiate()
			_mine = b.find_children("*", "MeshInstance3D", true, false)[0]
			_mine.get_parent().remove_child(_mine)
			b.free()
		m.mesh = _mine.mesh
		m.skin = _mine.skin
	else:
		m.mesh = _own[0]
		m.skin = _own[1]
	Figure.dress(m)


func _exit_tree() -> void:
	if _mine:
		_mine.free()


## Something nobody in this uniform would do: for a moment they see him as he is.
func deed() -> void:
	_deed = 3.0


func spotted() -> void:
	if on:
		if blown <= 0.0:
			g.hud.toast(Tr.t("guise_blown"))
		blown = AFTER


func tick(dt: float) -> void:
	if on and g.pack.count("uniform") == 0:
		# Laid down, given away or sold.
		dress(false)
	_deed = maxf(_deed - dt, 0.0)
	odd = _why() if on else ""
	if blown > 0.0:
		if g.fought() or g.hunt.size():
			blown = AFTER
		else:
			blown -= dt
			if blown <= 0.0:
				blown = 0.0
				if on:
					g.hud.toast(Tr.t("guise_back"))


func _why() -> String:
	var h := g.hero
	if h.seated or g.scout.on:
		return ""
	if g.hauling.size():
		return "body"
	if h.aiming:
		return "gun"
	if h.low:
		return "low"
	if h.speed_flat() > 4.8:
		return "run"
	if g.search.opened():
		return "loot"
	return ""


## What is left of a soldier's look at the hero: 1 when the clothes do not help, 0 when he sees one of his own.
func look(s: Soldier, d: float) -> float:
	if not on or blown > 0.0 or _deed > 0.0 or s.mood == Soldier.Mood.FIGHT:
		return 1.0
	if s is Dog:
		# It has its nose for that (Dog._nose).
		return 0.0
	var near: float = NEAR["officer" if s.kind == "officer" else ("sergeant" if s.who == "sergeant" else "")]
	if s.wary or s.mood == Soldier.Mood.SEARCH:
		near = maxf(near * 1.5, 5.5)
	var k := 0.25
	if odd != "":
		near = maxf(near, ODD)
		k = 0.45
	if d > near:
		return 0.0
	return k * (1.0 - 0.55 * d / near)


## For the glass: "" is quiet, otherwise the text and whether it is bad.
func sign_() -> Array:
	if not on:
		return []
	if blown > 0.0:
		return [Tr.t("guise_known"), 2]
	if odd != "":
		return [Tr.t("guise_" + odd), 1]
	return [Tr.t("guise_on"), 0]


## Somebody whose clothes can be worn: he gave up, or fell to the knife. Holes in a tunic give a man away.
func spare(h: Vector3) -> Dictionary:
	if g.pack.count("uniform") > 0:
		return {}
	for b in g.bodies:
		if (b.has("tied") or b.has("clean")) and not b.has("bare") and b.at.distance_to(h) < 2.4:
			return b
	return {}


func strip(b: Dictionary) -> void:
	if b.has("bare") or g.hero.busy > 0.0:
		return
	if g.pack.space("uniform") <= 0:
		g.hud.toast(Tr.t("full"))
		return
	b["bare"] = true
	g.hero.busy = 2.2
	g.hero._yaw = Person.yaw_of(b.at - g.hero.global_position)
	g.hero.figure.play_upper("interact", 0.7)
	Sfx.at("cloth", b.at, 0.0)
	await get_tree().create_timer(1.8, false).timeout
	if g.hero.alive and not g.over:
		g.pack.add("uniform", 1)
		g.hud.toast("+ " + Items.label("uniform"))
		Sfx.ui("take")
		g.hint("h_uniform")

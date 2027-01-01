class_name Kitchen
extends Node
## Cooking over a fire of his own: at the camp and in the cave. Cooked food fills him, and each dish does one thing more for some hours.

## dish, what it takes. "any": a piece of meat or a fish, whichever he has more of.
const DISHES := [["roast", {"meat_raw": 1, "wood": 1}], ["fish_grilled", {"fish_raw": 1, "wood": 1}], ["soup", {"any": 1, "can": 1, "flask": 1, "wood": 1}]]
const RAW := ["meat_raw", "fish_raw"]
## What a dish does besides, and for how many hours.
const DOES := {"roast": ["mend", 8.0], "fish_grilled": ["full", 10.0], "soup": ["warm", 12.0]}
const ICON := {"mend": "medic", "full": "food", "warm": "cold"}
const TAKES := 3.2

var g: Land
## mend, full, warm -> the hour until which it lasts.
var meal := {}
var busy := false


func back(d: Dictionary) -> void:
	meal = d.get("meal", {})


func keep() -> Dictionary:
	return {"meal": meal}


func has(what: String) -> bool:
	return g.clock < float(meal.get(what, 0.0))


func hours(what: String) -> float:
	return maxf(float(meal.get(what, 0.0)) - g.clock, 0.0)


## The fire he stands at, or INF.
func fire() -> Vector3:
	var h := g.hero.global_position
	if g.camp.size() and minf(g._hearth().distance_to(h), g.camp.at.distance_to(h)) < 3.6:
		return g._hearth()
	if g.sites.den.size() and g.sites.hearth().distance_to(h) < 2.6:
		return g.sites.hearth()
	return Vector3.INF


## Close enough to offer it by itself: at the camp only when he has something to cook.
func at_fire() -> bool:
	var h := g.hero.global_position
	return g.camp.size() > 0 and g._hearth().distance_to(h) < 2.2 and raw() or g.sites.den.size() > 0 and g.sites.hearth().distance_to(h) < 1.9


func raw() -> bool:
	return RAW.any(func(w: String) -> bool: return have(w) > 0)


func _chest() -> Bag:
	if g.sites.den.size() and g.sites.hearth().distance_to(g.hero.global_position) < 6.0:
		return g.sites.den.chest
	return g.camp.chest if g.camp.size() and g.camp.at.distance_to(g.hero.global_position) < 12.0 else null


func have(what: String) -> int:
	if what == "any":
		return have("meat_raw") + have("fish_raw")
	var c := _chest()
	return g.pack.count(what) + (c.count(what) if c else 0)


func enough(cost: Dictionary) -> bool:
	return cost.keys().all(func(w: String) -> bool: return have(w) >= int(cost[w]))


func _take(what: String, n: int) -> void:
	if what == "any":
		what = "meat_raw" if have("meat_raw") >= have("fish_raw") else "fish_raw"
	n -= g.pack.take(what, n)
	var c := _chest()
	if n > 0 and c:
		c.take(what, n)


func cook(i: int) -> void:
	var d: Array = DISHES[i]
	if busy or fire() == Vector3.INF or not enough(d[1]) or g.hero.busy > 0.0:
		return
	var at := fire()
	var h := g.hero
	busy = true
	for w: String in d[1]:
		_take(w, d[1][w])
	g._even(true)
	h.low = true
	h._yaw = Person.yaw_of(at - h.global_position)
	h.busy = TAKES + 0.1
	h.figure.play_full("kneel_work", 0.7)
	Sfx.at("sizzle", at + Vector3.UP * 0.4, 0.0)
	g.fx.puff("step", at + Vector3.UP * 0.5)
	await g._wait(TAKES)
	busy = false
	if not h.alive or g.over:
		return
	h.figure.stop_actions()
	h.low = false
	for q: Array in [[d[0], 1]] + ([["flask_empty", 1]] if d[1].has("flask") else []):
		var left := g.pack.add(q[0], q[1])
		if left and _chest():
			left = _chest().add(q[0], left)
		if left:
			g.leave_pile(g.data.on_ground(h.global_position + h.forward() * 0.8), Bag.make(2, [[q[0], left]]))
	g._even(true)
	g.hud.toast("+ " + Items.label(d[0]))
	Sfx.ui("take")
	g.stats["cooked"] = int(g.stats.get("cooked", 0)) + 1


## He has eaten it.
func eaten(what: String) -> void:
	if not DOES.has(what):
		return
	var d: Array = DOES[what]
	meal[d[0]] = g.clock + float(d[1])
	g.hud.toast(Tr.t("meal_" + str(d[0])))
	if what == "soup":
		# There is enough in the pot for everyone.
		for c in g.team():
			if c.bleed < 0.0 and c.global_position.distance_to(g.hero.global_position) < 14.0:
				c.hp = minf(c.hp + 50.0, c.max_hp)
				(c as Stranger).trust += 1
				(c as Stranger).say("r_eat")

class_name Items
extends Object
## Everything that can be carried in the open land: what it is, how many fit in one place of the pack, and where it is found.

## model, how big it lies there, how many to a place, and what it does.
const LIST := {
	"bread": {"model": "it_bread", "size": 1.25, "stack": 3, "food": 34, "water": -2},
	"can": {"model": "it_can", "size": 1.3, "stack": 3, "food": 48, "water": 4},
	"dates": {"model": "it_dates", "size": 1.15, "stack": 3, "food": 24, "water": 3},
	"flask": {"model": "it_flask", "size": 1.25, "stack": 1, "water": 65},
	"flask_empty": {"model": "it_flask_empty", "size": 1.25, "stack": 1},
	"rags": {"model": "it_rags", "size": 1.35, "stack": 6},
	"medkit": {"model": "medical_box", "size": 0.75, "stack": 1, "heal": 70},
	"rounds": {"model": "it_rounds", "size": 1.7, "stack": 40},
	"rounds_smg": {"model": "it_rounds_smg", "size": 1.6, "stack": 96},
	"grenade": {"model": "grenade", "size": 1.0, "stack": 4},
	"fuel": {"model": "jerrycan", "size": 0.9, "stack": 1, "litres": 12},
	"wood": {"model": "it_wood", "size": 0.95, "stack": 8},
	"scrap": {"model": "it_scrap", "size": 0.95, "stack": 8},
	"charge": {"model": "it_charge", "size": 1.3, "stack": 2},
	"army_map": {"model": "rags", "size": 1.0, "stack": 1},
	"tent": {"model": "it_tent", "size": 0.95, "stack": 1},
	"coat": {"model": "it_coat", "size": 1.1, "stack": 1},
	"big_bag": {"model": "it_big_bag", "size": 0.95, "stack": 1},
	"rifle": {"model": "rifle", "size": 1.0, "stack": 1},
	"pistol": {"model": "pistol", "size": 1.35, "stack": 1},
	"smg": {"model": "smg", "size": 1.0, "stack": 1},
	"lmg": {"model": "lmg", "size": 1.0, "stack": 1},
}
const GUNS := ["rifle", "pistol", "smg", "lmg"]
## What one of it is worth in a swap: a loaf is three.
const WORTH := {"bread": 3.0, "can": 5.0, "dates": 3.0, "flask": 4.0, "flask_empty": 1.0, "rags": 2.0, "medkit": 14.0, "rounds": 0.5, "rounds_smg": 0.2, "grenade": 6.0, "fuel": 9.0, "wood": 1.0, "scrap": 2.0, "charge": 16.0, "army_map": 6.0, "tent": 8.0, "coat": 8.0,
	"big_bag": 14.0, "rifle": 12.0, "pistol": 6.0, "smg": 22.0, "lmg": 45.0}
## What goes into the hidden pocket, and how much of it.
const SMALL := {"bread": 1, "dates": 1, "rags": 2, "medkit": 1, "grenade": 1, "rounds": 10, "rounds_smg": 32}
## Which rounds go in which gun.
const FEEDS := {"rifle": "rounds", "pistol": "rounds_smg", "smg": "rounds_smg", "lmg": "rounds"}

## what a kind of room holds: [thing, how likely, fewest, most]; "" is an empty table.
const ROOMS := {
	"home": [["", 4.0, 0, 0], ["rifle", 0.3, 1, 1], ["pistol", 0.7, 1, 1], ["rounds_smg", 0.8, 6, 12], ["bread", 4.0, 1, 2], ["dates", 3.0, 1, 1], ["flask_empty", 1.6, 1, 1], ["flask", 1.8, 1, 1], ["rags", 4.0, 1, 2], ["coat", 0.9, 1, 1], ["can", 2.0, 1, 1], ["rounds", 1.2, 3, 7], ["big_bag", 0.5, 1, 1], ["wood", 1.6, 1, 3], ["scrap", 0.6, 1, 1]],
	"food": [["", 2.0, 0, 0], ["bread", 5.0, 1, 3], ["can", 5.0, 1, 2], ["dates", 4.0, 1, 2], ["flask", 3.0, 1, 1]],
	"town": [["", 3.0, 0, 0], ["can", 3.0, 1, 2], ["rags", 3.0, 1, 3], ["rounds", 2.2, 5, 10], ["coat", 1.6, 1, 1], ["big_bag", 1.0, 1, 1], ["flask", 2.0, 1, 1], ["medkit", 1.0, 1, 1], ["rounds_smg", 0.8, 16, 32], ["pistol", 0.6, 1, 1], ["smg", 0.15, 1, 1], ["rifle", 0.35, 1, 1], ["scrap", 1.8, 1, 2]],
	"medical": [["", 1.5, 0, 0], ["rags", 5.0, 2, 4], ["medkit", 5.0, 1, 1], ["flask", 1.0, 1, 1]],
	"army": [["", 2.0, 0, 0], ["rounds", 6.0, 10, 20], ["rounds_smg", 4.0, 24, 48], ["grenade", 2.6, 1, 2], ["rifle", 1.5, 1, 1], ["smg", 1.0, 1, 1], ["medkit", 1.4, 1, 1], ["can", 2.0, 1, 2], ["fuel", 1.0, 1, 1], ["scrap", 1.6, 1, 2], ["charge", 0.7, 1, 1]],
	"garage": [["", 2.0, 0, 0], ["fuel", 6.0, 1, 1], ["scrap", 7.0, 1, 3], ["wood", 3.0, 2, 4], ["rags", 1.5, 1, 2], ["can", 1.0, 1, 1], ["rounds", 1.0, 5, 10], ["big_bag", 0.4, 1, 1]],
}


## [what, how many], or an empty place.
static func roll(room: String, r: RandomNumberGenerator) -> Array:
	var all := 0.0
	for q: Array in ROOMS[room]:
		all += q[1]
	var at := r.randf() * all
	for q: Array in ROOMS[room]:
		at -= q[1]
		if at <= 0.0:
			return [] if q[0] == "" else [q[0], r.randi_range(q[2], q[3])]
	return []


static func of(what: String, key: String, other: Variant = 0) -> Variant:
	return LIST[what].get(key, other)


## "Bread", or "Rifle rounds ×12".
static func label(what: String, n := 1) -> String:
	return Tr.t("i_" + what) + (" ×%d" % n if n > 1 else "")


static func model(what: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if GUNS.has(what):
		var s: Node = (load("res://art/props/%s.glb" % what) as PackedScene).instantiate()
		mi.mesh = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		s.free()
	elif what == "grenade":
		var s: Node = (load("res://art/props/%s.glb" % what) as PackedScene).instantiate()
		mi.mesh = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		s.free()
	else:
		mi.mesh = LandStage.mesh_of(LIST[what].model)
	mi.scale = Vector3.ONE * float(LIST[what].size)
	return mi

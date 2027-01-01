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
	"coat_thick": {"model": "it_coat_thick", "size": 1.0, "stack": 1},
	"boots": {"model": "it_boots", "size": 1.1, "stack": 1},
	"knife": {"model": "it_knife", "size": 1.4, "stack": 1},
	"keys": {"model": "it_keys", "size": 1.8, "stack": 5},
	"crowbar": {"model": "it_crowbar", "size": 1.0, "stack": 1},
	"gun_parts": {"model": "it_gun_parts", "size": 1.0, "stack": 4},
	"cigarettes": {"model": "it_cigarettes", "size": 1.6, "stack": 20},
	"gold": {"model": "it_gold", "size": 1.5, "stack": 10},
	"letter": {"model": "it_letter", "size": 1.1, "stack": 3},
	"rifle": {"model": "rifle", "size": 1.0, "stack": 1},
	"pistol": {"model": "pistol", "size": 1.35, "stack": 1},
	"smg": {"model": "smg", "size": 1.0, "stack": 1},
	"lmg": {"model": "lmg", "size": 1.0, "stack": 1},
	"scoped": {"model": "scoped", "size": 1.0, "stack": 1},
	"silent": {"model": "silent", "size": 1.25, "stack": 1},
	"uniform": {"model": "it_uniform", "size": 1.0, "stack": 1},
	"binoculars": {"model": "it_binoculars", "size": 1.5, "stack": 1},
	"tripwire": {"model": "it_tripwire", "size": 1.1, "stack": 2},
	"road_mine": {"model": "it_road_mine", "size": 1.0, "stack": 1},
	"meat_raw": {"model": "it_meat_raw", "size": 1.2, "stack": 4},
	"bait": {"model": "it_bait", "size": 1.1, "stack": 4},
	"fish_raw": {"model": "it_fish_raw", "size": 1.1, "stack": 6},
	"roast": {"model": "it_roast", "size": 1.1, "stack": 3, "food": 62, "water": -4},
	"fish_grilled": {"model": "it_fish_grilled", "size": 1.1, "stack": 3, "food": 44, "water": -2},
	"soup": {"model": "it_soup", "size": 1.1, "stack": 1, "food": 85, "water": 45},
}
## What he puts on as soon as he finds it, if he has none yet.
const WEAR := ["coat", "coat_thick", "boots", "knife"]
const GUNS := ["rifle", "pistol", "smg", "lmg", "scoped", "silent"]
## What one of it is worth in a swap: a loaf is three.
const WORTH := {"bread": 3.0, "can": 5.0, "dates": 3.0, "flask": 4.0, "flask_empty": 1.0, "rags": 2.0, "medkit": 14.0, "rounds": 0.5, "rounds_smg": 0.2, "grenade": 6.0, "fuel": 9.0, "wood": 1.0, "scrap": 2.0, "charge": 16.0, "army_map": 6.0, "tent": 8.0, "coat": 8.0,
	"big_bag": 14.0, "rifle": 12.0, "pistol": 6.0, "smg": 22.0, "lmg": 45.0, "coat_thick": 18.0, "boots": 12.0, "knife": 10.0, "keys": 8.0, "crowbar": 9.0, "gun_parts": 18.0, "cigarettes": 1.5, "gold": 14.0, "letter": 6.0,
	"uniform": 14.0, "binoculars": 15.0, "tripwire": 9.0, "road_mine": 20.0, "scoped": 55.0, "silent": 40.0,
	"bait": 4.0, "meat_raw": 3.0, "fish_raw": 2.0, "roast": 7.0, "fish_grilled": 5.0, "soup": 12.0}
## What goes into the hidden pocket, and how much of it.
const SMALL := {"bread": 1, "dates": 1, "rags": 2, "medkit": 1, "grenade": 1, "rounds": 10, "rounds_smg": 32, "gold": 10, "keys": 5, "cigarettes": 10, "gun_parts": 1, "letter": 1}
## Which rounds go in which gun.
const FEEDS := {"rifle": "rounds", "pistol": "rounds_smg", "smg": "rounds_smg", "lmg": "rounds", "scoped": "rounds", "silent": "rounds_smg"}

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

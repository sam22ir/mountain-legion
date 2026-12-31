class_name Loot
extends Object
## What lies in which piece of furniture. Three levels: common, good, rare; the more dangerous the place, the better the odds.
## Food is only where people keep food.

enum { COMMON, GOOD, RARE }

## Hours until somebody has put something into an emptied thing again, and what part of it comes back.
const REFILL := 72.0
const AGAIN := 0.6
## How dangerous a place is: the row of ODDS.
const TIER := {"": 0, "farm": 0, "ruin": 0, "village": 1, "post": 2, "town": 2, "base": 3, "fort": 3, "quarry": 2, "mill": 0, "cave": 1, "light": 1, "fall": 2, "hut": 0}
## [good, rare], out of one.
const ODDS := [[0.13, 0.012], [0.19, 0.025], [0.28, 0.055], [0.36, 0.11]]

## kind -> how likely nothing, one, two, three things; then what: [thing, weight, fewest, most, level].
const TABLES := {
	"kitchen": [[0.26, 0.44, 0.24, 0.06], [["bread", 3.0, 1, 1, 0], ["can", 2.6, 1, 1, 0], ["dates", 1.8, 1, 1, 0], ["flask_empty", 1.2, 1, 1, 0], ["rags", 1.6, 1, 1, 0], ["wood", 0.8, 1, 2, 0], ["flask", 2.0, 1, 1, 1], ["can", 1.6, 2, 2, 1], ["fuel", 0.5, 1, 1, 1], ["medkit", 1.0, 1, 1, 2], ["pistol", 1.0, 1, 1, 2], ["knife", 0.9, 1, 1, 1]]],
	"bedroom": [[0.30, 0.44, 0.21, 0.05], [["rags", 3.0, 1, 2, 0], ["rounds", 1.6, 2, 5, 0], ["scrap", 1.0, 1, 1, 0], ["rounds_smg", 1.0, 4, 10, 0], ["coat", 2.4, 1, 1, 1], ["rounds", 1.8, 6, 12, 1], ["pistol", 1.2, 1, 1, 1], ["medkit", 0.7, 1, 1, 1], ["big_bag", 1.0, 1, 1, 1], ["rifle", 1.2, 1, 1, 2], ["smg", 0.6, 1, 1, 2], ["grenade", 0.8, 1, 2, 2], ["cigarettes", 1.2, 1, 3, 0], ["letter", 0.7, 1, 1, 1], ["boots", 0.8, 1, 1, 1], ["gold", 0.9, 1, 1, 2], ["coat_thick", 0.6, 1, 1, 2]]],
	"hall": [[0.32, 0.42, 0.21, 0.05], [["rags", 2.0, 1, 2, 0], ["flask_empty", 1.4, 1, 1, 0], ["scrap", 1.8, 1, 2, 0], ["dates", 0.9, 1, 1, 0], ["rounds", 1.2, 3, 6, 0], ["flask", 1.4, 1, 1, 1], ["coat", 1.6, 1, 1, 1], ["rounds", 1.4, 8, 14, 1], ["fuel", 0.8, 1, 1, 1], ["pistol", 1.0, 1, 1, 1], ["rifle", 1.2, 1, 1, 2], ["medkit", 1.0, 1, 1, 2], ["charge", 0.5, 1, 1, 2], ["cigarettes", 1.0, 1, 3, 0], ["boots", 0.9, 1, 1, 1], ["knife", 0.6, 1, 1, 1], ["crowbar", 0.5, 1, 1, 1]]],
	"suitcase": [[0.22, 0.48, 0.25, 0.05], [["rags", 2.6, 1, 3, 0], ["dates", 0.8, 1, 1, 0], ["flask_empty", 1.0, 1, 1, 0], ["rounds", 1.2, 3, 7, 0], ["coat", 2.4, 1, 1, 1], ["big_bag", 1.4, 1, 1, 1], ["medkit", 1.2, 1, 1, 1], ["pistol", 1.4, 1, 1, 1], ["smg", 1.0, 1, 1, 2], ["charge", 1.0, 1, 1, 2], ["cigarettes", 1.2, 2, 5, 0], ["letter", 1.0, 1, 1, 1], ["boots", 0.8, 1, 1, 1], ["gold", 1.4, 1, 2, 2], ["coat_thick", 0.8, 1, 1, 2], ["binoculars", 0.6, 1, 1, 1], ["silent", 0.5, 1, 1, 2]]],
	"shop": [[0.16, 0.38, 0.34, 0.12], [["can", 3.0, 1, 1, 0], ["bread", 2.0, 1, 1, 0], ["dates", 2.0, 1, 1, 0], ["flask_empty", 1.2, 1, 1, 0], ["rags", 1.6, 1, 2, 0], ["scrap", 1.2, 1, 1, 0], ["can", 2.0, 2, 3, 1], ["flask", 2.0, 1, 1, 1], ["fuel", 1.2, 1, 1, 1], ["coat", 1.2, 1, 1, 1], ["big_bag", 1.0, 1, 1, 2], ["medkit", 1.4, 1, 1, 2], ["cigarettes", 2.0, 2, 5, 0], ["crowbar", 0.8, 1, 1, 1], ["boots", 0.7, 1, 1, 1], ["gold", 0.7, 1, 1, 2]]],
	"basket": [[0.40, 0.52, 0.08, 0.0], [["bread", 2.0, 1, 1, 0], ["dates", 2.4, 1, 1, 0], ["rags", 1.2, 1, 1, 0], ["bread", 1.0, 2, 2, 1], ["medkit", 1.0, 1, 1, 2]]],
	"desk": [[0.34, 0.44, 0.18, 0.04], [["rags", 1.4, 1, 1, 0], ["scrap", 1.6, 1, 1, 0], ["rounds", 1.8, 3, 7, 0], ["flask_empty", 0.8, 1, 1, 0], ["rounds_smg", 1.8, 12, 24, 1], ["flask", 1.0, 1, 1, 1], ["pistol", 1.8, 1, 1, 1], ["medkit", 1.0, 1, 1, 2], ["cigarettes", 1.4, 1, 4, 0], ["letter", 1.2, 1, 1, 1], ["gold", 0.8, 1, 1, 2]]],
	"army_desk": [[0.24, 0.46, 0.24, 0.06], [["rounds", 2.4, 5, 10, 0], ["rounds_smg", 1.6, 12, 20, 0], ["rags", 1.0, 1, 1, 0], ["scrap", 0.8, 1, 1, 0], ["pistol", 1.8, 1, 1, 1], ["flask", 1.0, 1, 1, 1], ["rounds_smg", 1.6, 24, 40, 1], ["army_map", 3.0, 1, 1, 2], ["smg", 1.0, 1, 1, 2], ["cigarettes", 1.4, 2, 5, 0], ["keys", 1.6, 1, 1, 1], ["letter", 0.6, 1, 1, 1], ["binoculars", 1.6, 1, 1, 1], ["silent", 0.9, 1, 1, 2]]],
	"locker": [[0.12, 0.40, 0.36, 0.12], [["rounds", 2.6, 5, 10, 0], ["rounds_smg", 2.0, 16, 32, 0], ["rags", 1.8, 1, 2, 0], ["can", 0.9, 1, 1, 0], ["flask_empty", 0.8, 1, 1, 0], ["grenade", 2.0, 1, 1, 1], ["coat", 1.6, 1, 1, 1], ["rifle", 2.0, 1, 1, 1], ["medkit", 1.4, 1, 1, 1], ["flask", 1.0, 1, 1, 1], ["smg", 2.4, 1, 1, 2], ["charge", 1.4, 1, 1, 2], ["big_bag", 1.4, 1, 1, 2], ["cigarettes", 1.6, 2, 6, 0], ["boots", 1.6, 1, 1, 1], ["knife", 1.0, 1, 1, 1], ["keys", 0.6, 1, 1, 1], ["coat_thick", 1.6, 1, 1, 2], ["gun_parts", 1.4, 1, 1, 2], ["uniform", 1.8, 1, 1, 2], ["binoculars", 0.9, 1, 1, 1], ["scoped", 0.5, 1, 1, 2]]],
	"footlocker": [[0.18, 0.46, 0.29, 0.07], [["rags", 2.0, 1, 2, 0], ["rounds", 2.4, 5, 9, 0], ["can", 1.2, 1, 1, 0], ["rounds_smg", 1.4, 12, 24, 0], ["grenade", 1.6, 1, 1, 1], ["flask", 1.4, 1, 1, 1], ["coat", 1.0, 1, 1, 1], ["medkit", 1.0, 1, 1, 1], ["smg", 1.6, 1, 1, 2], ["charge", 1.0, 1, 1, 2], ["cigarettes", 1.6, 2, 5, 0], ["boots", 1.2, 1, 1, 1], ["knife", 1.0, 1, 1, 1], ["letter", 0.5, 1, 1, 1], ["coat_thick", 1.0, 1, 1, 2], ["gun_parts", 0.8, 1, 1, 2], ["uniform", 1.4, 1, 1, 2], ["tripwire", 1.0, 1, 1, 1]]],
	"ammo": [[0.12, 0.42, 0.36, 0.10], [["rounds", 3.0, 10, 18, 0], ["rounds_smg", 3.0, 24, 40, 0], ["rounds", 1.6, 20, 30, 1], ["rounds_smg", 1.6, 48, 72, 1], ["grenade", 3.0, 1, 2, 1], ["grenade", 1.4, 3, 4, 2], ["charge", 2.0, 1, 1, 2], ["smg", 1.4, 1, 1, 2], ["tripwire", 1.4, 1, 2, 1], ["road_mine", 1.6, 1, 1, 2]]],
	"crate": [[0.24, 0.48, 0.24, 0.04], [["wood", 2.6, 1, 3, 0], ["scrap", 2.4, 1, 2, 0], ["can", 1.0, 1, 1, 0], ["rags", 1.4, 1, 2, 0], ["fuel", 2.0, 1, 1, 1], ["scrap", 1.8, 3, 4, 1], ["can", 1.2, 2, 2, 1], ["charge", 1.4, 1, 1, 2], ["medkit", 1.0, 1, 1, 2], ["big_bag", 0.8, 1, 1, 2], ["crowbar", 1.2, 1, 1, 1], ["gun_parts", 0.6, 1, 1, 2]]],
	"tools": [[0.08, 0.48, 0.36, 0.08], [["crowbar", 2.0, 1, 1, 0], ["scrap", 4.0, 1, 2, 0], ["rags", 1.4, 1, 1, 0], ["scrap", 2.6, 3, 4, 1], ["fuel", 1.6, 1, 1, 1], ["charge", 2.0, 1, 1, 2], ["crowbar", 2.4, 1, 1, 1], ["gun_parts", 2.0, 1, 1, 2]]],
	"barrel": [[0.52, 0.48, 0.0, 0.0], [["scrap", 1.6, 1, 1, 0], ["wood", 1.8, 1, 2, 0], ["rags", 0.8, 1, 1, 0], ["fuel", 4.0, 1, 1, 1], ["charge", 1.0, 1, 1, 2]]],
	"medical": [[0.10, 0.40, 0.38, 0.12], [["rags", 4.0, 1, 3, 0], ["flask_empty", 0.6, 1, 1, 0], ["medkit", 4.0, 1, 1, 1], ["flask", 1.0, 1, 1, 1], ["medkit", 1.0, 1, 1, 2]]],
	"strongbox": [[0.0, 0.14, 0.46, 0.40], [["rounds_smg", 1.0, 48, 80, 0], ["rounds", 1.0, 20, 36, 0], ["cigarettes", 1.0, 6, 10, 0], ["gold", 3.0, 1, 2, 1], ["grenade", 1.6, 2, 3, 1], ["medkit", 1.4, 1, 1, 1], ["pistol", 0.6, 1, 1, 1], ["letter", 1.0, 1, 1, 1], ["gold", 3.0, 2, 4, 2], ["gun_parts", 3.0, 1, 2, 2], ["smg", 1.8, 1, 1, 2], ["charge", 1.6, 1, 2, 2], ["coat_thick", 1.2, 1, 1, 2], ["army_map", 0.8, 1, 1, 2], ["scoped", 1.2, 1, 1, 2], ["silent", 1.4, 1, 1, 2]]],
	"well": [[0.60, 0.40, 0.0, 0.0], [["flask_empty", 2.0, 1, 1, 0], ["scrap", 1.0, 1, 1, 0], ["flask", 2.4, 1, 1, 1], ["letter", 1.0, 1, 1, 1], ["gold", 1.0, 1, 1, 2], ["pistol", 0.6, 1, 1, 2]]],
	"boat": [[0.26, 0.48, 0.22, 0.04], [["can", 1.4, 1, 1, 0], ["rags", 1.6, 1, 2, 0], ["flask_empty", 1.2, 1, 1, 0], ["wood", 1.0, 1, 2, 0], ["cigarettes", 1.6, 1, 4, 0], ["fuel", 1.8, 1, 1, 1], ["boots", 1.2, 1, 1, 1], ["knife", 1.2, 1, 1, 1], ["letter", 0.8, 1, 1, 1], ["gold", 1.0, 1, 2, 2], ["charge", 1.0, 1, 1, 2], ["smg", 0.6, 1, 1, 2], ["binoculars", 1.0, 1, 1, 1]]],
	"haystack": [[0.66, 0.34, 0.0, 0.0], [["bread", 0.8, 1, 1, 0], ["rags", 1.4, 1, 1, 0], ["rounds", 1.8, 4, 9, 0], ["rifle", 1.2, 1, 1, 1], ["pistol", 1.4, 1, 1, 1], ["letter", 1.0, 1, 1, 1], ["grenade", 1.0, 1, 2, 2], ["gold", 1.0, 1, 1, 2], ["scoped", 0.6, 1, 1, 2]]],
	"ruin": [[0.30, 0.50, 0.18, 0.02], [["wood", 2.2, 1, 3, 0], ["scrap", 2.4, 1, 2, 0], ["rags", 1.4, 1, 1, 0], ["can", 0.6, 1, 1, 0], ["crowbar", 1.4, 1, 1, 1], ["letter", 1.6, 1, 1, 1], ["coat", 1.0, 1, 1, 1], ["rounds", 1.2, 8, 14, 1], ["gold", 1.6, 1, 2, 2], ["gun_parts", 0.8, 1, 1, 2], ["rifle", 0.8, 1, 1, 2]]],
	"cart": [[0.56, 0.38, 0.06, 0.0], [["wood", 1.8, 1, 2, 0], ["dates", 1.0, 1, 1, 0], ["bread", 0.8, 1, 1, 0], ["rags", 1.4, 1, 1, 0], ["crowbar", 1.2, 1, 1, 1], ["flask", 1.2, 1, 1, 1], ["boots", 0.8, 1, 1, 1], ["charge", 1.0, 1, 1, 2], ["big_bag", 0.8, 1, 1, 2]]],
	"stall": [[0.46, 0.44, 0.10, 0.0], [["dates", 2.0, 1, 1, 0], ["bread", 1.4, 1, 1, 0], ["cigarettes", 2.0, 1, 3, 0], ["rags", 1.2, 1, 1, 0], ["can", 1.6, 2, 2, 1], ["knife", 1.2, 1, 1, 1], ["flask", 1.0, 1, 1, 1], ["gold", 1.0, 1, 1, 2], ["medkit", 1.0, 1, 1, 2]]],
	"wreck": [[0.12, 0.46, 0.34, 0.08], [["crowbar", 1.0, 1, 1, 0], ["scrap", 4.0, 1, 3, 0], ["rags", 1.0, 1, 1, 0], ["rounds", 1.2, 5, 10, 0], ["cigarettes", 0.8, 1, 2, 0], ["scrap", 2.0, 3, 5, 1], ["crowbar", 2.0, 1, 1, 1], ["fuel", 1.4, 1, 1, 1], ["boots", 0.6, 1, 1, 1], ["gun_parts", 1.6, 1, 1, 2], ["charge", 1.0, 1, 1, 2]]],
	"blast": [[0.0, 0.10, 0.50, 0.40], [["scrap", 2.0, 1, 3, 0], ["charge", 2.6, 1, 1, 0], ["rags", 0.8, 1, 1, 0], ["charge", 9.0, 1, 2, 1], ["scrap", 1.4, 3, 4, 1], ["crowbar", 1.0, 1, 1, 1], ["charge", 4.0, 2, 3, 2], ["road_mine", 1.6, 1, 1, 2]]],
	"granary": [[0.40, 0.50, 0.10, 0.0], [["bread", 2.6, 1, 2, 0], ["dates", 1.4, 1, 1, 0], ["rags", 0.8, 1, 1, 0], ["rifle", 1.0, 1, 1, 1], ["letter", 1.0, 1, 1, 1], ["bread", 1.6, 2, 3, 1], ["gold", 1.0, 1, 1, 2]]],
	"hollow": [[0.0, 0.10, 0.50, 0.40], [["gold", 2.0, 1, 1, 0], ["cigarettes", 1.6, 4, 8, 0], ["rounds", 1.4, 15, 25, 0], ["gold", 2.6, 2, 3, 1], ["medkit", 1.4, 1, 1, 1], ["binoculars", 1.0, 1, 1, 1], ["grenade", 1.2, 2, 2, 1], ["scoped", 2.0, 1, 1, 2], ["silent", 2.0, 1, 1, 2], ["gun_parts", 2.0, 2, 3, 2], ["coat_thick", 1.0, 1, 1, 2]]],
	"medbox": [[0.10, 0.62, 0.28, 0.0], [["rags", 3.0, 2, 3, 0], ["medkit", 3.0, 1, 1, 1], ["medkit", 1.0, 1, 1, 2]]],
}
## What a kind of furniture holds, for the map: water and wood it finds by itself.
const FINDS := {"kitchen": "food", "shop": "food", "basket": "food", "bedroom": "home", "hall": "home", "suitcase": "home", "medical": "medical", "medbox": "medical", "locker": "army", "ammo": "army", "footlocker": "army", "army_desk": "army", "tools": "garage", "barrel": "garage", "crate": "garage", "strongbox": "army", "blast": "army"}


static func level_of(what: String) -> int:
	return {"medkit": GOOD, "coat": GOOD, "flask": GOOD, "pistol": GOOD, "rifle": GOOD, "fuel": GOOD, "grenade": GOOD, "keys": GOOD, "crowbar": GOOD, "boots": GOOD, "knife": GOOD, "letter": GOOD, "gold": RARE, "gun_parts": RARE, "coat_thick": RARE, "big_bag": RARE, "smg": RARE, "lmg": RARE, "charge": RARE, "army_map": RARE, "binoculars": GOOD, "tripwire": GOOD, "uniform": RARE, "road_mine": RARE, "scoped": RARE, "silent": RARE}.get(what, COMMON)


## One thing of this kind of place: [what, how many].
static func one(kind: String, tier: int, r: RandomNumberGenerator) -> Array:
	var odds: Array = ODDS[clampi(tier, 0, ODDS.size() - 1)]
	var k := r.randf()
	var level := RARE if k < odds[1] else (GOOD if k < odds[1] + odds[0] else COMMON)
	var all := 0.0
	for q: Array in TABLES[kind][1]:
		all += q[1] if q[4] == level else 0.0
	var at := r.randf() * all
	for q: Array in TABLES[kind][1]:
		if q[4] != level:
			continue
		at -= q[1]
		if at <= 0.0:
			return [q[0], r.randi_range(q[2], q[3])]
	return []


## Everything in one piece of furniture. again: it has been emptied before.
static func roll(kind: String, tier: int, r: RandomNumberGenerator, again := false) -> Array:
	var k := r.randf()
	var n := 0
	for p: float in TABLES[kind][0]:
		k -= p
		if k <= 0.0:
			break
		n += 1
	var out := []
	for i in mini(n, 3):
		var q := one(kind, tier, r)
		if q.is_empty() or again and r.randf() > AGAIN:
			continue
		var same := out.filter(func(o: Array) -> bool: return o[0] == q[0])
		if same.is_empty():
			out.append(q)
		elif int(Items.of(q[0], "stack", 1)) >= same[0][1] + q[1]:
			same[0][1] += q[1]
	return out

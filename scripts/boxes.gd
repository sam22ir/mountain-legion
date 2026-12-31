class_name Boxes
extends Object
## The furniture that opens, and what can be looked through under the open sky. Numbers only: tools/godot/bake_land.gd reads this without the game around it.

## Furniture -> its picture, its sound, how far that is heard, how far its front is from its middle, and what moves:
## [part of the model, hinge, how ("turn" round the upright, "lid" up, "slide" out, "aside" put down), how much].
const ALL := {
	"cabinet": {"icon": "house", "sound": "open_wood", "heard": 7.0, "front": 0.32, "parts": [["a", Vector3(0.568, 0.533, 0.211), "turn", 1.75], ["b", Vector3(-0.568, 0.532, 0.211), "turn", -1.55]]},
	"dresser": {"icon": "food", "sound": "open_wood", "heard": 7.0, "front": 0.30, "parts": [["a", Vector3(0.233, 0.386, 0.268), "turn", 1.7], ["b", Vector3(0.0, 0.835, 0.099), "slide", 0.24]]},
	"drawers": {"icon": "house", "sound": "open_drawer", "heard": 6.0, "front": 0.32, "parts": [["a", Vector3(0.0, 0.0, 0.019), "slide", 0.30], ["b", Vector3(0.0, 0.0, 0.027), "slide", 0.17]]},
	"nightstand": {"icon": "house", "sound": "open_drawer", "heard": 5.0, "front": 0.25, "parts": [["a", Vector3(-0.001, 0.486, 0.2), "slide", 0.22]]},
	"desk": {"icon": "read", "sound": "open_drawer", "heard": 7.0, "front": 0.45, "parts": [["a", Vector3.ZERO, "slide", 0.34], ["b", Vector3.ZERO, "slide", 0.20]]},
	"locker": {"icon": "guard", "sound": "open_metal", "heard": 12.0, "front": 0.26, "parts": [["a", Vector3(0.448, 0.08, 0.236), "turn", 1.9], ["b", Vector3(-0.448, 0.08, 0.236), "turn", -1.5]]},
	"crate_ammo": {"icon": "fire", "sound": "open_wood", "heard": 9.0, "front": 0.28, "parts": [["a", Vector3(0.0, 0.416, -0.232), "lid", -1.85]]},
	"crate_old": {"icon": "guard", "sound": "open_wood", "heard": 8.0, "front": 0.28, "parts": [["a", Vector3(0.146, 0.251, -0.222), "lid", -1.8]]},
	"crate_wood": {"icon": "chest", "sound": "open_wood", "heard": 9.0, "front": 0.24, "parts": [["a", Vector3.ZERO, "aside", 0.30]]},
	"toolbox": {"icon": "gear", "sound": "open_metal", "heard": 9.0, "front": 0.20, "parts": [["a", Vector3(0.0, 0.149, -0.129), "lid", -1.8]]},
	"medical_box": {"icon": "medic", "sound": "open_metal", "heard": 6.0, "front": 0.20, "parts": [["a", Vector3(0.0, 0.066, -0.169), "lid", -1.9]]},
	"strongbox": {"icon": "lock", "sound": "open_metal", "heard": 9.0, "front": 0.30, "parts": [["a", Vector3(0.274, 0.085, 0.285), "turn", 1.9]]},
	"suitcase": {"icon": "bag", "sound": "zip", "heard": 5.0, "front": 0.15, "parts": []},
	"barrel": {"icon": "fuel", "sound": "open_metal", "heard": 10.0, "front": 0.32, "parts": []},
	"shelf": {"icon": "food", "sound": "rummage", "heard": 4.0, "front": 0.32, "parts": []},
	"basket": {"icon": "food", "sound": "rummage", "heard": 3.0, "front": 0.20, "parts": []},
}
const WHOLE := ["suitcase", "barrel", "shelf", "basket"]
## Under the open sky (LandData.outdoor): from any side, nothing swings. top: how high its sign hangs.
const OUTSIDE := {
	"well": {"icon": "drink", "sound": "bucket", "heard": 7.0, "table": "well", "top": 1.7},
	"boat": {"icon": "shore", "sound": "open_wood", "heard": 6.0, "table": "boat", "top": 1.2},
	"haystack": {"icon": "stay", "sound": "rummage", "heard": 3.0, "table": "haystack", "top": 2.0},
	"ruin": {"icon": "house", "sound": "rubble", "heard": 9.0, "table": "ruin", "top": 2.2},
	"cart": {"icon": "job", "sound": "open_wood", "heard": 6.0, "table": "cart", "top": 1.4},
	"stall": {"icon": "food", "sound": "rummage", "heard": 4.0, "table": "stall", "top": 1.6},
	"tent": {"icon": "tent", "sound": "zip", "heard": 5.0, "table": "footlocker", "top": 2.2},
	"wreck": {"icon": "jeep", "sound": "open_metal", "heard": 10.0, "table": "wreck", "top": 1.8},
	"barrel": {"icon": "fuel", "sound": "open_metal", "heard": 10.0, "table": "barrel", "top": 1.2},
	"crate_ammo": {"icon": "fire", "sound": "open_wood", "heard": 9.0, "table": "ammo", "top": 0.9},
	"granary": {"icon": "food", "sound": "open_wood", "heard": 5.0, "table": "granary", "top": 2.6},
	"hollow": {"icon": "chest", "sound": "rubble", "heard": 3.0, "table": "hollow", "top": 1.6},
}

## The strongbox is always locked; of these about every third, where the army is.
const MAYBE := ["locker", "crate_ammo", "crate_old"]
## The three ways in: seconds, how far it is heard.
const WAYS := {"keys": [1.0, 3.0], "crowbar": [3.4, 19.0], "charge": [0.0, 75.0]}


static func about(b: Dictionary) -> Dictionary:
	return OUTSIDE[b.what] if b.has("half") else ALL[b.what]


## The model of its body: what has doors stands open at the front.
static func model(what: String) -> String:
	return what if what in WHOLE else what + "__o"

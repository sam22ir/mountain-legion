extends Node
## What the hero has earned. It stays when he falls and when the story starts over.

signal changed

## Cost of the first and the second step.
const LIST := {"steady": [2, 3], "bolt": [2, 3], "coat": [2, 3], "steps": [2, 3], "medic": [1, 2], "pouch": [1, 2]}
const FILE := "user://gear.dat"

var points := 0
var have := {}
var claimed := {}


func _ready() -> void:
	if FileAccess.file_exists(FILE):
		var v: Variant = FileAccess.open(FILE, FileAccess.READ).get_var()
		if v is Dictionary:
			points = v.get("points", 0)
			have = v.get("have", {})
			claimed = v.get("claimed", {})


func _save() -> void:
	FileAccess.open(FILE, FileAccess.WRITE).store_var({"points": points, "have": have, "claimed": claimed})
	changed.emit()


## Each find counts once, ever. Returns what it was worth now.
func claim(id: String, worth: int) -> int:
	if claimed.has(id):
		return 0
	claimed[id] = true
	points += worth
	_save()
	return worth


func step(n: String) -> int:
	return have.get(n, 0)


func cost(n: String) -> int:
	return LIST[n][step(n)] if step(n) < 2 else 0


func buy(n: String) -> bool:
	if step(n) >= 2 or points < cost(n):
		return false
	points -= cost(n)
	have[n] = step(n) + 1
	_save()
	return true


## The number that goes with a step: gear.of("coat", [1.0, 0.87, 0.75]).
func of(n: String, values: Array) -> float:
	return values[step(n)]

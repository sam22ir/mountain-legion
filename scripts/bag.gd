class_name Bag
extends RefCounted
## A pack, a chest, the back of a truck, or what a dead man leaves: a number of places, each with some of one thing.

signal changed

var room := 12
## [[what, how many], ...]
var slots: Array = []


static func make(places: int, what: Array = []) -> Bag:
	var b := Bag.new()
	b.room = places
	for q: Array in what:
		b.add(q[0], q[1])
	return b


func count(what: String) -> int:
	var n := 0
	for s: Array in slots:
		if s[0] == what:
			n += s[1]
	return n


## Puts in as much as fits. Returns how much did not.
func add(what: String, n: int) -> int:
	var most: int = Items.LIST[what].stack
	var before := n
	for s: Array in slots:
		if s[0] == what and s[1] < most and n > 0:
			var k := mini(most - s[1], n)
			s[1] += k
			n -= k
	while n > 0 and slots.size() < room:
		var k := mini(most, n)
		slots.append([what, k])
		n -= k
	if n != before:
		changed.emit()
	return n


## How many more of it would go in.
func space(what: String) -> int:
	var most: int = Items.LIST[what].stack
	var n := (room - slots.size()) * most
	for s: Array in slots:
		if s[0] == what:
			n += maxi(most - int(s[1]), 0)
	return maxi(n, 0)


## Takes out up to n. Returns how many there were.
func take(what: String, n: int) -> int:
	var got := 0
	for i in range(slots.size() - 1, -1, -1):
		var s: Array = slots[i]
		if s[0] == what and got < n:
			var k := mini(s[1], n - got)
			s[1] -= k
			got += k
			if s[1] <= 0:
				slots.remove_at(i)
	if got:
		changed.emit()
	return got


## Exactly this many, no more, no fewer (if they fit).
func hold(what: String, n: int) -> void:
	var have := count(what)
	if n > have:
		add(what, n - have)
	elif n < have:
		take(what, have - n)


func empty() -> bool:
	return slots.is_empty()


## Everything out of here into another one, as far as it fits.
func pour(to: Bag) -> void:
	for s: Array in slots.duplicate(true):
		var left := to.add(s[0], s[1])
		take(s[0], s[1] - left)


func keep() -> Array:
	return [room, slots.duplicate(true)]


static func back(v: Array) -> Bag:
	var b := Bag.new()
	b.room = v[0]
	b.slots = v[1].duplicate(true)
	return b

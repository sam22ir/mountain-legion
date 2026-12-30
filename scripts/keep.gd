class_name Keep
extends Object
## Puts a saved game on the disk so that a phone which dies in the middle never loses it: the new one is written beside
## the old, and only when it is whole do they change places. The one before stays as .old and is read when the first cannot be.


static func write(path: String, what: Dictionary) -> bool:
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	f.store_var(what)
	f.flush()
	var good := f.get_error() == OK
	f.close()
	if not good:
		DirAccess.remove_absolute(path + ".new")
		return false
	if not _whole(path).is_empty():
		# Only a good one is worth keeping as the one before.
		DirAccess.rename_absolute(path, path + ".old")
	return DirAccess.rename_absolute(path + ".new", path) == OK


## What was saved, or an empty one.
static func read(path: String) -> Dictionary:
	for p: String in [path, path + ".new", path + ".old"]:
		var d := _whole(p)
		if not d.is_empty():
			return d
	return {}


static func drop(path: String) -> void:
	for p: String in [path, path + ".new", path + ".old"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## A file holds the length of what follows and then the thing itself: one that was cut short is not even tried.
static func _whole(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8 or f.get_32() > f.get_length() - 4:
		return {}
	f.seek(0)
	var v: Variant = f.get_var()
	return v if v is Dictionary else {}

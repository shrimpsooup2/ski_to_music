class_name Store
## Writes the game's own files. Goes through a second file, so a crash halfway never costs you your progress.

static func write(path: String, what: Variant) -> bool:
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) not in [OK, ERR_ALREADY_EXISTS]: return false
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(what, " ")); f.close()
	return DirAccess.rename_absolute(path + ".new", path) == OK
static func read(path: String) -> Variant:
	if not FileAccess.file_exists(path): return null
	var j := JSON.new(); return j.data if j.parse(FileAccess.get_file_as_string(path)) == OK else null

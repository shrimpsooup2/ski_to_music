class_name Library
## Every level there is, whoever made it.
##   main     levels/main.json lists them in playing order, the files are part of the game
##   mine     <root>/levels/<id>/level.json, with the song next to it
##   online   <root>/online/<id>/level.json, checked before it is ever stored. Songs never travel with a level

const MAIN_LIST := "res://levels/main.json"
static var root := "user://"        ## tests point this somewhere else

static func folder(source: String) -> String: return root.path_join("levels" if source == Level.MINE else "online")
static func list(source: String) -> Array[Level]:
	var out: Array[Level] = []
	if source == Level.MAIN:
		for id: String in Store.read(MAIN_LIST): out.append(Level.open("res://levels/%s.json" % id, source))
	elif DirAccess.dir_exists_absolute(folder(source)):
		for id in DirAccess.get_directories_at(folder(source)):
			var l := Level.open(folder(source).path_join(id).path_join("level.json"), source)
			if l.ok() and l.id() != id: l.problems.append("its folder has to be called %s" % l.id())
			out.append(l)
	return out
static func find(key: String) -> Level:      ## "main/shiawase", or null
	var id := key.get_slice("/", 1); var source := key.get_slice("/", 0)
	if source not in [Level.MAIN, Level.MINE, Level.ONLINE] or not Level.safe_id(id): return null
	for l in list(source): if l.ok() and l.id() == id: return l
	if source == Level.MAIN and FileAccess.file_exists("res://levels/%s.json" % id): var l := Level.open("res://levels/%s.json" % id, source); if l.ok(): return l      # part of the game, but not on the list yet
	return null
static func after(l: Level) -> Level:        ## the next main level, or null
	if l.source != Level.MAIN: return null
	var all := list(Level.MAIN)
	for i in all.size() - 1: if all[i].id() == l.id(): return all[i + 1]
	return null
## Stores a level that came from somewhere else. Anything that fails the checks stays out.
static func keep(d: Variant) -> Level:
	var l := Level.of(d, Level.ONLINE)
	if l.ok() and not l.save(): l.problems.append("could not save it")
	return l
static func free_id(title: String) -> String:   ## an unused id for a new level of yours
	var s := ""
	for c in title.to_lower().strip_edges().left(30): s += c if c in "abcdefghijklmnopqrstuvwxyz0123456789" else "_"
	if s.replace("_", "") == "": s = "level"
	var out := s; var n := 2
	while DirAccess.dir_exists_absolute(folder(Level.MINE).path_join(out)): out = "%s_%d" % [s, n]; n += 1
	return out

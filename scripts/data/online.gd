class_name Online
## The only door to the internet. Screens ask here, `host` does the talking. To go live, write a Host that calls a real server and set Online.host to it.
## Every answer is {"ok": true, ...} or {"ok": false, "why": "words for the player"}. Everything here has to be awaited.
## Two rules hold whatever the server says: a level is checked before it is stored, and a song file is never sent or fetched (they are not ours to share).

static var host := Host.new()

class Host:       ## nobody there yet
	func connected() -> bool: return false
	func browse(_sort: String, _page: int) -> Dictionary: return Online.no("online levels are not connected yet")     ## {"levels": [{"id", "title", "artist", "author", "piste", "seconds"}], "more": bool}
	func fetch(_id: String) -> Dictionary: return Online.no("online levels are not connected yet")                     ## {"level": {...}}
	func publish(_level: Dictionary) -> Dictionary: return Online.no("online levels are not connected yet")            ## {"id": "..."}

static func no(why: String) -> Dictionary: return {"ok": false, "why": why}
static func browse(sort := "new", page := 0) -> Dictionary: return await host.browse(sort, page)
static func fetch(id: String) -> Dictionary:             ## downloads, checks and stores it: {"level": Level}
	var a: Dictionary = await host.fetch(id)
	if not a.ok: return a
	var l := Library.keep(a.get("level"))
	return {"ok": true, "level": l} if l.ok() else no("that level is broken: " + l.problems[0])
static func publish(l: Level) -> Dictionary:
	var why := cannot_publish(l)
	return no(why) if why != "" else await host.publish(l.data)
static func cannot_publish(l: Level) -> String:          ## why not, or "" if you can
	if l.source != Level.MINE: return "you can only publish your own levels"
	if not l.ok(): return l.problems[0]
	if not Profile.run(l).done: return "finish it yourself first"
	return ""

class_name Saves extends RefCounted
## Where saves live. Every playthrough has a folder of its own, so a new one never touches an old one. In it are the save that the game keeps by itself, the one
## that F5 makes, and a few slots that nothing writes to but you. A playthrough is known by the path of its automatic save, which is G.SAVE while you play it.
const KINDS := {"auto": "Automatic", "quick": "Quick save", "1": "Slot 1", "2": "Slot 2", "3": "Slot 3", "before": "Before you went back"}
const SLOTS := ["1", "2", "3"]
const MARK := 0x33424e42 # "BNB3": what `tell` says comes first, so that a list of saves need not open each of them
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
static var root := "user://saves"
static var old := ["user://campaign_2.dat", "user://market_to_highland_2.dat", "user://second_age.dat"] # from before there were folders. They stay where they are
static var away := func(path: String) -> bool: return OS.move_to_trash(ProjectSettings.globalize_path(path)) == OK # it can be got back from there

## The game had another name until the third draft, and Godot keeps saves in a folder with the name on it. The first time the game starts under this one it
## copies what it finds under the old one, settings too. The old folder is only ever read, so an older build goes on as it was.
const NAMED := "The Tenth Chair"
const ONCE := ["Banners & Boons", "Banners and Boons"]
const CARRIED := ["prefs.cfg", "look.cfg", "audio.cfg", "campaign_2", "market_to_highland_2", "second_age"] # files that begin so
static var brought := {} # copy -> when it was really saved. A copy has the date of the copying
static var _asked := false

static func bring_over(home := OS.get_user_data_dir()) -> int: # how many files came
	var list := home.path_join("brought.cfg")
	if FileAccess.file_exists(list) or not NAMED in home.get_file(): return 0
	var n := 0
	var note := ConfigFile.new()
	for was: String in ONCE:
		var from := home.get_base_dir().path_join(home.get_file().replace(NAMED, was)) # "The Tenth Chair Playtest" had a neighbour too
		if n > 0 or not DirAccess.dir_exists_absolute(from): continue
		var files: Array = Array(DirAccess.get_files_at(from)).filter(func(f): return CARRIED.any(func(c): return f.begins_with(c)))
		if DirAccess.dir_exists_absolute(from.path_join("saves")): for d in DirAccess.get_directories_at(from.path_join("saves")): files.append_array(Array(DirAccess.get_files_at(from.path_join("saves").path_join(d))).map(func(f): return "saves".path_join(d).path_join(f)))
		for f: String in files:
			var to := home.path_join(f)
			if FileAccess.file_exists(to): continue # never over something that is here already
			DirAccess.make_dir_recursive_absolute(to.get_base_dir())
			if DirAccess.copy_absolute(from.path_join(f), to) != OK: continue
			n += 1
			if f.get_extension() in ["dat", "bak"]: note.set_value("when", f, FileAccess.get_modified_time(from.path_join(f)))
		if n > 0: note.set_value("from", "folder", was)
	note.set_value("from", "at", Time.get_unix_time_from_system())
	DirAccess.make_dir_recursive_absolute(home)
	note.save(list)
	_asked = false
	return n

static func _date(path: String) -> float: # when a save was made
	if not _asked:
		_asked = true
		brought = {}
		var c := ConfigFile.new()
		if c.load("user://brought.cfg") == OK and c.has_section("when"):
			for f in c.get_section_keys("when"): brought["user://" + f] = [c.get_value("when", f), c.get_value("from", "at", 0.0)]
	var on_disk := float(FileAccess.get_modified_time(path))
	return float(brought[path][0]) if brought.has(path) and on_disk <= brought[path][1] + 2.0 else on_disk # unless it has been written to since

static func fresh() -> String: # room for a new playthrough. The folder is made when something is written to it
	var at := root.path_join(Time.get_datetime_string_from_system().replace("T", "-").replace(":", "-"))
	var free := at
	var n := 2
	while DirAccess.dir_exists_absolute(free):
		free = "%s-%d" % [at, n]
		n += 1
	return free.path_join("auto.dat")

static func slot(own: String, kind: String) -> String: return own if kind == "auto" else "%s.%s.dat" % [own.get_basename(), kind]

static func is_ours(own: String) -> bool: return own in old or own.begins_with(root + "/") # and not one that a test or a playtest report is using

## What a list of saves says about one, from what is in it.
static func tell(d: Dictionary, when: float) -> Dictionary:
	var w: Dictionary = d.world
	var place := ""
	if d.hero.get("pos") is Vector2:
		var least := INF
		for t in w.setts:
			var far: float = t.pos.distance_squared_to(d.hero.pos)
			if far < least:
				least = far
				place = t.name
	return {"name": d.hero.name, "level": d.hero.level, "hour": w.hour, "realm": w.nations[w.player_nation].name, "place": place, "when": when,
		"story": "Market to Highland" if w.has("regional_route") else "The Second Age" if w.has("first_age") else ""}

static func about(path: String) -> Dictionary: # nothing, if there is no save there that opens
	var f := FileAccess.open(path, FileAccess.READ)
	if f != null:
		if f.get_length() > 24 and f.get_32() == MARK:
			var n := f.get_32()
			var q: Variant = bytes_to_var(f.get_buffer(n)) if n < f.get_length() else null
			if q is Dictionary and q.has("when"): return q
		f.close()
		var d: Dictionary = G._read(path)
		if not d.is_empty(): return tell(d, _date(path))
	return {} if path.ends_with(".bak") else about(path + ".bak")

static func run(own: String) -> Dictionary: # one playthrough: {own, saves: {kind: about}, last: the kind saved last, or "" if there is nothing in it}
	var q := {"own": own, "saves": {}, "last": ""}
	for k in KINDS:
		var a := about(slot(own, k))
		if a.is_empty() or k == "before" and a.when == q.saves.get("auto", {}).get("when", 0.0): continue # nothing has been saved since you went back
		q.saves[k] = a
		if q.last == "" or a.when > q.saves[q.last].when: q.last = k
	return q

static func runs() -> Array: # the one played last comes first
	var owns := old.duplicate()
	if DirAccess.dir_exists_absolute(root):
		for d in DirAccess.get_directories_at(root): owns.append(root.path_join(d).path_join("auto.dat"))
	var out := owns.map(run).filter(func(q): return q.last != "")
	out.sort_custom(func(a, b): return a.saves[a.last].when > b.saves[b.last].when)
	return out

## You are about to play on from this save. If the automatic one is from later, it would be written over within minutes, so it is put aside first. Says which to open.
static func go_back(own: String, kind: String) -> String:
	if kind == "auto": return kind
	var auto := slot(own, "auto")
	var before := slot(own, "before")
	if kind == "before": # the two change places
		DirAccess.rename_absolute(auto, auto + ".tmp")
		DirAccess.rename_absolute(before, auto)
		DirAccess.rename_absolute(auto + ".tmp", before)
		return "auto"
	if FileAccess.file_exists(auto) and about(auto).get("when", 0.0) > about(slot(own, kind)).get("when", 0.0): DirAccess.copy_absolute(auto, before)
	return kind

static func whose(q: Dictionary) -> String: return "%s, %s%s" % [q.name, q.realm, "" if q.story == "" else ".  " + q.story]

static func line(q: Dictionary) -> String:
	var t := Time.get_datetime_dict_from_unix_time(int(q.when) + int(Time.get_time_zone_from_system().bias) * 60)
	return "Day %d, level %d%s.  Saved on %d %s at %02d:%02d" % [int(q.hour / 24.0) + 1, q.level, "" if q.place == "" else ", near " + q.place, t.day, MONTHS[t.month - 1], t.hour, t.minute]

static func bin(own: String) -> bool: # a whole playthrough
	if not own in old and own.begins_with(root + "/"): return away.call(own.get_base_dir())
	var ok := true
	for k in KINDS:
		for file in [slot(own, k), slot(own, k) + ".bak"]:
			if FileAccess.file_exists(file): ok = away.call(file) and ok
	return ok

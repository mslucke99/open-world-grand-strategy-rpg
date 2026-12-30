class_name Content extends RefCounted
## Words, people and places live in files under res://content, so that somebody can write without touching the code. Each file is read once and kept.
static var _kept := {}

static func file(path: String) -> Variant: # "lines/first_watch" -> what is in content/lines/first_watch.json
	if not _kept.has(path):
		var full := "res://content/%s.json" % path
		var text := FileAccess.get_file_as_string(full)
		var got: Variant = JSON.parse_string(text) if text != "" else null
		if got == null: push_error("Nothing to read in " + full)
		_kept[path] = got if got != null else []
	return _kept[path]

static func all(folder: String) -> Array: # every file in a folder, by name
	var out := []
	for x in DirAccess.get_files_at("res://content/" + folder): if x.ends_with(".json"): out.append(folder + "/" + x.trim_suffix(".json"))
	out.sort()
	return out

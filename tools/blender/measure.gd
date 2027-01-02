extends SceneTree
## Writes data/trees.json: where src/gfx/flora.gd puts every trunk, root, bough, twig and clump of leaves of the trees it draws itself, so that the
## detailed tree keeps the shape of the plain one. Run it after changing one of them, then build leafy, needled, wold and abroad again.
##   godot --headless --path . -s tools/blender/measure.gd
## It reads the drawing code, adds a line to each of its tools that notes what it was asked for, and draws the trees with that.
const TREES := [["oak", 0], ["oak", 1], ["birch", 0], ["birch", 1], ["apple", 0], ["spruce", 0], ["spruce", 1], ["pine", 0],
	["willow", 0], ["poplar", 0], ["dead", 0], ["palm", 0], ["palm", 1], ["olive", 0], ["olive", 1], ["cypress", 0], ["cypress", 1]]

func _initialize() -> void:
	var code := FileAccess.get_file_as_string("res://src/gfx/flora.gd").replace("\r", "")
	code = code.replace("class_name Flora extends RefCounted", "extends RefCounted\nstatic var note := []\nstatic var role := \"bough\"")
	code = _after(code, "static func clump(", "note.append({\"is\": \"leaves\", \"at\": p, \"size\": size, \"fine\": fine})")
	code = _after(code, "static func limb(", "note.append({\"is\": role, \"from\": a, \"to\": z, \"r0\": r0, \"r1\": r1})")
	code = _round(code, "static func twigs(", "twig")
	code = _round(code, "static func trunk(", "trunk")
	var rec := GDScript.new()
	rec.source_code = code
	assert(rec.reload() == OK)
	var out: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/blender/data/trees.json"))
	for q: Array in TREES:
		var name := "%s%d" % q
		rec.note = []
		rec.role = "bough"
		var box: AABB = rec.mesh(q[0], q[1]).get_aabb()
		if out.has(name) and "--all" not in OS.get_cmdline_user_args(): continue
		out[name] = {"low": _n(box.position), "high": _n(box.end), "pieces": rec.note.map(func(x: Dictionary) -> Dictionary:
			var y := {}
			for k: String in x: y[k] = _n(x[k])
			if y.is == "trunk" and absf(x.from.y + 0.18) < 0.02: y.is = "root" # trunk() draws those too
			return y)}
		print(name, " ", rec.note.size(), " pieces")
	FileAccess.open("res://tools/blender/data/trees.json", FileAccess.WRITE).store_string(JSON.stringify(out, "", false))
	quit()

func _n(v): return [_n(v.x), _n(v.y), _n(v.z)] if v is Vector3 else snappedf(v, 0.001) if v is float else v

func _after(code: String, head: String, line: String) -> String: # the line goes first in that function
	var at := code.find("\n", code.find(head)) + 1
	return code.insert(at, "\t" + line + "\n")

func _round(code: String, head: String, role: String) -> String: # whatever that function draws is called by this name
	var from := code.find(head)
	var line := code.substr(from, code.find("\n", from) - from)
	var inner := line.replace(head, head.replace("(", "_(")).replace("static func ", "static func ")
	var names := []
	for a in line.get_slice("(", 1).get_slice(")", 0).split(", "): names.append(a.get_slice(":", 0).strip_edges())
	var back := not line.ends_with("-> void:")
	var wrap := line + "\n\trole = \"%s\"\n\t%s%s\n\trole = \"bough\"\n%s" % [role, "var out = " if back else "", head.trim_prefix("static func ").replace("(", "_(") + ", ".join(names) + ")", "\treturn out\n" if back else ""]
	return code.replace(line, wrap + "\n" + inner)

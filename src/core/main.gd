extends Node
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--test"):
			var t: Node = load("res://src/tests/tests.gd").new()
			t.mode = a.get_slice("=", 1)
			add_child(t)
			return
	G.boot(self)

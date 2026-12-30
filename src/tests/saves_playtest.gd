extends RefCounted
## Two playthroughs, slots, going back to an older save, a damaged one and one from before there were slots.
var pt: Node
func _init(p: Node) -> void: pt = p

func _press(like: String, nth := 0) -> bool:
	for b in G.ui.panel.find_children("*", "Button", true, false):
		if b.text.begins_with(like) and not b.disabled:
			if nth == 0:
				b.pressed.emit()
				return true
			nth -= 1
	return false

func _settle() -> void: await pt.wait(0.4 if DisplayServer.get_name() == "headless" else 3.5) # the curtain
func _print_of(own: String) -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(own.get_base_dir()): out[f] = FileAccess.get_md5(own.get_base_dir().path_join(f))
	return out
func _clear(at: String) -> void: # only what this test wrote
	assert(at.begins_with("user://playtest_saves_"))
	if not DirAccess.dir_exists_absolute(at): return
	for d in DirAccess.get_directories_at(at): _clear(at.path_join(d))
	for f in DirAccess.get_files_at(at): DirAccess.remove_absolute(at.path_join(f))
	DirAccess.remove_absolute(at)

func run() -> void:
	_clear(Saves.root)
	assert(Saves.runs().is_empty())
	G.ui.show_title()
	await pt.wait(1.0)
	await pt.shot("saves-first-evening")
	assert(not _press("\"I have the watch") and not _press("Load Game"))
	G.SAVE = Saves.fresh()
	var first: String = G.SAVE
	G.new_game(4242, 0, 1, "knight", "Mira")
	G.finish_saving()
	await _settle()
	G.hero.h.gold = 111
	G.ui.open(G.ui.pause_panel, Vector2(420, 480))
	await pt.shot("saves-pause")
	assert(_press("Save or load") and _press("Save here"))
	assert(Saves.about(Saves.slot(first, "1")).name == "Mira")
	G.ui.close()
	G.hero.h.gold = 222
	await pt.key(KEY_F5)
	assert(G.last_kind == "quick" and FileAccess.file_exists(Saves.slot(first, "quick")))
	# a used slot is only written over at the second press
	G.ui.open_saves()
	var was := FileAccess.get_md5(Saves.slot(first, "1"))
	assert(_press("Save over it") and FileAccess.get_md5(Saves.slot(first, "1")) == was)
	await pt.wait(0.3)
	await pt.shot("saves-slots")
	# back to the slot from further on: where you were is kept, and playing on does not touch it
	await pt.wait(1.1)
	G.hero.h.gold = 444
	assert(_press("Load", 2)) # automatic, quick, then the first slot
	await _settle()
	assert(G.hero.h.gold == 111 and G.last_kind == "1")
	G.hero.h.gold = 555
	await pt.wait(1.1)
	assert(G.save_game(true) and Saves.run(first).saves.has("before"))
	G.hero.h.gold = 666
	assert(G.load_game(G.last_kind) and G.hero.h.gold == 555)
	assert(G.load_game("before") and G.hero.h.gold == 444 and G.last_kind == "auto")
	assert(G.load_game("before") and G.hero.h.gold == 555) # and the other way again
	# it saves by itself, but not in danger
	await pt.wait(1.1)
	var when: float = Saves.about(first).when
	G.field.set_process(false)
	G.field.in_danger = true
	G._unsaved = G.AUTOSAVE + 100.0
	await pt.wait(0.3)
	G.finish_saving()
	assert(Saves.about(first).when == when)
	G.field.in_danger = false
	await pt.wait(0.3)
	G.finish_saving()
	G.field.set_process(true)
	assert(Saves.about(first).when > when and G._unsaved < 5.0)
	# another playthrough leaves the first alone
	G.end_session()
	var before := _print_of(first)
	await pt.wait(1.1)
	G.SAVE = Saves.fresh()
	var second: String = G.SAVE
	G.new_game(77, 1, 1, "ranger", "Rowan")
	assert(G.save_game(true) and second != first and _print_of(first) == before)
	G.begin_age(G.world, G.hero.h, 0, 1, "ranger", "Ansel") # and so does another age
	G.finish_saving()
	assert(G.SAVE != second and Saves.runs().size() == 3 and Saves.about(G.SAVE).story == "The Second Age")
	G.end_session()
	# one from before there were slots, and one that is damaged
	var d: Dictionary = G._read(second)
	var data := var_to_bytes(d)
	var f := FileAccess.open(Saves.root.path_join("old_2.dat"), FileAccess.WRITE)
	f.store_32(G.SAVE_MARK)
	f.store_32(data.size())
	f.store_buffer(G._digest(data))
	f.store_buffer(data.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()
	Saves.old = [Saves.root.path_join("old_2.dat")]
	assert(Saves.about(Saves.old[0]).name == "Rowan" and Saves.runs().size() == 4)
	G.SAVE = Saves.old[0]
	assert(G.load_game() and G.hero.h.name == "Rowan")
	G.end_session()
	for bytes in [PackedByteArray(), "BNB3 but then nonsense, all the way to the end".to_utf8_buffer()]:
		f = FileAccess.open(Saves.slot(second, "2"), FileAccess.WRITE)
		f.store_buffer(bytes)
		f.close()
		G.SAVE = second
		assert(Saves.about(Saves.slot(second, "2")).is_empty() and not G.load_game("2"))
	# the title lists them. Throwing one away takes two presses, and takes that one only
	G.ui.show_title()
	await pt.wait(0.5)
	await pt.shot("saves-title")
	assert(_press("Load Game"))
	await pt.wait(0.5)
	await pt.shot("saves-list")
	var gone := []
	Saves.away = func(path: String) -> bool:
		gone.append(path)
		if DirAccess.dir_exists_absolute(path): _clear(path)
		else: DirAccess.remove_absolute(path)
		return true
	var order: Array = G.ui._runs.map(func(q): return q.own)
	var target: String = order.filter(func(own): return own != Saves.old[0])[0]
	assert(_press("Throw away", order.find(target)) and gone.is_empty() and _press("Throw all of it away?"))
	assert(gone == [target.get_base_dir()] and G.ui._runs.size() == 3 and not G.ui._runs.any(func(q): return q.own == target))
	gone.clear() # the old one is a file among others, and only that file goes
	assert(Saves.bin(Saves.old[0]) and gone == Saves.old and Saves.runs().size() == 2)
	assert(_press("Back") and _press("\"I have the watch"))
	for i in 40:
		if not G.ui.find_children("*", "Control", false, false).filter(func(c): return c is Bedtime).is_empty(): break
		await pt.wait(0.1)
	await pt.wait(3.6)
	await pt.shot("saves-before")
	Bedtime.leave(G.ui, Bedtime.good_night(G.world, G.hero.h), func(): pass)
	await pt.wait(1.9)
	await pt.shot("saves-bed")
	await pt.wait(1.0)
	await _settle()
	assert(G.field != null and G.SAVE == G.ui._runs[0].own)
	print("saves ok")

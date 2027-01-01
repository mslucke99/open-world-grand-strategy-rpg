extends Control
## A local listening desk. It does not boot a campaign or change saved volume preferences.
var _recorded_steps := {}
var _classic := {}
var _sources := {}
var _cue: OptionButton
var _version: OptionButton
var _source: Label
var _volume: HSlider
var _note: TextEdit
var _decision: OptionButton
var _status: Label
var _player: AudioStreamPlayer
var _playing := false
var _take := 0
var _played_take := -1

func _ready() -> void:
	Sfx.setup(self)
	Tones.begin()
	while not Tones.ready(): await get_tree().create_timer(0.05).timeout
	_recorded_steps = Tones.variants.duplicate()
	_classic = Tones.made.duplicate()
	_sources = Tones.sources.duplicate()
	var background := ColorRect.new()
	background.color = Color("18212c")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]: margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)
	var title := Label.new()
	title.text = "Environmental audio review"
	title.add_theme_font_size_override("font_size", 30)
	layout.add_child(title)
	var help := Label.new()
	help.text = "Choose a sound, press Play, and compare the current version with its candidate.\nCompare recorded boots with the original synthesis, or try alternate wind, falls and fire."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(help)
	_cue = OptionButton.new()
	for key: String in Tones.made:
		_cue.add_item(("Ambience" if key in Tones.LOOPS else "World sound") + " / " + key.replace("_", " "))
		_cue.set_item_metadata(_cue.item_count - 1, {"key": key, "family": "world"})
	for key: String in Sfx.DEFS:
		_cue.add_item("Effect / " + key)
		_cue.set_item_metadata(_cue.item_count - 1, {"key": key, "family": "effect"})
	_cue.item_selected.connect(func(_i): _changed())
	layout.add_child(_cue)
	_version = OptionButton.new()
	_version.add_item("Current version")
	_version.add_item("Original boots / alternate ambience")
	_version.item_selected.connect(func(_i): _changed())
	layout.add_child(_version)
	_source = Label.new()
	_source.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_source)
	var controls := HBoxContainer.new()
	layout.add_child(controls)
	_button(controls, "Play / replay", _play)
	_button(controls, "Stop", func():
		_playing = false
		_player.stop())
	var volume_label := Label.new()
	volume_label.text = "Review volume"
	controls.add_child(volume_label)
	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.01
	_volume.value = 0.35
	_volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume.value_changed.connect(func(_x): _set_gain())
	controls.add_child(_volume)
	_note = TextEdit.new()
	_note.placeholder_text = "What sounds right or wrong? Try headphones and speakers, then test the cue in the world."
	_note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_note.custom_minimum_size.y = 100
	layout.add_child(_note)
	_decision = OptionButton.new()
	for text in ["Unsure", "Keep current", "Prefer alternate", "Replace both", "Adjust level"]: _decision.add_item(text)
	layout.add_child(_decision)
	_button(layout, "Save local note", _save_note)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "Notes stay on this computer. No campaign is running."
	layout.add_child(_status)
	_player = AudioStreamPlayer.new()
	_player.finished.connect(func(): _playing = false)
	add_child(_player)
	_changed()
	if "--self-check" in OS.get_cmdline_user_args():
		assert(Sfx.effect_sources == Sfx.EFFECT_RECORDINGS)
		assert(Sfx.strikes.size() == 3)
		var saved_volume := Sfx.volume
		Sfx.volume = 0.02
		var previous := -1
		for i in 12:
			Sfx.play("hit", 0.0, 0.001)
			assert(Sfx._last_take.hit != previous)
			previous = Sfx._last_take.hit
		Sfx.volume = saved_volume
		for i in _cue.item_count:
			_cue.select(i)
			for version in 2:
				_player.stop()
				_playing = false
				_version.select(version)
				_changed()
				assert(_player.stream != null and _player.stream.get_length() > 0)
				var item: Dictionary = _cue.get_selected_metadata()
				if version == 1 and item.family == "world" and Tones.CANDIDATE_RECORDINGS.has(item.key):
					assert(Tones.sources[item.key] == Tones.CANDIDATE_RECORDINGS[item.key], "The candidate must actually load")
				if item.family == "world" and Tones.BOOT_STEPS.has(item.key):
					if version == 1:
						assert(_player.stream == Tones.synthetic_steps[item.key] and not Tones.variants.has(item.key))
						continue
					assert(Tones.variants[item.key].size() == 3)
					assert(Tones.sources[item.key] == Tones.BOOT_STEPS[item.key][0])
					for take in 3:
						_play()
						assert(_played_take == take)
		print("audio review checked %d cues and both versions" % _cue.item_count)
		_player.stop()
		await get_tree().create_timer(0.15).timeout
		get_tree().quit()
	if "--review-shot" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("res://builds/audio-review")
		get_viewport().get_texture().get_image().save_png("res://builds/audio-review/screen.png")
		get_tree().quit()

func _button(parent: Node, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)

func _changed() -> void:
	Tones.made = _classic.duplicate()
	Tones.sources = _sources.duplicate()
	Tones.fallback.clear()
	_take = 0
	_played_take = -1
	if _version.selected == 1:
		Tones.apply_candidates()
		for step: String in Tones.synthetic_steps:
			Tones.made[step] = Tones.synthetic_steps[step]
			Tones.sources[step] = "synthesized"
		Tones.variants.clear()
	else:
		Tones.variants = _recorded_steps.duplicate()
	var item: Dictionary = _cue.get_selected_metadata()
	var key: String = item.key
	var stream: AudioStreamWAV = Tones.made[key] if item.family == "world" else Sfx.streams[key]
	_player.stream = stream
	_player.pitch_scale = Tones.pitch(key) if item.family == "world" else 1.0
	var source: String = Tones.sources[key] if item.family == "world" else Sfx.effect_sources.get(key, "synthesized")
	if item.family == "effect" and key == "hit" and not Sfx.strikes.is_empty():
		source = "Recorded leather and mail. Replay to cycle three strikes."
	_source.text = "%s\n%.2f seconds at %d Hz. Playback pitch %.2f. %s" % [source, stream.get_length(), stream.mix_rate, _player.pitch_scale, "Loops until stopped." if stream.loop_mode != AudioStreamWAV.LOOP_DISABLED else "One sound per press."]
	if Tones.variants.has(key) and item.family == "world":
		_source.text += "\nThree footstep takes. Press Play / replay to cycle through them."
	if _version.selected == 1 and (item.family != "world" or not (Tones.CANDIDATE_RECORDINGS.has(key) or Tones.BOOT_STEPS.has(key))):
		_source.text += "\nThis cue has no candidate yet, so both choices play the current version."
	_set_gain()
	if _playing: _play()

func _set_gain() -> void:
	if _player == null: return
	_player.volume_db = linear_to_db(maxf(_volume.value, 0.00001))
	_player.stream_paused = _volume.value == 0.0

func _play() -> void:
	_playing = true
	var item: Dictionary = _cue.get_selected_metadata()
	var takes: Array = Tones.variants.get(item.key, []) if item.family == "world" else []
	if item.family == "effect" and item.key == "hit": takes = Sfx.strikes
	if not takes.is_empty():
		_played_take = _take
		_player.stream = takes[_take]
		_status.text = "Playing take %d of %d." % [_take + 1, takes.size()]
		_take = (_take + 1) % takes.size()
	_player.play()

func _save_note() -> void:
	var folder := "res://builds/audio-review"
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join("feedback.jsonl")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		_status.text = "The note could not be saved. Copy it before closing."
		return
	file.seek_end()
	var item: Dictionary = _cue.get_selected_metadata()
	var source: String = Tones.sources[item.key] if item.family == "world" else Sfx.effect_sources.get(item.key, "synthesized")
	if item.family == "world" and Tones.variants.has(item.key) and _played_take >= 0: source = Tones.BOOT_STEPS[item.key][_played_take]
	if item.family == "effect" and item.key == "hit" and not Sfx.strikes.is_empty():
		source = Sfx.STRIKES[maxi(0, _played_take)]
	file.store_line(JSON.stringify({"time": Time.get_datetime_string_from_system(true), "cue": item.key, "family": item.family,
		"version": _version.get_item_text(_version.selected), "source": source,
		"volume": _volume.value, "take": _played_take + 1 if _played_take >= 0 else null, "decision": _decision.get_item_text(_decision.selected), "note": _note.text}))
	file.close()
	_status.text = "Saved locally to " + ProjectSettings.globalize_path(path)

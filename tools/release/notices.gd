extends SceneTree
## Writes the licences of the engine and of everything inside it to the file named after the --. Both build scripts use it.

func _initialize() -> void:
	var notice := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if notice == null:
		quit(1)
		return
	notice.store_string(Engine.get_license_text())
	for component in Engine.get_copyright_info():
		notice.store_line("\n" + component.name)
		for part in component.parts:
			for owner in part.copyright: notice.store_line(owner)
			notice.store_line("License: " + part.license)
	var licenses := Engine.get_license_info()
	for name in licenses:
		notice.store_string("\n" + name + "\n" + licenses[name] + "\n")
	quit()

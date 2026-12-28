extends SceneTree

const UpdaterScript := preload("res://scripts/updater.gd")
const FOLDER := "user://updater_prototype_test/.sky-roots-update"


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	await process_frame
	if not _expect(
		UpdaterScript.is_newer("v0.4.0", "0.3.0")
		and UpdaterScript.is_newer("v0.10.0", "0.9.9")
		and UpdaterScript.is_newer("v1.0", "0.9.9")
		and not UpdaterScript.is_newer("v0.3.0", "0.3.0")
		and not UpdaterScript.is_newer("v0.2.0", "0.3.0")
		and not UpdaterScript.is_newer("v0.3", "0.3.0")
		and not UpdaterScript.is_newer("nightly", "0.3.0")
		and not UpdaterScript.is_newer("v0.4.0", ""),
		"Only a later version should count as newer."
	):
		return
	if not _expect(
		not UpdaterScript._numbers(str(ProjectSettings.get_setting("application/config/version"))).is_empty(),
		"The project should have a version made of numbers."
	):
		return

	var good := {"name": "Sky.Roots.Mac.zip", "digest": "sha256:ab", "browser_download_url": "https://example.com/m"}
	var unchecked := {"name": "Sky.Roots.Windows.zip", "digest": null, "browser_download_url": "https://example.com/w"}
	var linux := {"name": "Sky.Roots.Linux.zip", "digest": "sha256:cd", "browser_download_url": "https://example.com/l"}
	var release := {"assets": [{"name": "INSTALL.md"}, unchecked, linux, good]}
	if not _expect(
		UpdaterScript.find_asset(release, "Mac") == good
		and UpdaterScript.find_asset(release, "Linux") == linux
		and UpdaterScript.find_asset(release, "Windows").is_empty()
		and UpdaterScript.find_asset({}, "Mac").is_empty(),
		"The zip for this system should be found, and refused without a checksum."
	):
		return

	# A Windows update: the player renamed the game, and keeps a file of their own beside it.
	var base := ProjectSettings.globalize_path(FOLDER).get_base_dir()
	var work := ProjectSettings.globalize_path(FOLDER)
	var game := base.path_join("My Game.exe")
	DirAccess.make_dir_recursive_absolute(work.path_join("new"))
	_write(game, "old game")
	_write(base.path_join("steam.dll"), "old dll")
	_write(base.path_join("notes.txt"), "mine")
	var zip_path := base.path_join("update.zip")
	var packer := ZIPPacker.new()
	packer.open(zip_path)
	for entry: Array in [["Sky Roots.exe", "new game"], ["steam.dll", "new dll"], ["extra.dll", "extra"]]:
		packer.start_file(entry[0])
		packer.write_file((entry[1] as String).to_utf8_buffer())
		packer.close_file()
	packer.close()
	var new_folder := work.path_join("new")
	if not _expect(
		not UpdaterScript._unpack(zip_path, "wrong", new_folder, false)
		and UpdaterScript.plan_moves(new_folder, game).is_empty()
		and UpdaterScript._unpack(zip_path, FileAccess.get_sha256(zip_path), new_folder, false),
		"A download should only be unpacked when its checksum is right."
	):
		return

	# A move that fails puts everything back.
	var moves := UpdaterScript.plan_moves(new_folder, game)
	var broken := moves.duplicate()
	broken.append(PackedStringArray([new_folder.path_join("missing.dll"), base.path_join("missing.dll")]))
	if not _expect(
		moves.size() == 3
		and not UpdaterScript.swap(broken, work.path_join("old"))
		and _read(game) == "old game"
		and _read(base.path_join("steam.dll")) == "old dll"
		and not FileAccess.file_exists(base.path_join("extra.dll")),
		"A failed swap should leave the old game in place."
	):
		return
	if not _expect(
		UpdaterScript.swap(moves, work.path_join("old"))
		and _read(game) == "new game"
		and _read(base.path_join("steam.dll")) == "new dll"
		and _read(base.path_join("extra.dll")) == "extra"
		and _read(base.path_join("notes.txt")) == "mine"
		and not FileAccess.file_exists(base.path_join("Sky Roots.exe")),
		"A swap should replace the game under the name the player gave it."
	):
		return

	# On Linux the new game must be allowed to run. Windows has no such permission to check.
	UpdaterScript.remove_folder(work)
	DirAccess.make_dir_recursive_absolute(new_folder)
	var linux_game := base.path_join("my-game")
	_write(linux_game, "old game")
	packer.open(zip_path)
	for entry: Array in [["Sky Roots.x86_64", "new game"], ["libsteam_api.so", "new library"]]:
		packer.start_file(entry[0])
		packer.write_file((entry[1] as String).to_utf8_buffer())
		packer.close_file()
	packer.close()
	var linux_unpacked := UpdaterScript._unpack(zip_path, FileAccess.get_sha256(zip_path), new_folder, false)
	var linux_moves := UpdaterScript.plan_moves(new_folder, linux_game)
	if not _expect(
		linux_unpacked
		and linux_moves.size() == 2
		and UpdaterScript.swap(linux_moves, work.path_join("old"))
		and _read(linux_game) == "new game"
		and _read(base.path_join("libsteam_api.so")) == "new library"
		and (OS.has_feature("windows") or FileAccess.get_unix_permissions(linux_game) & 0x49 == 0x49),
		"A Linux update should replace the game and keep it runnable."
	):
		return

	# On a Mac the app's folder stays and only its contents are replaced.
	UpdaterScript.remove_folder(work)
	var app := base.path_join("My Game.app")
	var new_app := new_folder.path_join("sky roots.app")
	DirAccess.make_dir_recursive_absolute(app.path_join("Contents"))
	DirAccess.make_dir_recursive_absolute(new_app.path_join("Contents"))
	_write(app.path_join("Contents/game"), "old game")
	_write(new_app.path_join("Contents/game"), "new game")
	var mac_moves := UpdaterScript.plan_moves(new_folder, app)
	if not _expect(
		mac_moves.size() == 1
		and UpdaterScript.swap(mac_moves, work.path_join("old"))
		and _read(app.path_join("Contents/game")) == "new game"
		and _read(work.path_join("old/Contents/game")) == "old game",
		"A Mac update should replace what is inside the app."
	):
		return
	DirAccess.remove_absolute(app.path_join("Contents/game"))
	DirAccess.remove_absolute(app.path_join("Contents"))
	DirAccess.remove_absolute(app)

	UpdaterScript.remove_folder(base)
	UpdaterScript.remove_folder(work)
	if not _expect(
		not DirAccess.dir_exists_absolute(work) and _read(game) == "new game",
		"Cleaning up should remove the updater's folder and nothing else."
	):
		return

	# The lobby shows the button only when there is something to tell.
	var updater := root.get_node("Updater")
	var lobby := (load("res://scenes/lobby_prototype.tscn") as PackedScene).instantiate()
	root.add_child(lobby)
	await process_frame
	await process_frame
	var button: Button = lobby.get("update_button")
	var hidden_at_first := not button.visible
	updater.set("new_version", "9.0.0")
	updater.set("state", UpdaterScript.State.UNPACKING)
	await process_frame
	await process_frame
	var busy := button.visible and button.disabled
	updater.set("state", UpdaterScript.State.BLOCKED)
	await process_frame
	await process_frame
	var offered := button.visible and not button.disabled and button.text == "Get v9.0.0"
	updater.set("state", UpdaterScript.State.IDLE)
	if not _expect(hidden_at_first and busy and offered, "The lobby button should follow the updater."):
		return

	for file in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base.path_join(file))
	DirAccess.remove_absolute(base)
	print("Updater checks passed.")
	quit()


func _write(path: String, text: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false

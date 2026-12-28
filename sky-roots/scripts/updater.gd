extends Node

# Autoload "Updater": keeps an exported copy of the game up to date from the releases in the
# public repository sky-roots-releases.
# It asks once, when the game opens. A newer release is downloaded and unpacked next to the
# game, and takes its place when the game closes. It cannot happen earlier, because Godot
# reads from the game's own files while it runs.
#
# The release's tag must be "v" and the project's config/version (release.sh sees to that).

const LATEST_URL := "https://api.github.com/repos/cookie-nubbler/sky-roots-releases/releases/latest"
const PAGE_URL := "https://github.com/cookie-nubbler/sky-roots-releases/releases/latest"
# After a restart the previous copy needs a moment to close before its files can be removed.
const START_DELAY := 2.0
# Holds the unpacked new files, and the previous ones after the swap.
const WORK_FOLDER := ".sky-roots-update"
const DOWNLOAD_PATH := "user://update.zip"
# Holds the version that could not take the game's place, so that it is not tried forever.
const FAILED_PATH := "user://update_failed.txt"

# BLOCKED: there is a newer version, but the player has to install it.
enum State { IDLE, DOWNLOADING, UNPACKING, READY, BLOCKED }

var state := State.IDLE
var new_version := ""

var _request: HTTPRequest
var _download_size := 0
var _digest := ""
var _thread: Thread
var _restart := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Only exported copies can be replaced, not the project in the editor or the tests.
	if not OS.has_feature("template") or DisplayServer.get_name() == "headless":
		return
	if _system() == "":
		return
	await get_tree().create_timer(START_DELAY).timeout
	remove_folder(_work_folder())
	_request = HTTPRequest.new()
	_request.use_threads = true
	add_child(_request)
	_request.request_completed.connect(_on_release_received, CONNECT_ONE_SHOT)
	# Without a connection the game just stays as it is.
	_request.timeout = 15.0
	_request.request(LATEST_URL, ["Accept: application/vnd.github+json"])


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
	if state != State.READY:
		return
	# Asked before the swap: afterwards macOS gives the place where the old files went.
	var game := game_path()
	var work := _work_folder()
	var moves := plan_moves(work.path_join("new"), game)
	if not swap(moves, work.path_join("old")):
		var failed := FileAccess.open(FAILED_PATH, FileAccess.WRITE)
		if failed != null:
			failed.store_string(new_version)
	if _restart:
		if OS.has_feature("macos"):
			OS.create_process("/usr/bin/open", ["-n", game])
		else:
			OS.create_process(game, [])


## What the lobby's button says. Empty when there is nothing to tell.
func button_text() -> String:
	match state:
		State.DOWNLOADING:
			var part := float(_request.get_downloaded_bytes()) / maxf(_download_size, 1.0)
			return "Getting v%s: %d%%" % [new_version, int(clampf(part, 0.0, 1.0) * 100.0)]
		State.UNPACKING:
			return "Unpacking v%s" % new_version
		State.READY:
			return "Restart to update"
		State.BLOCKED:
			return "Get v%s" % new_version
	return ""


func can_press() -> bool:
	return state == State.READY or state == State.BLOCKED


func press() -> void:
	if state == State.READY:
		_restart = true
		get_tree().quit()
	elif state == State.BLOCKED:
		OS.shell_open(PAGE_URL)


func _on_release_received(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var release: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not release is Dictionary:
		return
	var tag := str(release.get("tag_name", ""))
	if not is_newer(tag, str(ProjectSettings.get_setting("application/config/version", ""))):
		return
	new_version = tag.trim_prefix("v")
	var asset := find_asset(release, _system())
	var failed_before := FileAccess.get_file_as_string(FAILED_PATH) == new_version
	if asset.is_empty() or failed_before or not _can_install():
		state = State.BLOCKED
		return
	_digest = str(asset["digest"]).trim_prefix("sha256:")
	_download_size = int(asset["size"])
	_request.request_completed.connect(_on_downloaded, CONNECT_ONE_SHOT)
	_request.timeout = 0.0
	_request.download_file = DOWNLOAD_PATH
	if _request.request(asset["browser_download_url"]) == OK:
		state = State.DOWNLOADING


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		# The connection was lost. The next time the game opens it tries again.
		state = State.IDLE
		DirAccess.remove_absolute(DOWNLOAD_PATH)
		return
	state = State.UNPACKING
	_thread = Thread.new()
	_thread.start(_unpack.bind(
		ProjectSettings.globalize_path(DOWNLOAD_PATH), _digest, _work_folder().path_join("new"), OS.has_feature("macos")
	))


func _process(_delta: float) -> void:
	if _thread == null or _thread.is_alive():
		return
	var unpacked: bool = _thread.wait_to_finish()
	_thread = null
	DirAccess.remove_absolute(DOWNLOAD_PATH)
	state = State.READY if unpacked else State.BLOCKED


# Whether the game's folder can be written to. The unpacked files wait there, because a move
# within one drive cannot stop halfway.
func _can_install() -> bool:
	# macOS runs a downloaded app from a read-only copy until the player moves it somewhere.
	if game_path() == "" or "/AppTranslocation/" in game_path() or WORK_FOLDER in game_path():
		return false
	return DirAccess.make_dir_recursive_absolute(_work_folder().path_join("new")) == OK


func _work_folder() -> String:
	return game_path().get_base_dir().path_join(WORK_FOLDER)


# What this system is called in the names of the zips. Empty when there is no build for it.
static func _system() -> String:
	if OS.has_feature("macos"):
		return "Mac"
	if OS.has_feature("windows"):
		return "Windows"
	return "Linux" if OS.has_feature("linux") else ""


## The .app on macOS, the .exe on Windows and the .x86_64 on Linux, whatever the player has named it.
static func game_path() -> String:
	var path := OS.get_executable_path()
	if not OS.has_feature("macos"):
		return path
	# The app is three folders up: Sky Roots.app/Contents/MacOS/Sky Roots
	var app := path.get_base_dir().get_base_dir().get_base_dir()
	return app if app.ends_with(".app") else ""


## Whether a tag such as "v0.4.0" is a later version than one such as "0.3.0".
static func is_newer(tag: String, current: String) -> bool:
	var theirs := _numbers(tag)
	var ours := _numbers(current)
	if theirs.is_empty() or ours.is_empty():
		return false
	for index in maxi(theirs.size(), ours.size()):
		var their_number := theirs[index] if index < theirs.size() else 0
		var our_number := ours[index] if index < ours.size() else 0
		if their_number != our_number:
			return their_number > our_number
	return false


static func _numbers(version: String) -> PackedInt32Array:
	var numbers := PackedInt32Array()
	for part in version.trim_prefix("v").split("."):
		if not part.is_valid_int():
			return PackedInt32Array()
		numbers.append(int(part))
	return numbers


## The release's zip for "Mac", "Windows" or "Linux", or {} when it has none that can be checked.
static func find_asset(release: Dictionary, system: String) -> Dictionary:
	var assets: Variant = release.get("assets")
	if not assets is Array:
		return {}
	for asset: Variant in assets:
		# GitHub turns the spaces of "Sky Roots Mac.zip" into dots.
		if (
			asset is Dictionary
			and str(asset.get("name", "")).ends_with(system + ".zip")
			and str(asset.get("digest", "")).begins_with("sha256:")
			and str(asset.get("browser_download_url", "")).begins_with("https://")
		):
			return asset
	return {}


# Runs in a thread. False when the download is damaged or cannot be unpacked.
static func _unpack(zip_path: String, digest: String, folder: String, on_mac: bool) -> bool:
	if FileAccess.get_sha256(zip_path) != digest:
		return false
	if on_mac:
		# Godot's ZIPReader would lose the permission to run the game.
		return OS.execute("/usr/bin/ditto", ["-x", "-k", zip_path, folder]) == 0
	var reader := ZIPReader.new()
	if reader.open(zip_path) != OK:
		return false
	var complete := true
	for name in reader.get_files():
		# The Windows and Linux zips have no folders.
		if name.get_file() != name:
			complete = false
			break
		var file := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
		if file == null or not file.store_buffer(reader.read_file(name)):
			complete = false
			break
		file.close()
		# ZIPReader loses the permission to run the game, which Linux needs.
		if name.get_extension() == "x86_64" and FileAccess.set_unix_permissions(folder.path_join(name), 0x1ED) != OK:
			complete = false
			break
	reader.close()
	return complete


## Where each unpacked file goes, as [from, to]. Empty when the game itself is missing.
static func plan_moves(new_folder: String, game: String) -> Array[PackedStringArray]:
	var moves: Array[PackedStringArray] = []
	if game.get_extension() == "app":
		# Only what is inside the app is replaced, so that the Dock and aliases keep their app.
		for name in DirAccess.get_directories_at(new_folder):
			var contents := new_folder.path_join(name).path_join("Contents")
			if name.get_extension() == "app" and DirAccess.dir_exists_absolute(contents):
				moves.append(PackedStringArray([contents, game.path_join("Contents")]))
				break
		return moves
	var has_game := false
	for name in DirAccess.get_files_at(new_folder):
		var to := game.get_base_dir().path_join(name)
		if name.get_extension() in ["exe", "x86_64"]:
			to = game
			has_game = true
		moves.append(PackedStringArray([new_folder.path_join(name), to]))
	if not has_game:
		moves.clear()
	return moves


## Moves the present files to old_folder and the new ones into their place. Windows allows
## this while the game runs, although it refuses to overwrite or delete the files.
## When something fails, everything goes back to where it was.
static func swap(moves: Array[PackedStringArray], old_folder: String) -> bool:
	if moves.is_empty() or DirAccess.make_dir_recursive_absolute(old_folder) != OK:
		return false
	var done: Array[PackedStringArray] = []
	for move in moves:
		var steps: Array[PackedStringArray] = [move]
		if FileAccess.file_exists(move[1]) or DirAccess.dir_exists_absolute(move[1]):
			steps.push_front(PackedStringArray([move[1], old_folder.path_join(move[1].get_file())]))
		for step in steps:
			if DirAccess.rename_absolute(step[0], step[1]) != OK:
				done.reverse()
				for earlier in done:
					DirAccess.rename_absolute(earlier[1], earlier[0])
				return false
			done.append(step)
	return true


static func remove_folder(path: String) -> void:
	# Never anything but the updater's own folder.
	if not (path + "/").contains("/" + WORK_FOLDER + "/"):
		return
	var folder := DirAccess.open(path)
	if folder == null:
		return
	folder.include_hidden = true
	for name in folder.get_directories():
		if not folder.is_link(name):
			remove_folder(path.path_join(name))
		else:
			folder.remove(name)
	for name in folder.get_files():
		folder.remove(name)
	DirAccess.remove_absolute(path)

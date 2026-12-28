extends Node

# Wraps the GodotSteam plugin, so the rest of the game never touches it. Steam starts only
# when a player asks for co-op. Without the plugin, every call reports a message instead.

signal hosting_started(peer: MultiplayerPeer)
signal joined(peer: MultiplayerPeer)
signal join_started
signal failed(text: String)
signal friends_changed

# Valve's public test game "Spacewar". Free to use for testing with friends. A released game needs its own number.
const APP_ID := 480
const LOBBY_TYPE_FRIENDS_ONLY := 1
const FRIEND_FLAG_IMMEDIATE := 4
const ENTER_SUCCESS := 1
const RESULT_OK := 1
const INIT_OK := 0
const INIT_NO_CLIENT := 2
const INIT_OLD_CLIENT := 3
# App 480 is shared by many test games, so our lobbies carry a tag to tell them apart.
const GAME_KEY := "game"
const GAME_TAG := "sky-roots"
const NAME_KEY := "host"

# The friends who are hosting a game now: {"name": String, "lobby": int}.
var hosts: Array[Dictionary] = []

var _steam: Object = Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null
var _started := false
var _hosting := false
# True while Steam is still creating our lobby.
var _creating := false
# Set when the player leaves while the lobby is still being created.
var _cancelled := false
var _lobby := 0
var _joining_lobby := 0


func _ready() -> void:
	# Steam messages must keep flowing while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if _started:
		_steam.call("run_callbacks")


func _exit_tree() -> void:
	close_lobby()
	if _started:
		_steam.call("steamShutdown")
		_started = false


# Starts Steam for this game. Returns true when Steam is ready.
func start() -> bool:
	if _started:
		return true
	if _steam == null:
		failed.emit("Steam co-op is not available on this computer.")
		return false
	# Callbacks run from _process, not on a separate thread.
	var result: Dictionary = _steam.call("steamInitEx", APP_ID, false)
	var status := int(result.get("status", -1))
	if status == INIT_NO_CLIENT:
		failed.emit("Steam is not running. Open Steam, log in and try again.")
		return false
	if status == INIT_OLD_CLIENT:
		failed.emit("Steam needs an update.")
		return false
	if status != INIT_OK:
		failed.emit("Steam did not start: %s" % result.get("verbal", ""))
		return false
	_steam.connect("lobby_created", _on_lobby_created)
	_steam.connect("lobby_joined", _on_lobby_joined)
	_steam.connect("lobby_data_update", _on_lobby_data_update)
	_steam.connect("join_requested", _on_join_requested)
	# Lets friends on other networks reach us through Steam's relay.
	_steam.call("initRelayNetworkAccess")
	_started = true
	refresh_friends()
	return true


func my_name() -> String:
	if not _started:
		return ""
	return str(_steam.call("getPersonaName"))


# Opens a lobby that friends can see and join. The peer is ready once Steam confirms it.
func open_lobby(max_players: int) -> void:
	if not _started or _creating or _hosting or _joining_lobby != 0:
		return
	_hosting = true
	_creating = true
	_cancelled = false
	_steam.call("createLobby", LOBBY_TYPE_FRIENDS_ONLY, max_players)


func _on_lobby_created(result: int, lobby_id: int) -> void:
	if not _creating:
		return
	_creating = false
	if _cancelled:
		# The player left while Steam was still opening the lobby, so close it again.
		_cancelled = false
		if result == RESULT_OK:
			_steam.call("leaveLobby", lobby_id)
		return
	if result != RESULT_OK:
		_hosting = false
		failed.emit("Steam could not open your game to friends.")
		return
	var peer = ClassDB.instantiate("SteamMultiplayerPeer")
	var error: int = peer.create_host(0)
	if error != OK:
		_steam.call("leaveLobby", lobby_id)
		_hosting = false
		failed.emit("Could not open the game (error %d)." % error)
		return
	peer.set_no_nagle(true)
	_lobby = lobby_id
	_steam.call("setLobbyData", lobby_id, GAME_KEY, GAME_TAG)
	_steam.call("setLobbyData", lobby_id, NAME_KEY, my_name())
	_steam.call("setLobbyJoinable", lobby_id, true)
	hosting_started.emit(peer)


# Asks Steam to join a friend's lobby. The game starts when Steam confirms we are in.
func join(lobby_id: int) -> void:
	if not _started or _hosting or _lobby != 0 or _joining_lobby != 0:
		return
	_joining_lobby = lobby_id
	join_started.emit()
	_steam.call("joinLobby", lobby_id)


func _on_lobby_joined(lobby: int, _permissions: int, _locked: bool, response: int) -> void:
	# Steam also reports our own lobby right after we open it. That is not a join.
	if _hosting or lobby == _lobby:
		return
	if lobby != _joining_lobby:
		# The player gave up before Steam let us in.
		_steam.call("leaveLobby", lobby)
		return
	_joining_lobby = 0
	if response != ENTER_SUCCESS:
		failed.emit("That game is full or closed.")
		return
	var peer = ClassDB.instantiate("SteamMultiplayerPeer")
	var error: int = peer.create_client(int(_steam.call("getLobbyOwner", lobby)), 0)
	if error != OK:
		_steam.call("leaveLobby", lobby)
		failed.emit("Could not join (error %d)." % error)
		return
	peer.set_no_nagle(true)
	_lobby = lobby
	joined.emit(peer)


# A friend pressed "Join game" on us in Steam.
func _on_join_requested(lobby_id: int, _steam_id: int) -> void:
	if _lobby == 0 and _joining_lobby == 0 and not _hosting:
		join(lobby_id)


# Lets new players find our game (true) or keeps them out (false).
func set_open(open: bool) -> void:
	if _hosting and _lobby != 0:
		_steam.call("setLobbyJoinable", _lobby, open)


# Leaves or closes any lobby we are in or opening. Safe to call at any time.
func close_lobby() -> void:
	if _creating:
		_cancelled = true
	if _lobby != 0:
		_steam.call("leaveLobby", _lobby)
	_lobby = 0
	_hosting = false
	_joining_lobby = 0


# Asks Steam for the lobbies of friends who play this game, then lists the ones we can use.
func refresh_friends() -> void:
	if not _started:
		return
	for candidate in _friend_lobbies():
		_steam.call("requestLobbyData", candidate["lobby"])
	_rebuild_hosts()


func _on_lobby_data_update(success: int, _lobby_id: int, _member_id: int) -> void:
	# Only reads what Steam already has. Asking again here would loop forever.
	if success == 1:
		_rebuild_hosts()


# Friends who play this game and are in a lobby. Their lobby data may not have arrived yet.
func _friend_lobbies() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var count := int(_steam.call("getFriendCount", FRIEND_FLAG_IMMEDIATE))
	for index in count:
		var friend_id := int(_steam.call("getFriendByIndex", index, FRIEND_FLAG_IMMEDIATE))
		var game: Dictionary = _steam.call("getFriendGamePlayed", friend_id)
		if game.is_empty() or int(game.get("id", 0)) != APP_ID:
			continue
		var lobby: Variant = game.get("lobby", 0)
		# Steam sends text such as "No valid lobby" when the friend is in no lobby.
		if typeof(lobby) != TYPE_INT or int(lobby) <= 0:
			continue
		found.append({"name": str(_steam.call("getFriendPersonaName", friend_id)), "lobby": int(lobby)})
	return found


func _rebuild_hosts() -> void:
	var found: Array[Dictionary] = []
	var listed: Array[int] = []
	for candidate in _friend_lobbies():
		var lobby: int = candidate["lobby"]
		# Several friends can be in one game, which is listed once, under its host's name.
		# Other test games share app 480, so only our tagged lobbies are listed.
		if lobby in listed or str(_steam.call("getLobbyData", lobby, GAME_KEY)) != GAME_TAG:
			continue
		listed.append(lobby)
		var host_name := str(_steam.call("getLobbyData", lobby, NAME_KEY)).strip_edges().left(24)
		if host_name != "":
			candidate["name"] = host_name
		found.append(candidate)
	if found != hosts:
		hosts = found
		friends_changed.emit()

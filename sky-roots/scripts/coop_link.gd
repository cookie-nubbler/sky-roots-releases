extends Node

# Autoload "Coop": the connection between the players of a shared run. One player hosts and
# the others join; there is no server. Steam finds the friends and carries the messages
# (steam_link.gd). A direct connection does the same for tests and for several windows on one
# computer. In a run, coop_room.gd uses the messages to keep all the rooms alike.
#
# Everyone is connected to the host only. The host knows who is here, tells the others, and
# passes on what the joined players say to each other.

const SteamLink := preload("res://scripts/steam_link.gd")
const TreeTypes := preload("res://scripts/tree_types.gd")

# Raise this with every change to the messages, the bugs, the rooms or their generation.
# All players need the same number, because each computer builds the floors by itself.
const VERSION := 4
const MAX_PLAYERS := 4
const HOST_ID := 1
const LOCAL_PORT := 24817
const CONNECT_TIMEOUT := 15.0
# How long a player who cannot stay gets to hear why.
const FAREWELL_TIME := 1.0
const MAX_EARLY := 1024

enum State { OFF, WAITING, CONNECTING, TOGETHER }

# Something that the lobby's co-op card shows has changed.
signal changed
# A message from another player in this run. These always arrive, and in order.
signal heard(from: int, message: StringName, args: Array)
# A snapshot from another player. These are frequent, and old or lost ones are skipped.
signal streamed(from: int, kind: StringName, data: Array)
# Someone is out of this run. Who only went to the lobby is still in `players`.
signal left_run(id: int)
# This computer is no longer connected to the others.
signal closed
# The host has started a run, and its soil is waiting in RunSession.
signal run_announced

var state := State.OFF
var hosting := false
var my_name := ""
# In the lobby, whether this player is ready for the host to start.
var is_ready := false
# The other players by their connection's number: {"name", "tree", "ready"}.
var players: Dictionary = {}
# Everyone in the run that is going on, the host first. May include this player.
var party: Array[int] = []
# Whether this player is in the shared run, and not in the lobby.
var in_run := false
# How many started the run. Floors depend on it, so it is the same for everyone.
var run_size := 1
# The seed of the shared run's floors.
var run_seed := 0
# What went wrong last, for the co-op card. Empty when nothing did.
var problem := ""
var steam: SteamLink

var _my_tree := TreeTypes.DEFAULT_TREE
# Messages that came before the room could listen, because one game loaded faster.
var _early: Array[Array] = []
var _connecting_for := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The joined players only know the host. It passes messages on itself (see _receive).
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(_fail.bind("Could not reach the other player."))
	multiplayer.server_disconnected.connect(_on_peer_disconnected.bind(HOST_ID))
	_start_from_arguments.call_deferred()


func _process(delta: float) -> void:
	if state != State.CONNECTING:
		return
	_connecting_for += delta
	if _connecting_for >= CONNECT_TIMEOUT:
		_fail("Could not reach the other player.")


# "-- --coop-host" and "-- --coop-join" connect windows without Steam, to try co-op on one
# computer. "--coop-join=ADDRESS" reaches another computer on the same network.
func _start_from_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument == "--coop-host":
			host_directly()
		elif argument == "--coop-join" or argument.begins_with("--coop-join="):
			join_directly(argument.get_slice("=", 1) if "=" in argument else "127.0.0.1")


func is_together() -> bool:
	return state == State.TOGETHER


# Whether this player is in a run with someone else.
func shares_run() -> bool:
	return is_together() and in_run and party.size() > 1


func my_id() -> int:
	return multiplayer.get_unique_id()


func player_label(id: int) -> String:
	var known: String = players[id]["name"] if players.has(id) else ""
	return known if known != "" else "A friend"


# "Fern", or "2 others" when there is no room for more names.
func label_of(ids: Array) -> String:
	return player_label(ids[0]) if ids.size() == 1 else "%d others" % ids.size()


# The players the host still has to wait for in the lobby.
func unready() -> Array:
	return players.keys().filter(func(id: int) -> bool: return not players[id]["ready"])


# Starting and stopping -------------------------------------------------------

# Steam starts only when a player asks for co-op, because friends can see that it is on.
func start_steam() -> bool:
	problem = ""
	if steam == null:
		steam = SteamLink.new()
		add_child(steam)
		steam.hosting_started.connect(_begin.bind(true))
		steam.joined.connect(_begin.bind(false))
		steam.join_started.connect(_set_state.bind(State.CONNECTING))
		steam.failed.connect(_fail)
		steam.friends_changed.connect(changed.emit)
	var started := steam.start()
	if started:
		my_name = steam.my_name()
	return started


func host_on_steam() -> void:
	if state == State.OFF and start_steam():
		hosting = true
		_set_state(State.WAITING)
		steam.open_lobby(MAX_PLAYERS)


func join_on_steam(lobby_id: int) -> void:
	if state == State.OFF and start_steam():
		steam.join(lobby_id)


# Several windows on one computer, or computers on one network.
func host_directly(port := LOCAL_PORT) -> bool:
	var peer := ENetMultiplayerPeer.new()
	# One place more than there are players, so that who comes too late is told so at once.
	var error := peer.create_server(port, MAX_PLAYERS)
	if error != OK:
		_fail("Could not open the game to others (error %d)." % error)
		return false
	_begin(peer, true)
	return true


func join_directly(address := "127.0.0.1", port := LOCAL_PORT) -> bool:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		_fail("Could not join (error %d)." % error)
		return false
	_begin(peer, false)
	return true


func leave() -> void:
	problem = ""
	_end()


func _begin(peer: MultiplayerPeer, as_host: bool) -> void:
	hosting = as_host
	problem = ""
	_forget_everyone()
	multiplayer.multiplayer_peer = peer
	_set_state(State.WAITING if as_host else State.CONNECTING)


# Closes the connection a moment later. This is often called by a message or a signal of that
# connection, and Godot crashes when it is closed while it is being read.
func _fail(text: String) -> void:
	problem = text
	_end.call_deferred()


func _end() -> void:
	var was_together := is_together() or in_run
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	if steam != null:
		steam.close_lobby()
	_forget_everyone()
	_set_state(State.OFF)
	if was_together:
		closed.emit()


func _forget_everyone() -> void:
	players.clear()
	party.clear()
	in_run = false
	is_ready = false
	_early.clear()


func _set_state(next_state: State) -> void:
	state = next_state
	_connecting_for = 0.0
	changed.emit()


# Meeting ---------------------------------------------------------------------

func _on_peer_connected(peer_id: int) -> void:
	if hosting and _is_full():
		multiplayer.multiplayer_peer.disconnect_peer.call_deferred(peer_id)
	elif hosting or peer_id == HOST_ID:
		_hello.rpc_id(peer_id, VERSION, my_name, _my_tree)


func _is_full() -> bool:
	return players.size() >= MAX_PLAYERS - 1


func _on_peer_disconnected(peer_id: int) -> void:
	if state == State.OFF:
		return
	if not hosting:
		if peer_id == HOST_ID:
			_fail("%s left." % player_label(HOST_ID) if is_together() else "That game is full or closed.")
		return
	if not players.has(peer_id):
		return
	players.erase(peer_id)
	if steam != null:
		steam.set_open(true)
	if players.is_empty():
		_set_state(State.WAITING)
	_take_out_of_run(peer_id)


# The arguments must stay as they are, so that older copies of the game still understand them.
@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int, player_name: String, tree_id: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	var known_name := player_name.strip_edges().left(24)
	if hosting:
		if version != VERSION or _is_full():
			if version != VERSION:
				problem = "%s has a different version of the game." % (known_name if known_name != "" else "A friend")
				changed.emit()
			get_tree().create_timer(FAREWELL_TIME).timeout.connect(_turn_away.bind(sender))
			return
	elif sender != HOST_ID:
		return
	elif version != VERSION:
		_fail("You have different versions of the game (%s is newer)." % ("yours" if version < VERSION else "theirs"))
		return
	problem = ""
	players[sender] = _player(known_name, tree_id, false)
	_set_state(State.TOGETHER)
	if hosting:
		if steam != null:
			steam.set_open(not _is_full())
		_share_roster()


func _turn_away(peer_id: int) -> void:
	if hosting and state != State.OFF and peer_id in multiplayer.get_peers() and not players.has(peer_id):
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)


func _player(player_name: String, tree_id: String, ready_now: bool) -> Dictionary:
	return {
		"name": player_name,
		"tree": tree_id if TreeTypes.TREE_IDS.has(tree_id) else TreeTypes.DEFAULT_TREE,
		"ready": ready_now,
	}


# The host tells everyone who is here and who is in the run.
func _share_roster() -> void:
	var rows: Array = [[HOST_ID, my_name, _my_tree, true]]
	for id: int in players:
		rows.append([id, players[id]["name"], players[id]["tree"], players[id]["ready"]])
	for id: int in players:
		_receive.rpc_id(id, HOST_ID, false, &"roster", [rows, party])
	changed.emit()


func _take_roster(rows: Array, now_in_run: Array) -> void:
	players.clear()
	for row: Array in rows:
		if int(row[0]) != my_id():
			players[int(row[0])] = _player(str(row[1]), str(row[2]), bool(row[3]))
	var before := party.duplicate()
	party.assign(now_in_run)
	changed.emit()
	if in_run:
		for id: int in before:
			if id != my_id() and not party.has(id):
				left_run.emit(id)


func _take_out_of_run(id: int) -> void:
	var was_in_it := party.has(id)
	party.erase(id)
	# First the news, then whatever the room decides because of it.
	_share_roster()
	if was_in_it and in_run:
		left_run.emit(id)


# The lobby -------------------------------------------------------------------

func set_my_tree(tree_id: String) -> void:
	if tree_id == _my_tree:
		return
	_my_tree = tree_id
	if not is_together():
		return
	if hosting:
		_share_roster()
	else:
		_receive.rpc_id(HOST_ID, 0, false, &"tree", [tree_id])


func set_ready(ready_now: bool) -> void:
	if hosting or not is_together():
		return
	is_ready = ready_now
	_receive.rpc_id(HOST_ID, 0, false, &"ready", [ready_now])
	changed.emit()


# Called by the host. Everyone then enters a run in the host's soil.
func announce_run(features: Array, options: Dictionary, zone_centers: Dictionary) -> void:
	run_seed = randi()
	party.assign(players.keys())
	party.append(HOST_ID)
	party.sort()
	for id: int in players:
		players[id]["ready"] = false
		_receive.rpc_id(id, HOST_ID, false, &"run", [run_seed, party, features, options, zone_centers])
	_enter_run()


func _take_run(args: Array) -> void:
	run_seed = int(args[0])
	party.assign(args[1])
	for id: int in players:
		players[id]["ready"] = false
	var features: Array[Dictionary] = []
	features.assign(args[2])
	RunSession.prepare_soil_setup(features, args[3])
	RunSession.prepare_zone_layout(args[4])
	_enter_run()
	run_announced.emit()


func _enter_run() -> void:
	run_size = party.size()
	in_run = true
	is_ready = false
	_early.clear()


# Called whenever this player is back in the lobby. The others may still be in the run.
func enter_lobby() -> void:
	in_run = false
	_early.clear()
	if hosting:
		_take_out_of_run(HOST_ID)
	elif is_together():
		party.erase(my_id())
		_receive.rpc_id(HOST_ID, 0, false, &"lobby", [])


# Messages --------------------------------------------------------------------

# To everyone else in this run.
func tell(message: StringName, args: Array = []) -> void:
	if not shares_run():
		return
	if hosting:
		for id in party:
			if id != HOST_ID:
				_receive.rpc_id(id, HOST_ID, true, message, args)
	else:
		_receive.rpc_id(HOST_ID, 0, true, message, args)


# From a joined player to the host alone.
func tell_host(message: StringName, args: Array = []) -> void:
	if shares_run() and not hosting:
		_receive.rpc_id(HOST_ID, 0, false, message, args)


func stream(kind: StringName, data: Array) -> void:
	if not shares_run():
		return
	if hosting:
		for id in party:
			if id != HOST_ID:
				_receive_stream.rpc_id(id, HOST_ID, kind, data)
	else:
		_receive_stream.rpc_id(HOST_ID, 0, kind, data)


# `from` is only believed when the host says it. `shared` asks the host to pass it on.
@rpc("any_peer", "call_remote", "reliable")
func _receive(from: int, shared: bool, message: StringName, args: Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if hosting:
		if not players.has(sender) or _hear_in_lobby(sender, message, args) or not party.has(sender):
			return
		from = sender
		if shared:
			for id in party:
				if id != sender and id != HOST_ID:
					_receive.rpc_id(id, sender, true, message, args)
	elif sender != HOST_ID or not is_together() or _hear_from_host(message, args):
		return
	if not in_run:
		return
	if not heard.get_connections().is_empty():
		heard.emit(from, message, args)
	elif _early.size() < MAX_EARLY:
		_early.append([from, message, args])


func _hear_in_lobby(sender: int, message: StringName, args: Array) -> bool:
	match message:
		&"tree":
			players[sender] = _player(players[sender]["name"], str(args[0]), players[sender]["ready"])
			_share_roster()
		&"ready":
			players[sender]["ready"] = bool(args[0])
			_share_roster()
		&"lobby":
			_take_out_of_run(sender)
		_:
			return false
	return true


func _hear_from_host(message: StringName, args: Array) -> bool:
	match message:
		&"roster":
			_take_roster(args[0], args[1])
		&"run":
			_take_run(args)
		_:
			return false
	return true


func deliver_early() -> void:
	var waiting := _early.duplicate()
	_early.clear()
	for entry in waiting:
		heard.emit(entry[0], entry[1], entry[2])


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _receive_stream(from: int, kind: StringName, data: Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if hosting:
		if not party.has(sender):
			return
		from = sender
		for id in party:
			if id != sender and id != HOST_ID:
				_receive_stream.rpc_id(id, sender, kind, data)
	elif sender != HOST_ID:
		return
	if in_run:
		streamed.emit(from, kind, data)

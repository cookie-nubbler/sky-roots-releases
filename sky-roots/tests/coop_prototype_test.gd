extends SceneTree

# Plays a shared run with several copies of the game on this computer. This one hosts and
# starts the others, which join and do what they are told through the Remote node.
#
# The parts do not need each other. "-- --part=flow" (or bugs, ending, four) runs only one, so
# they can run side by side. Without it they run one after another.

const PARTS := {"flow": 24917, "bugs": 24918, "ending": 24919, "four": 24920}
const GUESTS := {"flow": ["Fern"], "bugs": ["Fern"], "ending": ["Fern"], "four": ["Fern", "Ivy", "Reed"]}
# What a joined game says with its exit code once it is alone again.
const TURNED_AWAY := 3
const RUN_ABANDONED := 4
const NOT_IN_RUN := 5
const LOBBY := "res://scenes/lobby_prototype.tscn"
const ROOMS := "RoomsView/RoomsViewport/UndergroundRoomsPrototype"
const WAIT_LIMIT := 12.0


# The same node in both games. The host calls a function of its Remote and waits for the answer.
class Remote:
	extends Node

	signal answered(value: Variant)
	var game: SceneTree

	@rpc("any_peer", "call_remote", "reliable")
	func ask(function: String, args: Array) -> void:
		answer.rpc(game.callv(function, args))

	@rpc("any_peer", "call_remote", "reliable")
	func answer(value: Variant) -> void:
		answered.emit(value)


var coop: Node
var remote: Remote
var guest_pids: Dictionary = {}
var is_guest := false
var failed := false
var part := ""
var my_name := "Moss"


func _initialize() -> void:
	is_guest = OS.get_cmdline_user_args().has("guest")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.trim_prefix("--part=")
		elif argument.begins_with("--name="):
			my_name = argument.trim_prefix("--name=")
	_begin.call_deferred()


func _begin() -> void:
	coop = root.get_node("Coop")
	remote = Remote.new()
	remote.name = "Remote"
	remote.game = self
	remote.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(remote)
	if is_guest:
		change_scene_to_file(LOBBY)
		await process_frame
		await process_frame
		coop.set("my_name", my_name)
		coop.connect("closed", func() -> void:
			await create_timer(0.3).timeout
			var here := rooms()
			quit(RUN_ABANDONED if here != null and here.get("run_outcome") == "abandoned" else NOT_IN_RUN)
		)
		coop.connect("changed", func() -> void:
			if "full" in coop.get("problem"):
				quit(TURNED_AWAY)
		)
		await create_timer(0.3).timeout
		coop.call("join_directly", "127.0.0.1", PARTS[part])
		# Never outlives a host that broke off.
		await create_timer(50.0).timeout
		quit(1)
		return
	for next_part: String in PARTS.keys() if part == "" else [part]:
		if not failed:
			await _play_part(next_part)
	if not failed:
		print("Co-op prototype checks passed.")
	quit(1 if failed else 0)


func _play_part(next_part: String) -> void:
	paused = false
	change_scene_to_file(LOBBY)
	await process_frame
	await process_frame
	coop.set("my_name", my_name)
	coop.call("host_directly", PARTS[next_part])
	guest_pids.clear()
	for guest_name: String in GUESTS[next_part]:
		add_guest(guest_name, next_part)
	if await _start_together():
		match next_part:
			"flow":
				await _check_flow()
			"bugs":
				await _meet_every_bug()
			"ending":
				await _check_ending()
			"four":
				await _check_four()
	for pid: int in guest_pids.values():
		if OS.is_process_running(pid):
			OS.kill(pid)
	coop.call("leave")


func add_guest(guest_name: String, in_part: String) -> void:
	guest_pids[guest_name] = OS.create_process(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/coop_prototype_test.gd", "--", "guest", "--part=" + in_part, "--name=" + guest_name,
	])


# Things that either game can be asked to do or tell ------------------------

func rooms() -> Node:
	return current_scene.get_node_or_null(ROOMS) if current_scene != null else null


func room_state() -> Dictionary:
	var here := rooms()
	if here == null:
		return {}
	var room: Dictionary = here.get("rooms")[here.get("current_room_index")]
	var bugs := {}
	for bug in here.call("get_children"):
		if bug is PrototypeEnemy and not bug.is_queued_for_deletion():
			bugs[bug.net_id] = [bug.position, bug.current_health, bug.stats.max_health, bug.puppet, bug.base_stats.display_name]
	var partners := {}
	if here.get("coop") != null:
		for partner in here.get("coop").partners.values():
			partners[partner.partner_name] = [partner.player_position, partner.fallen, partner.current_health]
	return {
		"room": here.get("current_room_index"), "floor": here.get("floor_number"), "cleared": room["cleared"],
		"layout": hash(here.get("rooms").map(func(each: Dictionary) -> Array: return [each["size"], each["special_type"], each["enemy_positions"], each["doors"]])),
		"bugs": bugs, "leaf": here.get("player_position"), "health": here.get("current_health"),
		"max_health": here.get("stats").max_health, "fallen": here.get("fallen"),
		"complete": here.get("run_complete"), "outcome": here.get("run_outcome"),
		"choosing_floor": here.get("floor_choice_pending"), "alone": here.get("coop") == null,
		"partners": partners,
		"paused": paused, "note": here.call("_status_text"),
	}


func press_start() -> void:
	current_scene.call("_start_run")


func start_text() -> String:
	var button := current_scene.get_node_or_null("StartRunButton") as Button
	return button.text if button != null else ""


func protect(on: bool) -> void:
	rooms().set("debug_invincible", on)


func put_leaf(spot: Vector2) -> void:
	rooms().set("player_position", spot)


func hit_bug(net_id: int, amount: int) -> void:
	var here := rooms()
	for bug in here.call("get_children"):
		if bug is PrototypeEnemy and bug.net_id == net_id:
			here.call("hurt", bug, amount)


func swing() -> void:
	rooms().call("_start_combo_swing", true)


func drop_leaf() -> void:
	protect(false)
	rooms().set("invulnerable_timer", 0.0)
	rooms().call("take_damage", 9999)


func wound(amount: int) -> void:
	rooms().set("current_health", rooms().get("current_health") - amount)


# This leaf's trap bites a bug, with the leaf standing right on it.
func bite_bug(net_id: int) -> void:
	var here := rooms()
	here.get("family_combat").set_counts({"flytrap": 5})
	for bug in here.call("get_children"):
		if bug is PrototypeEnemy and bug.net_id == net_id:
			put_leaf(bug.position)
			here.get("family_combat").call("_bite", bug)


# How many traps of the first partner this game shows.
func partner_traps() -> int:
	var partner: Node = rooms().get("coop").partners.values()[0]
	return partner.get("family_combat").traps.size()


func press_door_key() -> void:
	rooms().call("_try_enter_door")


# There is no scene for a moment while the game changes to another one.
func skip_choices() -> bool:
	var panel: Node = current_scene.get("level_up_panel") if current_scene != null else null
	if panel != null and panel.get("visible"):
		panel.call("skip")
	return panel == null or not panel.get("visible")


func pick_floor(option: int) -> void:
	rooms().call("_choose_floor", option)


func open_menu() -> void:
	current_scene.get("run_menus").pause_menu.open()


func close_menu() -> void:
	current_scene.get("run_menus").pause_menu.close()


func press_again() -> void:
	current_scene.get("run_menus").call("_on_again")


func again_text() -> String:
	return current_scene.get("run_menus").end_screen.again_button.text


func press_tree() -> void:
	current_scene.get("run_menus").call("_on_back_to_tree")


func leave_game() -> void:
	# Later, so that the answer still goes out.
	create_timer(0.1).timeout.connect(coop.leave)


# Checks ----------------------------------------------------------------------

func guest(function: String, args: Array = [], who := "Fern") -> Variant:
	var others: Dictionary = coop.get("players")
	for id: int in others:
		if others[id]["name"] == who:
			remote.ask.rpc_id(id, function, args)
			return await remote.answered
	check(false, "%s is not connected." % who)
	return {}


func check(condition: bool, message: String) -> bool:
	if not condition and not failed:
		failed = true
		push_error(message)
	return condition


# Waits until a condition on both room states holds. Choices of roots are skipped on the way.
func until(condition: Callable, message: String, keep_choices := false) -> bool:
	var end := Time.get_ticks_msec() + int(WAIT_LIMIT * 1000.0)
	while Time.get_ticks_msec() < end:
		if not keep_choices and rooms() != null:
			skip_choices()
			await guest("skip_choices")
		var here := room_state()
		var there: Dictionary = await guest("room_state")
		if not here.is_empty() and not there.is_empty() and condition.call(here, there):
			return true
		await create_timer(0.05).timeout
	check(false, "%s Host: %s Guest: %s" % [message, room_state(), await guest("room_state")])
	return false


# The same for every player in the run. The condition gets the room states by name.
func until_all(condition: Callable, message: String, keep_choices := false) -> bool:
	var end := Time.get_ticks_msec() + int(WAIT_LIMIT * 1000.0)
	var states := {}
	while Time.get_ticks_msec() < end and not failed:
		if not keep_choices:
			skip_choices()
		states = {my_name: room_state()}
		for id: int in coop.get("party"):
			if id != 1:
				var who: String = coop.get("players")[id]["name"]
				if not keep_choices:
					await guest("skip_choices", [], who)
				states[who] = await guest("room_state", [], who)
		if not states.values().has({}) and condition.call(states):
			return true
		await create_timer(0.05).timeout
	check(false, "%s %s" % [message, states])
	return false


func every(states: Dictionary, condition: Callable) -> bool:
	return states.values().all(condition)


# Defeats every wave of this room with hits from one of the two games.
func win_room(by_guest: bool) -> bool:
	var end := Time.get_ticks_msec() + int(WAIT_LIMIT * 1000.0)
	while Time.get_ticks_msec() < end and not room_state()["cleared"]:
		for net_id: int in room_state()["bugs"]:
			if by_guest:
				await guest("hit_bug", [net_id, 5000])
			else:
				hit_bug(net_id, 5000)
		await create_timer(0.05).timeout
	return await until(func(here: Dictionary, there: Dictionary) -> bool:
		return here["cleared"] and there["cleared"] and here["bugs"].is_empty() and there["bugs"].is_empty() and not here["paused"] and not there["paused"],
		"A won room should be won, and free to walk in, for both players."
	)


func _start_together() -> bool:
	var end := Time.get_ticks_msec() + int(WAIT_LIMIT * 1000.0)
	while coop.get("players").size() < guest_pids.size() and Time.get_ticks_msec() < end:
		await create_timer(0.05).timeout
	if not check(coop.get("players").size() == guest_pids.size(), "The games should find each other."):
		return false
	var names: Array = coop.get("players").values().map(func(player: Dictionary) -> String: return player["name"])
	names.sort()
	check(names == guest_pids.keys(), "The host should learn the joined players' names.")

	# The lobby: the host waits for the friend to be ready.
	check(start_text() == ("Waiting for Fern" if names.size() == 1 else "Waiting for 3 others"), "The host should wait for the friends.")
	for guest_name: String in names:
		press_start()
		check(rooms() == null and not coop.get("in_run"), "The host cannot start before everyone is ready.")
		await guest("press_start", [], guest_name)
		await create_timer(0.1).timeout
	check(start_text() == "Start together", "The host may start once the friend is ready.")
	press_start()

	# Both computers build the same floor, and meet the same bugs.
	if not await until(func(here: Dictionary, there: Dictionary) -> bool:
		return not here["bugs"].is_empty() and here["bugs"].size() == there["bugs"].size(),
		"Both players should meet the first room's bugs."
	):
		return false
	protect(true)
	await guest("protect", [true])
	return not failed


func _check_flow() -> void:
	var here := room_state()
	var there: Dictionary = await guest("room_state")
	check(here["layout"] == there["layout"], "Both computers should build the same floor.")
	check(here["bugs"].size() == 5, "The first room should hold one bug more than alone.")
	for net_id: int in here["bugs"]:
		check(there["bugs"].has(net_id) and there["bugs"][net_id][3] and not here["bugs"][net_id][3], "The host's bugs should be puppets for the friend.")
		check(there["bugs"][net_id][2] == here["bugs"][net_id][2], "Both should see the same bug health.")
	check(here["leaf"] != there["leaf"], "The leaves should not start inside each other.")

	# Leaves and bugs move alike in both games.
	put_leaf(Vector2(-200.0, 60.0))
	await guest("put_leaf", [Vector2(200.0, 60.0)])
	await create_timer(1.2).timeout
	here = room_state()
	there = await guest("room_state")
	check(here["partners"]["Fern"][0].distance_to(there["leaf"]) < 12.0, "The host should see where the friend is.")
	check(there["partners"]["Moss"][0].distance_to(here["leaf"]) < 12.0, "The friend should see where the host is.")
	for net_id: int in here["bugs"]:
		if there["bugs"].has(net_id):
			check(here["bugs"][net_id][0].distance_to(there["bugs"][net_id][0]) < 45.0, "Bugs should be in the same place in both games.")

	# A hit by the friend counts on the host's computer.
	var struck: int = here["bugs"].keys()[0]
	var health_before: int = here["bugs"][struck][1]
	await guest("hit_bug", [struck, 7])
	await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return host_side["bugs"][struck][1] == health_before - 7 and guest_side["bugs"][struck][1] == health_before - 7,
		"The friend's hit should hurt the bug in both games."
	)
	swing()
	await guest("swing")

	# A trap shows in both games. Its kill heals the closest leaf, here the friend's.
	rooms().get("family_combat").set_counts({"flytrap": 5})
	rooms().get("acted").emit(&"trap", [Vector2(-200.0, 60.0)])
	await guest("wound", [10])
	var hurt_health: int = (await guest("room_state"))["health"]
	rooms().call("heal_nearest", Vector2(190.0, 60.0), 1)
	await create_timer(0.4).timeout
	check((await guest("room_state"))["health"] == hurt_health + 1, "A trap's kill should heal the friend who stands closest.")
	check(await guest("partner_traps") == 1, "The friend should see the host's trap.")
	rooms().get("family_combat").set_counts({})
	# The friend's own trap: the bug dies on this computer, and the friend hears it a moment later.
	put_leaf(Vector2(-330.0, 150.0))
	for bug in rooms().call("get_children"):
		if bug is PrototypeEnemy and bug.net_id == struck:
			bug.current_health = 1
	await guest("bite_bug", [struck])
	await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return not host_side["bugs"].has(struck) and guest_side["health"] == hurt_health + 2,
		"A bug that dies of the friend's trap should heal the friend."
	)

	# A fallen leaf waits, and returns at half health once its partner wins the room.
	await guest("drop_leaf")
	await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return guest_side["fallen"] and host_side["partners"]["Fern"][1] and not host_side["complete"],
		"The run should go on while one leaf stands."
	)
	await create_timer(0.3).timeout
	for bug in rooms().call("get_children"):
		if bug is PrototypeEnemy:
			check(bug.player == rooms(), "Bugs should leave a fallen leaf alone.")
	if not await win_room(false):
		return
	there = await guest("room_state")
	check(not there["fallen"] and there["health"] >= ceili(there["max_health"] * 0.5), "The fallen leaf should return at half health.")
	check(not room_state()["partners"]["Fern"][1], "The host should see the friend's leaf return.")
	await guest("protect", [true])

	# Doors need both players.
	var door: Dictionary = rooms().get("rooms")[0]["doors"][0]
	put_leaf(rooms().call("_door_position", door, rooms().get("rooms")[0]) * 0.94)
	await create_timer(0.1).timeout
	press_door_key()
	await create_timer(0.3).timeout
	check(room_state()["room"] == 0, "One player alone should not leave the room.")
	there = await guest("room_state")
	check("WANTS TO GO" in there["note"], "The friend should see where the host wants to go: %s" % there["note"])
	await guest("press_door_key")
	if not await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return host_side["room"] == int(door["target"]) and guest_side["room"] == host_side["room"] and (host_side["cleared"] or host_side["bugs"].size() == guest_side["bugs"].size() and not host_side["bugs"].is_empty()),
		"Both players should go through the door together."
	):
		return

	# The friend can win a room too, and a root choice holds both games.
	if not await win_room(true):
		return
	current_scene.call("gain_level")
	await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return host_side["paused"] and guest_side["paused"],
		"Choosing a root should hold both games.", true
	)
	await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return not host_side["paused"] and not guest_side["paused"],
		"Both games should go on after the choice."
	)

	# So does either player's menu.
	await guest("open_menu")
	await create_timer(0.3).timeout
	check(paused, "The friend's menu should hold the host's game.")
	await guest("close_menu")
	await create_timer(0.3).timeout
	check(not paused, "Closing it should let the host's game go on.")

	# The stairs: both agree, and either one picks the floor.
	rooms().call("travel", "exit", 0)
	await guest("open_floor_map")
	await guest("pick_floor", [0])
	if not await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return host_side["floor"] == 2 and guest_side["floor"] == 2 and host_side["layout"] == guest_side["layout"] and not host_side["bugs"].is_empty() and host_side["bugs"].size() == guest_side["bugs"].size(),
		"Both players should reach the same second floor."
	):
		return

	# Who goes to the tree after a run brings the group back to the lobby, still connected.
	drop_leaf()
	await guest("drop_leaf")
	await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return host_side["complete"] and guest_side["complete"], "The run should end when both have fallen."
	)
	await create_timer(1.6).timeout
	press_again()
	await guest("press_tree")
	await create_timer(1.5).timeout
	check(room_state()["complete"] and again_text() == "Fern went to the tree", "The host should learn that the friend went to the tree.")
	press_tree()
	await create_timer(1.5).timeout
	check(start_text() == "Waiting for Fern", "The two should meet in the lobby again.")
	await guest("press_start")
	await create_timer(0.1).timeout
	press_start()
	await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return host_side["layout"] == guest_side["layout"] and host_side["bugs"].size() == 5 and guest_side["bugs"].size() == 5,
		"The two should start another run from the lobby."
	)


func _check_ending() -> void:
	# The run ends only when both have fallen, and both must want another one.
	drop_leaf()
	await create_timer(0.3).timeout
	check(not room_state()["complete"], "One fallen leaf should not end the run.")
	await guest("drop_leaf")
	await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return host_side["outcome"] == "death" and guest_side["outcome"] == "death",
		"The run should end for both when both have fallen."
	)
	await create_timer(1.6).timeout
	press_again()
	await create_timer(0.3).timeout
	check(room_state()["complete"], "One player alone should not start again.")
	await guest("press_again")
	if not await until(func(host_side: Dictionary, guest_side: Dictionary) -> bool:
		return not host_side["complete"] and not guest_side["complete"] and host_side["floor"] == 1 and host_side["layout"] == guest_side["layout"] and host_side["bugs"].size() == 5 and guest_side["bugs"].size() == 5,
		"Both players should start again together."
	):
		return

	# A friend who leaves does not end the host's run.
	protect(true)
	await guest("leave_game")
	await create_timer(1.0).timeout
	var here := room_state()
	check(here["alone"] and not here["complete"] and here["bugs"].size() == 5, "The host should go on alone.")
	check(coop.get("state") == 1, "The host's game should stay open for the friend.")


func open_floor_map() -> void:
	rooms().call("travel", "exit", 0)


func _meet_every_bug() -> void:
	var here := rooms()
	here.call("_clear_active_enemies")
	await create_timer(0.2).timeout
	var kinds: Array = here.call("_bug_kinds")
	for index in range(kinds.size() - 2):
		# The antlion waits in the middle, where both leaves pass its pit.
		var spot := Vector2(260.0, 130.0) * Vector2.from_angle(TAU * index / (kinds.size() - 2))
		here.call("_spawn_enemy", kinds[index], Vector2.ZERO if kinds[index].display_name == "Antlion" else spot, false, index + 1, 0)
	for boss_id: String in ["centipede", "borer"]:
		here.get("rooms")[here.get("current_room_index")]["boss"] = boss_id
		here.call("_spawn_boss")
	here.get("active_boss").call("take_damage", 1)
	var seen := {}
	for bug in here.call("get_children"):
		if bug is PrototypeEnemy:
			# Impatient bugs show their attacks sooner.
			bug.stats.attack_interval = 0.6
			bug.attack_cooldown = 0.0
			bug.acted.connect(func(method: StringName, _args: Array) -> void: seen[method] = true)
	for step in range(12):
		put_leaf(Vector2(-90.0, 0.0).rotated(step * 0.7))
		await guest("put_leaf", [Vector2(120.0, 0.0).rotated(step * 0.7)])
		await create_timer(0.5).timeout
	for needed: StringName in [&"_bite", &"_throw_silk", &"_drop_patch", &"_close_jaws", &"_sing"]:
		check(seen.has(needed), "A bug should have used %s on two leaves. Seen: %s" % [needed, seen.keys()])
	check(seen.has(&"_slam") or seen.has(&"_break_ground") or seen.has(&"_hit_ground"), "The Borer should fight two leaves. Seen: %s" % [seen.keys()])


func _check_four() -> void:
	var everyone := ["Moss", "Fern", "Ivy", "Reed"]
	if not await until_all(func(states: Dictionary) -> bool:
		return states.size() == 4 and every(states, func(state: Dictionary) -> bool: return state["bugs"].size() == 7),
		"Four players should meet three bugs more than one."
	):
		return
	for who: String in everyone.slice(1):
		await guest("protect", [true], who)
	var layout: int = room_state()["layout"]
	for bug in rooms().call("get_children"):
		if bug is PrototypeEnemy:
			check(bug.stats.max_health == roundi(bug.base_stats.max_health * 2.8), "Bugs should have 60% more health for each extra leaf.")

	# Everyone sees everyone, also two players who are not connected to each other.
	put_leaf(Vector2(-210.0, 60.0))
	await guest("put_leaf", [Vector2(-70.0, 60.0)], "Fern")
	await guest("put_leaf", [Vector2(70.0, 60.0)], "Ivy")
	await guest("put_leaf", [Vector2(210.0, 60.0)], "Reed")
	await until_all(func(states: Dictionary) -> bool:
		for who: String in everyone:
			for other: String in everyone:
				if who != other and states[who]["partners"][other][0].distance_to(states[other]["leaf"]) > 12.0:
					return false
		return every(states, func(state: Dictionary) -> bool: return state["layout"] == layout),
		"Every player should see where the others are, on the same floor."
	)
	var struck: int = room_state()["bugs"].keys()[0]
	var health_before: int = room_state()["bugs"][struck][1]
	await guest("hit_bug", [struck, 7], "Ivy")
	await until_all(func(states: Dictionary) -> bool:
		return every(states, func(state: Dictionary) -> bool: return state["bugs"][struck][1] == health_before - 7),
		"A joined player's hit should hurt the bug in every game."
	)

	# The run goes on while one leaf stands, and then everyone returns.
	drop_leaf()
	await guest("drop_leaf", [], "Fern")
	await guest("drop_leaf", [], "Ivy")
	await until_all(func(states: Dictionary) -> bool:
		return states["Moss"]["fallen"] and states["Reed"]["partners"]["Ivy"][1] and states["Reed"]["partners"]["Fern"][1] and not states["Reed"]["complete"],
		"The run should go on while one of four leaves stands."
	)
	await create_timer(0.2).timeout
	for bug in rooms().call("get_children"):
		if bug is PrototypeEnemy:
			check(bug.player != rooms() and bug.player.partner_name == "Reed", "Bugs should hunt the leaf that stands.")
	check(rooms().get("camera").position.distance_to(room_state()["partners"]["Reed"][0]) < 40.0, "A fallen player should look at the leaf that stands.")
	var end := Time.get_ticks_msec() + int(WAIT_LIMIT * 1000.0)
	while Time.get_ticks_msec() < end and not room_state()["cleared"]:
		for net_id: int in room_state()["bugs"]:
			await guest("hit_bug", [net_id, 5000], "Reed")
		await create_timer(0.05).timeout
	await until_all(func(states: Dictionary) -> bool:
		return every(states, func(state: Dictionary) -> bool:
			return (
				state["cleared"] and not state["fallen"] and not state["paused"] and state["health"] * 2 >= state["max_health"]
				and state["partners"].values().all(func(partner: Array) -> bool: return not partner[1])
			)),
		"Every fallen leaf should return when the room is won."
	)
	protect(true)
	for who: String in everyone.slice(1):
		await guest("protect", [true], who)

	# A door needs all four.
	var door: Dictionary = rooms().get("rooms")[0]["doors"][0]
	await guest("put_leaf", [rooms().call("_door_position", door, rooms().get("rooms")[0]) * 0.94], "Reed")
	await create_timer(0.1).timeout
	for who: String in ["Reed", "Fern", "Ivy"]:
		await guest("press_door_key", [], who)
		await create_timer(0.15).timeout
		check(room_state()["room"] == 0, "Nobody should leave before all four agree.")
	check("REED WANTS TO GO" in room_state()["note"], "The host should see who asked: %s" % room_state()["note"])
	check("WAITING FOR MOSS" in (await guest("room_state", [], "Ivy"))["note"], "Who agreed should see who is missing.")
	press_door_key()
	if not await until_all(func(states: Dictionary) -> bool:
		return every(states, func(state: Dictionary) -> bool: return state["room"] == int(door["target"])),
		"All four should go through the door together."
	):
		return

	# Someone who leaves with the menu open neither ends the run nor holds it.
	await guest("open_menu", [], "Reed")
	await until_all(func(states: Dictionary) -> bool:
		return every(states, func(state: Dictionary) -> bool: return state["paused"]), "One menu should hold all four games.", true
	)
	await guest("leave_game", [], "Reed")
	await until_all(func(states: Dictionary) -> bool:
		return states.size() == 3 and every(states, func(state: Dictionary) -> bool:
			return state["partners"].size() == 2 and not state["paused"] and not state["complete"]),
		"The other three should go on."
	)

	# A friend who comes late waits in the lobby, and there is no room for a fifth.
	add_guest("Sage", "four")
	end = Time.get_ticks_msec() + int(WAIT_LIMIT * 1000.0)
	while coop.get("players").size() < 3 and Time.get_ticks_msec() < end:
		await create_timer(0.05).timeout
	check(await guest("start_text", [], "Sage") == "Ready", "Who comes late should wait in the lobby.")
	check(room_state()["partners"].size() == 2, "Who comes late should not be in the run.")
	add_guest("Thorn", "four")
	while OS.is_process_running(guest_pids["Thorn"]) and Time.get_ticks_msec() < end:
		await create_timer(0.05).timeout
	check(OS.get_process_exit_code(guest_pids["Thorn"]) == TURNED_AWAY, "A fifth player should be told that the game is full.")
	check(coop.get("players").size() == 3, "A fifth player should not get in.")

	# The run ends when the last of them falls, and starts again when all want it.
	drop_leaf()
	await guest("drop_leaf", [], "Fern")
	await create_timer(0.2).timeout
	check(not room_state()["complete"], "The run should not end before the last leaf falls.")
	await guest("drop_leaf", [], "Ivy")
	await until_all(func(states: Dictionary) -> bool:
		return every(states, func(state: Dictionary) -> bool: return state["outcome"] == "death"), "The run should end for all three."
	)
	await create_timer(1.6).timeout
	press_again()
	check(again_text() == "Waiting for 2 others", "The host should wait for two answers: %s" % again_text())
	await guest("press_again", [], "Fern")
	await create_timer(0.2).timeout
	check(again_text() == "Waiting for Ivy" and room_state()["complete"], "The host should wait for the last answer: %s" % again_text())
	await guest("press_again", [], "Ivy")
	if not await until_all(func(states: Dictionary) -> bool:
		return every(states, func(state: Dictionary) -> bool:
			return not state["complete"] and state["bugs"].size() == 6 and state["layout"] == states["Moss"]["layout"]),
		"The three should start again, with one bug less than four had."
	):
		return

	# Without the host the run is over for the others, who still get their fertilizer.
	coop.call("leave")
	check(room_state()["outcome"] == "abandoned", "The host's run should end when the host leaves.")
	end = Time.get_ticks_msec() + int(WAIT_LIMIT * 1000.0)
	for who: String in ["Fern", "Ivy"]:
		while OS.is_process_running(guest_pids[who]) and Time.get_ticks_msec() < end:
			await create_timer(0.05).timeout
		check(OS.get_process_exit_code(guest_pids[who]) == RUN_ABANDONED, "%s's run should end when the host leaves." % who)

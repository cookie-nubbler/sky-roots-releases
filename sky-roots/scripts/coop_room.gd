extends Node

# Keeps every copy of a shared run alike. Only exists in co-op, as a child of the room
# (underground_rooms_prototype.gd), and talks through the Coop autoload.
#
# - All computers build the same floors from one seed.
# - The host moves the bugs, counts their health and decides when a room is won. The joined
#   players see puppets of them and send the host each hit.
# - Each computer decides alone whether its own leaf was hit, so dodging does not depend on
#   how far apart the players are.
# - A door, the stairs or a jump on the map need everyone: one asks, the others agree.
#
# Players are known by the number of their connection (`id`). The host's is Coop.HOST_ID.

const PartnerLeaf := preload("res://scripts/partner_leaf.gd")
const ScreenTransition := preload("res://scripts/screen_transition.gd")
const GameSettings := preload("res://scripts/game_settings.gd")
const Rooms := preload("res://scripts/underground_rooms_prototype.gd")

const LEAF_INTERVAL := 1.0 / 30.0
const BUG_INTERVAL := 1.0 / 20.0
# A snapshot has to fit one network packet, so a full room takes several.
const BUGS_PER_SNAPSHOT := 5
const BUILD_INTERVAL := 0.5
# A fallen leaf comes back with this share of its health.
const RETURN_HEALTH := 0.5
const RETURN_INVULNERABILITY := 1.2
const PLAN_TIME := 12.0
# A bug turns to another leaf only when that one is clearly closer.
const RETARGET_SHARE := 0.8
# How far apart the leaves arrive.
const SIDE_STEP := 46.0
const NOTICE_TIME := 4.0
const MAX_HIT := 100000
const MAX_HEAL := 5
# How many arguments each message has. Anything else is dropped.
const MESSAGES := {
	&"arrived": 1, &"build": 1, &"did": 2, &"fell": 0, &"rose": 0, &"hold": 1, &"again": 0,
	&"heal": 2,
	# From a joined player to the host.
	&"hit": 4, &"freeze": 2, &"stun": 2, &"thaw": 1, &"parried": 1, &"press": 2, &"floor": 1,
	# From the host.
	&"bug": 8, &"act": 3, &"died": 1, &"wave": 3, &"cleared": 0, &"plan": 4, &"travel": 2,
	&"descend": 2, &"ended": 1, &"restart": 2,
}
const TO_HOST: Array[StringName] = [&"hit", &"freeze", &"stun", &"thaw", &"parried", &"press", &"floor"]
const FROM_HOST: Array[StringName] = [
	&"bug", &"act", &"died", &"wave", &"cleared", &"plan", &"travel", &"descend", &"ended", &"restart",
]

var rooms: Rooms
# run_menus.gd, once it is ready.
var menus: Node
var hosting := false
var my_id := 0
# Everyone who started the run, in the same order for all. Gives each a place and a color.
var seats: Array[int] = []
# The other leaves by player.
var partners: Dictionary = {}
# Counts the rooms entered, here and by each partner. The host lets the bugs out once all
# counts match.
var place := 0
var partner_places: Dictionary = {}
var room_filled := false
# Bugs of this room by the number all computers know them by.
var bugs: Dictionary = {}
var next_bug_id := 1
# Where the group is asked to go: {"kind", "id", "by", "agreed", "time"}, or empty. The host
# decides; the others only show it.
var plan: Dictionary = {}
# The players who want another run.
var wanting_again: Array[int] = []
# Set once someone went to the tree after the run, because then all have to.
var group_goes_home := false
# Why the game is held still: "menu", "choice" or "". For partners only what holds it.
var my_hold := ""
var partner_holds: Dictionary = {}
var notice: Label
var notice_time := 0.0

# The leaf that a fallen player looks at.
var _watched: PartnerLeaf
var _greeted: Array[int] = []
var _leaf_wait := 0.0
var _bug_wait := 0.0
var _build_wait := 0.0
var _told_build: Dictionary = {}


# Called by the room once this node is its child.
func set_up() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hosting = Coop.hosting
	my_id = Coop.my_id()
	seats = Coop.party.duplicate()
	for id in seats:
		if id != my_id:
			_add_partner(id)
	_greeted.assign(Coop.players.keys())
	rooms.acted.connect(func(action: StringName, args: Array) -> void: Coop.tell(&"did", [action, args]))
	Coop.heard.connect(_on_heard)
	Coop.streamed.connect(_on_streamed)
	Coop.left_run.connect(_on_left_run)
	Coop.closed.connect(_on_closed)
	Coop.changed.connect(_greet_newcomers)
	Coop.deliver_early()


func _add_partner(id: int) -> void:
	var known: Dictionary = Coop.players[id]
	var partner := PartnerLeaf.new()
	partner.name = "Partner%d" % seats.find(id)
	partner.partner_name = Coop.player_label(id)
	partner.name_color = PartnerLeaf.NAME_COLORS[seats.find(id) % PartnerLeaf.NAME_COLORS.size()]
	partner.base_stats = PartnerLeaf.TreeTypes.tree(known["tree"])["base_stats"]
	partner.process_mode = Node.PROCESS_MODE_PAUSABLE
	rooms.add_child(partner)
	partner.apply_tree(known["tree"])
	partners[id] = partner


func _process(delta: float) -> void:
	_share_hold()
	_show_notice(delta)


func _physics_process(delta: float) -> void:
	if rooms.run_complete:
		return
	_build_wait -= delta
	if _build_wait <= 0.0:
		_build_wait = BUILD_INTERVAL
		var build := PartnerLeaf.build_of(rooms)
		if build != _told_build:
			_told_build = build.duplicate(true)
			Coop.tell(&"build", [build])
	_leaf_wait -= delta
	if _leaf_wait <= 0.0:
		_leaf_wait += LEAF_INTERVAL
		Coop.stream(&"leaf", PartnerLeaf.snapshot(rooms))
	if not plan.is_empty():
		plan["time"] -= delta
		if plan["time"] <= 0.0:
			plan.clear()
	if not hosting:
		return
	if not room_filled and place > 0 and _late_ids().is_empty() and not get_tree().paused:
		room_filled = true
		rooms.spawn_room_bugs()
	_pick_targets()
	_bug_wait -= delta
	if _bug_wait <= 0.0 and not get_tree().paused:
		_bug_wait += BUG_INTERVAL
		_send_bugs()


func _exit_tree() -> void:
	if not partner_holds.is_empty() and my_hold == "":
		get_tree().paused = false


# Leaves ------------------------------------------------------------------

func leaf_count() -> int:
	return partners.size() + 1


func _leaf_of(id: int) -> TopDownPlayer:
	return partners.get(id, rooms)


func _standing_leaves() -> Array:
	var standing := partners.values().filter(func(leaf: TopDownPlayer) -> bool: return not leaf.fallen)
	if not rooms.fallen:
		standing.append(rooms)
	return standing


func _closest_leaf(spot: Vector2, leaves: Array) -> TopDownPlayer:
	var closest: TopDownPlayer = null
	for leaf: TopDownPlayer in leaves:
		if closest == null or spot.distance_to(leaf.player_position) < spot.distance_to(closest.player_position):
			closest = leaf
	return closest


func _id_of(leaf: TopDownPlayer) -> int:
	return my_id if leaf == rooms else partners.find_key(leaf)


func _closest_standing(spot: Vector2) -> PartnerLeaf:
	var closest: PartnerLeaf = null
	for partner: PartnerLeaf in partners.values():
		if partner.fallen:
			continue
		if closest == null or spot.distance_to(partner.player_position) < spot.distance_to(closest.player_position):
			closest = partner
	return closest


# A fallen player keeps looking at the same leaf for as long as it stands.
func watched_position() -> Vector2:
	if _watched == null or _watched.fallen:
		_watched = _closest_standing(rooms.player_position)
	return _watched.player_position if _watched != null else rooms.player_position


# Rooms -------------------------------------------------------------------

# Every computer calls this whenever its leaf enters a room that may hold bugs.
func arrive() -> void:
	place += 1
	room_filled = false
	bugs.clear()
	plan.clear()
	for id: int in partners:
		partners[id].place_at(rooms.player_position - side_step() + _step_of(id))
		partners[id].reset_combat_motion()
	Coop.tell(&"arrived", [place])


# The partners who are not in this room yet.
func _late_ids() -> Array:
	return partners.keys().filter(func(id: int) -> bool: return partner_places.get(id, 0) < place)


# Whether this computer decides when the room is won, and may do so by now.
func decides_room() -> bool:
	return hosting and room_filled


# The leaves arrive side by side.
func side_step(along := Vector2.RIGHT) -> Vector2:
	return _step_of(my_id, along)


func _step_of(id: int, along := Vector2.RIGHT) -> Vector2:
	return along * SIDE_STEP * (seats.find(id) - (seats.size() - 1) * 0.5)


func on_bug_added(bug: PrototypeEnemy, kind: int, spot: Vector2, falls_in: bool, number: int) -> void:
	bug.net_id = next_bug_id
	next_bug_id += 1
	_know_bug(bug)
	bug.acted.connect(func(method: StringName, args: Array) -> void: Coop.tell(&"act", [bug.net_id, method, args]))
	bug.defeated.connect(func() -> void: Coop.tell(&"died", [bug.net_id]))
	Coop.tell(&"bug", [
		bug.net_id, kind, spot, falls_in, number, int(bug.get_meta("encounter_stage")),
		bug.stats.max_health, bug.stats.attack_damage,
	])


# However a bug goes, beaten or left behind, it goes from the list too.
func _know_bug(bug: PrototypeEnemy) -> void:
	bugs[bug.net_id] = bug
	var known_id := bug.net_id
	bug.tree_exiting.connect(func() -> void: bugs.erase(known_id))


func on_wave(room: Dictionary) -> void:
	Coop.tell(&"wave", [room["encounter_stage"], room["stage_enemy_count"], room["reinforcement_waves_spawned"]])


func on_cleared() -> void:
	Coop.tell(&"cleared")


# A joined player's hits, sent to the host --------------------------------

func tell_hit(bug: PrototypeEnemy, amount: int, push: Vector2, interrupt: bool) -> void:
	# Flashes at once, so a hit feels like one before the host has answered.
	bug.hit_flash_timer = 0.16
	Coop.tell_host(&"hit", [bug.net_id, amount, push, interrupt])


func tell_freeze(bug: PrototypeEnemy, duration: float) -> bool:
	if not bug.freeze(duration):
		return false
	bug.puppet_freeze_hold = PrototypeEnemy.PUPPET_FREEZE_HOLD
	Coop.tell_host(&"freeze", [bug.net_id, duration])
	return true


func tell_stun(bug: PrototypeEnemy, duration: float) -> void:
	Coop.tell_host(&"stun", [bug.net_id, duration])


func tell_thaw(bug: PrototypeEnemy) -> void:
	bug.thaw()
	bug.puppet_freeze_hold = PrototypeEnemy.PUPPET_FREEZE_HOLD
	Coop.tell_host(&"thaw", [bug.net_id])


# A friend's flytrap may feed this leaf, and the other way round.
func heal_nearest(spot: Vector2, amount: int) -> void:
	var leaf := _closest_leaf(spot, _standing_leaves())
	if leaf == rooms:
		rooms.gain_health(amount)
	elif leaf != null:
		Coop.tell(&"heal", [_id_of(leaf), amount])


func tell_parried(bug: PrototypeEnemy) -> void:
	Coop.tell_host(&"parried", [bug.net_id])


# Travelling together -----------------------------------------------------

# Whether pressing the door key now follows someone else's plan.
func accept_wish() -> bool:
	if plan.is_empty() or plan["agreed"].has(my_id) or not rooms.room_is_safe():
		return false
	wish("", 0)
	return true


func wish(kind: String, id: int) -> void:
	if hosting:
		_press(my_id, kind, id)
	else:
		Coop.tell_host(&"press", [kind, id])


# The first press makes a plan, and every other player's press agrees to it. Who made a plan
# may still change it while nobody has agreed.
func _press(from: int, kind: String, id: int) -> void:
	if not rooms.room_is_safe() or rooms.floor_choice_pending or rooms.run_complete:
		return
	var agreed: Array = plan["agreed"] if not plan.is_empty() else []
	if agreed.is_empty() or (agreed.size() == 1 and agreed.has(from)):
		if not kind in ["exit", "door", "room"]:
			return
		_set_plan(kind, id, from, [from])
	elif not agreed.has(from):
		_set_plan(plan["kind"], plan["id"], plan["by"], agreed + [from])
	else:
		return
	Coop.tell(&"plan", [plan["kind"], plan["id"], plan["by"], plan["agreed"]])
	_travel_if_agreed()


func _set_plan(kind: String, id: int, by: int, agreed: Array) -> void:
	if plan.is_empty() and by != my_id:
		rooms.play_sound("parry")
	plan = {"kind": kind, "id": id, "by": by, "agreed": agreed, "time": PLAN_TIME}


func _undecided_ids() -> Array:
	return partners.keys().filter(func(id: int) -> bool: return not plan["agreed"].has(id))


func _travel_if_agreed() -> void:
	if not hosting or plan.is_empty() or not plan["agreed"].has(my_id) or not _undecided_ids().is_empty():
		return
	var kind: String = plan["kind"]
	var id: int = plan["id"]
	Coop.tell(&"travel", [kind, id])
	_travel(kind, id)


func _travel(kind: String, id: int) -> void:
	plan.clear()
	rooms.travel(kind, id)


# Anyone may pick the next floor; the first pick counts.
func choose_floor(option_index: int) -> void:
	if not hosting:
		Coop.tell_host(&"floor", [option_index])
	elif rooms.floor_choice_pending and rooms.digging_option < 0 and option_index in rooms._floor_web_option_indices(rooms.floor_number):
		Coop.tell(&"descend", [option_index, leaf_count()])
		_descend(option_index, leaf_count())


func _descend(option_index: int, for_leaves: int) -> void:
	rooms.party_size = for_leaves
	rooms._begin_descent(option_index)


# Falling and returning ---------------------------------------------------

func fall() -> void:
	rooms.lie_down()
	Coop.tell(&"fell")
	# Something that was still flying when the room was won.
	if rooms.room_is_safe():
		get_up()
	else:
		_end_if_all_fell()


func get_up() -> void:
	var beside := _closest_standing(rooms.player_position)
	var spot := beside.player_position if beside != null else rooms.player_position
	rooms.stand_up(spot + side_step(), RETURN_HEALTH, RETURN_INVULNERABILITY)
	Coop.tell(&"rose")


func _end_if_all_fell() -> void:
	if hosting and rooms.fallen and _closest_standing(Vector2.ZERO) == null and not rooms.run_complete:
		Coop.tell(&"ended", ["death"])
		rooms._finish_run("death")


# Bugs, on the host -------------------------------------------------------

func _pick_targets() -> void:
	var standing := _standing_leaves()
	for bug: PrototypeEnemy in bugs.values():
		var closest := _closest_leaf(bug.position, standing)
		if closest == null or closest == bug.player:
			continue
		if bug.player.fallen:
			bug.player = closest
		elif not bug.windup_active and not bug.dash_active:
			var here := bug.position.distance_to(bug.player.player_position)
			if bug.position.distance_to(closest.player_position) < here * RETARGET_SHARE:
				bug.player = closest


func _send_bugs() -> void:
	if bugs.is_empty():
		return
	var states: Array = []
	for id: int in bugs:
		var bug: PrototypeEnemy = bugs[id]
		states.append([id, bug.position, _id_of(bug.player), bug.net_state()])
		if states.size() == BUGS_PER_SNAPSHOT:
			Coop.stream(&"bugs", states)
			states = []
	if not states.is_empty():
		Coop.stream(&"bugs", states)


func partner_stops(point: Vector2, radius: float) -> bool:
	for partner: PartnerLeaf in partners.values():
		if (
			not partner.fallen and partner.invulnerable_timer <= 0.0
			and point.distance_to(partner.player_position) <= radius
		):
			return true
	return false


# Hearing from the others -------------------------------------------------

func _on_streamed(from: int, kind: StringName, data: Array) -> void:
	if rooms.run_complete:
		return
	match kind:
		&"leaf":
			# Not from the room before or after this one.
			if partners.has(from) and partner_places.get(from, 0) == place:
				partners[from].follow(data)
		&"bugs":
			if from != Coop.HOST_ID:
				return
			for entry: Array in data:
				var bug: PrototypeEnemy = bugs.get(entry[0])
				if bug != null:
					bug.player = _leaf_of(int(entry[2]))
					bug.apply_net_state(entry[1], entry[3], BUG_INTERVAL)


func _on_heard(from: int, message: StringName, args: Array) -> void:
	if args.size() != MESSAGES.get(message, -1) or not partners.has(from):
		return
	if (message in FROM_HOST and from != Coop.HOST_ID) or (message in TO_HOST and not hosting):
		return
	var partner: PartnerLeaf = partners[from]
	match message:
		&"arrived":
			partner_places[from] = int(args[0])
		&"build":
			partner.apply_build(args[0])
		&"did":
			partner.play_action(args[0], args[1])
		&"heal":
			if int(args[0]) == my_id and not rooms.fallen:
				rooms.gain_health(clampi(int(args[1]), 0, MAX_HEAL))
		&"fell":
			partner.fallen = true
			partner.current_health = 0
			_end_if_all_fell()
		&"rose":
			partner.fallen = false
		&"hold":
			if str(args[0]) == "":
				partner_holds.erase(from)
			else:
				partner_holds[from] = str(args[0])
		&"again":
			_want_again(from)
		&"press":
			_press(from, str(args[0]), int(args[1]))
		&"floor":
			choose_floor(int(args[0]))
		&"plan":
			_set_plan(str(args[0]), int(args[1]), int(args[2]), args[3])
		&"travel":
			_travel(str(args[0]), int(args[1]))
		&"descend":
			_descend(int(args[0]), int(args[1]))
		&"ended":
			rooms._finish_run(str(args[0]))
		&"restart":
			_start_again(int(args[0]), int(args[1]))
		&"wave":
			var room: Dictionary = rooms.rooms[rooms.current_room_index]
			room["encounter_stage"] = int(args[0])
			room["stage_enemy_count"] = int(args[1])
			room["reinforcement_waves_spawned"] = int(args[2])
		&"cleared":
			rooms.clear_current_room()
		&"bug":
			var added := rooms.add_puppet(args)
			if added != null:
				_know_bug(added)
		_:
			_hear_about_bug(message, args)


func _hear_about_bug(message: StringName, args: Array) -> void:
	var bug: PrototypeEnemy = bugs.get(int(args[0]))
	if bug == null or not is_instance_valid(bug) or bug.is_queued_for_deletion():
		return
	match message:
		&"hit":
			if not bug.untouchable:
				bug.take_damage(clampi(int(args[1]), 0, MAX_HIT), args[2], bool(args[3]))
		&"freeze":
			if bug.freeze(clampf(float(args[1]), 0.0, 5.0)):
				rooms.family_combat.show_ice(bug)
		&"stun":
			bug.stun(clampf(float(args[1]), 0.0, 5.0))
		&"thaw":
			bug.thaw()
		&"parried":
			bug.on_parried()
		&"act":
			if args[1] in PrototypeEnemy.SHARED_ACTS and bug.has_method(args[1]):
				bug.callv(args[1], args[2])
		&"died":
			bug.die()


# Holding the game still --------------------------------------------------

# A menu or a choice of roots holds every game, as it does alone.
func _share_hold() -> void:
	if menus == null:
		return
	var hold := ""
	if menus.pause_menu.is_open:
		hold = "menu"
	elif menus.run.level_up_panel.visible:
		hold = "choice"
	if hold != my_hold:
		my_hold = hold
		Coop.tell(&"hold", [hold])
	if rooms.run_complete or ScreenTransition.is_covering():
		return
	var held := my_hold != "" or not partner_holds.is_empty()
	if get_tree().paused != held:
		get_tree().paused = held
	# The map stays usable while anyone chooses a root.
	var map_mode := Node.PROCESS_MODE_ALWAYS if held and my_hold != "menu" else Node.PROCESS_MODE_INHERIT
	var map: Node = menus.run.get_node("RootView")
	if map.process_mode != map_mode:
		map.process_mode = map_mode


# The end of a run --------------------------------------------------------

func ask_again() -> void:
	Coop.tell(&"again")
	_want_again(my_id)


func _want_again(id: int) -> void:
	if not wanting_again.has(id):
		wanting_again.append(id)
	_show_who_is_missing()
	_start_again_if_agreed()


func _show_who_is_missing() -> void:
	if menus == null or group_goes_home or not wanting_again.has(my_id):
		return
	var missing := partners.keys().filter(func(id: int) -> bool: return not wanting_again.has(id))
	if not missing.is_empty():
		menus.end_screen.block_again("Waiting for %s" % Coop.label_of(missing))


func _start_again_if_agreed() -> void:
	if not hosting or group_goes_home or not rooms.run_complete or wanting_again.size() < leaf_count():
		return
	var seed_value := randi()
	Coop.tell(&"restart", [seed_value, leaf_count()])
	_start_again(seed_value, leaf_count())


func _start_again(seed_value: int, for_leaves: int) -> void:
	wanting_again.clear()
	for partner: PartnerLeaf in partners.values():
		partner.fallen = false
	rooms.party_size = for_leaves
	menus.restart(seed_value)


# Leaving -----------------------------------------------------------------

func _on_left_run(id: int) -> void:
	if not partners.has(id):
		return
	var who: String = partners[id].partner_name
	_remove_partner(id)
	if rooms.run_complete and Coop.players.has(id):
		# The group stays together: they wait in the lobby for the others.
		group_goes_home = true
		if menus != null:
			menus.end_screen.block_again("%s went to the tree" % who)
		return
	if partners.is_empty():
		say("%s left." % who if rooms.run_complete else "%s left. You go on alone." % who)
		_go_on_alone()
		return
	say("%s left." % who)
	_show_who_is_missing()
	_travel_if_agreed()
	_end_if_all_fell()
	_start_again_if_agreed()


func _remove_partner(id: int) -> void:
	var partner: PartnerLeaf = partners[id]
	partners.erase(id)
	partner_places.erase(id)
	partner_holds.erase(id)
	wanting_again.erase(id)
	if not plan.is_empty():
		plan["agreed"].erase(id)
		if plan["agreed"].is_empty():
			plan.clear()
	for bug: PrototypeEnemy in bugs.values():
		if bug.player == partner:
			bug.player = rooms
	if _watched == partner:
		_watched = null
	partner.queue_free()


# Only the host can go on, because the bugs live on its computer.
func _go_on_alone() -> void:
	var must_fill := not room_filled
	var had_fallen := rooms.fallen
	rooms.go_on_alone()
	if rooms.run_complete:
		if wanting_again.has(my_id):
			menus.restart()
	elif had_fallen:
		rooms._finish_run("death")
	elif must_fill:
		rooms.spawn_room_bugs()
	queue_free()


# The host left, or this player did.
func _on_closed() -> void:
	if Coop.problem != "":
		say(Coop.problem)
	for id: int in partners.keys():
		_remove_partner(id)
	rooms.go_on_alone()
	if not rooms.run_complete:
		rooms._finish_run("abandoned")
	elif wanting_again.has(my_id):
		menus.restart()
	queue_free()


# Someone who comes during the run waits in the lobby, so the others should know.
func _greet_newcomers() -> void:
	for id: int in Coop.players:
		if not _greeted.has(id):
			_greeted.append(id)
			say("%s is waiting at the tree for the next run" % Coop.player_label(id))


# Words on screen ---------------------------------------------------------

# Replaces the status line while there is something to say about the others.
func status_note() -> String:
	var key := GameSettings.binding_text("interact").to_upper()
	if rooms.fallen:
		var standing := partners.keys().filter(func(id: int) -> bool: return not partners[id].fallen)
		if standing.size() == 1:
			return "YOUR LEAF FELL  -  IT RETURNS WHEN %s CLEARS THE ROOM" % Coop.label_of(standing).to_upper()
		return "YOUR LEAF FELL  -  IT RETURNS WHEN THE ROOM IS CLEARED"
	if not plan.is_empty():
		if plan["agreed"].has(my_id):
			var undecided := _undecided_ids()
			return "WAITING FOR %s TO FOLLOW" % Coop.label_of(undecided).to_upper() if not undecided.is_empty() else ""
		var goal: String = {"exit": "TO TAKE THE STAIRS", "door": "TO GO THROUGH A DOOR"}.get(plan["kind"], "TO TRAVEL")
		return "%s WANTS %s  -  PRESS %s TO FOLLOW" % [Coop.player_label(plan["by"]).to_upper(), goal, key]
	var late := _late_ids()
	return "WAITING FOR %s" % Coop.label_of(late).to_upper() if not late.is_empty() else ""


func say(text: String) -> void:
	_make_notice()
	if notice == null:
		return
	notice.text = text
	notice_time = NOTICE_TIME
	notice.visible = true
	# Outlives this node, which goes when the last partner does.
	var fade := notice.create_tween()
	fade.set_ignore_time_scale(true)
	fade.tween_interval(NOTICE_TIME)
	fade.tween_callback(notice.hide)


func _show_notice(delta: float) -> void:
	if notice_time > 0.0:
		notice_time -= delta
		return
	var text := ""
	if my_hold == "" and not rooms.run_complete and not partner_holds.is_empty():
		var id: int = partner_holds.keys()[0]
		text = ("%s paused the game" if partner_holds[id] == "menu" else "%s is choosing a root") % Coop.player_label(id)
	if text != "":
		_make_notice()
	if notice != null:
		notice.text = text
		notice.visible = text != ""


func _make_notice() -> void:
	if notice != null or menus == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 82
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	menus.add_child(layer)
	notice = Label.new()
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# Below the health bar.
	notice.offset_top = 92.0
	notice.add_theme_font_size_override("font_size", 20)
	notice.add_theme_color_override("font_color", Color("#fff1bc"))
	notice.add_theme_constant_override("outline_size", 7)
	notice.add_theme_color_override("font_outline_color", Color("#08110f"))
	layer.add_child(notice)

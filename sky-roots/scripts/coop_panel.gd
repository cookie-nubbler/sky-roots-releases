extends Control

# The "Play together" button in the lobby and the card it opens. The card lets a player host
# a game on Steam or join a friend who is hosting, and shows who is here and what to press.

const MenuKit := preload("res://scripts/menu_kit.gd")
const TreeTypes := preload("res://scripts/tree_types.gd")

# The friend list is asked again this often while the card is open and nothing is joined.
const FRIEND_REFRESH_SECONDS := 2.0

var button: Button
var card: PanelContainer

var _content: VBoxContainer
var _friend_timer := 0.0


func _ready() -> void:
	button = MenuKit.button("Play together", "leaf")
	button.position = Vector2.ZERO
	button.size = Vector2(190.0, 42.0)
	button.custom_minimum_size = Vector2(190.0, 42.0)
	button.clip_text = true
	# Keyboard focus would show a ring around the button, which the lobby does not need.
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_on_button_pressed)
	add_child(button)

	card = MenuKit.panel(16.0)
	card.position = Vector2(202.0, 0.0)
	card.custom_minimum_size = Vector2(320.0, 0.0)
	card.visible = false
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	card.add_child(_content)
	add_child(card)

	Coop.changed.connect(refresh)
	refresh()


func _process(delta: float) -> void:
	if not card.visible or Coop.state != Coop.State.OFF or Coop.steam == null:
		return
	_friend_timer -= delta
	if _friend_timer > 0.0:
		return
	_friend_timer = FRIEND_REFRESH_SECONDS
	Coop.steam.refresh_friends()


func _input(event: InputEvent) -> void:
	if card.visible and event.is_action_pressed("ui_cancel"):
		close_card()
		get_viewport().set_input_as_handled()


func open_card() -> void:
	card.visible = true
	# Steam starts the first time the card opens, so friends only see the game then.
	if Coop.state == Coop.State.OFF:
		Coop.start_steam()
	# Ask for the friend list at once instead of waiting for the next timer tick.
	_friend_timer = 0.0
	refresh()


func close_card() -> void:
	card.visible = false


func _on_button_pressed() -> void:
	if card.visible:
		close_card()
	else:
		open_card()


# Updates the button text, and rebuilds the card when it is open.
func refresh() -> void:
	_update_button()
	if not card.visible:
		return
	for child in _content.get_children():
		# Removed at once, so the old rows do not count in the layout while they wait to be freed.
		_content.remove_child(child)
		child.queue_free()
	_content.add_child(MenuKit.heading("Play together", "leaf"))
	if Coop.problem != "":
		_content.add_child(MenuKit.paragraph(Coop.problem, 14, MenuKit.DANGER))
	if Coop.state == Coop.State.OFF:
		_build_off()
	elif Coop.state == Coop.State.WAITING:
		_build_waiting()
	elif Coop.state == Coop.State.CONNECTING:
		_build_connecting()
	else:
		_build_together()


func _update_button() -> void:
	if Coop.state == Coop.State.WAITING:
		button.text = "Waiting for friends"
	elif Coop.state == Coop.State.CONNECTING:
		button.text = "Joining..."
	elif Coop.state == Coop.State.TOGETHER:
		var others := Coop.players.keys()
		button.text = "With %s" % (Coop.label_of(others) if others.size() == 1 else "%d friends" % others.size())
	else:
		button.text = "Play together"


func _build_off() -> void:
	_content.add_child(MenuKit.paragraph(
		"Up to %d players share one run. You all need Steam running and this card open." % Coop.MAX_PLAYERS, 14, MenuKit.TEXT
	))
	_add_button("Host a game", "door", Coop.host_on_steam)
	_content.add_child(MenuKit.label("Friends who are hosting", 14, MenuKit.LABEL))
	var hosts: Array[Dictionary] = []
	if Coop.steam != null:
		hosts = Coop.steam.hosts
	for host in hosts:
		_add_button("Join %s" % host["name"], "play", Coop.join_on_steam.bind(int(host["lobby"])))
	if hosts.is_empty():
		_content.add_child(MenuKit.label("Nobody yet. This list updates by itself.", 13, MenuKit.SOFT))
	_content.add_child(MenuKit.paragraph("Steam shows you as playing Spacewar, its free test game.", 12, MenuKit.SOFT))


func _build_waiting() -> void:
	_content.add_child(MenuKit.paragraph(
		"Your game is open. Friends open this card and press Join.", 14, MenuKit.TEXT
	))
	_add_button("Stop hosting", "", Coop.leave)


func _build_connecting() -> void:
	_content.add_child(MenuKit.paragraph("Joining...", 14, MenuKit.TEXT))
	_add_button("Cancel", "", Coop.leave)


func _build_together() -> void:
	for id: int in Coop.players:
		_add_player(id)
	if not Coop.hosting:
		var host_label := Coop.player_label(Coop.HOST_ID)
		var host_plays: bool = Coop.party.has(Coop.HOST_ID)
		_content.add_child(MenuKit.paragraph(
			("%s is in a run. You can come along on the next one." if host_plays
			else "You play in %s's soil. Press Ready when you are done here.") % host_label, 14, MenuKit.TEXT
		))
	var free := Coop.MAX_PLAYERS - 1 - Coop.players.size()
	if free > 0:
		_content.add_child(MenuKit.label("Room for %d more." % free, 13, MenuKit.SOFT))
	_add_button("Leave", "", Coop.leave)


# A name, with the tree they grow and what they are doing below it.
func _add_player(id: int) -> void:
	var player: Dictionary = Coop.players[id]
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.add_child(MenuKit.label(Coop.player_label(id), 16, MenuKit.TITLE))
	var doing := "not ready yet"
	if Coop.party.has(id):
		doing = "in a run"
	elif id == Coop.HOST_ID:
		doing = "hosting"
	elif player["ready"]:
		doing = "ready"
	var tree_name: String = TreeTypes.tree(player["tree"])["name"]
	row.add_child(MenuKit.label("%s, %s" % [tree_name, doing], 13, MenuKit.GOOD if doing == "ready" else MenuKit.SOFT))
	_content.add_child(row)


func _add_button(text: String, icon: String, action: Callable) -> void:
	var made := MenuKit.button(text, icon)
	made.pressed.connect(action)
	_content.add_child(made)

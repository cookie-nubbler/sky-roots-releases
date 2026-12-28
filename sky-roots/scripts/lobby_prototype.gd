extends Control

const RUN_SCENE_PATH := "res://scenes/root_rooms_prototype.tscn"
const TREE_PICKER := preload("res://scripts/tree_picker.gd")
const GameSettings := preload("res://scripts/game_settings.gd")
const MenuKit := preload("res://scripts/menu_kit.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")
const ScreenTransition := preload("res://scripts/screen_transition.gd")
const COOP_PANEL := preload("res://scripts/coop_panel.gd")

@onready var start_run_button: Button = $StartRunButton
@onready var attack_aim_option: OptionButton = $AttackSettingsPanel/VBoxContainer/AttackAimOption
@onready var root_system: Node = $LobbyView/LobbyViewport/RootSystemPrototype

var settings_menu: PauseMenu
var coop_panel: Control
var update_button: Button


func _ready() -> void:
	for option in GameSettings.definition("aim_mode")["options"]:
		attack_aim_option.add_item(option)
	attack_aim_option.select(
		clampi(int(GameSettings.value("aim_mode")), 0, attack_aim_option.item_count - 1)
	)
	attack_aim_option.item_selected.connect(_on_attack_aim_mode_selected)
	start_run_button.pressed.connect(_start_run)
	_add_settings_menu()
	_add_update_button()
	# Added before the tree picker, so that the open tree card covers the co-op button and card.
	coop_panel = COOP_PANEL.new()
	coop_panel.position = Vector2(18.0, 196.0)
	add_child(coop_panel)
	_add_tree_picker()
	Coop.enter_lobby()
	Coop.changed.connect(_update_start_button)
	Coop.run_announced.connect(_on_run_announced)
	_update_start_button()


func _process(_delta: float) -> void:
	Coop.set_my_tree(root_system.get("selected_tree"))
	_refresh_update_button()


# Added before the tree picker, so that Escape closes an open tree card first.
func _add_settings_menu() -> void:
	settings_menu = PauseMenu.new()
	settings_menu.in_lobby = true
	settings_menu.can_open = func() -> bool: return not ScreenTransition.is_covering()
	settings_menu.setting_changed.connect(_on_setting_changed)
	add_child(settings_menu)
	var button := MenuKit.button("Settings", "gear")
	button.position = Vector2(18.0, 146.0)
	button.size = Vector2(190.0, 42.0)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(settings_menu.open)
	add_child(button)


# Only visible while a newer version is on its way or waiting (see updater.gd).
func _add_update_button() -> void:
	update_button = MenuKit.button("", "", true)
	update_button.position = Vector2(18.0, 246.0)
	update_button.size = Vector2(190.0, 42.0)
	update_button.focus_mode = Control.FOCUS_NONE
	update_button.visible = false
	update_button.pressed.connect(Updater.press)
	add_child(update_button)


func _refresh_update_button() -> void:
	update_button.text = Updater.button_text()
	update_button.visible = update_button.text != ""
	update_button.disabled = not Updater.can_press()


func _on_setting_changed(id: String) -> void:
	if id == "aim_mode":
		attack_aim_option.select(int(GameSettings.value("aim_mode")))


func _add_tree_picker() -> void:
	var picker := TREE_PICKER.new()
	picker.root_system = root_system
	picker.position = Vector2(18.0, 92.0)
	add_child(picker)


func _on_attack_aim_mode_selected(index: int) -> void:
	GameSettings.set_value("aim_mode", index)


# The start button reads "Start a run" when playing alone, and waits for the friends otherwise.
func _update_start_button() -> void:
	start_run_button.clip_text = true
	if not Coop.is_together():
		start_run_button.text = "Start a run"
		start_run_button.disabled = false
	elif Coop.hosting:
		var unready := Coop.unready()
		start_run_button.disabled = not unready.is_empty()
		start_run_button.text = "Start together" if unready.is_empty() else "Waiting for %s" % Coop.label_of(unready)
	else:
		# The friend can always press Ready, and press again to take it back.
		start_run_button.disabled = false
		start_run_button.text = "Not ready yet?" if Coop.is_ready else "Ready"


func _start_run() -> void:
	if Coop.is_together() and not Coop.hosting:
		# The friend only says ready. The host starts the run.
		Coop.set_ready(not Coop.is_ready)
		return
	if Coop.is_together():
		if not Coop.unready().is_empty():
			return
		# Sends the host's soil to the friends, so that everyone builds the same run.
		Coop.announce_run(
			root_system.get("soil_features"),
			root_system.get("soil_options_enabled"),
			root_system.call("get_zone_centers")
		)
	elif Coop.state != Coop.State.OFF:
		# Hosting or joining with nobody here: stop, so the run is played alone.
		Coop.leave()
	ScreenTransition.play(get_tree(), ScreenTransition.Kind.DIG, _enter_run)


# The host's run starts here, on the host's computer.
func _enter_run() -> void:
	RunSession.prepare_soil_setup(
		root_system.get("soil_features"),
		root_system.get("soil_options_enabled")
	)
	RunSession.prepare_zone_layout(root_system.call("get_zone_centers"))
	_change_to_run()


# The friend's run starts here. Coop has already filled RunSession with the host's soil.
func _on_run_announced() -> void:
	ScreenTransition.play(get_tree(), ScreenTransition.Kind.DIG, _change_to_run)


func _change_to_run() -> void:
	var change_error := get_tree().change_scene_to_file(RUN_SCENE_PATH)
	if change_error != OK:
		RunSession.clear_prepared_soil_setup()
		push_error("Could not start a run (error %d)." % change_error)

extends RefCounted

# Ready-made controls in the game's wooden look, for the pause menu and the end screens.

const HudArt := preload("res://scripts/hud_art.gd")
const MenuIcons := preload("res://scripts/menu_icons.gd")

const PANEL_FILL := Color("#1a2524")
const PANEL_BORDER := Color("#4a3a2b")
const BUTTON_FILL := Color("#33281e")
const BUTTON_BORDER := Color("#d9ae74")
const MAIN_FILL := Color("#4f7a3a")
const MAIN_BORDER := Color("#b5d35c")
const DISABLED_FILL := Color("#1b2120")
const DISABLED_BORDER := Color("#3d4a47")
const TITLE := Color("#fff1bc")
const LABEL := Color("#e8cf82")
const TEXT := Color("#d5e2d8")
const SOFT := Color("#8fa39a")
const GOOD := Color("#b5d35c")
const DANGER := Color("#f09a84")
const TRACK := Color("#0f1716")
const SWITCH_SIZE := Vector2(48.0, 26.0)


static func label(text: String, font_size: int, color: Color) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", color)
	return made


# A paragraph that wraps to the width of its container.
static func paragraph(text: String, font_size: int, color: Color) -> Label:
	var made := label(text, font_size, color)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


static func panel(margin := 20.0) -> PanelContainer:
	var made := PanelContainer.new()
	made.add_theme_stylebox_override("panel", _box(PANEL_FILL, PANEL_BORDER, margin, margin, 10.0, margin))
	return made


# main marks the button most players want. An empty icon leaves the text centred.
static func button(text: String, icon := "", main := false, height := 42.0) -> Button:
	var made := Button.new()
	made.text = text
	made.custom_minimum_size = Vector2(0.0, height)
	made.add_theme_font_size_override("font_size", 16 if main else 15)
	var fill := MAIN_FILL if main else BUTTON_FILL
	var border := MAIN_BORDER if main else BUTTON_BORDER
	var left := 14.0
	if icon != "":
		left = height + 4.0
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
		made.draw.connect(func() -> void:
			MenuIcons.draw(made, icon, Vector2(height * 0.5 + 3.0, made.size.y * 0.5 - 1.0), height * 0.52, 0.4 if made.disabled else 1.0)
		)
	made.add_theme_stylebox_override("normal", _box(fill, border.darkened(0.35), left, 14.0))
	made.add_theme_stylebox_override("hover", _box(fill.lightened(0.12), border, left, 14.0))
	made.add_theme_stylebox_override("pressed", _box(fill.darkened(0.15), border, left, 14.0))
	made.add_theme_stylebox_override("disabled", _box(DISABLED_FILL, DISABLED_BORDER, left, 14.0))
	made.add_theme_stylebox_override("focus", _box(Color(0.0, 0.0, 0.0, 0.0), TITLE, left, 14.0, 0.0))
	made.add_theme_color_override("font_color", TITLE)
	made.add_theme_color_override("font_hover_color", Color.WHITE)
	made.add_theme_color_override("font_disabled_color", SOFT)
	return made


# A tall button with its icon above the text, for the tabs down the side of a menu.
static func tab(text: String, icon: String) -> Button:
	var made := Button.new()
	made.toggle_mode = true
	made.custom_minimum_size = Vector2(92.0, 82.0)
	made.tooltip_text = text
	made.add_theme_stylebox_override("normal", _box(PANEL_FILL, PANEL_BORDER, 6.0, 6.0))
	made.add_theme_stylebox_override("hover", _box(BUTTON_FILL, BUTTON_BORDER, 6.0, 6.0))
	made.add_theme_stylebox_override("pressed", _box(BUTTON_FILL.lightened(0.08), LABEL, 6.0, 6.0))
	made.add_theme_stylebox_override("focus", _box(Color(0.0, 0.0, 0.0, 0.0), TITLE, 6.0, 6.0, 0.0))
	made.draw.connect(func() -> void:
		var chosen := made.button_pressed
		MenuIcons.draw(made, icon, Vector2(made.size.x * 0.5, 32.0), 36.0, 1.0 if chosen or made.is_hovered() else 0.75)
		made.draw_string(
			ThemeDB.fallback_font, Vector2(0.0, 69.0), text, HORIZONTAL_ALIGNMENT_CENTER, made.size.x, 13,
			TITLE if chosen else SOFT
		)
	)
	return made


# A heading with its icon.
static func heading(text: String, icon: String, font_size := 16) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(MenuIcons.control(icon, font_size + 10.0))
	row.add_child(label(text, font_size, LABEL))
	return row


# An on-off switch. Read button_pressed and connect toggled.
static func switch(on: bool) -> Button:
	var made := Button.new()
	made.toggle_mode = true
	made.button_pressed = on
	made.custom_minimum_size = SWITCH_SIZE
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		made.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	made.draw.connect(func() -> void:
		var lit := made.button_pressed
		var rim := TITLE if made.has_focus() or made.is_hovered() else (MAIN_BORDER if lit else PANEL_BORDER.lightened(0.15))
		HudArt.card(made, Rect2(Vector2.ZERO, SWITCH_SIZE), MAIN_FILL if lit else TRACK, rim, 1.0, 1.0, 0.0)
		var knob := Vector2(SWITCH_SIZE.x - 13.0 if lit else 13.0, SWITCH_SIZE.y * 0.5 - 1.0)
		made.draw_circle(knob, 8.0, TITLE if lit else SOFT)
	)
	made.focus_entered.connect(made.queue_redraw)
	made.focus_exited.connect(made.queue_redraw)
	return made


static func slider(value: float, lowest: float, highest: float, step: float) -> HSlider:
	var made := HSlider.new()
	made.min_value = lowest
	made.max_value = highest
	made.step = step
	made.value = value
	made.custom_minimum_size = Vector2(190.0, 26.0)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = TRACK
	track.set_corner_radius_all(5)
	track.content_margin_top = 5.0
	track.content_margin_bottom = 5.0
	var filled := track.duplicate() as StyleBoxFlat
	filled.bg_color = MAIN_FILL.lightened(0.12)
	made.add_theme_stylebox_override("slider", track)
	made.add_theme_stylebox_override("grabber_area", filled)
	made.add_theme_stylebox_override("grabber_area_highlight", filled)
	return made


# An icon with a big value and a small caption, for one number of a run.
static func stat(icon: String, value: String, caption: String, value_size := 20) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.tooltip_text = caption
	row.add_child(MenuIcons.control(icon, 34.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -4)
	column.add_child(label(value, value_size, TITLE))
	column.add_child(label(caption, 12, SOFT))
	row.add_child(column)
	return row


static func _box(fill: Color, border: Color, left: float, right: float, shadow := 3.0, upright := 7.0) -> StyleBoxFlat:
	# The kept boxes must not be changed, so the margins go on a copy.
	var style := HudArt.box(fill, border, 2.0, 1.0, shadow).duplicate() as StyleBoxFlat
	style.content_margin_left = left
	style.content_margin_right = right
	style.content_margin_top = upright
	style.content_margin_bottom = upright + 1.0
	style.draw_center = fill.a > 0.0
	return style

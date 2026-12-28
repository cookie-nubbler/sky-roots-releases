extends CanvasLayer

# Covers the screen, runs one step while nothing shows, then uncovers it. It hangs on the
# root window, so it outlasts a change of scene.
#
# DIG   soil rises from below and passes off the top: the leaf goes down.
# RISE  the same soil the other way: back up to the tree.
# WILT  a leaf-shaped opening closes on a point, then opens again.

const GameSettings := preload("res://scripts/game_settings.gd")

enum Kind { DIG, RISE, WILT }

const COVER_TIME := 0.42
const UNCOVER_TIME := 0.5
const WILT_COVER_TIME := 0.8
const QUICK_TIME := 0.13
const SHADER_CODE := """
shader_type canvas_item;

// 0 is open, 1 is covered, 2 is open again.
uniform float progress = 0.0;
uniform int kind = 0;
uniform vec2 focus = vec2(0.5);
uniform vec2 size = vec2(1280.0, 720.0);

const float BLOCK = 4.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

vec4 soil(vec2 px) {
	float y = px.y / size.y;
	float facing = 1.0;
	if (kind == 1) {
		y = 1.0 - y;
		facing = -1.0;
	}
	float rough = (noise(vec2(px.x * 0.011, 3.0)) - 0.5) * 0.17 + (noise(vec2(px.x * 0.06, 9.0)) - 0.5) * 0.05;
	float under = (noise(vec2(px.x * 0.013, 31.0)) - 0.5) * 0.17 + (noise(vec2(px.x * 0.07, 40.0)) - 0.5) * 0.05;
	float lead = 1.13 - 1.26 * min(progress, 1.0) + rough;
	float trail = 1.13 - 1.26 * max(progress - 1.0, 0.0) + under;
	if (y < lead || y > trail) {
		return vec4(0.0);
	}
	// The grain travels with the soil.
	vec2 grain = px + vec2(0.0, facing * progress * size.y * 1.26);
	float shade = noise(grain * 0.012) * 0.6 + noise(grain * 0.05) * 0.4;
	vec3 color = mix(vec3(0.075, 0.055, 0.043), vec3(0.165, 0.112, 0.075), floor(shade * 6.0) / 6.0);
	vec2 cell = floor(grain / 44.0);
	vec2 inside = fract(grain / 44.0) - 0.5 + (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 0.5;
	if (hash(cell + 3.0) > 0.8 && length(inside * vec2(1.0, 1.3)) < 0.1 + 0.12 * hash(cell + 5.0)) {
		color = mix(vec3(0.29, 0.27, 0.23), vec3(0.2, 0.18, 0.16), step(0.0, inside.y));
	}
	float edge = min(y - lead, trail - y) * size.y;
	if (edge < 5.0) {
		color = vec3(0.031, 0.067, 0.059);
	} else if (edge < 15.0) {
		color = vec3(0.49, 0.345, 0.2);
	} else if (edge < 28.0) {
		color = vec3(0.29, 0.2, 0.125);
	}
	return vec4(color, 1.0);
}

// Distance to an almond with half width 0.5 and half height 0.866, before scaling.
float almond(vec2 p) {
	p = abs(p);
	const float D = 0.5;
	const float B = 0.8660254;
	return ((p.y - B) * D > p.x * B) ? length(p - vec2(0.0, B)) : length(p - vec2(-D, 0.0)) - 1.0;
}

vec4 wilt(vec2 px) {
	float open = abs(1.0 - progress);
	float reach = 5.4 * open * open;
	vec2 p = (px - focus * size) / size.y;
	float turn = 0.7 + 0.5 * (1.0 - open);
	p = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * p;
	float away = reach < 0.004 ? 1.0 : almond(p / reach) * reach;
	if (away < 0.0) {
		return vec4(0.0);
	}
	if (away < 0.012) {
		return vec4(0.79, 0.47, 0.18, 1.0);
	}
	if (away < 0.022) {
		return vec4(0.42, 0.22, 0.11, 1.0);
	}
	return vec4(0.035, 0.055, 0.05, 1.0);
}

void fragment() {
	vec2 px = floor(UV * size / BLOCK) * BLOCK;
	COLOR = kind == 2 ? wilt(px) : soil(px);
}
"""

static var _current: CanvasLayer
static var _shader: Shader

var kind := Kind.DIG
var focus := Vector2(0.5, 0.5)
var midpoint: Callable
var covering := true
var cover: ColorRect


# focus is where WILT closes, as a share of the window. A call while the screen is being
# covered is ignored, so a double click cannot run the step twice. While it is being
# uncovered the new transition takes over, so a leaf that dies then still gets its ending.
static func play(tree: SceneTree, next_kind: Kind, next_midpoint: Callable, next_focus := Vector2(0.5, 0.5)) -> void:
	if is_covering():
		return
	if is_instance_valid(_current):
		_current.queue_free()
	var transition := new()
	transition.kind = next_kind
	transition.midpoint = next_midpoint
	transition.focus = next_focus
	_current = transition
	tree.root.add_child(transition)


static func is_covering() -> bool:
	return is_instance_valid(_current) and _current.get("covering")


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	cover = ColorRect.new()
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(cover)
	var quick: bool = GameSettings.value("quick_transitions")
	if quick:
		cover.color = Color("#0b1312")
		cover.modulate.a = 0.0
	else:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = SHADER_CODE
		var material := ShaderMaterial.new()
		material.shader = _shader
		material.set_shader_parameter("kind", kind)
		material.set_shader_parameter("focus", focus)
		cover.material = material
		cover.resized.connect(_match_size)
		_match_size()
	_run(quick)


func _run(quick: bool) -> void:
	var cover_time := WILT_COVER_TIME if kind == Kind.WILT else COVER_TIME
	await _slide(0.0, 1.0, QUICK_TIME if quick else cover_time, quick)
	if midpoint.is_valid():
		midpoint.call()
	# From here on another transition may take over.
	covering = false
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The first frames of a new scene are slow and would swallow the start of the uncovering.
	for _frame in range(3):
		await get_tree().process_frame
	await _slide(1.0, 2.0, QUICK_TIME if quick else UNCOVER_TIME, quick)
	queue_free()


func _slide(from: float, to: float, duration: float, quick: bool) -> void:
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	var move := tween.tween_method(_show_progress.bind(quick), from, to, duration)
	move.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN if to < 1.5 else Tween.EASE_OUT)
	await tween.finished


func _show_progress(progress: float, quick: bool) -> void:
	if quick:
		cover.modulate.a = 1.0 - absf(1.0 - progress)
	else:
		(cover.material as ShaderMaterial).set_shader_parameter("progress", progress)


func _match_size() -> void:
	(cover.material as ShaderMaterial).set_shader_parameter("size", cover.size)


# Nothing may react to keys or clicks while the screen is being covered.
func _input(_event: InputEvent) -> void:
	if covering:
		get_viewport().set_input_as_handled()

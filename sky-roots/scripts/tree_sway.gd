extends RefCounted

# Wind for the upgrade tree. The graphics card bends the finished drawings, so the tree
# moves without being drawn again. at() gives the same bend to anything riding on it.

const MAX_JOINTS := 40
const SETTLE_SPEED := 1.5
# Repeats exactly after this long, because the wind speeds below are multiples of 0.1.
const WIND_CYCLE := TAU * 10.0
const SHADER_CODE := """
shader_type canvas_item;

uniform vec4 joints[40];
uniform int joint_count = 0;
uniform float now = 0.0;
uniform float flutter = 0.0;

void vertex() {
	vec2 bend = vec2(0.0);
	float total = 0.0;
	for (int i = 0; i < joint_count; i++) {
		vec2 gap = VERTEX - joints[i].xy;
		float closeness = 100.0 / (dot(gap, gap) + 60.0);
		closeness *= closeness;
		bend += joints[i].zw * closeness;
		total += closeness;
	}
	if (total > 0.0) {
		VERTEX += bend / total;
	}
	// Leaves store how loose each corner is in UV.x, and their own timing in UV.y.
	if (flutter > 0.0) {
		float beat = sin(now * 1.7 + UV.y * 6.283) * 0.6 + sin(now * 3.1 + UV.y * 17.0) * 0.4;
		VERTEX += vec2(0.5, 1.0) * beat * UV.x * flutter;
	}
}
"""

var wood_material := _make_material(0.0)
var leaf_material := _make_material(1.7)
var _places := PackedVector2Array()
var _strengths := PackedFloat32Array()
var _targets := PackedFloat32Array()
var _bends := PackedVector2Array()


# strengths are how far, in pixels, each joint swings. Joints that were already there
# ease to their new strength, so buying a branch never makes the tree jump.
func set_joints(places: PackedVector2Array, strengths: PackedFloat32Array) -> void:
	var current := PackedFloat32Array()
	for index in range(places.size()):
		var known := _places.find(places[index])
		current.append(_strengths[known] if known >= 0 else strengths[index])
	_places = places
	_targets = strengths
	_strengths = current
	_bends.resize(places.size())


func update(delta: float, time: float) -> void:
	var packed := PackedVector4Array()
	for index in range(_places.size()):
		_strengths[index] = lerpf(_strengths[index], _targets[index], minf(1.0, delta * SETTLE_SPEED))
		var place := _places[index]
		# The gust rolls across the tree from left to right.
		var gust := sin(time * 0.9 - place.x * 0.008) * 0.7 + sin(time * 1.9 + place.y * 0.02) * 0.3
		var bend := Vector2(gust, gust * 0.25) * _strengths[index]
		_bends[index] = bend
		packed.append(Vector4(place.x, place.y, bend.x, bend.y))
	for material: ShaderMaterial in [wood_material, leaf_material]:
		material.set_shader_parameter("joints", packed)
		material.set_shader_parameter("joint_count", mini(packed.size(), MAX_JOINTS))
	leaf_material.set_shader_parameter("now", fposmod(time, WIND_CYCLE))


# Must match the shader above.
func at(point: Vector2) -> Vector2:
	var bend := Vector2.ZERO
	var total := 0.0
	for index in range(_places.size()):
		var closeness := 100.0 / (point.distance_squared_to(_places[index]) + 60.0)
		closeness *= closeness
		bend += _bends[index] * closeness
		total += closeness
	return bend / total if total > 0.0 else Vector2.ZERO


static func _make_material(flutter: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = SHADER_CODE
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("flutter", flutter)
	return material

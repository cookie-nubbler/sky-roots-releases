extends Node

## Placeholder combat sounds, synthesized so the prototype needs no audio files.

const MIX_RATE := 22050
# name: [start Hz, end Hz, seconds, noise amount, volume]
const SOUNDS := {
	"swing": [520.0, 180.0, 0.09, 0.8, 0.18],
	"hit": [240.0, 90.0, 0.08, 0.5, 0.45],
	"finisher": [190.0, 50.0, 0.18, 0.45, 0.6],
	"hurt": [320.0, 110.0, 0.2, 0.25, 0.5],
	"dash": [180.0, 620.0, 0.12, 0.7, 0.22],
	"parry": [1400.0, 900.0, 0.14, 0.05, 0.4],
	"defeat": [420.0, 60.0, 0.22, 0.3, 0.4],
	"slam": [110.0, 35.0, 0.35, 0.55, 0.65],
	"dig": [90.0, 55.0, 0.45, 0.85, 0.4],
	"roar": [150.0, 60.0, 0.6, 0.4, 0.6],
	"bell": [660.0, 652.0, 0.9, 0.02, 0.45]
}

# Kept between scenes: making the sounds takes long enough to be felt when a run starts.
static var streams := {}

var players := {}


func _ready() -> void:
	if streams.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for sound_name in SOUNDS:
			streams[sound_name] = _synthesize(SOUNDS[sound_name], rng)
	for sound_name in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = streams[sound_name]
		player.max_polyphony = 3
		add_child(player)
		players[sound_name] = player


func play(sound_name: String) -> void:
	if players.has(sound_name):
		players[sound_name].play()


func _synthesize(shape: Array, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var sample_count := int(float(shape[2]) * MIX_RATE)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var phase := 0.0
	for index in range(sample_count):
		var progress := float(index) / float(sample_count)
		phase += TAU * lerpf(shape[0], shape[1], progress) / MIX_RATE
		var sample := lerpf(sin(phase), rng.randf_range(-1.0, 1.0), shape[3])
		sample *= (1.0 - progress) * (1.0 - progress) * float(shape[4])
		data.encode_s16(index * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = data
	return stream

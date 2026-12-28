class_name RunExperience
extends RefCounted

# Untested starting values.
const PER_KILL := 10.0
const FIRST_LEVEL_COST := 50.0
const COST_PER_LEVEL := 30.0
const TUBER_SHARE := 0.2
const MAX_TUBER_SHARE := 0.6

var level := 1
var experience := 0.0


func _init(starting_experience: float = 0.0) -> void:
	experience = starting_experience


func cost() -> float:
	return FIRST_LEVEL_COST + COST_PER_LEVEL * (level - 1)


# Returns how many levels this kill gained.
func add_kill(tubers: int, bonus: float = 0.0) -> int:
	return add(PER_KILL, tubers, bonus)


# Adds experience from any source and returns how many levels it gained.
func add(amount: float, tubers: int, bonus: float = 0.0) -> int:
	experience += amount * (1.0 + bonus) * (1.0 - minf(TUBER_SHARE * tubers, MAX_TUBER_SHARE))
	var gained := 0
	while experience >= cost():
		experience -= cost()
		level += 1
		gained += 1
	return gained

extends RefCounted

# Garden families. Roots of one family that are joined on the map work together: the
# largest joined group decides which of the family's two gifts the leaf carries.
# The gifts themselves are in family_combat.gd. Numbers are untested starting values.

const STEPS: Array[int] = [3, 5]
const FAMILIES := {
	"bramble": {
		"name": "Bramble",
		"color": Color("#e0607e"),
		"gifts": [
			"Every 5th hit grows a thorn blade beside you, up to 2. Your finisher throws them.",
			"Blades grow every 4th hit, up to 4."
		]
	},
	"moonseed": {
		"name": "Moonseed",
		"color": Color("#f0dc8c"),
		"gifts": [
			"A small moon circles you and strikes bugs it touches.",
			"A second moon takes a wider path."
		]
	},
	"hoarfrost": {
		"name": "Hoarfrost",
		"color": Color("#9fd4f0"),
		"gifts": [
			"Your 4th hit on a bug freezes it for a moment.",
			"Your finisher shatters the ice for 50% more damage."
		]
	},
	"fairy_ring": {
		"name": "Fairy Ring",
		"color": Color("#c79af0"),
		"gifts": [
			"Mushrooms sprout where a bug dies, then burst and hurt others.",
			"Bugs killed by a burst sprout mushrooms too."
		]
	},
	"flytrap": {
		"name": "Flytrap",
		"color": Color("#8fce5a"),
		"gifts": [
			"Every 6 seconds a trap sprouts where you stand. It bites the first bug that comes close.",
			"Two traps at once. A trap that kills a bug heals the closest leaf 1 health."
		]
	},
	"dandelion": {
		"name": "Dandelion",
		"color": Color("#f2a65a"),
		"gifts": [
			"Each dash drops 2 seeds that drift to bugs close by and strike them.",
			"3 seeds. Seeds that find no bug land and wait for one, up to 6."
		]
	}
}

# How likely a root is to be offered or found, next to 1 for any other root. Only families
# that already give a gift count, and the one with the most joined roots gets the most.
const ACTIVE_WEIGHT := 1.5
const LARGEST_WEIGHT := 2.0


# How many of the family's gifts a joined group of this size gives: 0, 1 or 2.
static func tier(count: int) -> int:
	return STEPS.filter(func(step: int) -> bool: return count >= step).size()


static func offer_weight(family: String, counts: Dictionary) -> float:
	var joined := int(counts.get(family, 0))
	if tier(joined) == 0:
		return 1.0
	return LARGEST_WEIGHT if joined == int(counts.values().max()) else ACTIVE_WEIGHT


# "2/3" while growing toward the first gift, then "4/5", then "6".
static func progress_text(count: int) -> String:
	for step in STEPS:
		if count < step:
			return "%d/%d" % [count, step]
	return str(count)

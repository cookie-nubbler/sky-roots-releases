extends RefCounted

# What each tree's leaf fights with. Damage is a share of the leaf's attack damage.
#
# "tempo" stretches every swing and the time between swings (below 1 is faster).
# "arc_dot" is how narrow the swing is: 1 is a straight line, 0 is half a circle.
# "tip_from" and "tip_damage" reward hitting bugs with the end of the weapon.
# Each swing turns the weapon between two angles beside the aim. The last swing is the
# finisher, which interrupts wind-ups.
#
# Optional parts of a swing:
# "shot" throws something instead of hitting. One that "pierces" flies through bugs, and one
#   that "returns" comes back to the leaf and can hit every bug a second time.
#   One that "bounces" leaps on to that many more bugs, each of them within "bounce_range".
# "slam" hits every bug around a point ahead of the leaf.
# "ring" stuns every bug around the leaf for a moment, besides the swing's own hit.
# "thrust" pushes the weapon this far forward and back.
# "windup" is a longer pull back. The slash gets shorter, so the hit lands at the same moment.
# "overhead" lifts the weapon above the leaf's head before it comes down.
# Optional parts of a weapon:
# "rest" is the angle beside the aim where it is held. "swing_speed" slows the leaf while it
# swings. "guards_open" holds it out in front to parry. "ranged" weapons deal less damage.
# "curls" is for a whip: its end cocks back, flicks past the hit and rolls up.
const WEAPONS := {
	"sword": {
		"name": "Sword",
		"description": "Two wide swings. The second hits harder.",
		"tempo": 1.0, "reach": 72.0, "visual_reach": 56.0, "arc_dot": 0.4, "lunge": 180.0,
		"swings": [
			{"damage": 1.0, "knockback": 300.0, "from": -1.0, "to": 1.0},
			{"damage": 1.3, "knockback": 520.0, "from": 1.0, "to": -1.0},
		],
	},
	"fan": {
		"name": "War Fan",
		"description": "Two quick slaps, then a gust of petals that flies through bugs.",
		"tempo": 0.65, "reach": 54.0, "visual_reach": 42.0, "arc_dot": 0.3, "lunge": 130.0,
		"guards_open": true,
		"swings": [
			{"damage": 0.55, "knockback": 160.0, "from": -0.95, "to": 0.95},
			{"damage": 0.55, "knockback": 160.0, "from": 0.95, "to": -0.95},
			{
				"damage": 1.0, "knockback": 380.0, "from": -1.3, "to": 0.0,
				"shot": {"look": "petals", "speed": 520.0, "range": 240.0, "radius": 26.0, "pierces": true},
			},
		],
	},
	"switch": {
		"name": "Willow Switch",
		"description": "A long, narrow whip. The tip hits for 50% more.",
		"tempo": 1.2, "reach": 130.0, "visual_reach": 122.0, "arc_dot": 0.8, "lunge": 60.0,
		"tip_from": 95.0, "tip_damage": 1.5, "curls": true,
		"swings": [
			{"damage": 0.8, "knockback": 220.0, "from": -1.7, "to": 0.8, "windup": 0.13},
			{"damage": 1.0, "knockback": 380.0, "from": 1.7, "to": -0.8, "windup": 0.13},
		],
	},
	"bow": {
		"name": "Needle Bow",
		"description": "Three shots from afar. The third flies through bugs. You walk slower while shooting.",
		"tempo": 0.95, "reach": 40.0, "visual_reach": 40.0, "arc_dot": 0.9, "lunge": 0.0,
		"rest": 0.0, "swing_speed": 0.55, "guards_open": true, "ranged": true,
		"swings": [
			{
				"damage": 0.6, "knockback": 120.0, "from": 0.0, "to": 0.0,
				"shot": {"look": "needle", "speed": 760.0, "range": 360.0, "radius": 8.0, "pierces": false},
			},
			{
				"damage": 0.6, "knockback": 120.0, "from": 0.0, "to": 0.0,
				"shot": {"look": "needle", "speed": 760.0, "range": 360.0, "radius": 8.0, "pierces": false},
			},
			{
				"damage": 1.1, "knockback": 380.0, "from": 0.0, "to": 0.0,
				"shot": {"look": "long_needle", "speed": 860.0, "range": 420.0, "radius": 11.0, "pierces": true},
			},
		],
	},
	"samara": {
		"name": "Whirlwing",
		"description": "A cut, then a spinning seed that flies out and back.",
		"tempo": 0.9, "reach": 66.0, "visual_reach": 60.0, "arc_dot": 0.35, "lunge": 150.0,
		"swings": [
			{"damage": 0.85, "knockback": 200.0, "from": -0.95, "to": 0.95},
			{
				"damage": 0.6, "knockback": 200.0, "from": 1.3, "to": 0.0,
				"shot": {
					"look": "samara", "speed": 560.0, "range": 190.0, "radius": 20.0,
					"pierces": true, "returns": true,
				},
			},
		],
	},
	"hammer": {
		"name": "Burl Hammer",
		"description": "One huge sweep, then a slam that hits everything around it.",
		"tempo": 1.6, "reach": 78.0, "visual_reach": 66.0, "arc_dot": 0.15, "lunge": 110.0,
		"swings": [
			{"damage": 1.5, "knockback": 460.0, "from": -1.35, "to": 1.15},
			{
				"damage": 2.1, "knockback": 620.0, "from": 0.0, "to": 0.0, "windup": 0.16, "overhead": true,
				"slam": {"radius": 64.0, "distance": 62.0},
			},
		],
	},
	"lance": {
		"name": "Thorn Lance",
		"description": "Three quick, narrow jabs. The last one goes deep.",
		"tempo": 0.8, "reach": 106.0, "visual_reach": 88.0, "arc_dot": 0.9, "lunge": 230.0,
		"rest": -0.3,
		"swings": [
			{"damage": 0.7, "knockback": 130.0, "from": -0.1, "to": 0.0, "thrust": 38.0},
			{"damage": 0.7, "knockback": 130.0, "from": 0.1, "to": 0.0, "thrust": 38.0},
			{"damage": 1.35, "knockback": 460.0, "from": 0.0, "to": 0.0, "thrust": 20.0},
		],
	},
	"daggers": {
		"name": "Paper Daggers",
		"description": "Three very quick cuts, then both blades at once. Short reach.",
		"tempo": 0.5, "reach": 48.0, "visual_reach": 38.0, "arc_dot": 0.3, "lunge": 170.0,
		"rest": -0.5,
		"swings": [
			{"damage": 0.42, "knockback": 90.0, "from": -1.1, "to": 0.7},
			{"damage": 0.42, "knockback": 90.0, "from": 1.1, "to": -0.7},
			{"damage": 0.42, "knockback": 90.0, "from": -1.1, "to": 0.7},
			{"damage": 0.85, "knockback": 340.0, "from": -0.6, "to": 0.0, "thrust": 14.0},
		],
	},
	"coconut": {
		"name": "Coconut Sling",
		"description": "A thrown coconut leaps to one more bug, the second one to three more.",
		"tempo": 1.2, "reach": 50.0, "visual_reach": 46.0, "arc_dot": 0.5, "lunge": 0.0,
		"swing_speed": 0.7, "ranged": true,
		"swings": [
			{
				"damage": 0.8, "knockback": 200.0, "from": -1.7, "to": 0.0,
				"shot": {
					"look": "coconut", "speed": 480.0, "range": 260.0, "radius": 13.0,
					"pierces": false, "bounces": 1, "bounce_range": 170.0,
				},
			},
			{
				"damage": 1.05, "knockback": 420.0, "from": 1.7, "to": 0.0,
				"shot": {
					"look": "big_coconut", "speed": 520.0, "range": 290.0, "radius": 16.0,
					"pierces": false, "bounces": 3, "bounce_range": 170.0,
				},
			},
		],
	},
	"flail": {
		"name": "Bell Flail",
		"description": "Two wide swings, then a ringing blow that stuns every bug close by.",
		"tempo": 1.35, "reach": 88.0, "visual_reach": 78.0, "arc_dot": 0.3, "lunge": 100.0,
		"swings": [
			{"damage": 1.2, "knockback": 320.0, "from": -1.4, "to": 1.1},
			{"damage": 1.2, "knockback": 320.0, "from": 1.4, "to": -1.1},
			{
				"damage": 1.7, "knockback": 480.0, "from": -1.9, "to": 0.2, "windup": 0.12,
				"ring": {"radius": 120.0, "stun": 0.5},
			},
		],
	},
}


static func weapon(weapon_id: String) -> Dictionary:
	return WEAPONS.get(weapon_id, WEAPONS["sword"])

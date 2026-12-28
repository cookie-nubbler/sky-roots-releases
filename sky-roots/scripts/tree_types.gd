extends RefCounted

# The trees a player can grow. Each one is a character: a look, a leaf, base stats, a
# weapon, and any mix of a trait (always on), an ability (Q, with a cooldown) and a stat
# zone that only it can use. Add a tree by adding an entry here and its id to TREE_IDS.
#
# "unlock" is empty for a tree that is always open, {"fertilizer": n} for one that is
# bought, or {"feat": id} for one that is earned. Most trees should be earned.

# In the order the lobby shows them.
const TREE_IDS := ["oak", "cherry", "willow", "pine", "maple", "baobab", "blackthorn", "birch", "palm", "ginkgo"]
const DEFAULT_TREE := "oak"

# What the lobby says to earn each feat.
const FEATS := {
	"centipede": "Beat the Centipede on floor 3",
	"victory": "Win a run",
	"hundred_bugs": "Defeat 100 bugs in one run",
	"untouched": "Clear 4 fights in a row without being hurt",
	"five_families": "Have roots of 5 families joined at once",
	"four_at_once": "Defeat 4 bugs within 2 seconds",
	"three_trees": "Win a run with 3 different trees",
}

const TREES := {
	"oak": {
		"name": "Oak",
		"summary": "Steady and simple. No strengths, no weaknesses.",
		"unlock": {},
		"base_stats": preload("res://resources/base_player_stats.tres"),
		"stat_text": "50 health",
		"weapon": "sword",
		"leaf": "oak",
		"leaf_color": Color("#72d6bc"),
		"look": {
			"bark": Color("#8c6239"), "bark_lit": Color("#a57548"), "bark_shade": Color("#6b4426"),
			"twig": Color("#5d3f27"),
			"leaf_deep": Color("#4f7a3a"), "leaf_mid": Color("#7fae4a"), "leaf_young": Color("#b5d35c"),
			"foliage": "leaves", "base_foliage": 0.0, "bands": false, "falling": 0,
			"back_tint": Color(0.6, 0.7, 0.68),
		},
	},
	"cherry": {
		"name": "Cherry Blossom",
		"summary": "Fast and fragile. Dash through bugs and keep swinging.",
		"unlock": {"fertilizer": 5},
		"base_stats": preload("res://resources/cherry_player_stats.tres"),
		"stat_text": "40 health, 8% faster",
		"weapon": "fan",
		"leaf": "petal",
		"leaf_color": Color("#f29dbb"),
		"trait": {
			"id": "petal_step", "name": "Petal Step",
			"description": "Dashing through a bug cuts it for 40% attack damage.",
			"damage": 0.4,
		},
		"ability": {
			"id": "petal_burst", "name": "Petal Burst",
			"description": "Petals hit every bug close by for 50% attack damage and shove it away.",
			"cooldown": 10.0, "radius": 120.0, "damage": 0.5,
		},
		"zone": {
			"stat": "BLOSSOM", "color": Color("#ee8fb4"),
			"description": "+5% critical chance per point, up to 25%",
		},
		"look": {
			"bark": Color("#6e4a47"), "bark_lit": Color("#8d625b"), "bark_shade": Color("#4c3034"),
			"twig": Color("#553637"),
			"leaf_deep": Color("#d56f98"), "leaf_mid": Color("#f2a3c0"), "leaf_young": Color("#fde0ea"),
			"foliage": "blossom", "base_foliage": 5.0, "bands": true, "falling": 26,
			"back_tint": Color(0.82, 0.62, 0.74),
		},
	},
	"willow": {
		"name": "Weeping Willow",
		"summary": "Tough and slow. Keep bugs at the tip of the whip.",
		"unlock": {"feat": "centipede"},
		"base_stats": preload("res://resources/willow_player_stats.tres"),
		"stat_text": "60 health, 10% slower",
		"weapon": "switch",
		"leaf": "willow",
		"leaf_color": Color("#b4d168"),
		"ability": {
			"id": "gather", "name": "Gather",
			"description": "Strands drag nearby bugs to the tip of your whip for 25% attack damage.",
			"cooldown": 9.0, "radius": 240.0, "damage": 0.25,
		},
		"zone": {
			"stat": "SAP", "color": Color("#d9a441"),
			"description": "+0.2 health per bug killed per point, up to 1",
		},
		"look": {
			"bark": Color("#7d7257"), "bark_lit": Color("#9c9070"), "bark_shade": Color("#5a523e"),
			"twig": Color("#6b7a42"),
			"leaf_deep": Color("#5f8a48"), "leaf_mid": Color("#97b957"), "leaf_young": Color("#d2e288"),
			"foliage": "strands", "base_foliage": 3.0, "bands": false, "falling": 6,
			"back_tint": Color(0.6, 0.7, 0.68),
		},
	},
	"pine": {
		"name": "Pine",
		"summary": "Fights from far away. Stop, shoot, move on.",
		"unlock": {"feat": "victory"},
		"base_stats": preload("res://resources/pine_player_stats.tres"),
		"stat_text": "55 health, 8% slower",
		"weapon": "bow",
		"leaf": "pine",
		"leaf_color": Color("#4fa070"),
		"ability": {
			"id": "needle_ring", "name": "Needle Ring",
			"description": "Needles fly out in every direction for 45% attack damage.",
			"cooldown": 9.0, "damage": 0.45, "count": 12,
			"shot": {"look": "needle", "speed": 640.0, "range": 220.0, "radius": 8.0, "pierces": false},
		},
		"zone": {
			"stat": "NEEDLES", "color": Color("#5fb3a1"),
			"description": "+4% damage per point to far bugs, up to 20%",
		},
		"look": {
			"bark": Color("#6a4a38"), "bark_lit": Color("#86604a"), "bark_shade": Color("#47302a"),
			"twig": Color("#4f3a2c"),
			"leaf_deep": Color("#24543f"), "leaf_mid": Color("#3f7d57"), "leaf_young": Color("#86b878"),
			"foliage": "needles", "base_foliage": 8.0, "bands": false, "falling": 5,
			"back_tint": Color(0.6, 0.7, 0.68),
		},
	},
	"maple": {
		"name": "Maple",
		"summary": "Quick, and most dangerous when almost beaten.",
		"unlock": {"feat": "hundred_bugs"},
		"base_stats": preload("res://resources/maple_player_stats.tres"),
		"stat_text": "45 health, 4% faster",
		"weapon": "samara",
		"leaf": "maple",
		"leaf_color": Color("#f2983d"),
		# Its own colour is close to the usual red flash.
		"hurt_color": Color("#fff1bc"),
		"trait": {
			"id": "autumn_fire", "name": "Autumn Fire",
			"description": "Below half health you deal 15% more damage.",
			"damage": 0.15,
		},
		"zone": {
			"stat": "AUTUMN", "color": Color("#e07b3c"),
			"description": "+4% damage per point to half-dead bugs, up to 20%",
		},
		"look": {
			"bark": Color("#7a5a44"), "bark_lit": Color("#98735a"), "bark_shade": Color("#543b2f"),
			"twig": Color("#5a3c2c"),
			"leaf_deep": Color("#9c2f2a"), "leaf_mid": Color("#e0662f"), "leaf_young": Color("#f6bb4d"),
			"foliage": "leaves", "base_foliage": 5.0, "bands": false, "falling": 18,
			"back_tint": Color(0.8, 0.62, 0.56),
		},
	},
	"baobab": {
		"name": "Baobab",
		"summary": "Huge and slow. Every swing is a decision.",
		"unlock": {"fertilizer": 15},
		"base_stats": preload("res://resources/baobab_player_stats.tres"),
		"stat_text": "75 health, 15% slower",
		"weapon": "hammer",
		"leaf": "baobab",
		"leaf_color": Color("#a3a54f"),
		"ability": {
			"id": "bark_up", "name": "Bark Up",
			"description": "Thick bark blocks the next hit within 4 seconds.",
			"cooldown": 14.0, "duration": 4.0,
		},
		"zone": {
			"stat": "HEARTWOOD", "color": Color("#c0805a"),
			"description": "Hits hurt 4% less per point, up to 20%",
		},
		"look": {
			"bark": Color("#9a7a68"), "bark_lit": Color("#b89684"), "bark_shade": Color("#6f5549"),
			"twig": Color("#6b5245"),
			"leaf_deep": Color("#4f6b35"), "leaf_mid": Color("#86a04a"), "leaf_young": Color("#c6cf6e"),
			"foliage": "leaves", "base_foliage": 2.0, "bands": false, "falling": 0,
			"back_tint": Color(0.6, 0.7, 0.68), "trunk_scale": 1.7,
		},
	},
	"blackthorn": {
		"name": "Blackthorn",
		"summary": "Sharp on every side. Hurting it hurts back.",
		"unlock": {"feat": "untouched"},
		"base_stats": preload("res://resources/blackthorn_player_stats.tres"),
		"stat_text": "42 health, 5% faster",
		"weapon": "lance",
		"leaf": "thorn",
		"leaf_color": Color("#8f86d8"),
		"trait": {
			"id": "prickles", "name": "Prickles",
			"description": "When you are hurt, thorns hit bugs close by for 60% attack damage.",
			"damage": 0.6, "radius": 95.0,
		},
		"ability": {
			"id": "skewer", "name": "Skewer",
			"description": "Charge through bugs for 90% attack damage.",
			"cooldown": 8.0, "damage": 0.9, "duration": 0.26,
		},
		"zone": {
			"stat": "SLOE", "color": Color("#7f82d6"),
			"description": "+5% finisher damage per point, up to 25%",
		},
		"look": {
			"bark": Color("#463c4b"), "bark_lit": Color("#62566a"), "bark_shade": Color("#2b2431"),
			"twig": Color("#332b38"),
			"leaf_deep": Color("#aeb9c4"), "leaf_mid": Color("#dfe6ea"), "leaf_young": Color("#ffffff"),
			"foliage": "blossom", "base_foliage": 3.0, "bands": false, "falling": 10,
			"back_tint": Color(0.62, 0.64, 0.74), "thorns": true,
		},
	},
	"birch": {
		"name": "Birch",
		"summary": "Light and quick. Stay close and never stop cutting.",
		"unlock": {"feat": "five_families"},
		"base_stats": preload("res://resources/birch_player_stats.tres"),
		"stat_text": "38 health, 10% faster",
		"weapon": "daggers",
		"leaf": "birch",
		"leaf_color": Color("#e3ebcf"),
		"trait": {
			"id": "quick_cuts", "name": "Quick Cuts",
			"description": "Each hit within 1.5 seconds of the last adds 3% damage, up to 18%.",
			"damage": 0.03, "most": 6, "window": 1.5,
		},
		"ability": {
			"id": "shed_bark", "name": "Shed Bark",
			"description": "Spring back and leave a curl of bark that bursts for 90% attack damage.",
			"cooldown": 8.0, "damage": 0.9, "duration": 0.16, "fuse": 0.5, "radius": 75.0,
		},
		"zone": {
			"stat": "SILVER", "color": Color("#c3cfd8"),
			"description": "+5% damage per point after a dash, up to 25%",
		},
		"look": {
			"bark": Color("#ddd8c9"), "bark_lit": Color("#f6f2e6"), "bark_shade": Color("#a9a292"),
			"twig": Color("#6b574a"),
			"leaf_deep": Color("#6f8f3a"), "leaf_mid": Color("#adc04c"), "leaf_young": Color("#ece07a"),
			"foliage": "leaves", "base_foliage": 4.0, "bands": true, "falling": 10,
			"back_tint": Color(0.66, 0.72, 0.66), "band_color": Color("#3a332e"), "falling_shape": "oval",
		},
	},
	"palm": {
		"name": "Palm",
		"summary": "Few bugs, few problems. Many bugs, many coconuts.",
		"unlock": {"feat": "four_at_once"},
		"base_stats": preload("res://resources/palm_player_stats.tres"),
		"stat_text": "50 health, 3% slower",
		"weapon": "coconut",
		"leaf": "palm",
		"leaf_color": Color("#3fc873"),
		"trait": {
			"id": "windfall", "name": "Windfall",
			"description": "Beaten bugs drop a coconut that hits bugs around it for 40% attack damage.",
			"damage": 0.4, "radius": 62.0, "fall": 0.45,
		},
		"zone": {
			"stat": "SHORE", "color": Color("#e6c98a"),
			"description": "+4% damage per point with 3 bugs near, up to 20%",
		},
		"look": {
			"bark": Color("#a5865f"), "bark_lit": Color("#c6a679"), "bark_shade": Color("#765c40"),
			"twig": Color("#5f8a48"),
			"leaf_deep": Color("#237048"), "leaf_mid": Color("#45a864"), "leaf_young": Color("#b4dd74"),
			"foliage": "fronds", "base_foliage": 5.0, "bands": false, "falling": 0,
			"back_tint": Color(0.6, 0.72, 0.7), "rings": true,
		},
	},
	"ginkgo": {
		"name": "Ginkgo",
		"summary": "Ancient and steady. Everything stops when the bell rings.",
		"unlock": {"feat": "three_trees"},
		"base_stats": preload("res://resources/ginkgo_player_stats.tres"),
		"stat_text": "65 health, 12% slower",
		"weapon": "flail",
		"leaf": "ginkgo",
		"leaf_color": Color("#f6cd4c"),
		"ability": {
			"id": "great_toll", "name": "Great Toll",
			"description": "Bugs close by take 40% attack damage and stand still for 1.2 seconds.",
			"cooldown": 12.0, "damage": 0.4, "radius": 170.0, "stun": 1.2,
		},
		"zone": {
			"stat": "AGES", "color": Color("#e2b23c"),
			"description": "Ability recharges 5% faster per point, up to 25%",
		},
		"look": {
			"bark": Color("#8a7866"), "bark_lit": Color("#a8957f"), "bark_shade": Color("#5e5044"),
			"twig": Color("#6a5a48"),
			"leaf_deep": Color("#c48a1c"), "leaf_mid": Color("#f0bd33"), "leaf_young": Color("#ffe88c"),
			"foliage": "fans", "base_foliage": 5.0, "bands": false, "falling": 22,
			"back_tint": Color(0.76, 0.68, 0.5),
		},
	},
}


static func tree(tree_id: String) -> Dictionary:
	return TREES.get(tree_id, TREES[DEFAULT_TREE])

extends Node2D

signal stat_totals_changed(totals: Dictionary)
# Family id to the size of its largest joined group.
signal root_families_changed(counts: Dictionary)
signal unlocked_skills_changed(skill_ids: Array[String])
signal meta_combat_effects_changed(effects: Dictionary)

const PANEL_X := 920.0
const MAP_SIZE := Vector2(2400.0, 1900.0)
const SOIL_LINE_Y := 300.0
const SKY_PAN_DISTANCE := 320.0
const MIN_CAMERA_ZOOM := 0.5
const MAX_CAMERA_ZOOM := 1.5
const CAMERA_ZOOM_FACTOR := 1.1
const SOIL_CLEARANCE := 3.0
const ORIGIN_POSITION := Vector2(1200.0, 328.0)
const CONNECTION_RADIUS := 20.0
const MIN_BRANCH_ANGLE_DEGREES := 10.0
const MIN_CROSSING_ANGLE_DEGREES := 45.0
const ANCESTOR_COLLISION_DEPTH := 2
const RootArt := preload("res://scripts/root_art.gd")
const SkyArt := preload("res://scripts/sky_art.gd")
const SoilArt := preload("res://scripts/soil_art.gd")
const TreeArt := preload("res://scripts/tree_art.gd")
const TreeFall := preload("res://scripts/tree_fall.gd")
const GameSettings := preload("res://scripts/game_settings.gd")
const TreeSway := preload("res://scripts/tree_sway.gd")
const TreeCritters := preload("res://scripts/tree_critters.gd")
const Moles := preload("res://scripts/moles.gd")
const ZoneArt := preload("res://scripts/zone_art.gd")
const RootPieceView := preload("res://scripts/root_piece_view.gd")
const RootFamilies := preload("res://scripts/root_families.gd")
const HudArt := preload("res://scripts/hud_art.gd")
const SurfaceCritters := preload("res://scripts/surface_critters.gd")
const TreeTypes := preload("res://scripts/tree_types.gd")
# The tree trunk thickens each time this many upgrades have been grown.
const TRUNK_STAGE_UPGRADES := 4
const TRUNK_MAX_STAGE := 6
const TREE_GROWTH_SECONDS := 1.1
# Leaf sprays on each 80 px of branch: for every repeatable level anywhere on the tree,
# and extra for each level on the same main limb.
const SPRAYS_PER_LEVEL := 0.55
const SPRAYS_PER_LIMB_LEVEL := 0.6
# Animals move into the tree once it has this many upgrades. Each takes the first perch
# whose branch is owned: [branch, how far along it].
const TREE_RESIDENTS := [
	{"kind": "bluetit", "upgrades": 3, "perches": [["quickstep", 0.55], ["silk_cutter", 0.55], ["sunlight", 0.8], ["silk_guard", 0.8]]},
	{"kind": "squirrel", "upgrades": 6, "perches": [["quiet_instinct", 0.45], ["silk_cutter", 0.4], ["silk_guard", 0.75], ["sunlight", 0.75]]},
	{"kind": "butterflies", "upgrades": 9, "perches": [["extra_shoot", 1.0], ["trunk", 1.0]]},
	{"kind": "owl", "upgrades": 12, "perches": [["sunlight", 0.5], ["silk_guard", 0.5]]},
	{"kind": "woodpecker", "upgrades": 15, "perches": [["trunk", 0.5]]},
	{"kind": "dormouse", "upgrades": 18, "perches": [["second_leaf", 0.5], ["waxy_cuticle", 0.5], ["wide_canopy", 0.5]]},
	{"kind": "bat", "upgrades": 22, "perches": [["sunlight", 0.85], ["silk_guard", 0.85]]},
	{"kind": "nest", "upgrades": 26, "perches": [["harvest", 0.35], ["buried_cache", 0.4], ["wide_canopy", 0.5]]},
	{"kind": "raccoon", "upgrades": 30, "perches": [["silk_guard", 0.5]]}
]
# The lobby opens looking up at the tree.
const LOBBY_CAMERA_Y := 125.0
const BUD_SHOOT_WIDTH := 3.5
const MAX_SWAY := 6.0
# Where falling petals start.
const CROWN_AREA := Rect2(990.0, 10.0, 420.0, 260.0)
# Slow twinkling and swaying does not need a redraw every frame.
const SKY_REDRAW_SECONDS := 0.1
const BUD_REDRAW_SECONDS := 0.06
const ROOT_REDRAW_SECONDS := 0.12
const PANEL_REDRAW_MSEC := 100
# Extra map drawn around the view, so a drag seldom shows ground that needs a repaint.
const SCENERY_MARGIN := 160.0
const CONNECTION_TOUCH_TOLERANCE := 10.0
const ROCK_CLEARANCE := 5.0
const SOIL_MODIFIERS := [
	{
		"id": "rocks",
		"name": "Rocks",
		"kind": "obstacle",
		"visual": "rock",
		"color": Color("#a3a998"),
		"effect_label": "ROOT BLOCKER",
		"default_enabled": true,
		"count": 30,
		"radius_min": 24.0,
		"radius_max": 38.0,
		"stat_multiplier": 1.0,
		"fertilizer_reward": 1
	},
	{
		"id": "loam",
		"name": "Loam",
		"kind": "stat_field",
		"visual": "air_pockets",
		"color": Color("#a7c3b4"),
		"effect_label": "NO STAT GAIN",
		"default_enabled": false,
		"count": 18,
		"radius_min": 32.0,
		"radius_max": 58.0,
		"stat_multiplier": 0.0,
		"fertilizer_reward": 1
	},
	{
		"id": "mulch",
		"name": "Mulch",
		"kind": "stat_field",
		"visual": "mulch",
		"color": Color("#c4a46d"),
		"effect_label": "1.5X STAT GAIN",
		"default_enabled": false,
		"count": 8,
		"radius_min": 22.0,
		"radius_max": 42.0,
		"stat_multiplier": 1.5,
		"fertilizer_reward": 0
	}
]
const SOIL_REWARD_FLOOR := 3
const SOIL_TOGGLE_Y := 656.0
const SOIL_TOGGLE_GAP := 6.0
const SOIL_TOGGLE_WIDTH := 100.0
const META_RESET_RECT := Rect2(Vector2(PANEL_X + 26.0, 262.0), Vector2(308.0, 30.0))
const MYCORRHIZAL_BRIDGE_BONUS := 0.25
const META_SAVE_PATH := "user://sky_roots_meta_progression.cfg"
const META_SAVE_VERSION := 4
const STARTING_META_POINTS := 5

# Stat zones. "weights" maps each stat to how much a root in the falloff adds
# (1.0 for a single stat; blends give 0.4 of each of two stats). "center" is the
# fixed layout used by tests; runs use randomised centers (see _build_zone_layout).
# Zones with an "unlock" key stay hidden and give nothing until that flag is active.
const STAT_ZONES := [
	{
		"name": "DAMAGE",
		"color": Color("#d47b63"),
		"center": Vector2(850.0, 500.0),
		"falloff": Vector2(230.0, 220.0),
		"weights": {"DAMAGE": 1.0}
	},
	{
		"name": "MOVEMENT",
		"color": Color("#6baed0"),
		"center": Vector2(1550.0, 500.0),
		"falloff": Vector2(230.0, 220.0),
		"weights": {"MOVEMENT": 1.0}
	},
	{
		"name": "ATTACK SPEED",
		"color": Color("#d2b45f"),
		"center": Vector2(1000.0, 1130.0),
		"falloff": Vector2(230.0, 220.0),
		"weights": {"ATTACK SPEED": 1.0}
	},
	{
		"name": "HEALTH",
		"color": Color("#82bd7b"),
		"center": Vector2(1400.0, 1130.0),
		"falloff": Vector2(230.0, 220.0),
		"weights": {"HEALTH": 1.0}
	},
	{
		"name": "EVASION",
		"color": Color("#c9e27a"),
		"center": Vector2(600.0, 1000.0),
		"falloff": Vector2(230.0, 220.0),
		"weights": {"EVASION": 1.0},
		"unlock": "evasion_zone"
	},
	{
		"name": "MOMENTUM",
		"color": Color("#a074c4"),
		"center": Vector2(2000.0, 560.0),
		"falloff": Vector2(230.0, 220.0),
		"weights": {"MOMENTUM": 1.0},
		"unlock": "momentum_zone"
	},
	{
		"name": "DAMAGE + SPEED",
		"color": Color("#d39861"),
		"center": Vector2(260.0, 1300.0),
		"falloff": Vector2(230.0, 220.0),
		"weights": {"DAMAGE": 0.4, "ATTACK SPEED": 0.4},
		"unlock": "blend_zones"
	},
	{
		"name": "MOVE + HEALTH",
		"color": Color("#76b6a6"),
		"center": Vector2(1850.0, 1450.0),
		"falloff": Vector2(230.0, 220.0),
		"weights": {"MOVEMENT": 0.4, "HEALTH": 0.4},
		"unlock": "blend_zones"
	},
	# A place kept for the selected tree's own zone, filled in by _refresh_tree_zone.
	# Its title, colour and weights come from the tree, so switching trees never moves the other zones.
	{
		"name": "TREE ZONE",
		"color": Color.WHITE,
		"center": Vector2(1300.0, 1670.0),
		"falloff": Vector2(230.0, 220.0),
		"weights": {},
		"unlock": "tree_zone"
	}
]
# Every stat that a zone can feed. Totals are keyed by these names.
const STAT_NAMES := [
	"DAMAGE", "MOVEMENT", "ATTACK SPEED", "HEALTH", "EVASION", "MOMENTUM", "BLOSSOM", "SAP",
	"NEEDLES", "AUTUMN", "HEARTWOOD", "SLOE", "SILVER", "SHORE", "AGES"
]
# The stats that Deep Roots, Mycorrhizal Bridge and Deeper Reach act on.
const CORE_STAT_NAMES := ["DAMAGE", "MOVEMENT", "ATTACK SPEED", "HEALTH"]
# Randomised layout rules (centres are chosen per lobby load).
const ZONE_MIN_SPACING := 400.0
const ZONE_ORIGIN_RANGE := 500.0
const ZONE_BUBBLE_CLEARANCE := 120.0
const ZONE_LAYOUT_ATTEMPTS := 200
const ZONE_POINT_ATTEMPTS := 300
# Hand-made layout that satisfies every rule above; used when sampling keeps failing.
const FALLBACK_ZONE_CENTERS := {
	"DAMAGE": Vector2(900.0, 620.0),
	"MOVEMENT": Vector2(1500.0, 620.0),
	"ATTACK SPEED": Vector2(1000.0, 1130.0),
	"HEALTH": Vector2(1420.0, 1130.0),
	"EVASION": Vector2(600.0, 1000.0),
	"MOMENTUM": Vector2(2000.0, 560.0),
	"DAMAGE + SPEED": Vector2(260.0, 1300.0),
	"MOVE + HEALTH": Vector2(1850.0, 1450.0),
	"TREE ZONE": Vector2(1300.0, 1670.0)
}

const SKILL_BUBBLES := [
	{
		"id": "critical_bloom",
		"name": "CRITICAL BLOOM",
		"description": "10% chance: 175% damage",
		"position": Vector2(850.0, 760.0),
		"radius": 46.0
	},
	{
		"id": "root_whip",
		"name": "ROOT WHIP",
		"description": "Right-click sweep + parry",
		"position": Vector2(850.0, 1390.0),
		"radius": 46.0
	},
	{
		"id": "swift_thorn",
		"name": "SWIFT THORN",
		"description": "3 Movement = +1 damage",
		"position": Vector2(1550.0, 760.0),
		"radius": 46.0
	},
	{
		"id": "deep_roots",
		"name": "DEEP ROOTS",
		"description": "+0.5 to all root stats",
		"position": Vector2(1200.0, 1500.0),
		"radius": 48.0
	},
	{
		"id": "mycorrhizal_bridge",
		"name": "MYCORRHIZAL BRIDGE",
		"description": "+0.25 all stats across 2+ zones",
		"position": Vector2(1200.0, 930.0),
		"radius": 48.0
	},
	{
		"id": "second_wind",
		"name": "SECOND WIND",
		"description": "+1 dash charge",
		"position": Vector2(650.0, 1650.0),
		"radius": 28.0,
		"unlock": "second_wind"
	},
	{
		"id": "dew_drop",
		"name": "DEW DROP",
		"description": "Heal 3% on clearing a room",
		"position": Vector2(620.0, 640.0),
		"radius": 28.0,
		"unlock": "dew_drop"
	},
	{
		"id": "light_step",
		"name": "LIGHT STEP",
		"description": "Dash recharges 10% faster",
		"position": Vector2(1780.0, 640.0),
		"radius": 28.0,
		"unlock": "light_step"
	},
	{
		"id": "long_stem",
		"name": "LONG STEM",
		"description": "Weapon reach +6%",
		"position": Vector2(1780.0, 1650.0),
		"radius": 28.0,
		"unlock": "long_stem"
	}
]

const META_TREE_NODES := [
	{
		"id": "seed", "name": "Seed", "description": "The root of permanent growth.",
		"parent": "", "position": Vector2(1200.0, 289.0), "depth": 0, "cost": 0
	},
	{
		"id": "trunk", "name": "First Growth", "description": "Unlock stat gains from your root network.",
		"parent": "seed", "position": Vector2(1200.0, 212.0), "depth": 1, "cost": 1, "growth_role": "trunk",
		"unlocks": ["root_stats"]
	},
	{
		"id": "silk_guard", "name": "Silk Guard", "description": "Unlock melee parry, with a 0.12s longer window.",
		"parent": "trunk", "position": Vector2(1096.0, 166.0), "depth": 2, "cost": 1, "growth_role": "branch",
		"unlocks": ["parry"],
		"effects": {"parry_duration_bonus": 0.12}
	},
	{
		"id": "silk_cutter", "name": "Silk Cutter", "description": "Parry also blocks projectiles.",
		"parent": "silk_guard", "position": Vector2(1006.0, 132.0), "depth": 3, "cost": 1, "growth_role": "offshoot",
		"effects": {"parry_projectiles": 1}
	},
	{
		"id": "waxy_cuticle", "name": "Waxy Cuticle", "description": "Block the first hit on every floor.",
		"parent": "silk_guard", "position": Vector2(1062.0, 96.0), "depth": 3, "cost": 1, "growth_role": "offshoot",
		"effects": {"leaf_shield": 1}
	},
	{
		"id": "second_leaf", "name": "Second Leaf", "description": "Once per run, survive death at half health.",
		"parent": "waxy_cuticle", "position": Vector2(1012.0, 52.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"revive": 1}
	},
	{
		"id": "extra_shoot", "name": "Extra Shoot", "description": "Start each run with 4 roots.",
		"parent": "trunk", "position": Vector2(1204.0, 142.0), "depth": 2, "cost": 1, "growth_role": "branch",
		"effects": {"starting_roots": 1}
	},
	{
		"id": "forked_start", "name": "Forked Start", "description": "One starting root is always a Fork.",
		"parent": "extra_shoot", "position": Vector2(1192.0, 80.0), "depth": 3, "cost": 1, "growth_role": "offshoot",
		"effects": {"starting_fork": 1}
	},
	{
		"id": "buried_cache", "name": "Buried Cache", "description": "Treasure rooms give 2 roots.",
		"parent": "forked_start", "position": Vector2(1176.0, 22.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"treasure_roots": 1}
	},
	{
		"id": "sunlight", "name": "Sunlight", "description": "Gain 25% more exp.",
		"parent": "trunk", "position": Vector2(1306.0, 162.0), "depth": 2, "cost": 1, "growth_role": "branch",
		"effects": {"experience_bonus": 0.25}
	},
	{
		"id": "quickstep", "name": "Quickstep", "description": "Hold a second dash charge.",
		"parent": "sunlight", "position": Vector2(1398.0, 128.0), "depth": 3, "cost": 1, "growth_role": "offshoot",
		"effects": {"dash_charges": 1}
	},
	{
		"id": "wide_canopy", "name": "Wide Canopy", "description": "Choose from 4 roots on level-up.",
		"parent": "sunlight", "position": Vector2(1338.0, 92.0), "depth": 3, "cost": 1, "growth_role": "offshoot",
		"effects": {"level_options": 1}
	},
	{
		"id": "second_look", "name": "Second Look", "description": "Once per run, reroll a choice of roots.",
		"parent": "wide_canopy", "position": Vector2(1306.0, 38.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"rerolls": 1}
	},
	{
		"id": "harvest", "name": "Harvest", "description": "Winning a run pays 3 extra fertilizer.",
		"parent": "wide_canopy", "position": Vector2(1376.0, 44.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"victory_fertilizer": 3}
	},
	{
		"id": "sap_flow", "name": "Sap Flow", "description": "Recover 10% health on each new floor.",
		"parent": "second_leaf", "position": Vector2(972.0, 8.0), "depth": 5, "cost": 1, "growth_role": "leaf",
		"effects": {"floor_heal": 0.1}
	},
	{
		"id": "root_hairs", "name": "Root Hairs", "description": "Skill spots are 15% easier to reach.",
		"parent": "buried_cache", "position": Vector2(1120.0, 6.0), "depth": 5, "cost": 1, "growth_role": "leaf",
		"effects": {"skill_reach": 0.15}
	},
	{
		"id": "morning_dew", "name": "Morning Dew", "description": "Start each run with 10 exp.",
		"parent": "harvest", "position": Vector2(1420.0, 6.0), "depth": 5, "cost": 1, "growth_role": "leaf",
		"effects": {"starting_experience": 10}
	},
	{
		"id": "quiet_instinct", "name": "Quiet Instinct", "description": "Unlocks Evasion, Dew Drop, Sleeper and Sponge.",
		"parent": "silk_guard", "position": Vector2(1018.0, 218.0), "depth": 3, "cost": 3, "growth_role": "offshoot",
		"unlocks": ["evasion_zone", "dew_drop", "quiet_instinct_roots"]
	},
	{
		"id": "restless_growth", "name": "Restless Growth", "description": "Unlocks Momentum, Light Step, Second Wind, Tuber and Weeper.",
		"parent": "sunlight", "position": Vector2(1384.0, 204.0), "depth": 3, "cost": 3, "growth_role": "offshoot",
		"unlocks": ["momentum_zone", "light_step", "second_wind", "restless_growth_roots"]
	},
	{
		"id": "crossbreeding", "name": "Crossbreeding", "description": "Unlocks blend zones, Long Stem, Graft, Lightning and Mycelium.",
		"parent": "extra_shoot", "position": Vector2(1266.0, 82.0), "depth": 3, "cost": 3, "growth_role": "offshoot",
		"unlocks": ["blend_zones", "long_stem", "crossbreeding_roots"]
	},
	{
		"id": "pruning", "name": "Pruning", "description": "Once per floor, cut an end root back into stock ({prune}).",
		"parent": "extra_shoot", "position": Vector2(1130.0, 106.0), "depth": 3, "cost": 3, "growth_role": "offshoot",
		"effects": {"prune": 1}
	},
	{
		"id": "perfect_guard", "name": "Perfect Guard", "description": "Parry within 0.15s of raising your guard: stun bugs close by for 0.8s and get a dash back.",
		"parent": "silk_cutter", "position": Vector2(949.0, 157.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"perfect_guard": 1}
	},
	{
		"id": "unbroken", "name": "Unbroken", "description": "Each bug beaten gives +1% damage, up to 10%. Being hurt resets it.",
		"parent": "silk_cutter", "position": Vector2(954.0, 92.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"unbroken": 0.01}
	},
	{
		"id": "last_drops", "name": "Last Drops", "description": "Winning a fight below 30% health heals 10%.",
		"parent": "waxy_cuticle", "position": Vector2(1057.0, 9.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"low_health_heal": 0.1}
	},
	{
		"id": "clean_cut", "name": "Clean Cut", "description": "A finisher that interrupts a bug stuns it 0.3s longer.",
		"parent": "crossbreeding", "position": Vector2(1250.0, 11.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"clean_cut": 0.3}
	},
	{
		"id": "close_call", "name": "Close Call", "description": "Dash through an attack and your next hit deals 20% more.",
		"parent": "quickstep", "position": Vector2(1457.0, 104.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"close_call": 0.2}
	},
	{
		"id": "spotless", "name": "Spotless", "description": "Winning a fight unhurt gives 25 exp.",
		"parent": "quickstep", "position": Vector2(1445.0, 169.0), "depth": 4, "cost": 1, "growth_role": "offshoot",
		"effects": {"unhurt_experience": 25}
	}
]

# Bought any number of times up to the limit. Entries in a group share their
# level limit and price. The next level costs base_cost (default 1) plus the
# group's current level.
const REPEAT_MAX_LEVEL := 5
const REPEAT_UPGRADES := [
	{"id": "thicker_bark", "name": "Thicker Bark", "parent": "silk_guard", "position": Vector2(1030.0, 174.0), "description": "+2% health per level.", "group": "bark", "effect": "health_bonus", "amount": 0.02},
	{"id": "supple_stem", "name": "Supple Stem", "parent": "silk_guard", "position": Vector2(1084.0, 222.0), "description": "+5% slow resistance per level.", "group": "supple", "effect": "slow_resistance", "amount": 0.05, "base_cost": 2},
	{"id": "reach_damage", "name": "Deeper Reach: Damage", "parent": "extra_shoot", "position": Vector2(1150.0, 138.0), "description": "+0.1 Damage per level.", "group": "reach", "stat": "DAMAGE", "amount": 0.1},
	{"id": "reach_movement", "name": "Deeper Reach: Movement", "parent": "extra_shoot", "position": Vector2(1258.0, 134.0), "description": "+0.1 Movement per level.", "group": "reach", "stat": "MOVEMENT", "amount": 0.1},
	{"id": "reach_speed", "name": "Deeper Reach: Speed", "parent": "extra_shoot", "position": Vector2(1230.0, 52.0), "description": "+0.1 Attack Speed per level.", "group": "reach", "stat": "ATTACK SPEED", "amount": 0.1},
	{"id": "reach_health", "name": "Deeper Reach: Health", "parent": "extra_shoot", "position": Vector2(1154.0, 64.0), "description": "+0.1 Health per level.", "group": "reach", "stat": "HEALTH", "amount": 0.1},
	{"id": "richer_soil", "name": "Richer Soil", "parent": "sunlight", "position": Vector2(1372.0, 166.0), "description": "+2% exp per level.", "group": "soil", "effect": "experience_bonus", "amount": 0.02},
	{"id": "sweet_sap", "name": "Sweet Sap", "parent": "silk_guard", "position": Vector2(1124.0, 216.0), "description": "Skipping a choice of roots heals 2% more per level.", "group": "sap", "effect": "skip_heal", "amount": 0.02}
]
# Full Bloom: a group at its level limit opens into a flower with a small perk.
const REPEAT_BLOOMS := {
	"bark": {"description": "beating the Centipede heals 10%.", "effects": {"centipede_heal": 0.1}},
	"supple": {"description": "a dash ends a slow.", "effects": {"dash_ends_slow": 1}},
	"reach": {"description": "your highest Reach stat gets +0.1 more.", "effects": {"reach_bloom": 0.1}},
	"soil": {"description": "winning a challenge room gives 20 exp.", "effects": {"challenge_experience": 20}},
	"sap": {"description": "skipping at full health gives 10 exp.", "effects": {"full_health_skip_experience": 10}}
}

const ROOT_PARTS := {
	"origin": {
		"name": "Origin",
		"color": Color("#a8d977"),
		"ports": [Vector2(14.0, 0.0)],
		"angles": [0.0],
	},
	"feeder": {
		"name": "Feeder",
		"family": "fairy_ring",
		"color": Color("#a982a8"),
		"effect": "+25% per feeder directly before it.",
		"ports": [Vector2(108.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -8.0), Vector2(28.0, -7.0), Vector2(58.0, -5.0),
			Vector2(84.0, -3.0), Vector2(108.0, 0.0), Vector2(84.0, 3.0),
			Vector2(58.0, 5.0), Vector2(28.0, 7.0), Vector2(0.0, 8.0)
		]
	},
	"bend": {
		"name": "Bend",
		"family": "hoarfrost",
		"color": Color("#7d95b0"),
		"effect": "The next root ignores loam.",
		"ports": [Vector2(114.0, -61.0)],
		"angles": [-0.62],
		"body": [
			Vector2(0.0, -6.0), Vector2(34.0, -6.0), Vector2(47.0, -10.0),
			Vector2(58.0, -20.0), Vector2(72.0, -37.0), Vector2(85.0, -52.0),
			Vector2(100.0, -59.0), Vector2(114.0, -61.0), Vector2(104.0, -52.0),
			Vector2(101.0, -47.0), Vector2(94.0, -42.0), Vector2(84.0, -31.0),
			Vector2(70.0, -14.0), Vector2(56.0, -4.0), Vector2(47.0, 0.0),
			Vector2(0.0, 0.0)
		]
	},
	"fork": {
		"name": "Fork",
		"family": "bramble",
		"color": Color("#b0705a"),
		"effect": "Roots on its two ends get +50%.",
		"ports": [Vector2(114.0, -48.0), Vector2(114.0, 48.0)],
		"angles": [-0.62, 0.62],
		"body": [
			Vector2(0.0, -5.0), Vector2(38.0, -5.0), Vector2(50.0, -10.0),
			Vector2(86.0, -43.0), Vector2(100.0, -49.0), Vector2(114.0, -48.0),
			Vector2(103.0, -39.0), Vector2(96.0, -37.0), Vector2(58.0, -5.0),
			Vector2(50.0, 0.0), Vector2(58.0, 5.0), Vector2(96.0, 37.0),
			Vector2(103.0, 39.0), Vector2(114.0, 48.0), Vector2(100.0, 49.0),
			Vector2(86.0, 43.0), Vector2(50.0, 10.0), Vector2(38.0, 5.0),
			Vector2(0.0, 5.0)
		]
	},
	"bulb": {
		"name": "Bulb",
		"family": "moonseed",
		"color": Color("#c2a468"),
		"effect": "2x stats while nothing grows from it.",
		"ports": [Vector2(134.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -5.0), Vector2(45.0, -5.0), Vector2(78.0, -8.0),
			Vector2(100.0, -13.0), Vector2(118.0, -8.0), Vector2(134.0, 0.0),
			Vector2(118.0, 8.0), Vector2(100.0, 13.0), Vector2(78.0, 8.0),
			Vector2(45.0, 5.0), Vector2(0.0, 5.0)
		]
	},
	"lightning": {
		"name": "Lightning",
		"family": "fairy_ring",
		"unlock": "crossbreeding_roots",
		"color": Color("#d3a5f2"),
		"effect": "Copies half its parent bonus.",
		"ports": [Vector2(130.0, -27.5)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -3.0), Vector2(35.0, -3.0), Vector2(59.0, -3.0),
			Vector2(82.0, -33.0), Vector2(88.0, -37.5), Vector2(93.0, -34.0),
			Vector2(89.5, -30.5), Vector2(130.0, -30.5), Vector2(130.0, -24.5),
			Vector2(89.5, -24.5), Vector2(84.0, -27.0), Vector2(57.5, 2.5),
			Vector2(53.0, 5.0), Vector2(48.0, 2.0), Vector2(54.0, -3.0),
			Vector2(35.0, 3.0), Vector2(0.0, 2.5)
		]
	},
	"taproot": {
		"name": "Taproot",
		"family": "hoarfrost",
		"color": Color("#6fa3cf"),
		"effect": "Stronger the farther it is from the origin.",
		"ports": [Vector2(170.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -8.0), Vector2(60.0, -6.0), Vector2(120.0, -4.0), Vector2(170.0, 0.0), Vector2(120.0, 4.0), Vector2(60.0, 6.0), Vector2(0.0, 8.0)
		]
	},
	"creeper": {
		"name": "Creeper",
		"family": "bramble",
		"color": Color("#8fb04f"),
		"effect": "Can cross rocks.",
		"ports": [Vector2(120.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -4.0), Vector2(30.0, -12.0), Vector2(60.0, -2.0), Vector2(90.0, -12.0), Vector2(120.0, 0.0), Vector2(90.0, -4.0), Vector2(60.0, 6.0), Vector2(30.0, -4.0), Vector2(0.0, 4.0)
		]
	},
	"nodule": {
		"name": "Nodule",
		"family": "moonseed",
		"color": Color("#f3dfa6"),
		"effect": "Doubles its parent bonus. Ends the branch.",
		"center": Vector2(32.0, 0.0),
		"ports": [],
		"angles": [],
		"body": [
			Vector2(0.0, -3.0), Vector2(16.0, -4.0), Vector2(26.0, -14.0), Vector2(42.0, -12.0), Vector2(48.0, 0.0), Vector2(42.0, 12.0), Vector2(26.0, 14.0), Vector2(16.0, 4.0), Vector2(0.0, 3.0)
		]
	},
	"graft": {
		"name": "Graft",
		"family": "bramble",
		"unlock": "crossbreeding_roots",
		"color": Color("#c77f8e"),
		"effect": "Tip on another branch: both ends +50%.",
		"ports": [Vector2(104.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -5.0), Vector2(80.0, -4.0), Vector2(92.0, -10.0), Vector2(104.0, 0.0), Vector2(92.0, 10.0), Vector2(80.0, 4.0), Vector2(0.0, 5.0)
		]
	},
	"mycelium": {
		"name": "Mycelium",
		"family": "fairy_ring",
		"unlock": "crossbreeding_roots",
		"color": Color("#e6dcf0"),
		"effect": "Weak. Passes connection bonuses through.",
		"ports": [Vector2(150.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -2.0), Vector2(150.0, -2.0), Vector2(150.0, 2.0), Vector2(0.0, 2.0)
		]
	},
	"thorn": {
		"name": "Thorn",
		"family": "bramble",
		"color": Color("#c65b7c"),
		"effect": "+damage per root behind; half if in a zone.",
		"ports": [Vector2(110.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -5.0), Vector2(25.0, -5.0), Vector2(33.0, -15.0), Vector2(40.0, -5.0), Vector2(65.0, -4.0), Vector2(73.0, -13.0), Vector2(80.0, -3.0), Vector2(110.0, 0.0), Vector2(80.0, 3.0), Vector2(68.0, 13.0), Vector2(60.0, 4.0), Vector2(33.0, 5.0), Vector2(25.0, 13.0), Vector2(18.0, 5.0), Vector2(0.0, 5.0)
		]
	},
	"sponge": {
		"name": "Sponge",
		"family": "fairy_ring",
		"unlock": "quiet_instinct_roots",
		"color": Color("#8f7fdc"),
		"effect": "Removes loam patches it touches.",
		"ports": [Vector2(96.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -6.0), Vector2(20.0, -12.0), Vector2(38.0, -8.0), Vector2(56.0, -13.0), Vector2(76.0, -9.0), Vector2(96.0, 0.0), Vector2(76.0, 9.0), Vector2(56.0, 13.0), Vector2(38.0, 8.0), Vector2(20.0, 12.0), Vector2(0.0, 6.0)
		]
	},
	"tuber": {
		"name": "Tuber",
		"family": "moonseed",
		"unlock": "restless_growth_roots",
		"color": Color("#dccf9a"),
		"effect": "No stats. +1 fertilizer at floor 4. -20% exp.",
		"ports": [Vector2(92.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -4.0), Vector2(20.0, -6.0), Vector2(38.0, -18.0), Vector2(62.0, -20.0), Vector2(82.0, -10.0), Vector2(92.0, 0.0), Vector2(82.0, 10.0), Vector2(62.0, 20.0), Vector2(38.0, 18.0), Vector2(20.0, 6.0), Vector2(0.0, 4.0)
		]
	},
	"weeper": {
		"name": "Weeper",
		"family": "hoarfrost",
		"unlock": "restless_growth_roots",
		"color": Color("#7ec8e3"),
		"effect": "+40% stats when growing downward.",
		"ports": [Vector2(110.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -5.0), Vector2(60.0, -5.0), Vector2(85.0, 4.0), Vector2(110.0, 0.0),
			Vector2(95.0, 16.0), Vector2(75.0, 12.0), Vector2(50.0, 5.0), Vector2(0.0, 5.0)
		]
	},
	"sleeper": {
		"name": "Sleeper",
		"family": "hoarfrost",
		"unlock": "quiet_instinct_roots",
		"color": Color("#a9bccd"),
		"effect": "Hit at half health: 2x for 8s. No HEALTH.",
		"ports": [Vector2(90.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -4.0), Vector2(50.0, -4.0), Vector2(60.0, -11.0), Vector2(74.0, -9.0), Vector2(90.0, 0.0), Vector2(74.0, 9.0), Vector2(60.0, 11.0), Vector2(50.0, 4.0), Vector2(0.0, 4.0)
		]
	},
	"briar": {
		"name": "Briar",
		"family": "bramble",
		"color": Color("#a8324f"),
		"effect": "+1 Damage, -0.5 Health, wherever it grows.",
		"ports": [Vector2(112.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -5.0), Vector2(20.0, -6.0), Vector2(30.0, -14.0), Vector2(38.0, -7.0), Vector2(58.0, -9.0), Vector2(66.0, -18.0), Vector2(74.0, -8.0), Vector2(94.0, -4.0), Vector2(112.0, 0.0), Vector2(94.0, 4.0), Vector2(84.0, 14.0), Vector2(76.0, 6.0), Vector2(54.0, 5.0), Vector2(46.0, 15.0), Vector2(38.0, 6.0), Vector2(18.0, 5.0), Vector2(0.0, 5.0)
		]
	},
	"crescent": {
		"name": "Crescent",
		"family": "moonseed",
		"color": Color("#e9c96a"),
		"effect": "Waxes: +10% stats each floor, up to +30%.",
		"ports": [Vector2(100.0, -30.0)],
		"angles": [-0.9],
		"body": [
			Vector2(0.0, -4.0), Vector2(24.0, 0.0), Vector2(46.0, 2.0), Vector2(66.0, -2.0), Vector2(84.0, -14.0), Vector2(100.0, -30.0), Vector2(92.0, -6.0), Vector2(74.0, 12.0), Vector2(48.0, 20.0), Vector2(22.0, 16.0), Vector2(0.0, 4.0)
		]
	},
	"icicle": {
		"name": "Icicle",
		"family": "hoarfrost",
		"color": Color("#8ed0ee"),
		"effect": "+30% stats with no other branch close by.",
		"ports": [Vector2(140.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -9.0), Vector2(30.0, -8.0), Vector2(42.0, -13.0), Vector2(52.0, -7.0), Vector2(90.0, -5.0), Vector2(140.0, 0.0), Vector2(90.0, 5.0), Vector2(66.0, 7.0), Vector2(58.0, 13.0), Vector2(48.0, 7.0), Vector2(24.0, 8.0), Vector2(0.0, 9.0)
		]
	},
	"puffball": {
		"name": "Puffball",
		"family": "fairy_ring",
		"color": Color("#b98ae6"),
		"effect": "-20% alone. +20% per other Puffball, up to +40%.",
		"ports": [Vector2(88.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -4.0), Vector2(20.0, -5.0), Vector2(28.0, -17.0), Vector2(44.0, -22.0), Vector2(60.0, -17.0), Vector2(68.0, -5.0), Vector2(88.0, 0.0), Vector2(68.0, 5.0), Vector2(60.0, 15.0), Vector2(44.0, 18.0), Vector2(28.0, 15.0), Vector2(20.0, 5.0), Vector2(0.0, 4.0)
		]
	},
	"tide": {
		"name": "Tide",
		"family": "moonseed",
		"color": Color("#cfc6f0"),
		"effect": "+40% stats on the floor you plant it, -10% on the next, and so on.",
		"ports": [Vector2(116.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -4.0), Vector2(18.0, -10.0), Vector2(36.0, -12.0), Vector2(54.0, -4.0), Vector2(74.0, 4.0), Vector2(92.0, 2.0), Vector2(116.0, 0.0), Vector2(94.0, 12.0), Vector2(74.0, 14.0), Vector2(52.0, 6.0), Vector2(34.0, -2.0), Vector2(16.0, 2.0), Vector2(0.0, 4.0)
		]
	},
	"sundew": {
		"name": "Sundew",
		"family": "flytrap",
		"color": Color("#d9565f"),
		"effect": "+15% stats per root of another branch close by, up to +45%.",
		"ports": [Vector2(78.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -4.0), Vector2(26.0, -5.0), Vector2(36.0, -14.0), Vector2(50.0, -17.0), Vector2(64.0, -12.0), Vector2(70.0, -4.0), Vector2(78.0, 0.0), Vector2(70.0, 4.0), Vector2(64.0, 12.0), Vector2(50.0, 17.0), Vector2(36.0, 14.0), Vector2(26.0, 5.0), Vector2(0.0, 4.0)
		]
	},
	"snapjaw": {
		"name": "Snapjaw",
		"family": "flytrap",
		"color": Color("#7fbf4d"),
		"effect": "+40% stats while a root grows from both of its ends.",
		"ports": [Vector2(98.0, -34.0), Vector2(98.0, 34.0)],
		"angles": [-0.4, 0.4],
		"body": [
			Vector2(0.0, -5.0), Vector2(30.0, -6.0), Vector2(44.0, -22.0), Vector2(66.0, -36.0), Vector2(98.0, -34.0), Vector2(72.0, -24.0), Vector2(56.0, -10.0), Vector2(50.0, 0.0), Vector2(56.0, 10.0), Vector2(72.0, 24.0), Vector2(98.0, 34.0), Vector2(66.0, 36.0), Vector2(44.0, 22.0), Vector2(30.0, 6.0), Vector2(0.0, 5.0)
		]
	},
	"pitcher": {
		"name": "Pitcher",
		"family": "flytrap",
		"color": Color("#a9c95c"),
		"effect": "+10% stats per root behind it, up to +50%. Ends the branch.",
		"center": Vector2(44.0, 0.0),
		"ports": [],
		"angles": [],
		"body": [
			Vector2(0.0, -4.0), Vector2(18.0, -5.0), Vector2(30.0, -14.0), Vector2(48.0, -16.0), Vector2(66.0, -13.0), Vector2(74.0, -18.0), Vector2(80.0, 0.0), Vector2(74.0, 18.0), Vector2(66.0, 13.0), Vector2(48.0, 16.0), Vector2(30.0, 14.0), Vector2(18.0, 5.0), Vector2(0.0, 4.0)
		]
	},
	"bladder": {
		"name": "Bladder",
		"family": "flytrap",
		"color": Color("#6fb89a"),
		"effect": "+2% stats per bug beaten, up to +30%. Empties each floor.",
		"ports": [Vector2(92.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -4.0), Vector2(18.0, -5.0), Vector2(28.0, -16.0), Vector2(42.0, -20.0), Vector2(56.0, -16.0), Vector2(66.0, -6.0), Vector2(92.0, 0.0), Vector2(66.0, 6.0), Vector2(56.0, 16.0), Vector2(42.0, 20.0), Vector2(28.0, 16.0), Vector2(18.0, 5.0), Vector2(0.0, 4.0)
		]
	},
	"runner": {
		"name": "Runner",
		"family": "dandelion",
		"color": Color("#9cc26a"),
		"effect": "The longest root. -40% stats.",
		"ports": [Vector2(215.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -4.0), Vector2(50.0, -7.0), Vector2(105.0, -3.0), Vector2(160.0, -7.0), Vector2(215.0, 0.0), Vector2(160.0, 1.0), Vector2(105.0, 5.0), Vector2(50.0, 1.0), Vector2(0.0, 4.0)
		]
	},
	"clock": {
		"name": "Clock",
		"family": "dandelion",
		"color": Color("#e9e4d2"),
		"effect": "Splits into three ends. -50% stats.",
		"ports": [Vector2(88.0, -46.0), Vector2(104.0, 0.0), Vector2(88.0, 46.0)],
		"angles": [-0.75, 0.0, 0.75],
		"body": [
			Vector2(0.0, -5.0), Vector2(36.0, -5.0), Vector2(56.0, -22.0), Vector2(76.0, -40.0), Vector2(88.0, -46.0), Vector2(82.0, -32.0), Vector2(64.0, -10.0), Vector2(80.0, -4.0), Vector2(104.0, 0.0), Vector2(80.0, 4.0), Vector2(64.0, 10.0), Vector2(82.0, 32.0), Vector2(88.0, 46.0), Vector2(76.0, 40.0), Vector2(56.0, 22.0), Vector2(36.0, 5.0), Vector2(0.0, 5.0)
		]
	},
	"stray": {
		"name": "Stray",
		"family": "dandelion",
		"color": Color("#f2b04f"),
		"effect": "+15% stats per family with 3 or more roots planted, up to +45%.",
		"ports": [Vector2(106.0, 14.0)],
		"angles": [0.35],
		"body": [
			Vector2(0.0, -5.0), Vector2(22.0, -12.0), Vector2(40.0, -13.0), Vector2(56.0, -2.0), Vector2(70.0, 8.0), Vector2(86.0, 7.0), Vector2(106.0, 14.0), Vector2(86.0, 17.0), Vector2(66.0, 18.0), Vector2(48.0, 8.0), Vector2(36.0, -3.0), Vector2(22.0, -2.0), Vector2(0.0, 5.0)
		]
	},
	"chimera": {
		"name": "Chimera",
		"family": "dandelion",
		"color": Color("#f08a4b"),
		"effect": "Also counts as the family of its parent and of its child.",
		"ports": [Vector2(108.0, 0.0)],
		"angles": [0.0],
		"body": [
			Vector2(0.0, -6.0), Vector2(26.0, -10.0), Vector2(54.0, -4.0), Vector2(82.0, -10.0), Vector2(108.0, 0.0), Vector2(82.0, 10.0), Vector2(54.0, 4.0), Vector2(26.0, 10.0), Vector2(0.0, 6.0)
		]
	}
}

const PART_IDS := [
	"feeder", "bend", "fork", "bulb", "lightning", "taproot", "creeper",
	"nodule", "graft", "mycelium", "thorn", "sponge", "tuber", "sleeper", "weeper",
	"briar", "crescent", "icicle", "puffball", "tide", "sundew", "snapjaw", "pitcher", "bladder",
	"runner", "clock", "stray", "chimera"
]
const FORK_BONUS := 1.5
const FEEDER_CHAIN_BONUS := 0.25
const BULB_TIP_BONUS := 2.0
const LIGHTNING_COPY := 0.5
const TAPROOT_DISTANCE := 800.0
const MYCELIUM_STRENGTH := 0.25
const GRAFT_BONUS := 0.5
const GRAFT_REACH := 14.0
const THORN_DAMAGE_PER_ROOT := 0.25
const THORN_ZONE_PENALTY := 0.5
const SPONGE_REACH := 30.0
const TUBER_FLOOR := 4
const TUBER_FERTILIZER := 1
const SLEEPER_BONUS := 2.0
const SLEEPER_DURATION := 8.0
const WEEPER_BONUS := 1.4
const BRIAR_DAMAGE := 1.0
const BRIAR_HEALTH := -0.5
const CRESCENT_PER_FLOOR := 0.1
const CRESCENT_MAX := 0.3
const ICICLE_BONUS := 1.3
# How near another branch counts as close by, for the icicle and the sundew.
const CLOSE_BRANCH := 130.0
const PUFFBALL_ALONE := 0.8
const PUFFBALL_PER_OTHER := 0.2
const PUFFBALL_MAX := 0.4
const TIDE_HIGH := 1.4
const TIDE_LOW := 0.9
const SUNDEW_PER_ROOT := 0.15
const SUNDEW_MAX := 0.45
const SNAPJAW_BONUS := 1.4
const PITCHER_PER_ROOT := 0.1
const PITCHER_MAX := 0.5
const BLADDER_PER_BUG := 0.02
const BLADDER_FULL := 15
const RUNNER_STRENGTH := 0.6
const CLOCK_STRENGTH := 0.5
const STRAY_PER_FAMILY := 0.15
const STRAY_MAX := 0.45
# How many roots of a family have to be planted, joined or not, for a stray to count it.
const STRAY_FAMILY_SIZE := 3
const WEEPER_DOWN_ANGLE_DEGREES := 30.0
const STARTING_PART_COUNT := 3
const PALETTE_Y := 182.0
const PALETTE_SPACING := 42.0
const COMPACT_PANEL_HEIGHT := 204.0
const COMPACT_MARGIN := 15.0
const COMPACT_PALETTE_TOP := 14.0
const COMPACT_PALETTE_HEIGHT := 118.0
const COMPACT_TILE_MIN_WIDTH := 84.0
const COMPACT_TILE_HEIGHT := 56.0
const COMPACT_TILE_GAP := 6.0
const COMPACT_ICON_HEIGHT := 30.0
const COMPACT_POPUP_WIDTH := 240.0

@export var compact_layout := false
@export var limited_sections := false
@export var lobby_mode := false

var sections: Array[Dictionary] = []
var part_stock: Dictionary = {}
var unlocked_skills: Array[String] = []
var unlocked_meta_nodes: Array[String] = ["seed"]
var meta_tree_positions: Dictionary = {}
var repeat_levels: Dictionary = {}
var selected_tree := TreeTypes.DEFAULT_TREE
var bought_trees: Array[String] = []
var feats: Array[String] = []
# The different trees that have won a run.
var winning_trees: Array[String] = []
var soil_features: Array[Dictionary] = []
var soil_options_enabled: Dictionary = {}
# Zones with this run's centres. Copies of STAT_ZONES, so the constant is never changed.
var active_zones: Array[Dictionary] = []
# -1 picks a random layout each time; tests pass a seed to reproduce one.
var zone_layout_seed := -1
var zone_layout_used_fallback := false
var selected_part_index := 0
var palette_scroll_row := 0
var hovered_palette_index := -1
var sleeper_buds_awake := false
var prune_used_this_floor := false
var floors_survived := 0
# Fills the bladders. Counts no further than a full one, and starts again on each floor.
var bugs_this_floor := 0
var sleeper_time_left := 0.0
var next_flip := false
var meta_skill_points := STARTING_META_POINTS
var meta_total_fertilizer := STARTING_META_POINTS
var meta_save_path := META_SAVE_PATH
var meta_save_message := ""
var hovered_meta_node_id := ""
var placement_message := ""
var meta_reset_confirmation_armed := false
var camera_offset := Vector2.ZERO
var camera_zoom := 1.0
var is_panning := false
var active_root_drag := false
var drag_has_moved := false
var drag_parent_index := -1
var drag_port_index := -1
var drag_position := Vector2.ZERO
var drag_growth_angle := 0.0
var drag_rotation := 0.0
var last_emitted_stat_totals: Dictionary = {}
var known_stat_totals: Dictionary = {}
var known_stat_state := 0
var family_counts: Dictionary = {}
# Section index to its family colour, for roots whose joined group has earned a gift.
var family_glows: Dictionary = {}
var family_state := 0
var preview_state := 0
var preview_status := ""
var preview_text := ""
# When each upgrade was bought this session, so its branch or leaves can grow in.
var tree_growth_started: Dictionary = {}
var critters := SurfaceCritters.new()
var tree_critters := TreeCritters.new()
var resident_homes: Dictionary = {}
var residents_known := false
var moles := Moles.new()
var sway := TreeSway.new()
# Drawn behind this node, back to front.
var sky_layer: Node2D
var ground_layer: Node2D
var soil_layer: Node2D
var scenery_layer: Node2D
var back_leaf_layer: Node2D
var wood_layer: Node2D
var leaf_layer: Node2D
var sprout_layer: Node2D
var bud_layer: Node2D
var lively_layer: Node2D
var roots_layer: Node2D
var endpoints_layer: Node2D
# Drawn in front of this node.
var panel_layer: Node2D
var drawn_endpoints_state := 0
var drawn_panel_state := 0
var drawn_scenery_view := Rect2()
var drawn_soil_state := 0
var drawn_view := Rect2()
var sky_redraw_timer := 0.0
var bud_redraw_timer := 0.0
var drawn_tree_state := 0
var drawn_bud_state := 0
var leaf_sprays: Array[Dictionary] = []
# Full-grown sprays on each branch. Only the others need redrawing while something grows.
var settled_sprays: Dictionary = {}
var tree_bounds := Rect2(ORIGIN_POSITION, Vector2.ZERO)
var placement_results: Dictionary = {}
var placement_results_state := 0
var part_reach: Dictionary = {}
var root_redraw_budget := 0.0
var next_root_to_redraw := 0


func _ready() -> void:
	_build_layers()
	if lobby_mode:
		camera_offset = Vector2(PANEL_X * 0.5 - ORIGIN_POSITION.x, LOBBY_CAMERA_Y)
	elif compact_layout:
		camera_offset = Vector2(
			get_viewport_rect().size.x * 0.5 - ORIGIN_POSITION.x,
			0.0
		)
	else:
		camera_offset = Vector2((PANEL_X - MAP_SIZE.x) * 0.5, 0.0)
	_clamp_camera_offset()
	_build_meta_tree_positions()
	if not (limited_sections and RunSession.has_prepared_soil_setup()):
		_build_soil_features()
	if limited_sections and RunSession.has_prepared_soil_setup():
		var prepared_soil: Dictionary = RunSession.take_prepared_soil_setup()
		soil_features.assign(prepared_soil["features"])
		soil_options_enabled = prepared_soil["options"]
	if limited_sections and RunSession.has_prepared_zone_layout():
		_apply_zone_centers(RunSession.take_prepared_zone_layout())
	else:
		_build_zone_layout()
	_load_meta_progression()
	if limited_sections:
		part_stock = _random_starting_stock()

	_append_origin()


func _append_origin() -> void:
	sections.append({
		"part_id": "origin",
		"position": ORIGIN_POSITION,
		"rotation": PI * 0.5,
		"flip": false,
		"port_children": [[]]
	})


func reset_for_new_run() -> void:
	sections.clear()
	_append_origin()
	sleeper_buds_awake = false
	prune_used_this_floor = false
	floors_survived = 0
	bugs_this_floor = 0
	unlocked_skills.clear()
	unlocked_skills_changed.emit(unlocked_skills.duplicate())
	selected_part_index = 0
	next_flip = false
	placement_message = ""
	active_root_drag = false
	drag_parent_index = -1
	drag_port_index = -1
	if limited_sections:
		part_stock = _random_starting_stock()
	last_emitted_stat_totals.clear()
	queue_redraw()


func _random_starting_stock() -> Dictionary:
	var stock: Dictionary = {}
	var available_parts: Array = _available_part_ids()
	var random := RandomNumberGenerator.new()
	random.randomize()
	for available_part_id in PART_IDS:
		stock[available_part_id] = 0
	var count := STARTING_PART_COUNT + int(get_meta_effect("starting_roots"))
	if get_meta_effect("starting_fork") > 0.0:
		stock["fork"] = 1
		available_parts.erase("fork")
		count -= 1
	for _section_index in range(count):
		var choice_index := random.randi_range(0, available_parts.size() - 1)
		var selected_part: String = available_parts[choice_index]
		stock[selected_part] = 1
		available_parts.remove_at(choice_index)
	return stock


func grant_random_section() -> String:
	if not limited_sections:
		push_error("Root section rewards require limited section stock.")
		return ""
	var part_id: String = _drawn_part_ids()[0]
	part_stock[part_id] = int(part_stock.get(part_id, 0)) + 1
	placement_message = "Treasure earned: " + ROOT_PARTS[part_id]["name"] + "."
	queue_redraw()
	return part_id


func grant_section(part_id: String, source := "Level up") -> void:
	if not limited_sections or not ROOT_PARTS.has(part_id) or part_id == "origin":
		push_error("Cannot grant root section: %s." % part_id)
		return
	part_stock[part_id] = int(part_stock.get(part_id, 0)) + 1
	selected_part_index = _listed_part_ids().find(part_id)
	placement_message = source + ": " + ROOT_PARTS[part_id]["name"] + "."
	queue_redraw()


# Roots that can be handed out: the basic ones plus any the tree has unlocked.
func _available_part_ids() -> Array:
	return PART_IDS.filter(
		func(part_id: String) -> bool: return _is_content_available(ROOT_PARTS[part_id])
	)


# The available roots in a random order. Families that already give a gift tend to come first.
func _drawn_part_ids() -> Array:
	var places := {}
	for part_id: String in _available_part_ids():
		var weight := RootFamilies.offer_weight(ROOT_PARTS[part_id]["family"], family_counts)
		places[part_id] = pow(randf(), 1.0 / weight)
	var ids := places.keys()
	ids.sort_custom(func(first: String, second: String) -> bool: return places[first] > places[second])
	return ids


# Distinct parts to choose between on a level-up.
func roll_part_options(count: int, avoid: Array = []) -> Array[Dictionary]:
	var ids := _drawn_part_ids()
	# Roots in avoid go last, so a reroll shows new roots while there are enough.
	var ordered: Array = ids.filter(func(part_id: String) -> bool: return not avoid.has(part_id))
	ordered.append_array(ids.filter(func(part_id: String) -> bool: return avoid.has(part_id)))
	var options: Array[Dictionary] = []
	for part_id in ordered.slice(0, count):
		var definition: Dictionary = ROOT_PARTS[part_id]
		options.append({
			"id": part_id, "name": definition["name"], "effect": definition["effect"],
			"color": definition["color"], "body": definition["body"],
			"joints": definition["ports"].size(), "stock": int(part_stock.get(part_id, 0)),
			"family": definition["family"], "joined": int(family_counts.get(definition["family"], 0)),
		})
	return options


func get_tuber_count() -> int:
	return sections.filter(
		func(section: Dictionary) -> bool: return section["part_id"] == "tuber"
	).size()


func award_fertilizer(amount: int) -> bool:
	if amount <= 0:
		push_error("Fertilizer rewards must be a positive amount.")
		return false
	var updated_total := meta_total_fertilizer + amount
	var updated_points := meta_skill_points + amount
	if not _save_meta_progression(updated_points, unlocked_meta_nodes, updated_total):
		return false
	meta_total_fertilizer = updated_total
	meta_skill_points = updated_points
	queue_redraw()
	return true


func _process(delta: float) -> void:
	_update_layers(delta)
	queue_redraw()
	if sleeper_buds_awake and not get_tree().paused:
		sleeper_time_left -= delta
		if sleeper_time_left <= 0.0:
			set_sleeper_buds_awake(false)
	var totals := _current_stat_totals()
	if totals != last_emitted_stat_totals:
		last_emitted_stat_totals = totals.duplicate()
		# The zone labels show these numbers.
		scenery_layer.queue_redraw()
		stat_totals_changed.emit(totals.duplicate())
	_update_family_counts()


func _update_family_counts() -> void:
	if family_state == known_stat_state and not family_counts.is_empty():
		return
	family_state = known_stat_state
	var groups := _largest_family_groups()
	family_glows.clear()
	for family in groups:
		if RootFamilies.tier(groups[family].size()) > 0:
			for index in groups[family]:
				family_glows[index] = RootFamilies.FAMILIES[family]["color"]
	var counts := _group_sizes(groups)
	if counts != family_counts:
		family_counts = counts
		root_families_changed.emit(counts.duplicate())


func count_families() -> Dictionary:
	return _group_sizes(_largest_family_groups())


func _group_sizes(groups: Dictionary) -> Dictionary:
	var sizes := {}
	for family in groups:
		sizes[family] = groups[family].size()
	return sizes


# The section indexes of each family's largest group of roots that grow from one another.
# Mycelium belongs to the Fairy Ring, but it also passes the other families' links through.
# A graft joins the branch it touches, and a chimera belongs to several families at once.
func _largest_family_groups() -> Dictionary:
	var families: Array[Array] = []
	var links: Array[Array] = []
	for index in range(sections.size()):
		families.append(_families_of(index))
		var linked := [int(sections[index].get("parent_index", -1)), _link_parent(index)]
		if sections[index]["part_id"] == "graft":
			linked.append(_graft_other(index))
		links.append(linked)
	var largest := {}
	for family in RootFamilies.FAMILIES:
		largest[family] = _largest_group(family, families, links)
	return largest


func _largest_group(family: String, families: Array[Array], links: Array[Array]) -> Array:
	# Each root of the family starts as its own group, and every link merges two of them.
	var group := {}
	for index in range(sections.size()):
		if families[index].has(family):
			group[index] = index
	for index: int in group:
		for other: int in links[index]:
			if group.has(other) and group[other] != group[index]:
				var absorbed: int = group[index]
				for member: int in group:
					if group[member] == absorbed:
						group[member] = group[other]
	var members := {}
	var largest: Array = []
	for index: int in group:
		var joined: Array = members.get_or_add(group[index], [])
		joined.append(index)
		if joined.size() > largest.size():
			largest = joined
	return largest


func _family_of(section_index: int) -> String:
	return ROOT_PARTS[sections[section_index]["part_id"]].get("family", "")


# The families a root counts for: its own, and for a chimera also its parent's and first child's.
func _families_of(section_index: int) -> Array[String]:
	var found: Array[String] = []
	var sources: Array[int] = [section_index]
	if sections[section_index]["part_id"] == "chimera":
		sources.append(int(sections[section_index].get("parent_index", -1)))
		sources.append_array(sections[section_index]["port_children"][0].slice(0, 1))
	for source in sources:
		var family := _family_of(source) if source >= 0 else ""
		if not family.is_empty() and not found.has(family):
			found.append(family)
	return found


# How many families have enough roots planted, joined or not.
func _well_grown_families() -> int:
	var planted := {}
	for index in range(sections.size()):
		for family in _families_of(index):
			planted[family] = int(planted.get(family, 0)) + 1
	return planted.values().filter(func(count: int) -> bool: return count >= STRAY_FAMILY_SIZE).size()


# Everything that decides what the placed roots add to the leaf's stats.
func _stat_state() -> int:
	return hash([
		sections, soil_features, soil_options_enabled, active_zones,
		unlocked_meta_nodes, unlocked_skills, repeat_levels, sleeper_buds_awake, floors_survived,
		bugs_this_floor
	])


# Totals are asked for every frame but rarely change. Callers must not edit the result.
func _current_stat_totals() -> Dictionary:
	var state := _stat_state()
	if known_stat_totals.is_empty() or state != known_stat_state:
		known_stat_state = state
		known_stat_totals = _calculate_stat_totals()
	return known_stat_totals


func _build_layers() -> void:
	sky_layer = _add_layer(_draw_sky_layer)
	ground_layer = _add_layer(func() -> void: SoilArt.ground(ground_layer, Vector2.ZERO, Rect2(Vector2.ZERO, MAP_SIZE), MAP_SIZE, SOIL_LINE_Y))
	soil_layer = _add_layer(_draw_soil_layer)
	scenery_layer = _add_layer(_draw_scenery_layer)
	back_leaf_layer = _add_layer(func() -> void: _draw_foliage(back_leaf_layer, true, true))
	wood_layer = _add_layer(func() -> void: _draw_tree_wood(wood_layer, _art_time()))
	leaf_layer = _add_layer(func() -> void: _draw_foliage(leaf_layer, true, false))
	sprout_layer = _add_layer(func() -> void: _draw_foliage(sprout_layer, false, false))
	bud_layer = _add_layer(func() -> void: _draw_tree_buds(bud_layer, _art_time()))
	for layer: Node2D in [wood_layer, bud_layer]:
		layer.material = sway.wood_material
	for layer: Node2D in [back_leaf_layer, leaf_layer, sprout_layer]:
		layer.material = sway.leaf_material
	lively_layer = _add_layer(_draw_lively_layer)
	roots_layer = _add_layer(Callable())
	endpoints_layer = _add_layer(_draw_endpoints)
	endpoints_layer.visible = not lobby_mode
	panel_layer = _add_layer(_draw_panels)
	panel_layer.show_behind_parent = false
	for node in META_TREE_NODES:
		tree_bounds = tree_bounds.expand(_meta_node_position(node))
	for upgrade in REPEAT_UPGRADES:
		tree_bounds = tree_bounds.expand(upgrade["position"])
	tree_bounds = tree_bounds.grow(100.0)


func _art_time() -> float:
	return Time.get_ticks_msec() * 0.001


func _add_layer(draw_function: Callable) -> Node2D:
	var layer := Node2D.new()
	layer.show_behind_parent = true
	if draw_function.is_valid():
		layer.draw.connect(draw_function)
	add_child(layer)
	return layer


# The part of the map on screen, in map coordinates.
func _map_view() -> Rect2:
	return Rect2(-camera_offset, get_viewport_rect().size / camera_zoom)


func _update_layers(delta: float) -> void:
	var view := _map_view()
	critters.update(delta, view)
	moles.update(delta)
	# These sit in map space, so panning and zooming move them without a redraw.
	for layer: Node2D in [ground_layer, soil_layer, back_leaf_layer, wood_layer, leaf_layer, sprout_layer, bud_layer, roots_layer, endpoints_layer, scenery_layer]:
		layer.scale = Vector2.ONE * camera_zoom
		layer.position = camera_offset * camera_zoom
	for layer: Node2D in [sky_layer, lively_layer]:
		layer.scale = Vector2.ONE * camera_zoom

	var open_zones := active_zones.filter(_is_content_available).size()
	var soil_state := hash([soil_options_enabled, soil_features, open_zones, get_zone_centers(), selected_tree])
	if soil_state != drawn_soil_state:
		drawn_soil_state = soil_state
		soil_layer.queue_redraw()
	sky_redraw_timer -= delta
	var sway_due := sky_redraw_timer <= 0.0
	# The hills slide at their own speeds, so the sky follows every move of the view.
	if sway_due or view != drawn_view:
		drawn_view = view
		sky_layer.queue_redraw()
	if sway_due or not drawn_scenery_view.encloses(view):
		drawn_scenery_view = view.grow(SCENERY_MARGIN)
		scenery_layer.queue_redraw()
	if sway_due:
		sky_redraw_timer = SKY_REDRAW_SECONDS
	lively_layer.queue_redraw()
	_update_tree_layers(delta)
	_update_root_pieces(delta)
	_update_endpoints()
	_update_panel()


# Markers sit in map space like the roots, so panning does not redraw them.
func _update_endpoints() -> void:
	if lobby_mode:
		return
	var state := hash([
		sections, soil_features, soil_options_enabled, part_stock, limited_sections,
		_selected_part_id(), next_flip, active_root_drag, drag_parent_index, drag_port_index, drag_rotation
	])
	if state != drawn_endpoints_state:
		drawn_endpoints_state = state
		endpoints_layer.queue_redraw()


# The panels repaint at once when something they show changes, and otherwise only
# often enough for their roots to sway.
func _update_panel() -> void:
	@warning_ignore("integer_division")
	var sway_step := Time.get_ticks_msec() / PANEL_REDRAW_MSEC
	# Only the wide map panel has labels that follow the camera.
	var follows_camera := not lobby_mode and not compact_layout
	var state := hash([
		sway_step, get_viewport_rect().size, _map_view() if follows_camera else Rect2(), sections.size(),
		part_stock, limited_sections, selected_part_index, hovered_palette_index, palette_scroll_row,
		next_flip, placement_message, _prune_available(), unlocked_skills.size(), soil_options_enabled,
		hovered_meta_node_id, meta_skill_points, unlocked_meta_nodes, repeat_levels,
		selected_tree, bought_trees, feats,
		meta_save_message, meta_reset_confirmation_armed
	])
	if state != drawn_panel_state:
		drawn_panel_state = state
		panel_layer.queue_redraw()


# The wood and full-grown leaves only change when something is bought, and the buds only
# need to glow and answer the mouse. The wind bends all of them without a redraw.
func _update_tree_layers(delta: float) -> void:
	var on_screen := _map_view().intersects(tree_bounds)
	for layer: Node2D in [back_leaf_layer, wood_layer, leaf_layer, sprout_layer, bud_layer]:
		layer.visible = on_screen
	if not on_screen:
		return
	var growing := false
	for started: int in tree_growth_started.values():
		growing = growing or Time.get_ticks_msec() - started < TREE_GROWTH_SECONDS * 1000.0
	var tree_state := hash([unlocked_meta_nodes, repeat_levels, growing, selected_tree])
	if growing or tree_state != drawn_tree_state:
		drawn_tree_state = tree_state
		TreeArt.look = TreeTypes.tree(selected_tree)["look"]
		# Leaves behind the wood lie in its shade.
		back_leaf_layer.modulate = TreeArt.look["back_tint"]
		_set_sway_joints()
		_update_leaves(growing)
		resident_homes = _find_resident_homes()
		wood_layer.queue_redraw()
	elif not unlocked_meta_nodes.has("trunk"):
		# The sapling is small enough to move with every frame.
		wood_layer.queue_redraw()
	sway.update(delta, _art_time())
	# Whoever lives here when the map opens is already home. Later ones travel in.
	tree_critters.update(delta, resident_homes, residents_known)
	residents_known = true
	bud_redraw_timer -= delta
	var bud_state := hash([hovered_meta_node_id, meta_skill_points, tree_state])
	if bud_redraw_timer <= 0.0 or bud_state != drawn_bud_state:
		drawn_bud_state = bud_state
		bud_redraw_timer = BUD_REDRAW_SECONDS
		bud_layer.queue_redraw()


# Each branch swings with its parent and adds some of its own: more when long and thin.
func _set_sway_joints() -> void:
	var base := Vector2(ORIGIN_POSITION.x, SOIL_LINE_Y)
	var places := PackedVector2Array([ORIGIN_POSITION, base + Vector2(-30.0, 0.0), base + Vector2(30.0, 0.0), base])
	var strengths := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var swing := {"seed": 0.0}
	for depth in range(1, 6):
		for node in META_TREE_NODES:
			if node["depth"] != depth or not _meta_node_is_revealed(node) or not swing.has(node["parent"]):
				continue
			var from := base if depth == 1 else _meta_node_position(_meta_node_by_id(node["parent"]))
			var width := _branch_width(node["id"]) if unlocked_meta_nodes.has(node["id"]) else BUD_SHOOT_WIDTH
			swing[node["id"]] = swing[node["parent"]] + _branch_give(from.distance_to(_meta_node_position(node)), width)
			places.append(_meta_node_position(node))
			strengths.append(minf(swing[node["id"]], MAX_SWAY))
	for upgrade in REPEAT_UPGRADES:
		if _repeat_is_revealed(upgrade) and swing.has(upgrade["parent"]):
			var from := _meta_node_position(_meta_node_by_id(upgrade["parent"]))
			var width := 4.0 + 0.8 * int(repeat_levels.get(upgrade["id"], 0))
			places.append(upgrade["position"])
			strengths.append(minf(swing[upgrade["parent"]] + _branch_give(from.distance_to(upgrade["position"]), width), MAX_SWAY))
	sway.set_joints(places, strengths)


func _branch_give(length: float, width: float) -> float:
	return length / 90.0 * clampf(9.0 / width, 0.25, 2.4)


# While something grows, only the new sprays are redrawn each frame.
func _update_leaves(growing: bool) -> void:
	var counts := _spray_counts()
	var lost_leaves := settled_sprays.keys().any(
		func(id: String) -> bool: return counts.get(id, 0.0) < settled_sprays[id]
	)
	if not growing or lost_leaves:
		settled_sprays.clear()
		for id: String in counts:
			settled_sprays[id] = floori(counts[id])
		back_leaf_layer.queue_redraw()
		leaf_layer.queue_redraw()
	leaf_sprays = _collect_leaf_sprays()
	sprout_layer.queue_redraw()


# Where each animal lives, and the way up to it, for those the tree is big enough for.
func _find_resident_homes() -> Dictionary:
	var homes := {}
	var grown := _upgrades_grown()
	for resident in TREE_RESIDENTS:
		if grown < resident["upgrades"]:
			continue
		for perch in resident["perches"]:
			if unlocked_meta_nodes.has(perch[0]):
				homes[resident["kind"]] = _resident_home(resident["kind"], perch[0], perch[1])
				break
	return homes


func _resident_home(kind: String, node_id: String, along: float) -> Dictionary:
	var base := Vector2(ORIGIN_POSITION.x, _surface_y(ORIGIN_POSITION.x))
	var crown := _meta_node_position(_meta_node_by_id("trunk"))
	if node_id == "trunk":
		var bark := base.lerp(crown, along) + Vector2(TreeArt.trunk_width(_trunk_stage()) * 0.5, 0.0)
		return {"at": crown + Vector2(0.0, -120.0) if kind == "butterflies" else bark, "path": PackedVector2Array([base, crown])}
	# Walk down to the trunk, then climb back up along every branch on the way.
	var climb: Array[Dictionary] = []
	var node := _meta_node_by_id(node_id)
	while node["id"] != "trunk":
		climb.push_front(node)
		node = _meta_node_by_id(node["parent"])
	var path := PackedVector2Array([base, crown])
	for step in climb:
		var branch := TreeArt.branch_path(_meta_node_position(_meta_node_by_id(step["parent"])), _meta_node_position(step), _branch_seed(step["id"]))
		path.append_array(branch if step["id"] != node_id else branch.slice(0, 1 + roundi(along * (branch.size() - 1))))
	var at := path[path.size() - 1]
	if kind == "butterflies":
		at += Vector2(0.0, -50.0)
	else:
		at.y += _branch_width(node_id) * (0.45 if kind == "bat" else -0.45)
	path[path.size() - 1] = at
	return {"at": at, "path": path}


# Roots take turns redrawing, so a big network sways without costing more each frame.
func _update_root_pieces(delta: float) -> void:
	while roots_layer.get_child_count() < sections.size():
		roots_layer.add_child(RootPieceView.new())
	while roots_layer.get_child_count() > sections.size():
		var extra := roots_layer.get_child(roots_layer.get_child_count() - 1)
		roots_layer.remove_child(extra)
		extra.queue_free()
	var view := _map_view().grow(180.0)
	for index in range(sections.size()):
		var piece: Node2D = roots_layer.get_child(index)
		var section := sections[index]
		piece.visible = section["part_id"] != "origin" and view.has_point(section["position"])
		if piece.visible:
			piece.show_section(section, ROOT_PARTS[section["part_id"]], family_glows.get(index, Color.TRANSPARENT))
	root_redraw_budget = minf(root_redraw_budget + sections.size() * delta / ROOT_REDRAW_SECONDS, sections.size())
	while root_redraw_budget >= 1.0:
		root_redraw_budget -= 1.0
		next_root_to_redraw = (next_root_to_redraw + 1) % sections.size()
		roots_layer.get_child(next_root_to_redraw).queue_redraw()


func _build_meta_tree_positions() -> void:
	for node in META_TREE_NODES:
		meta_tree_positions[node["id"]] = node["position"]


func _build_soil_features() -> void:
	soil_features.clear()
	soil_options_enabled.clear()
	var random := RandomNumberGenerator.new()
	random.randomize()
	for modifier in SOIL_MODIFIERS:
		var modifier_id: String = modifier["id"]
		soil_options_enabled[modifier_id] = modifier["default_enabled"]
		for _feature_index in range(modifier["count"]):
			var radius := random.randf_range(modifier["radius_min"], modifier["radius_max"])
			soil_features.append({
				"id": modifier_id,
				"position": _random_soil_spot(random, radius),
				"radius": radius
			})


# Anywhere in the soil except on top of the moles' burrow. The feature is moved, never dropped.
func _random_soil_spot(random: RandomNumberGenerator, radius: float) -> Vector2:
	var spot := Vector2.ZERO
	for _attempt in range(20):
		spot = Vector2(
			random.randf_range(90.0, MAP_SIZE.x - 90.0),
			random.randf_range(SOIL_LINE_Y + 70.0, MAP_SIZE.y - 90.0)
		)
		if spot.distance_to(spot.clamp(Moles.BURROW.position, Moles.BURROW.end)) > radius:
			break
	return spot


func get_zone_centers() -> Dictionary:
	var centers := {}
	for zone in active_zones:
		centers[zone["name"]] = zone["center"]
	return centers


# Random centres that satisfy the layout rules. Falls back to a hand-made layout
# when sampling keeps failing. Changes only centres; falloffs and weights stay.
func _build_zone_layout() -> void:
	var random := RandomNumberGenerator.new()
	if zone_layout_seed >= 0:
		random.seed = zone_layout_seed
	else:
		random.randomize()
	for _attempt in range(ZONE_LAYOUT_ATTEMPTS):
		var centers := _sample_zone_centers(random)
		if not centers.is_empty():
			zone_layout_used_fallback = false
			_apply_zone_centers(centers)
			return
	zone_layout_used_fallback = true
	_apply_zone_centers(FALLBACK_ZONE_CENTERS)


# Fixed layout for tests: the original four zones at their STAT_ZONES centres.
func _use_default_zone_layout() -> void:
	var centers := {}
	for zone in STAT_ZONES:
		centers[zone["name"]] = zone["center"]
	_apply_zone_centers(centers)


func _apply_zone_centers(centers: Dictionary) -> void:
	active_zones.clear()
	for zone in STAT_ZONES:
		var zone_name: String = zone["name"]
		if not centers.has(zone_name):
			push_error("Missing centre for stat zone %s." % zone_name)
			continue
		var active: Dictionary = zone.duplicate(true)
		active["center"] = centers[zone_name]
		active_zones.append(active)
	_refresh_tree_zone()
	queue_redraw()


# Gives the TREE ZONE entry the selected tree's stat, colour and note. The name stays
# "TREE ZONE" because get_zone_centers and RunSession use it as a key.
func _refresh_tree_zone() -> void:
	for zone in active_zones:
		if zone["name"] != "TREE ZONE":
			continue
		var data: Dictionary = TreeTypes.tree(selected_tree).get("zone", {})
		if data.is_empty():
			zone["title"] = ""
			zone["weights"] = {}
			zone.erase("note")
		else:
			zone["title"] = data["stat"]
			zone["color"] = data["color"]
			zone["weights"] = {data["stat"]: 1.0}
			zone["note"] = data["description"]
	queue_redraw()


func _sample_zone_centers(random: RandomNumberGenerator) -> Dictionary:
	var centers := {}
	for zone in STAT_ZONES:
		var falloff: Vector2 = zone["falloff"]
		var placed := false
		for _point_attempt in range(ZONE_POINT_ATTEMPTS):
			var candidate := Vector2(
				random.randf_range(falloff.x, MAP_SIZE.x - falloff.x),
				random.randf_range(SOIL_LINE_Y + falloff.y, MAP_SIZE.y - falloff.y)
			)
			if _zone_centre_fits(candidate, centers.values()):
				centers[zone["name"]] = candidate
				placed = true
				break
		if not placed:
			return {}
	return centers if _zone_layout_is_valid(centers) else {}


func _zone_centre_fits(candidate: Vector2, placed_centres: Array) -> bool:
	for other in placed_centres:
		if candidate.distance_to(other) < ZONE_MIN_SPACING:
			return false
	for bubble in SKILL_BUBBLES:
		if candidate.distance_to(bubble["position"]) < ZONE_BUBBLE_CLEARANCE:
			return false
	return true


# Rules: each falloff ellipse inside the map and below the soil line; centres at
# least ZONE_MIN_SPACING apart; one always-on zone centre within ZONE_ORIGIN_RANGE of the origin;
# no centre within ZONE_BUBBLE_CLEARANCE of a skill bubble.
func _zone_layout_is_valid(centers: Dictionary) -> bool:
	var origin_near := false
	var names := centers.keys()
	for zone in STAT_ZONES:
		if not centers.has(zone["name"]):
			return false
	for zone in STAT_ZONES:
		var centre: Vector2 = centers[zone["name"]]
		var falloff: Vector2 = zone["falloff"]
		if (
			centre.x - falloff.x < 0.0
			or centre.x + falloff.x > MAP_SIZE.x
			or centre.y - falloff.y < SOIL_LINE_Y
			or centre.y + falloff.y > MAP_SIZE.y
		):
			return false
		if not zone.has("unlock") and centre.distance_to(ORIGIN_POSITION) <= ZONE_ORIGIN_RANGE:
			origin_near = true
		for bubble in SKILL_BUBBLES:
			if centre.distance_to(bubble["position"]) < ZONE_BUBBLE_CLEARANCE:
				return false
	for first_index in range(names.size()):
		for second_index in range(first_index + 1, names.size()):
			if centers[names[first_index]].distance_to(centers[names[second_index]]) < ZONE_MIN_SPACING:
				return false
	return origin_near


func _set_soil_modifier_enabled(modifier_id: String, enabled: bool) -> void:
	if not _soil_modifier_definition(modifier_id).is_empty():
		soil_options_enabled[modifier_id] = enabled
		queue_redraw()


func _soil_modifier_definition(modifier_id: String) -> Dictionary:
	for modifier in SOIL_MODIFIERS:
		if modifier["id"] == modifier_id:
			return modifier
	return {}


func _soil_modifier_is_enabled(modifier_id: String) -> bool:
	return soil_options_enabled.get(modifier_id, false)


func _unhandled_input(event: InputEvent) -> void:
	if _handle_zoom_input(event):
		return
	if lobby_mode:
		_handle_lobby_input(event)
		return

	if event.is_action_pressed("prune") and limited_sections and get_meta_effect("prune") > 0.0:
		_prune_at_screen_position(get_viewport().get_mouse_position())
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("flip_root"):
		next_flip = not next_flip
		placement_message = ""
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("previous_root") or event.is_action_pressed("next_root"):
		var step := -1 if event.is_action_pressed("previous_root") else 1
		var listed_count := _listed_part_ids().size()
		if listed_count > 0:
			selected_part_index = posmod(selected_part_index + step, listed_count)
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var key_index: int = event.keycode - KEY_1
			if key_index < _listed_part_ids().size():
				selected_part_index = key_index
			queue_redraw()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		is_panning = event.pressed and event.position.x < PANEL_X
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		if is_panning:
			camera_offset += event.relative / camera_zoom
			_clamp_camera_offset()
			get_viewport().set_input_as_handled()
		elif active_root_drag:
			_update_root_drag(event.position)
		else:
			_update_meta_hover(event.position)
			if compact_layout:
				hovered_palette_index = _compact_palette_index_at(event.position)
		queue_redraw()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if compact_layout and event.position.y >= _compact_panel_top():
				_handle_palette_click(event.position)
			elif event.position.x >= PANEL_X:
				_handle_palette_click(event.position)
			elif _is_tree_screen_position(event.position):
				_handle_meta_tree_click(event.position)
			else:
				_begin_root_drag(event.position)
		else:
			if active_root_drag:
				_finish_root_drag(event.position)
		get_viewport().set_input_as_handled()


func _handle_lobby_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			is_panning = event.pressed and event.position.x < PANEL_X
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseMotion:
			if is_panning:
				camera_offset += event.relative / camera_zoom
				_clamp_camera_offset()
			else:
				_update_meta_hover(event.position)
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if event.position.x < PANEL_X and _is_tree_screen_position(event.position):
					meta_reset_confirmation_armed = false
					_handle_meta_tree_click(event.position)
				elif event.position.x >= PANEL_X:
					if META_RESET_RECT.has_point(event.position):
						_handle_meta_tree_reset_click()
					else:
						meta_reset_confirmation_armed = false
						for index in range(SOIL_MODIFIERS.size()):
							if _lobby_soil_toggle_rect(index).has_point(event.position):
								var modifier_id: String = SOIL_MODIFIERS[index]["id"]
								_set_soil_modifier_enabled(
									modifier_id,
									not _soil_modifier_is_enabled(modifier_id)
								)
								break
			get_viewport().set_input_as_handled()


func _handle_zoom_input(event: InputEvent) -> bool:
	if (
		compact_layout
		and event is InputEventMouseButton
		and event.pressed
		and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		and event.position.y >= _compact_panel_top()
	):
		palette_scroll_row += -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_clamp_palette_scroll(_listed_part_ids().size())
		hovered_palette_index = _compact_palette_index_at(event.position)
		queue_redraw()
		get_viewport().set_input_as_handled()
		return true
	if (
		not event is InputEventMouseButton
		or not event.pressed
		or event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		or not _is_map_screen_position(event.position)
	):
		return false
	var zoom_multiplier := (
		CAMERA_ZOOM_FACTOR
		if event.button_index == MOUSE_BUTTON_WHEEL_UP
		else 1.0 / CAMERA_ZOOM_FACTOR
	)
	_set_camera_zoom(camera_zoom * zoom_multiplier, event.position)
	get_viewport().set_input_as_handled()
	return true


func _is_map_screen_position(screen_position: Vector2) -> bool:
	if compact_layout:
		return screen_position.y < _compact_panel_top()
	return screen_position.x < PANEL_X


func _is_tree_screen_position(screen_position: Vector2) -> bool:
	return screen_position.y <= (SOIL_LINE_Y + camera_offset.y) * camera_zoom + 8.0


func _set_camera_zoom(next_zoom: float, anchor_screen: Vector2) -> void:
	var clamped_zoom := clampf(next_zoom, MIN_CAMERA_ZOOM, MAX_CAMERA_ZOOM)
	if is_equal_approx(clamped_zoom, camera_zoom):
		return
	var anchor_world := anchor_screen / camera_zoom - camera_offset
	camera_zoom = clamped_zoom
	camera_offset = anchor_screen / camera_zoom - anchor_world
	_clamp_camera_offset()
	queue_redraw()


func _begin_root_drag(mouse_position: Vector2) -> void:
	var connection := _nearest_connection(mouse_position, CONNECTION_RADIUS * camera_zoom)
	if connection.is_empty():
		return

	active_root_drag = true
	drag_has_moved = false
	drag_parent_index = connection["section_index"]
	drag_port_index = connection["port_index"]
	drag_position = connection["position"]
	drag_growth_angle = connection["growth_angle"]
	drag_rotation = drag_growth_angle
	placement_message = ""


func _update_root_drag(mouse_position: Vector2) -> void:
	var drag_vector := mouse_position / camera_zoom - camera_offset - drag_position
	if drag_vector.length() >= 8.0:
		drag_has_moved = true
		drag_rotation = drag_vector.angle()


func _finish_root_drag(mouse_position: Vector2) -> void:
	_update_root_drag(mouse_position)
	active_root_drag = false
	if not drag_has_moved:
		placement_message = "Drag away from a joint to aim, then release."
		drag_parent_index = -1
		drag_port_index = -1
		queue_redraw()
		return

	_place_root_at_connection(drag_parent_index, drag_port_index, drag_rotation)
	drag_parent_index = -1
	drag_port_index = -1
	drag_has_moved = false


func _handle_palette_click(mouse_position: Vector2) -> void:
	if compact_layout:
		var clicked_index := _compact_palette_index_at(mouse_position)
		if clicked_index >= 0:
			selected_part_index = clicked_index
			queue_redraw()
			return
		if not limited_sections:
			for index in range(SOIL_MODIFIERS.size()):
				if _compact_soil_button_rect(index).has_point(mouse_position):
					var modifier_id: String = SOIL_MODIFIERS[index]["id"]
					_set_soil_modifier_enabled(
						modifier_id,
						not _soil_modifier_is_enabled(modifier_id)
					)
					placement_message = ""
		return

	if not limited_sections:
		for index in range(SOIL_MODIFIERS.size()):
			if _soil_toggle_rect(index).has_point(mouse_position):
				var modifier_id: String = SOIL_MODIFIERS[index]["id"]
				_set_soil_modifier_enabled(
					modifier_id,
					not _soil_modifier_is_enabled(modifier_id)
				)
				placement_message = ""
				return

	for index in range(_listed_part_ids().size()):
		var button_rect := _part_button_rect(index)
		if button_rect.has_point(mouse_position):
			selected_part_index = index
			queue_redraw()
			return


func _clamp_camera_offset() -> void:
	var viewport_size := get_viewport_rect().size
	var map_view_width := viewport_size.x if compact_layout else PANEL_X
	camera_offset.x = clampf(
		camera_offset.x,
		minf(0.0, map_view_width / camera_zoom - MAP_SIZE.x),
		0.0
	)
	camera_offset.y = clampf(
		camera_offset.y,
		minf(0.0, viewport_size.y / camera_zoom - MAP_SIZE.y),
		SKY_PAN_DISTANCE
	)


func _load_meta_progression() -> void:
	var config := ConfigFile.new()
	var load_error := config.load(meta_save_path)
	if load_error == ERR_FILE_NOT_FOUND:
		return
	if load_error != OK:
		_report_meta_save_error("Could not load meta progression (error %d)." % load_error)
		return

	var saved_points: Variant = config.get_value("meta", "skill_points", STARTING_META_POINTS)
	var saved_nodes: Variant = config.get_value("meta", "unlocked_nodes", ["seed"])
	var saved_version: Variant = config.get_value("meta", "version", 1)
	if (
		typeof(saved_points) != TYPE_INT
		or typeof(saved_nodes) != TYPE_ARRAY
		or typeof(saved_version) != TYPE_INT
		or saved_version < 1
		or saved_version > META_SAVE_VERSION
	):
		_report_meta_save_error("Meta progression save has invalid data.")
		return
	var saved_total: Variant = config.get_value(
		"meta",
		"total_fertilizer",
		STARTING_META_POINTS
	)
	if (
		typeof(saved_total) != TYPE_INT
		or saved_points < 0
		or saved_total < STARTING_META_POINTS
		or saved_points > saved_total
	):
		_report_meta_save_error("Meta progression save has an invalid skill point total.")
		return

	var loaded_nodes: Array[String] = ["seed"]
	var points_spent := 0
	for node_id in saved_nodes:
		if typeof(node_id) != TYPE_STRING:
			_report_meta_save_error("Meta progression save contains an invalid node ID.")
			return
		if node_id == "seed":
			continue
		if saved_version < META_SAVE_VERSION and node_id != "trunk":
			continue
		var definition := _meta_node_by_id(node_id)
		if (
			definition.is_empty()
			or loaded_nodes.has(node_id)
			or not loaded_nodes.has(definition["parent"])
		):
			_report_meta_save_error(
				"Meta progression save contains invalid branch '%s' (requires '%s')."
				% [node_id, definition.get("parent", "<missing>")]
			)
			return
		loaded_nodes.append(node_id)
		points_spent += definition["cost"]

	var saved_levels: Variant = config.get_value("meta", "repeat_levels", {})
	if typeof(saved_levels) != TYPE_DICTIONARY:
		_report_meta_save_error("Meta progression save has invalid repeatable upgrades.")
		return
	points_spent += _repeat_spent(saved_levels)

	# Trees, feats and wins are optional: older saves lack the keys, so they read as empty.
	var saved_trees: Variant = config.get_value("meta", "bought_trees", [])
	var saved_feats: Variant = config.get_value("meta", "feats", [])
	var saved_winners: Variant = config.get_value("meta", "winning_trees", [])
	var saved_selected: Variant = config.get_value("meta", "selected_tree", TreeTypes.DEFAULT_TREE)
	if (
		typeof(saved_trees) != TYPE_ARRAY
		or typeof(saved_feats) != TYPE_ARRAY
		or typeof(saved_winners) != TYPE_ARRAY
		or typeof(saved_selected) != TYPE_STRING
		or not _string_array_is_valid(saved_trees)
		or not _string_array_is_valid(saved_feats)
		or not _string_array_is_valid(saved_winners)
	):
		_report_meta_save_error("Meta progression save has invalid trees or feats.")
		return
	# Unknown ids and repeats are dropped. A dropped tree has no known price, so it costs nothing here.
	var loaded_trees := _known_unique_ids(saved_trees, TreeTypes.TREE_IDS)
	var loaded_feats := _known_unique_ids(saved_feats, TreeTypes.FEATS.keys())
	# A bought tree's price was already paid out of fertilizer, so it counts as spent.
	points_spent += _trees_cost(loaded_trees)
	# Version 3 was the first to record lifetime fertilizer.
	var expected_total: int = int(saved_total) if saved_version >= 3 else STARTING_META_POINTS
	if saved_version < META_SAVE_VERSION:
		saved_points = expected_total - points_spent
	if points_spent + saved_points != expected_total:
		_report_meta_save_error("Meta progression save does not match the starting point total.")
		return

	# A saved tree that is unknown or no longer unlocked quietly falls back to the default.
	var chosen_tree: String = saved_selected
	if not _tree_is_unlocked_with(chosen_tree, loaded_trees, loaded_feats):
		chosen_tree = TreeTypes.DEFAULT_TREE

	meta_skill_points = saved_points
	meta_total_fertilizer = saved_total
	unlocked_meta_nodes = loaded_nodes
	repeat_levels = saved_levels
	bought_trees = loaded_trees
	feats = loaded_feats
	winning_trees = _known_unique_ids(saved_winners, TreeTypes.TREE_IDS)
	selected_tree = chosen_tree
	meta_save_message = ""
	_refresh_tree_zone()


# True when every entry in the list is a String.
func _string_array_is_valid(values: Array) -> bool:
	for value in values:
		if typeof(value) != TYPE_STRING:
			return false
	return true


# The strings in values that are in known, in order, with repeats removed.
func _known_unique_ids(values: Array, known: Array) -> Array[String]:
	var result: Array[String] = []
	for value in values:
		var id: String = value
		if known.has(id) and not result.has(id):
			result.append(id)
	return result


func _save_meta_progression(
	points: int,
	unlocked_nodes: Array[String],
	total_fertilizer: int = -1
) -> bool:
	if total_fertilizer < 0:
		total_fertilizer = meta_total_fertilizer
	if points < 0 or total_fertilizer < STARTING_META_POINTS or points > total_fertilizer:
		_report_meta_save_error("Meta progression save has an invalid fertilizer total.")
		return false
	var config := ConfigFile.new()
	config.set_value("meta", "version", META_SAVE_VERSION)
	config.set_value("meta", "skill_points", points)
	config.set_value("meta", "total_fertilizer", total_fertilizer)
	config.set_value("meta", "unlocked_nodes", unlocked_nodes)
	config.set_value("meta", "repeat_levels", repeat_levels)
	config.set_value("meta", "selected_tree", selected_tree)
	config.set_value("meta", "bought_trees", bought_trees)
	config.set_value("meta", "feats", feats)
	config.set_value("meta", "winning_trees", winning_trees)
	var save_error := config.save(meta_save_path)
	if save_error != OK:
		_report_meta_save_error("Could not save meta progression (error %d)." % save_error)
		return false
	meta_save_message = ""
	return true


func _report_meta_save_error(message: String) -> void:
	meta_save_message = message
	push_error(message)


func _meta_node_by_id(node_id: String) -> Dictionary:
	for node in META_TREE_NODES:
		if node["id"] == node_id:
			return node
	return {}


func _meta_node_position(node: Dictionary) -> Vector2:
	return meta_tree_positions.get(node["id"], node["position"])


func _meta_node_at_screen_position(screen_position: Vector2) -> Dictionary:
	var nearest: Dictionary = {}
	var nearest_distance := 18.0 * camera_zoom
	var hit_radius := nearest_distance
	for node in META_TREE_NODES:
		if not _meta_node_is_revealed(node):
			continue
		var node_screen_position := (_meta_node_position(node) + camera_offset) * camera_zoom
		var distance := node_screen_position.distance_to(screen_position)
		if distance <= hit_radius and distance <= nearest_distance:
			nearest = node
			nearest_distance = distance
	return nearest


# Repeatables show once First Growth is grown and their parent branch is owned.
# Levels already bought stay visible, so a save from before the parent rule still shows them.
func _repeat_is_revealed(upgrade: Dictionary) -> bool:
	if not _meta_unlock_is_active("root_stats"):
		return false
	return unlocked_meta_nodes.has(upgrade["parent"]) or int(repeat_levels.get(upgrade["id"], 0)) > 0


# Buying needs the parent branch owned.
func _repeat_is_buyable(upgrade: Dictionary) -> bool:
	return _meta_unlock_is_active("root_stats") and unlocked_meta_nodes.has(upgrade["parent"])


func _repeat_at_screen_position(screen_position: Vector2) -> Dictionary:
	for upgrade in REPEAT_UPGRADES:
		if not _repeat_is_revealed(upgrade):
			continue
		var node_position: Vector2 = (upgrade["position"] + camera_offset) * camera_zoom
		if node_position.distance_to(screen_position) <= 18.0 * camera_zoom:
			return upgrade
	return {}


func _repeat_by_id(upgrade_id: String) -> Dictionary:
	for upgrade in REPEAT_UPGRADES:
		if upgrade["id"] == upgrade_id:
			return upgrade
	return {}


func _meta_node_is_available(node: Dictionary) -> bool:
	if node.is_empty() or unlocked_meta_nodes.has(node["id"]) or meta_skill_points < node["cost"]:
		return false
	return unlocked_meta_nodes.has(node["parent"])


func _meta_node_is_revealed(node: Dictionary) -> bool:
	if node.is_empty() or node["parent"].is_empty():
		return true
	return unlocked_meta_nodes.has(node["id"]) or unlocked_meta_nodes.has(node["parent"])


func _update_meta_hover(mouse_position: Vector2) -> void:
	if _is_tree_screen_position(mouse_position) and mouse_position.x < PANEL_X:
		var node := _meta_node_at_screen_position(mouse_position)
		if node.is_empty():
			node = _repeat_at_screen_position(mouse_position)
		hovered_meta_node_id = node.get("id", "")
	else:
		hovered_meta_node_id = ""


func _handle_meta_tree_click(mouse_position: Vector2) -> void:
	var node := _meta_node_at_screen_position(mouse_position)
	if node.is_empty():
		var upgrade := _repeat_at_screen_position(mouse_position)
		if not upgrade.is_empty():
			hovered_meta_node_id = upgrade["id"]
			_buy_repeat_upgrade(upgrade)
		return
	hovered_meta_node_id = node["id"]
	if not _meta_node_is_available(node):
		placement_message = "Unlock its parent first, or spend a point."
		queue_redraw()
		return

	var updated_nodes := unlocked_meta_nodes.duplicate()
	updated_nodes.append(node["id"])
	var updated_points: int = meta_skill_points - node["cost"]
	if not _save_meta_progression(updated_points, updated_nodes, meta_total_fertilizer):
		placement_message = meta_save_message
		queue_redraw()
		return

	unlocked_meta_nodes = updated_nodes
	meta_skill_points = updated_points
	tree_growth_started[node["id"]] = Time.get_ticks_msec()
	placement_message = "Meta branch grown: " + node["name"]
	meta_combat_effects_changed.emit(get_meta_combat_effects())
	queue_redraw()


func _repeat_group_level(group: String) -> int:
	var level := 0
	for upgrade in REPEAT_UPGRADES:
		if upgrade["group"] == group:
			level += int(repeat_levels.get(upgrade["id"], 0))
	return level


func _has_bloomed(group: String) -> bool:
	return _repeat_group_level(group) >= REPEAT_MAX_LEVEL


# The bud that carries a group's flower: the one with the most levels, or the first of those.
func _bloom_bud(group: String) -> Dictionary:
	var best := {}
	for upgrade in REPEAT_UPGRADES:
		if upgrade["group"] != group:
			continue
		if best.is_empty() or int(repeat_levels.get(upgrade["id"], 0)) > int(repeat_levels.get(best["id"], 0)):
			best = upgrade
	return best


# Price of the next level: base_cost plus the group's current level.
func _repeat_next_cost(upgrade: Dictionary) -> int:
	return int(upgrade.get("base_cost", 1)) + _repeat_group_level(upgrade["group"])


# Total paid for a set of levels: base, base + 1, ... for each group.
func _repeat_spent(levels: Dictionary) -> int:
	var group_levels: Dictionary = {}
	var group_base_costs: Dictionary = {}
	for upgrade in REPEAT_UPGRADES:
		var group: String = upgrade["group"]
		group_levels[group] = int(group_levels.get(group, 0)) + int(levels.get(upgrade["id"], 0))
		group_base_costs[group] = int(upgrade.get("base_cost", 1))
	var spent := 0
	for group in group_levels:
		var level: int = group_levels[group]
		var base_cost: int = group_base_costs[group]
		spent += base_cost * level + level * (level - 1) / 2
	return spent


func _buy_repeat_upgrade(upgrade: Dictionary) -> void:
	var level := _repeat_group_level(upgrade["group"])
	var cost := _repeat_next_cost(upgrade)
	if not _meta_unlock_is_active("root_stats"):
		meta_save_message = "Grow First Growth before repeatable upgrades."
	elif not _repeat_is_buyable(upgrade):
		meta_save_message = "Grow %s first." % _meta_node_by_id(upgrade["parent"]).get("name", upgrade["parent"])
	elif level >= REPEAT_MAX_LEVEL:
		meta_save_message = "That upgrade is at its limit."
	elif meta_skill_points < cost:
		meta_save_message = "Needs %d fertilizer." % cost
	else:
		var previous := repeat_levels.duplicate()
		repeat_levels[upgrade["id"]] = int(repeat_levels.get(upgrade["id"], 0)) + 1
		if _save_meta_progression(meta_skill_points - cost, unlocked_meta_nodes, meta_total_fertilizer):
			meta_skill_points -= cost
			tree_growth_started[upgrade["id"]] = Time.get_ticks_msec()
			meta_combat_effects_changed.emit(get_meta_combat_effects())
		else:
			repeat_levels = previous
	queue_redraw()


func _handle_meta_tree_reset_click() -> void:
	if not meta_reset_confirmation_armed:
		meta_reset_confirmation_armed = true
		queue_redraw()
		return

	var reset_nodes: Array[String] = ["seed"]
	var previous_levels := repeat_levels
	# Bought trees stay bought, so their fertilizer is not refunded.
	var refund := meta_total_fertilizer - _bought_trees_cost()
	repeat_levels = {}
	if not _save_meta_progression(refund, reset_nodes, meta_total_fertilizer):
		repeat_levels = previous_levels
		queue_redraw()
		return
	unlocked_meta_nodes = reset_nodes
	meta_skill_points = refund
	tree_growth_started.clear()
	meta_reset_confirmation_armed = false
	meta_save_message = "Tree reset; spent fertilizer refunded."
	meta_combat_effects_changed.emit(get_meta_combat_effects())
	queue_redraw()


# Whether the tree can be chosen. A tree with no unlock is always open.
func is_tree_unlocked(tree_id: String) -> bool:
	return _tree_is_unlocked_with(tree_id, bought_trees, feats)


func _tree_is_unlocked_with(tree_id: String, trees: Array[String], feat_ids: Array[String]) -> bool:
	if not TreeTypes.TREE_IDS.has(tree_id):
		return false
	var unlock: Dictionary = TreeTypes.tree(tree_id).get("unlock", {})
	if unlock.is_empty():
		return true
	if unlock.has("fertilizer"):
		return trees.has(tree_id)
	if unlock.has("feat"):
		return feat_ids.has(unlock["feat"])
	return false


func select_tree(tree_id: String) -> bool:
	if not is_tree_unlocked(tree_id):
		return false
	if tree_id == selected_tree:
		return true
	var previous := selected_tree
	selected_tree = tree_id
	if not _save_meta_progression(meta_skill_points, unlocked_meta_nodes, meta_total_fertilizer):
		selected_tree = previous
		return false
	_refresh_tree_zone()
	queue_redraw()
	return true


# Spends skill points on a tree that is sold for fertilizer, then selects it.
func buy_tree(tree_id: String) -> bool:
	if not TreeTypes.TREE_IDS.has(tree_id) or is_tree_unlocked(tree_id):
		return false
	var unlock: Dictionary = TreeTypes.tree(tree_id).get("unlock", {})
	if not unlock.has("fertilizer"):
		return false
	var price: int = unlock["fertilizer"]
	if meta_skill_points < price:
		return false
	bought_trees.append(tree_id)
	if not _save_meta_progression(meta_skill_points - price, unlocked_meta_nodes, meta_total_fertilizer):
		bought_trees.erase(tree_id)
		return false
	meta_skill_points -= price
	return select_tree(tree_id)


# Records an earned feat, which can unlock trees. Returns true only the first time.
func record_feat(feat_id: String) -> bool:
	if not TreeTypes.FEATS.has(feat_id):
		push_error("Unknown feat: %s" % feat_id)
		return false
	if feats.has(feat_id):
		return false
	feats.append(feat_id)
	if not _save_meta_progression(meta_skill_points, unlocked_meta_nodes, meta_total_fertilizer):
		feats.erase(feat_id)
		return false
	queue_redraw()
	return true


# Remembers that the selected tree has won a run. Returns how many different trees have.
func record_win() -> int:
	if not winning_trees.has(selected_tree):
		winning_trees.append(selected_tree)
		if not _save_meta_progression(meta_skill_points, unlocked_meta_nodes, meta_total_fertilizer):
			winning_trees.erase(selected_tree)
	return winning_trees.size()


func _bought_trees_cost() -> int:
	return _trees_cost(bought_trees)


# Total fertilizer price of the given trees. Unknown ids and trees with no price cost nothing.
func _trees_cost(tree_ids: Array) -> int:
	var total := 0
	for tree_id in tree_ids:
		var unlock: Dictionary = TreeTypes.tree(tree_id).get("unlock", {})
		total += int(unlock.get("fertilizer", 0))
	return total


func _get_meta_root_stat_bonus() -> Dictionary:
	var bonuses := {}
	for stat_name in CORE_STAT_NAMES:
		bonuses[stat_name] = 0.0
	for node in META_TREE_NODES:
		if not unlocked_meta_nodes.has(node["id"]):
			continue
		var node_effects: Dictionary = node.get("effects", {})
		var stat_bonuses: Dictionary = node_effects.get("root_stat_bonus", {})
		for stat_name in bonuses:
			bonuses[stat_name] += float(stat_bonuses.get(stat_name, 0.0))
	for upgrade in REPEAT_UPGRADES:
		if upgrade.has("stat"):
			bonuses[upgrade["stat"]] += upgrade["amount"] * int(repeat_levels.get(upgrade["id"], 0))
	bonuses[_bloom_bud("reach")["stat"]] += get_meta_effect("reach_bloom")
	return bonuses


func get_meta_combat_effects() -> Dictionary:
	var effects := {
		"parry_unlocked": _meta_unlock_is_active("parry"),
		"parry_duration_bonus": 0.0,
		"parry_projectiles": get_meta_effect("parry_projectiles") > 0.0,
		"dash_charges": int(get_meta_effect("dash_charges")),
		"leaf_shield": get_meta_effect("leaf_shield") > 0.0,
		"revive": get_meta_effect("revive") > 0.0,
		"floor_heal": get_meta_effect("floor_heal"),
		"health_bonus": get_meta_effect("health_bonus"),
		"slow_resistance": get_meta_effect("slow_resistance"),
		"low_health_heal": get_meta_effect("low_health_heal"),
		"perfect_guard": get_meta_effect("perfect_guard") > 0.0,
		"unbroken": get_meta_effect("unbroken"),
		"clean_cut": get_meta_effect("clean_cut"),
		"close_call": get_meta_effect("close_call"),
		"dash_ends_slow": get_meta_effect("dash_ends_slow") > 0.0
	}
	for node in META_TREE_NODES:
		if unlocked_meta_nodes.has(node["id"]):
			var node_effects: Dictionary = node.get("effects", {})
			effects["parry_duration_bonus"] += float(
				node_effects.get("parry_duration_bonus", 0.0)
			)
	return effects


# Total of one numeric effect across unlocked upgrades.
func get_meta_effect(effect_name: String) -> float:
	var total := 0.0
	for upgrade in REPEAT_UPGRADES:
		if upgrade.get("effect", "") == effect_name:
			total += upgrade["amount"] * int(repeat_levels.get(upgrade["id"], 0))
	for group: String in REPEAT_BLOOMS:
		var perks: Dictionary = REPEAT_BLOOMS[group]["effects"]
		if perks.has(effect_name) and _has_bloomed(group):
			total += perks[effect_name]
	for node in META_TREE_NODES:
		if unlocked_meta_nodes.has(node["id"]):
			total += float(node.get("effects", {}).get(effect_name, 0.0))
	return total


# Zones and bubbles with an "unlock" flag stay hidden, give nothing and cannot be
# reached until a tree node turns that flag on. Entries without the key are always on.
func _is_content_available(entry: Dictionary) -> bool:
	return not entry.has("unlock") or _meta_unlock_is_active(entry["unlock"])


func _available_bubble_count() -> int:
	var count := 0
	for bubble in SKILL_BUBBLES:
		if _is_content_available(bubble):
			count += 1
	return count


func _meta_unlock_is_active(unlock_id: String) -> bool:
	# The tree zone is open only for a tree that has one.
	if unlock_id == "tree_zone":
		return not TreeTypes.tree(selected_tree).get("zone", {}).is_empty()
	for node in META_TREE_NODES:
		if unlocked_meta_nodes.has(node["id"]) and node.get("unlocks", []).has(unlock_id):
			return true
	return false


func _nearest_connection(mouse_position: Vector2, max_distance: float) -> Dictionary:
	var nearest: Dictionary = {}
	var nearest_distance := max_distance
	for section_index in range(sections.size()):
		var part_id: String = sections[section_index]["part_id"]
		var definition: Dictionary = ROOT_PARTS[part_id]
		var ports: Array = definition["ports"]
		for port_index in range(ports.size()):
			var endpoint := (_port_position(section_index, port_index) + camera_offset) * camera_zoom
			var distance := endpoint.distance_to(mouse_position)
			if distance <= nearest_distance:
				nearest = {
					"section_index": section_index,
					"port_index": port_index,
					"position": _port_position(section_index, port_index),
					"growth_angle": _connection_growth_angle(section_index, port_index)
				}
				nearest_distance = distance

	return nearest


func _connection_growth_angle(section_index: int, port_index: int) -> float:
	var section: Dictionary = sections[section_index]
	var definition: Dictionary = ROOT_PARTS[section["part_id"]]
	var port_angle: float = definition["angles"][port_index]
	if section.get("flip", false):
		port_angle = -port_angle
	return section["rotation"] + port_angle


func _place_root_at_connection(parent_index: int, port_index: int, rotation: float) -> void:
	var part_id := _selected_part_id()
	if part_id.is_empty():
		placement_message = "No roots left in stock this run."
		queue_redraw()
		return
	if limited_sections and int(part_stock.get(part_id, 0)) <= 0:
		placement_message = "No %s sections left this run." % ROOT_PARTS[part_id]["name"].to_lower()
		queue_redraw()
		return
	var part_rotation := rotation
	var part_position := _port_position(parent_index, port_index)
	placement_message = _placement_error(
		parent_index,
		port_index,
		part_id,
		part_position,
		part_rotation,
		next_flip
	)
	if not placement_message.is_empty():
		queue_redraw()
		return

	var definition: Dictionary = ROOT_PARTS[part_id]
	var port_children: Array = []
	for _port_index in range(definition["ports"].size()):
		port_children.append([])

	var child_index := sections.size()
	sections[parent_index]["port_children"][port_index].append(child_index)
	sections.append({
		"part_id": part_id,
		"position": part_position,
		"rotation": part_rotation,
		"flip": next_flip,
		"parent_index": parent_index,
		"parent_port": port_index,
		"port_children": port_children,
		"planted_floor": floors_survived
	})
	if limited_sections:
		part_stock[part_id] = int(part_stock[part_id]) - 1
		_clamp_selected_part_index()
	next_flip = false
	placement_message = ""
	if part_id == "sponge":
		_absorb_loam(sections[child_index])
	_update_skill_unlocks(child_index)
	queue_redraw()


func _placement_error(
	parent_index: int,
	port_index: int,
	part_id: String,
	position: Vector2,
	rotation: float,
	flip: bool
) -> String:
	if limited_sections and int(part_stock.get(part_id, 0)) <= 0:
		return "No %s sections left this run." % ROOT_PARTS[part_id]["name"].to_lower()
	if _part_crosses_soil(part_id, position, rotation, flip):
		return "That piece would cross the soil divider."
	if _part_outside_map(part_id, position, rotation, flip):
		return "That piece would leave the map."
	if part_id != "creeper" and _part_overlaps_soil_obstacle(part_id, position, rotation, flip):
		return "That piece would hit a soil obstacle."

	var children: Array = sections[parent_index]["port_children"][port_index]
	for child_index in children:
		var existing_rotation: float = sections[child_index]["rotation"]
		if _angle_distance(rotation, existing_rotation) + 0.000001 < deg_to_rad(MIN_BRANCH_ANGLE_DEGREES):
			return "Branches here need at least 10 deg spacing."
	if _overlaps_existing_root(part_id, position, rotation, flip, parent_index):
		return "Roots cannot touch ancestors or overlap at a shallow angle."
	return ""


func _overlaps_existing_root(
	part_id: String,
	position: Vector2,
	rotation: float,
	flip: bool,
	parent_index: int
) -> bool:
	var new_polygon := _part_world_points(part_id, position, rotation, flip)
	for section_index in range(sections.size()):
		if sections[section_index]["part_id"] == "origin":
			continue

		var existing: Dictionary = sections[section_index]
		# Two parts further apart than their combined reach cannot touch.
		if position.distance_to(existing["position"]) > _part_reach(part_id) + _part_reach(existing["part_id"]) + 1.0:
			continue
		var existing_polygon := _part_world_points(
			existing["part_id"],
			existing["position"],
			existing["rotation"],
			existing.get("flip", false)
		)
		var ancestor_distance := _ancestor_distance(section_index, parent_index)
		if ancestor_distance == 1:
			if _polygons_overlap_outside_anchor(new_polygon, existing_polygon, position):
				return true
			continue
		if ancestor_distance > 1:
			if _polygons_overlap(new_polygon, existing_polygon):
				return true
			continue
		if not _polygons_overlap(new_polygon, existing_polygon):
			continue

		var crossing_angle := _undirected_angle_distance(rotation, existing["rotation"])
		if crossing_angle + 0.000001 < deg_to_rad(MIN_CROSSING_ANGLE_DEGREES):
			return true
	return false


# How far a part's body gets from the point where it is attached.
func _part_reach(part_id: String) -> float:
	if not part_reach.has(part_id):
		var reach := 0.0
		for point: Vector2 in ROOT_PARTS[part_id]["body"]:
			reach = maxf(reach, point.length())
		part_reach[part_id] = reach
	return part_reach[part_id]


func _ancestor_distance(section_index: int, parent_index: int) -> int:
	var ancestor_index := parent_index
	for distance in range(1, ANCESTOR_COLLISION_DEPTH + 1):
		if ancestor_index < 0 or ancestor_index >= sections.size():
			return 0
		if ancestor_index == section_index:
			return distance
		ancestor_index = int(sections[ancestor_index].get("parent_index", -1))
	return 0


func _polygons_overlap_outside_anchor(
	first: PackedVector2Array,
	second: PackedVector2Array,
	anchor: Vector2
) -> bool:
	for point in first:
		if (
			point.distance_to(anchor) > CONNECTION_TOUCH_TOLERANCE
			and _point_in_polygon(point, second)
		):
			return true
	for point in second:
		if (
			point.distance_to(anchor) > CONNECTION_TOUCH_TOLERANCE
			and _point_in_polygon(point, first)
		):
			return true

	for first_index in range(first.size()):
		var first_start: Vector2 = first[first_index]
		var first_end: Vector2 = first[(first_index + 1) % first.size()]
		for second_index in range(second.size()):
			var second_start: Vector2 = second[second_index]
			var second_end: Vector2 = second[(second_index + 1) % second.size()]
			if _segments_intersect_beyond_anchor(
				first_start,
				first_end,
				second_start,
				second_end,
				anchor
			):
				return true
	return false


func _segments_intersect_beyond_anchor(
	a: Vector2,
	b: Vector2,
	c: Vector2,
	d: Vector2,
	anchor: Vector2
) -> bool:
	var first_edge := b - a
	var second_edge := d - c
	var denominator := _cross_product(first_edge, second_edge)
	var offset := c - a
	if absf(denominator) < 0.000001:
		if absf(_cross_product(offset, first_edge)) >= 0.000001:
			return false
		var edge_length_squared := first_edge.length_squared()
		if edge_length_squared == 0.0:
			return a.distance_to(c) <= 0.000001 and a.distance_to(anchor) > CONNECTION_TOUCH_TOLERANCE
		var first_projection := (c - a).dot(first_edge) / edge_length_squared
		var second_projection := (d - a).dot(first_edge) / edge_length_squared
		var overlap_start := maxf(0.0, minf(first_projection, second_projection))
		var overlap_end := minf(1.0, maxf(first_projection, second_projection))
		if overlap_start > overlap_end:
			return false
		return (
			(a + first_edge * overlap_start).distance_to(anchor) > CONNECTION_TOUCH_TOLERANCE
			or (a + first_edge * overlap_end).distance_to(anchor) > CONNECTION_TOUCH_TOLERANCE
		)

	var first_t := _cross_product(offset, second_edge) / denominator
	var second_t := _cross_product(offset, first_edge) / denominator
	if first_t < 0.0 or first_t > 1.0 or second_t < 0.0 or second_t > 1.0:
		return false
	return (a + first_edge * first_t).distance_to(anchor) > CONNECTION_TOUCH_TOLERANCE


func _undirected_angle_distance(first: float, second: float) -> float:
	var directed_distance := _angle_distance(first, second)
	return minf(directed_distance, PI - directed_distance)


func _polygons_overlap(first: PackedVector2Array, second: PackedVector2Array) -> bool:
	for point in first:
		if _point_in_polygon(point, second):
			return true
	for point in second:
		if _point_in_polygon(point, first):
			return true

	for first_index in range(first.size()):
		var first_start: Vector2 = first[first_index]
		var first_end: Vector2 = first[(first_index + 1) % first.size()]
		for second_index in range(second.size()):
			var second_start: Vector2 = second[second_index]
			var second_end: Vector2 = second[(second_index + 1) % second.size()]
			if _segments_intersect(first_start, first_end, second_start, second_end):
				return true
	return false


func _segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var first_edge := b - a
	var second_edge := d - c
	var denominator := _cross_product(first_edge, second_edge)
	if absf(denominator) < 0.000001:
		if absf(_cross_product(c - a, first_edge)) >= 0.000001:
			return false
		var edge_length_squared := first_edge.length_squared()
		if edge_length_squared == 0.0:
			return a.distance_to(c) < 0.000001
		var first_projection := (c - a).dot(first_edge) / edge_length_squared
		var second_projection := (d - a).dot(first_edge) / edge_length_squared
		return (
			maxf(0.0, minf(first_projection, second_projection))
			<= minf(1.0, maxf(first_projection, second_projection))
		)

	var offset := c - a
	var first_t := _cross_product(offset, second_edge) / denominator
	var second_t := _cross_product(offset, first_edge) / denominator
	return first_t >= 0.0 and first_t <= 1.0 and second_t >= 0.0 and second_t <= 1.0


func _cross_product(first: Vector2, second: Vector2) -> float:
	return first.x * second.y - first.y * second.x


func _angle_distance(first: float, second: float) -> float:
	return absf(wrapf(first - second + PI, 0.0, TAU) - PI)


func _part_crosses_soil(part_id: String, position: Vector2, rotation: float, flip: bool) -> bool:
	for world_point in _part_contact_points(part_id, position, rotation, flip):
		if world_point.y < SOIL_LINE_Y + SOIL_CLEARANCE:
			return true
	return false


func _part_outside_map(part_id: String, position: Vector2, rotation: float, flip: bool) -> bool:
	for world_point in _part_contact_points(part_id, position, rotation, flip):
		if (
			world_point.x < 0.0
			or world_point.y < SOIL_LINE_Y
			or world_point.x > MAP_SIZE.x
			or world_point.y > MAP_SIZE.y
		):
			return true
	return false


func _part_overlaps_soil_obstacle(
	part_id: String,
	position: Vector2,
	rotation: float,
	flip: bool
) -> bool:
	for feature in soil_features:
		var definition := _soil_modifier_definition(feature["id"])
		if (
			definition.is_empty()
			or definition["kind"] != "obstacle"
			or not _soil_modifier_is_enabled(feature["id"])
		):
			continue
		if _part_overlaps_circle(
			part_id,
			position,
			rotation,
			flip,
			feature["position"],
			feature["radius"] + ROCK_CLEARANCE
		):
			return true
	return false


func _part_overlaps_circle(
	part_id: String,
	position: Vector2,
	rotation: float,
	flip: bool,
	center: Vector2,
	radius: float
) -> bool:
	var points := _part_world_points(part_id, position, rotation, flip)
	if _point_in_polygon(center, points):
		return true

	for point_index in range(points.size()):
		if _segment_overlaps_circle(
			points[point_index],
			points[(point_index + 1) % points.size()],
			center,
			radius
		):
			return true

	var extra_points := _part_extra_world_points(part_id, position, rotation, flip)
	for point_index in range(0, extra_points.size(), 2):
		if _segment_overlaps_circle(
			extra_points[point_index],
			extra_points[point_index + 1],
			center,
			radius
		):
			return true
	return false


func _segment_overlaps_circle(start: Vector2, end: Vector2, center: Vector2, radius: float) -> bool:
	var edge := end - start
	var edge_length_squared := edge.length_squared()
	var closest_point := start
	if edge_length_squared > 0.0:
		var projection := clampf((center - start).dot(edge) / edge_length_squared, 0.0, 1.0)
		closest_point = start + edge * projection
	return center.distance_to(closest_point) <= radius


func _part_world_points(
	part_id: String,
	position: Vector2,
	rotation: float,
	flip: bool
) -> PackedVector2Array:
	var world_points: PackedVector2Array = []
	for local_point in ROOT_PARTS[part_id]["body"]:
		world_points.append(position + _transform_local_point(local_point, rotation, flip))
	return world_points


func _part_extra_world_points(
	part_id: String,
	position: Vector2,
	rotation: float,
	flip: bool
) -> PackedVector2Array:
	var world_points: PackedVector2Array = []
	if part_id != "feeder":
		return world_points

	for local_point in [
		Vector2(43.0, -5.0), Vector2(35.0, -17.0),
		Vector2(67.0, -4.0), Vector2(61.0, -16.0),
		Vector2(43.0, 5.0), Vector2(35.0, 17.0),
		Vector2(67.0, 4.0), Vector2(61.0, 16.0)
	]:
		world_points.append(position + _transform_local_point(local_point, rotation, flip))
	return world_points


func _part_contact_points(
	part_id: String,
	position: Vector2,
	rotation: float,
	flip: bool
) -> PackedVector2Array:
	var points := _part_world_points(part_id, position, rotation, flip)
	points.append_array(_part_extra_world_points(part_id, position, rotation, flip))
	return points


func _transform_local_point(local_point: Vector2, rotation: float, flip: bool) -> Vector2:
	if flip:
		local_point.y = -local_point.y
	return local_point.rotated(rotation)


func _point_in_polygon(point: Vector2, polygon: PackedVector2Array) -> bool:
	var inside := false
	var previous_index := polygon.size() - 1
	for index in range(polygon.size()):
		var current: Vector2 = polygon[index]
		var previous: Vector2 = polygon[previous_index]
		var crosses_height := (current.y > point.y) != (previous.y > point.y)
		if crosses_height:
			var crossing_x := (
				(previous.x - current.x)
				* (point.y - current.y)
				/ (previous.y - current.y)
				+ current.x
			)
			if point.x < crossing_x:
				inside = not inside
		previous_index = index
	return inside


func _port_position(section_index: int, port_index: int) -> Vector2:
	var section: Dictionary = sections[section_index]
	var definition: Dictionary = ROOT_PARTS[section["part_id"]]
	var local_port: Vector2 = definition["ports"][port_index]
	return (
		section["position"]
		+ _transform_local_point(local_port, section["rotation"], section.get("flip", false))
	)


func _draw() -> void:
	if lobby_mode:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * camera_zoom)
	_draw_placement_preview()
	draw_set_transform(Vector2.ZERO)


func _draw_panels() -> void:
	if lobby_mode:
		_draw_lobby_panel(get_viewport_rect().size)
	else:
		_draw_panel(get_viewport_rect().size)


func _draw_sky_layer() -> void:
	SkyArt.sky(sky_layer, camera_offset, _map_view(), SOIL_LINE_Y, Time.get_ticks_msec() * 0.001)


func _draw_soil_layer() -> void:
	Moles.burrow(soil_layer, Vector2.ZERO, _surface_y)
	_draw_stat_zones(soil_layer)
	_draw_soil_features(soil_layer)


func _draw_scenery_layer() -> void:
	var edge := PackedVector2Array([
		Vector2(0.0, SOIL_LINE_Y), Vector2(0.0, MAP_SIZE.y), MAP_SIZE, Vector2(MAP_SIZE.x, SOIL_LINE_Y)
	])
	scenery_layer.draw_polyline(edge, Color("#7a6043", 0.6), 3.0)
	_draw_stat_zone_labels(scenery_layer)
	if not lobby_mode:
		_draw_skill_bubbles(scenery_layer)
	SoilArt.surface(scenery_layer, Vector2.ZERO, drawn_scenery_view, SOIL_LINE_Y, _art_time())


# Everything that moves freely, so it is redrawn every frame.
func _draw_lively_layer() -> void:
	var view := _map_view()
	for zone in active_zones:
		var falloff: Vector2 = zone["falloff"]
		if _is_content_available(zone) and view.intersects(Rect2(zone["center"] - falloff, falloff * 2.0)):
			ZoneArt.motes(
				lively_layer, zone["center"] + camera_offset, falloff, zone["weights"].keys(),
				_zone_colors(zone), hash(zone["name"]) % 1000, _art_time()
			)
	critters.draw(lively_layer, camera_offset, _surface_y)
	if view.intersects(tree_bounds):
		tree_critters.draw(lively_layer, camera_offset, sway.at)
		if unlocked_meta_nodes.has("trunk"):
			TreeFall.draw(lively_layer, camera_offset, CROWN_AREA, _surface_y, TreeArt.look, _art_time())
	if view.intersects(Moles.AREA):
		moles.draw(lively_layer, camera_offset, _surface_y)
	SkyArt.fireflies(lively_layer, camera_offset, _map_view(), SOIL_LINE_Y, _art_time())


func _surface_y(x: float) -> float:
	return SoilArt.surface_y(x, SOIL_LINE_Y)


func _draw_lobby_panel(viewport_size: Vector2) -> void:
	_draw_lobby_title(viewport_size)
	_draw_side_shade(viewport_size, Color("#0d1516"))
	RootArt.frame(panel_layer, Rect2(PANEL_X + 9.0, 12.0, viewport_size.x - PANEL_X - 21.0, viewport_size.y - 24.0), 1.0)
	var left := PANEL_X + 26.0
	var gold := Color("#e8cf82")
	var soft := Color("#afc3b9")

	SoilArt.mulch(panel_layer, Vector2(left + 26.0, 58.0), 24.0, 41, 0.0)
	_draw_label(Vector2(left + 62.0, 70.0), str(meta_skill_points), 34, Color("#fff1bc"))
	_draw_label(Vector2(left + 62.0 + 21.0 * str(meta_skill_points).length() + 8.0, 69.0), "fertilizer to spend", 14, soft)

	_draw_upgrade_card(Rect2(left, 100.0, 308.0, 150.0))

	HudArt.card(
		panel_layer, META_RESET_RECT, Color("#604139") if meta_reset_confirmation_armed else Color("#2a2420"),
		Color("#df967a") if meta_reset_confirmation_armed else Color("#6b5239"), 1.0
	)
	_draw_label(
		META_RESET_RECT.position + Vector2(0.0, 20.0),
		"Click again to confirm" if meta_reset_confirmation_armed else "Reset tree and refund fertilizer",
		12, Color("#f2c5a5") if meta_reset_confirmation_armed else soft, META_RESET_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER
	)

	_draw_label(Vector2(left, 326.0), "SOIL EFFECTS", 16, gold)
	_draw_label(Vector2(left, 345.0), "Hard soil pays extra fertilizer from floor %d." % SOIL_REWARD_FLOOR, 12, soft)
	for index in range(SOIL_MODIFIERS.size()):
		_draw_soil_card(index, _lobby_soil_toggle_rect(index))


# The map fades into the panel instead of stopping at a line.
func _draw_side_shade(viewport_size: Vector2, color: Color) -> void:
	HudArt.fade(
		panel_layer, Vector2(PANEL_X + 8.0, 0.0), Vector2(PANEL_X + 8.0, viewport_size.y),
		Vector2(-70.0, 0.0), color, 71
	)
	panel_layer.draw_rect(Rect2(PANEL_X + 8.0, 0.0, viewport_size.x - PANEL_X - 8.0, viewport_size.y), color)


func _draw_lobby_title(viewport_size: Vector2) -> void:
	var font := ThemeDB.fallback_font
	panel_layer.draw_string_outline(font, Vector2(28.0, 54.0), "SKY ROOTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 8, Color("#08110f"))
	panel_layer.draw_string(font, Vector2(28.0, 54.0), "SKY ROOTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("#f3e3b3"))
	_draw_label(Vector2(30.0, 78.0), "Grow before you descend", 15, Color("#b5d35c"))
	var hint := Rect2(18.0, viewport_size.y - 40.0, 292.0, 24.0)
	HudArt.card(panel_layer, hint, Color(0.05, 0.09, 0.09, 0.6), Color(0.05, 0.09, 0.09, 0.0), 1.0, 1.0, 10.0)
	_draw_label(hint.position + Vector2(10.0, 17.0), "Right-drag to look around, wheel to zoom", 13, Color("#c7d8c6"))


func _draw_label(
	place: Vector2, text: String, size: int, color: Color,
	width: float = -1.0, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
) -> void:
	panel_layer.draw_string(ThemeDB.fallback_font, place, text, alignment, width, size, color)


# Describes whatever part of the tree the pointer is on.
func _draw_upgrade_card(card: Rect2) -> void:
	HudArt.card(panel_layer, card, Color("#1a2524"), Color("#4a3a2b"))
	var node := _meta_node_by_id(hovered_meta_node_id)
	var upgrade := _repeat_by_id(hovered_meta_node_id)
	var title := "Your tree"
	var status := ""
	var description := "Click a glowing bud to grow it. Buds grow branches, and leaf buds can be grown again and again."
	if not upgrade.is_empty():
		var level := _repeat_group_level(upgrade["group"])
		title = "%s, level %d" % [upgrade["name"], int(repeat_levels.get(upgrade["id"], 0))]
		var bloom: String = REPEAT_BLOOMS[upgrade["group"]]["description"]
		description = "%s\n%s %s" % [upgrade["description"], "In bloom:" if level >= REPEAT_MAX_LEVEL else "At level %d:" % REPEAT_MAX_LEVEL, bloom]
		status = "Costs %d fertilizer" % _repeat_next_cost(upgrade)
		if level >= REPEAT_MAX_LEVEL:
			status = "Fully grown"
		elif not _repeat_is_buyable(upgrade):
			status = "Grow %s first" % _meta_node_by_id(upgrade["parent"]).get("name", "")
		status += "  (%d of %d levels used)" % [level, REPEAT_MAX_LEVEL]
	elif not node.is_empty():
		title = node["name"]
		# {prune} stands for the key bound to pruning.
		description = str(node["description"]).replace("{prune}", GameSettings.binding_text("prune"))
		status = "Grown" if unlocked_meta_nodes.has(node["id"]) else "Costs %d fertilizer" % int(node["cost"])
	if not meta_save_message.is_empty():
		status = meta_save_message
	_draw_label(card.position + Vector2(14.0, 27.0), title, 17, Color("#fff1bc"), card.size.x - 28.0)
	_draw_label(card.position + Vector2(14.0, 48.0), status, 13, Color("#b5d35c"), card.size.x - 28.0)
	var text_top := 70.0 if not status.is_empty() else 52.0
	panel_layer.draw_multiline_string(
		ThemeDB.fallback_font, card.position + Vector2(14.0, text_top), description,
		HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 28.0, 14, 3, Color("#d5e2d8")
	)


func _draw_soil_card(index: int, card: Rect2) -> void:
	var modifier: Dictionary = SOIL_MODIFIERS[index]
	var enabled := _soil_modifier_is_enabled(modifier["id"])
	HudArt.card(panel_layer, card, Color("#33281e") if enabled else Color("#1b2120"), Color("#d9ae74") if enabled else Color("#3d4a47"))
	_draw_soil_patch(panel_layer, modifier["id"], card.position + Vector2(card.size.x * 0.5, 35.0), 27.0, 23 + index * 5)
	if not enabled:
		HudArt.card(panel_layer, card, Color(0.06, 0.09, 0.09, 0.62), Color("#3d4a47"), 2.0, 1.0, 0.0)
	if int(modifier["fertilizer_reward"]) > 0:
		_draw_label(card.position + Vector2(0.0, 18.0), "+%d" % modifier["fertilizer_reward"], 14, Color("#fff1bc") if enabled else Color("#8fa39a"), card.size.x - 8.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var name_color := Color("#fff1bc") if enabled else Color("#8fa39a")
	_draw_label(card.position + Vector2(0.0, 79.0), "%s %s" % [modifier["name"], "on" if enabled else "off"], 13, name_color, card.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_label(card.position + Vector2(0.0, 93.0), str(modifier["effect_label"]).capitalize(), 11, Color(name_color, 0.8), card.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_stat_zones(canvas: CanvasItem) -> void:
	for zone in active_zones:
		if _is_content_available(zone):
			ZoneArt.zone(canvas, zone["center"], zone["falloff"], zone["weights"].keys(), _zone_colors(zone), hash(zone["name"]) % 1000)


# A blended zone shows the colours of the stats it mixes.
func _zone_colors(zone: Dictionary) -> Array:
	var colors := []
	for stat_name: String in zone["weights"]:
		var found := false
		for single in STAT_ZONES:
			if single["name"] == stat_name:
				colors.append(single["color"])
				found = true
		# The tree zone is named "TREE ZONE" but feeds a stat such as BLOSSOM, so it
		# has no zone of that name. It brings its own colour instead.
		if not found and zone.has("color"):
			colors.append(zone["color"])
	return colors


func _draw_stat_zone_labels(canvas: CanvasItem) -> void:
	var totals := _current_stat_totals()
	var stats_unlocked := _meta_unlock_is_active("root_stats")
	for zone in active_zones:
		if not _is_content_available(zone):
			continue
		var stats: Array = zone["weights"].keys()
		var value := ""
		var note := "Grow the trunk to use this"
		if stats_unlocked and stats.size() > 1:
			note = "40% of each, best in the middle"
		elif stats_unlocked and zone.has("note"):
			value = "+%.1f" % totals[stats[0]]
			note = zone["note"]
		elif stats_unlocked:
			value = "+%.1f" % totals[stats[0]]
			note = "Best in the middle"
		var title: String = zone.get("title", "")
		if title.is_empty():
			title = zone["name"]
		ZoneArt.label(canvas, zone["center"], title, value, note, stats, _zone_colors(zone), not stats_unlocked)


func _draw_soil_features(canvas: CanvasItem) -> void:
	# Rocks are drawn last, because they block whatever they overlap.
	for solid in [false, true]:
		for feature in soil_features:
			var is_rock: bool = feature["id"] == "rocks"
			if is_rock != solid or not _soil_modifier_is_enabled(feature["id"]):
				continue
			_draw_soil_patch(canvas, feature["id"], feature["position"], feature["radius"], hash(Vector2i(feature["position"])) % 100000)


func _draw_soil_patch(canvas: CanvasItem, modifier_id: String, center: Vector2, radius: float, seed_value: int) -> void:
	match modifier_id:
		"rocks":
			SoilArt.rock(canvas, center, radius, seed_value)
		"loam":
			SoilArt.loam(canvas, center, radius, seed_value, 0.0)
		"mulch":
			SoilArt.mulch(canvas, center, radius, seed_value, 0.0)


func _draw_skill_bubbles(canvas: CanvasItem) -> void:
	var font := ThemeDB.fallback_font
	for bubble in SKILL_BUBBLES:
		if not _is_content_available(bubble):
			continue
		var center: Vector2 = bubble["position"]
		var radius: float = bubble["radius"] * (1.0 + get_meta_effect("skill_reach"))
		var is_unlocked: bool = unlocked_skills.has(bubble["id"])
		var bubble_color := Color("#e8cf82") if is_unlocked else Color("#80d0d1")
		canvas.draw_circle(center, radius + 8.0, Color(bubble_color, 0.06))
		canvas.draw_circle(center, radius, Color(bubble_color, 0.12))
		canvas.draw_arc(center, radius, 0.0, TAU, 48, Color(bubble_color, 0.9), 2.0)
		canvas.draw_arc(center, radius - 6.0, 0.0, TAU, 48, Color(bubble_color, 0.42), 1.0)
		canvas.draw_circle(center, 5.0, Color(bubble_color, 0.9))
		canvas.draw_string(
			font,
			center + Vector2(-90.0, radius + 19.0),
			bubble["name"],
			HORIZONTAL_ALIGNMENT_CENTER,
			180.0,
			11,
			bubble_color
		)
		canvas.draw_string(
			font,
			center + Vector2(-100.0, radius + 34.0),
			bubble["description"],
			HORIZONTAL_ALIGNMENT_CENTER,
			200.0,
			9,
			Color("#e8f2e7", 0.8)
		)
		var status := "ACQUIRED" if is_unlocked else "TOUCH ROOT"
		canvas.draw_string(
			font,
			center + Vector2(-60.0, radius + 48.0),
			status,
			HORIZONTAL_ALIGNMENT_CENTER,
			120.0,
			10,
			Color("#e8f2e7", 0.8)
		)


func _upgrades_grown() -> int:
	var total := unlocked_meta_nodes.size() - 1
	for upgrade_id in repeat_levels:
		total += int(repeat_levels[upgrade_id])
	return maxi(0, total)


func _trunk_stage() -> int:
	return clampi(_upgrades_grown() / TRUNK_STAGE_UPGRADES, 0, TRUNK_MAX_STAGE)


# 0 when just bought, easing to 1 once fully grown.
func _tree_growth(upgrade_id: String) -> float:
	if not tree_growth_started.has(upgrade_id):
		return 1.0
	var age: float = (Time.get_ticks_msec() - tree_growth_started[upgrade_id]) * 0.001
	return ease(clampf(age / TREE_GROWTH_SECONDS, 0.0, 1.0), 0.4)


# How many upgrades hang from this branch, itself included. Heavier branches are thicker.
func _branch_load(node_id: String) -> float:
	var total := _tree_growth(node_id)
	for node in META_TREE_NODES:
		if node["parent"] == node_id and unlocked_meta_nodes.has(node["id"]):
			total += _branch_load(node["id"])
	for upgrade in REPEAT_UPGRADES:
		if upgrade["parent"] == node_id:
			total += 0.5 * int(repeat_levels.get(upgrade["id"], 0))
	return total


func _branch_width(node_id: String) -> float:
	return minf(2.5 + 4.0 * sqrt(_branch_load(node_id)), TreeArt.trunk_width(_trunk_stage()) * 0.7)


func _branch_seed(node_id: String) -> int:
	return hash(node_id) % 10000


func _draw_tree_wood(canvas: CanvasItem, time: float) -> void:
	var base := Vector2(ORIGIN_POSITION.x, _surface_y(ORIGIN_POSITION.x) + 2.0)
	var crown := _meta_node_position(_meta_node_by_id("trunk"))
	var has_trunk := unlocked_meta_nodes.has("trunk")
	RootArt.limb(canvas, RootArt.wobble(RootArt.curve(base, base.lerp(ORIGIN_POSITION, 0.5) + Vector2(4.0, 0.0), ORIGIN_POSITION, 6), 5, 1.5), 13.0, 9.0, RootArt.BARK)
	if not has_trunk:
		TreeArt.branch(canvas, base, crown, 5.0, 2.5, 1.0, 3)
		TreeArt.sapling(canvas, base, time)

	# Thin shoots reach out to whatever could grow next.
	for node in META_TREE_NODES:
		if node["depth"] > 1 and _meta_node_is_revealed(node):
			var parent_position := _meta_node_position(_meta_node_by_id(node["parent"]))
			TreeArt.branch(canvas, parent_position, _meta_node_position(node), BUD_SHOOT_WIDTH, 2.0, 1.0, _branch_seed(node["id"]))
	for upgrade in REPEAT_UPGRADES:
		if _repeat_is_revealed(upgrade):
			var width := 4.0 + 0.8 * int(repeat_levels.get(upgrade["id"], 0))
			TreeArt.branch(
				canvas, _meta_node_position(_meta_node_by_id(upgrade["parent"])),
				upgrade["position"], width, 2.5, 1.0, _branch_seed(upgrade["id"])
			)

	# Outer branches first, so the thicker limb covers each joint.
	for depth in range(5, 1, -1):
		for node in META_TREE_NODES:
			if node["depth"] != depth or not unlocked_meta_nodes.has(node["id"]):
				continue
			var tip_width := 3.5
			for child in META_TREE_NODES:
				if child["parent"] == node["id"] and unlocked_meta_nodes.has(child["id"]):
					tip_width = maxf(tip_width, _branch_width(child["id"]))
			TreeArt.branch(
				canvas, _meta_node_position(_meta_node_by_id(node["parent"])),
				_meta_node_position(node), _branch_width(node["id"]), tip_width,
				_tree_growth(node["id"]), _branch_seed(node["id"])
			)
	if has_trunk:
		var limbs: Array = []
		for node in META_TREE_NODES:
			if node["parent"] == "trunk" and unlocked_meta_nodes.has(node["id"]) and _tree_growth(node["id"]) >= 0.5:
				limbs.append([TreeArt.branch_path(crown, _meta_node_position(node), _branch_seed(node["id"])), _branch_width(node["id"])])
		TreeArt.trunk(canvas, base, base.lerp(crown, maxf(0.3, _tree_growth("trunk"))), _trunk_stage(), 7, limbs)


# The heart of the root network, where every run starts.
func _draw_heart(canvas: CanvasItem, time: float) -> void:
	var glow := 0.5 + 0.5 * sin(time * 1.6)
	canvas.draw_circle(ORIGIN_POSITION, 17.0 + glow * 2.0, Color("#a8d977", 0.12))
	canvas.draw_circle(ORIGIN_POSITION, 11.0, RootArt.BARK_DARK)
	canvas.draw_circle(ORIGIN_POSITION, 8.5, Color("#a8d977"))
	canvas.draw_circle(ORIGIN_POSITION + Vector2(-1.5, -1.5), 4.5, Color("#d6f2a4"))


# Every level of a repeatable upgrade adds leaves all over the tree, most of them on the
# limb it was bought on. Some trees also carry a little foliage from the start.
func _draw_foliage(canvas: CanvasItem, settled: bool, behind_wood: bool) -> void:
	TreeArt.leaf_sprays(canvas, leaf_sprays.filter(
		func(spray: Dictionary) -> bool:
			return spray["settled"] == settled and (not settled or spray["behind"] == behind_wood)
	))


func _collect_leaf_sprays() -> Array[Dictionary]:
	var sprays: Array[Dictionary] = []
	var counts := _spray_counts()
	for branch in _leafy_branches():
		var id: String = branch["id"]
		var path := TreeArt.branch_path(branch["from"], branch["to"], _branch_seed(id))
		for index in range(ceili(counts[id])):
			var spray := _leaf_spray(path, _branch_seed(id) + index * 31, index, minf(1.0, counts[id] - index))
			spray["settled"] = index < settled_sprays.get(id, 0)
			sprays.append(spray)
	return sprays


# The places on a branch are always filled in the same order, so new leaves never move old ones.
func _leaf_spray(path: PackedVector2Array, key: int, index: int, grown: float) -> Dictionary:
	var spot := (0.25 + 0.75 * fposmod(0.6 + index * 0.618, 1.0)) * (path.size() - 1)
	var before := mini(int(spot), path.size() - 2)
	var root := path[before].lerp(path[before + 1], spot - before)
	var side := 1.0 if index % 2 == 0 else -1.0
	var heading := (path[before + 1] - path[before]).normalized().rotated(side * (0.8 + 0.5 * RootArt.noise(key, 1)))
	var reach := minf(5.0 + index * 1.5, 26.0) * (0.8 + 0.2 * RootArt.noise(key, 2))
	return {
		"root": root, "at": root + heading * reach, "angle": heading.angle(), "seed": key,
		"size": (15.0 + 2.5 * RootArt.noise(key, 3)) * grown, "behind": index % 5 in [1, 3]
	}


# How many sprays each branch carries. The fraction is the size of its newest one.
func _spray_counts() -> Dictionary:
	var total: float = TreeTypes.tree(selected_tree)["look"]["base_foliage"]
	var on_limb := {}
	var on_twig := {}
	for upgrade in REPEAT_UPGRADES:
		var level := float(repeat_levels.get(upgrade["id"], 0))
		if level > 0.0:
			level += _tree_growth(upgrade["id"]) - 1.0
		var limb := _limb_of(upgrade["parent"])
		total += level
		on_limb[limb] = on_limb.get(limb, 0.0) + level
		on_twig[upgrade["id"]] = level
	var counts := {}
	for branch in _leafy_branches():
		var density: float = total * SPRAYS_PER_LEVEL + on_limb.get(branch["limb"], 0.0) * SPRAYS_PER_LIMB_LEVEL
		var length: float = branch["from"].distance_to(branch["to"])
		# A new branch reaches its full length before it carries leaves.
		var ready := clampf((_tree_growth(branch["id"]) - 0.6) / 0.4, 0.0, 1.0) if not on_twig.has(branch["id"]) else 1.0
		counts[branch["id"]] = (density * length / 80.0 + on_twig.get(branch["id"], 0.0)) * ready
	return counts


# Every bought branch above the trunk, and the twig of every repeatable with a level.
func _leafy_branches() -> Array[Dictionary]:
	var branches: Array[Dictionary] = []
	for node in META_TREE_NODES:
		if node["depth"] > 1 and unlocked_meta_nodes.has(node["id"]):
			branches.append({
				"id": node["id"], "limb": _limb_of(node["id"]),
				"from": _meta_node_position(_meta_node_by_id(node["parent"])), "to": _meta_node_position(node)
			})
	for upgrade in REPEAT_UPGRADES:
		if int(repeat_levels.get(upgrade["id"], 0)) > 0:
			branches.append({
				"id": upgrade["id"], "limb": _limb_of(upgrade["parent"]),
				"from": _meta_node_position(_meta_node_by_id(upgrade["parent"])), "to": upgrade["position"]
			})
	return branches


# The main limb, grown straight from the trunk, that a branch belongs to.
func _limb_of(node_id: String) -> String:
	var node := _meta_node_by_id(node_id)
	while node["depth"] > 2:
		node = _meta_node_by_id(node["parent"])
	return node["id"]


func _draw_tree_buds(canvas: CanvasItem, time: float) -> void:
	_draw_heart(canvas, time)
	for node in META_TREE_NODES:
		if node["id"] == "seed" or not _meta_node_is_revealed(node):
			continue
		var center := _meta_node_position(node)
		var hovered: bool = node["id"] == hovered_meta_node_id
		if unlocked_meta_nodes.has(node["id"]):
			TreeArt.bud(canvas, center, 8.0, "owned", hovered, time)
		else:
			TreeArt.bud(canvas, center, 11.0, "available" if _meta_node_is_available(node) else "locked", hovered, time)
		if hovered:
			_draw_tree_label(canvas, center, node["name"])
	for upgrade in REPEAT_UPGRADES:
		if not _repeat_is_revealed(upgrade):
			continue
		var level := _repeat_group_level(upgrade["group"])
		var affordable := (
			_repeat_is_buyable(upgrade)
			and level < REPEAT_MAX_LEVEL
			and meta_skill_points >= _repeat_next_cost(upgrade)
		)
		var center: Vector2 = upgrade["position"]
		var hovered: bool = upgrade["id"] == hovered_meta_node_id
		var in_bloom: bool = level >= REPEAT_MAX_LEVEL and _bloom_bud(upgrade["group"])["id"] == upgrade["id"]
		TreeArt.repeat_bud(canvas, center, int(repeat_levels.get(upgrade["id"], 0)), REPEAT_MAX_LEVEL, affordable, hovered, time, in_bloom)
		if hovered:
			_draw_tree_label(canvas, center, upgrade["name"])


func _draw_tree_label(canvas: CanvasItem, center: Vector2, text: String) -> void:
	var font := ThemeDB.fallback_font
	var place := center + Vector2(-90.0, -20.0)
	canvas.draw_string_outline(font, place, text, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 13, 5, Color("#08110f"))
	canvas.draw_string(font, place, text, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 13, Color("#fff1bc"))


func _empty_stat_values() -> Dictionary:
	var values: Dictionary = {}
	for stat_name in STAT_NAMES:
		values[stat_name] = 0.0
	return values


func _calculate_stat_totals() -> Dictionary:
	var totals := _empty_stat_values()

	if not _meta_unlock_is_active("root_stats"):
		return totals

	for contribution in _section_contributions():
		for stat_name in contribution:
			totals[stat_name] += contribution[stat_name]
	# Mycorrhizal Bridge counts only the four core stats.
	var touched_stats := 0
	for stat_name in CORE_STAT_NAMES:
		if totals[stat_name] > 0.0:
			touched_stats += 1
	if unlocked_skills.has("mycorrhizal_bridge") and touched_stats >= 2:
		for stat_name in CORE_STAT_NAMES:
			totals[stat_name] += MYCORRHIZAL_BRIDGE_BONUS
	var meta_stat_bonus := _get_meta_root_stat_bonus()
	for stat_name in CORE_STAT_NAMES:
		totals[stat_name] += meta_stat_bonus[stat_name]
	return totals


# What each section adds, including connection rules. Parents precede children.
func _section_contributions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in range(sections.size()):
		var values := _empty_stat_values()
		result.append(values)
		var part_id: String = sections[index]["part_id"]
		if part_id == "origin":
			continue
		var parent := _link_parent(index)
		var parent_part: String = sections[parent]["part_id"] if parent >= 0 else ""
		if part_id == "thorn":
			for ancestor in _ancestors(index):
				if sections[ancestor]["part_id"] == "origin":
					continue
				values["DAMAGE"] += THORN_DAMAGE_PER_ROOT * (
					THORN_ZONE_PENALTY if _in_stat_zone(_section_center(sections[ancestor])) else 1.0
				)
		if part_id == "briar":
			values["DAMAGE"] += BRIAR_DAMAGE
			values["HEALTH"] += BRIAR_HEALTH
		if part_id in ["nodule", "thorn", "tuber", "briar"] or (part_id == "sleeper" and not sleeper_buds_awake):
			continue

		var multiplier := 1.0
		if parent_part == "fork":
			multiplier *= FORK_BONUS
		match part_id:
			"feeder":
				var chain := 0
				var ancestor := parent
				while ancestor >= 0 and sections[ancestor]["part_id"] == "feeder":
					chain += 1
					ancestor = _link_parent(ancestor)
				multiplier *= 1.0 + FEEDER_CHAIN_BONUS * chain
			"bulb":
				if not _has_children(index):
					multiplier *= BULB_TIP_BONUS
			"taproot":
				multiplier *= 1.0 + _section_center(sections[index]).distance_to(ORIGIN_POSITION) / TAPROOT_DISTANCE
			"mycelium":
				multiplier *= MYCELIUM_STRENGTH
			"sleeper":
				multiplier *= SLEEPER_BONUS
			"tide":
				multiplier *= TIDE_HIGH if _floors_grown(index) % 2 == 0 else TIDE_LOW
			"sundew":
				multiplier *= 1.0 + minf(SUNDEW_PER_ROOT * _close_branch_roots(index), SUNDEW_MAX)
			"snapjaw":
				if sections[index]["port_children"].all(func(children: Array) -> bool: return not children.is_empty()):
					multiplier *= SNAPJAW_BONUS
			"pitcher":
				# The origin is always the last one behind it.
				multiplier *= 1.0 + minf(PITCHER_PER_ROOT * (_ancestors(index).size() - 1), PITCHER_MAX)
			"bladder":
				multiplier *= 1.0 + BLADDER_PER_BUG * bugs_this_floor
			"runner":
				multiplier *= RUNNER_STRENGTH
			"clock":
				multiplier *= CLOCK_STRENGTH
			"stray":
				multiplier *= 1.0 + minf(STRAY_PER_FAMILY * _well_grown_families(), STRAY_MAX)
		if part_id == "weeper" and _grows_downward(index):
			multiplier *= WEEPER_BONUS
		if part_id == "crescent":
			multiplier *= 1.0 + minf(CRESCENT_PER_FLOOR * _floors_grown(index), CRESCENT_MAX)
		if part_id == "icicle" and _close_branch_roots(index) == 0:
			multiplier *= ICICLE_BONUS
		if part_id == "puffball":
			var others := 0
			for other in range(sections.size()):
				if other != index and sections[other]["part_id"] == "puffball":
					others += 1
			if others == 0:
				multiplier *= PUFFBALL_ALONE
			else:
				multiplier *= 1.0 + minf(PUFFBALL_PER_OTHER * others, PUFFBALL_MAX)

		var center := _section_center(sections[index])
		var soil := _soil_stat_multiplier_at(center, parent_part == "bend")
		for zone in active_zones:
			if not _is_content_available(zone):
				continue
			var distance: Vector2 = (center - zone["center"]) / zone["falloff"]
			var zone_value := maxf(0.0, 1.0 - distance.length()) * soil * multiplier
			var weights: Dictionary = zone["weights"]
			for stat_name in weights:
				if part_id == "sleeper" and stat_name == "HEALTH":
					continue
				values[stat_name] += zone_value * float(weights[stat_name])
		if part_id == "lightning" and parent >= 0:
			for stat_name in values:
				values[stat_name] += result[parent][stat_name] * LIGHTNING_COPY

	_apply_nodules(result)
	_apply_grafts(result)
	return result


# How many floors ago a root was planted.
func _floors_grown(index: int) -> int:
	return floors_survived - int(sections[index].get("planted_floor", 0))


# How many roots have their centre close by, without those directly joined to this one.
func _close_branch_roots(index: int) -> int:
	var center := _section_center(sections[index])
	var direct_parent := int(sections[index].get("parent_index", -1))
	var link_parent := _link_parent(index)
	var close := 0
	for other in range(sections.size()):
		if other == index or other == direct_parent or other == link_parent:
			continue
		if sections[other]["part_id"] == "origin":
			continue
		if int(sections[other].get("parent_index", -1)) == index or _link_parent(other) == index:
			continue
		if _section_center(sections[other]).distance_to(center) < CLOSE_BRANCH:
			close += 1
	return close


# Called when a floor starts.
func set_floors_survived(floors: int) -> void:
	floors_survived = floors
	bugs_this_floor = 0


func count_beaten_bug() -> void:
	bugs_this_floor = mini(bugs_this_floor + 1, BLADDER_FULL)


func _grows_downward(index: int) -> bool:
	var offset: Vector2 = _section_center(sections[index]) - sections[index]["position"]
	return offset.length() > 0.0 and offset.normalized().dot(Vector2.DOWN) >= cos(deg_to_rad(WEEPER_DOWN_ANGLE_DEGREES))


func _in_stat_zone(point: Vector2) -> bool:
	return active_zones.any(
		func(zone: Dictionary) -> bool:
			return _is_content_available(zone) and ((point - zone["center"]) / zone["falloff"]).length() < 1.0
	)


func _apply_nodules(result: Array[Dictionary]) -> void:
	var doubled: Array[int] = []
	for index in range(sections.size()):
		if sections[index]["part_id"] != "nodule":
			continue
		var parent := _link_parent(index)
		if parent < 0 or doubled.has(parent):
			continue
		doubled.append(parent)
		for stat_name in result[index]:
			result[index][stat_name] += result[parent][stat_name]


func _apply_grafts(result: Array[Dictionary]) -> void:
	var joined: Array[int] = []
	for index in range(sections.size()):
		if sections[index]["part_id"] != "graft":
			continue
		var other := _graft_other(index)
		if other < 0:
			continue
		for end in [_link_parent(index), other]:
			if end >= 0 and not joined.has(end):
				joined.append(end)
	var bonuses: Array[Dictionary] = []
	for index in joined:
		bonuses.append(result[index].duplicate())
	for bonus_index in range(joined.size()):
		for stat_name in bonuses[bonus_index]:
			result[joined[bonus_index]][stat_name] += bonuses[bonus_index][stat_name] * GRAFT_BONUS


# The root on another branch that this graft's tip touches, or -1.
func _graft_other(index: int) -> int:
	var tip := _port_position(index, 0)
	for other in range(sections.size()):
		if (
			other != index
			and sections[other]["part_id"] != "origin"
			and not _ancestors(index).has(other)
			and not _ancestors(other).has(index)
			and _point_touches_section(tip, sections[other])
		):
			return other
	return -1


func _point_touches_section(point: Vector2, section: Dictionary) -> bool:
	var polygon := _part_world_points(
		section["part_id"], section["position"], section["rotation"], section.get("flip", false)
	)
	if _point_in_polygon(point, polygon):
		return true
	for index in range(polygon.size()):
		if _segment_overlaps_circle(polygon[index], polygon[(index + 1) % polygon.size()], point, GRAFT_REACH):
			return true
	return false


func _ancestors(index: int) -> Array[int]:
	var found: Array[int] = []
	var ancestor := int(sections[index].get("parent_index", -1))
	while ancestor >= 0:
		found.append(ancestor)
		ancestor = int(sections[ancestor].get("parent_index", -1))
	return found


# The nearest parent that is not mycelium, which only passes connections through.
func _link_parent(index: int) -> int:
	var parent := int(sections[index].get("parent_index", -1))
	while parent >= 0 and sections[parent]["part_id"] == "mycelium":
		parent = int(sections[parent].get("parent_index", -1))
	return parent


func _has_children(index: int) -> bool:
	for children in sections[index]["port_children"]:
		if not children.is_empty():
			return true
	return false


func _absorb_loam(section: Dictionary) -> void:
	if not _soil_modifier_is_enabled("loam"):
		return
	for index in range(soil_features.size() - 1, -1, -1):
		var feature: Dictionary = soil_features[index]
		if feature["id"] == "loam" and _part_overlaps_circle(
			section["part_id"], section["position"], section["rotation"],
			section.get("flip", false), feature["position"], feature["radius"] + SPONGE_REACH
		):
			soil_features.remove_at(index)


func set_sleeper_buds_awake(awake: bool) -> void:
	# Hits while already awake do not extend the timer.
	if awake and not sleeper_buds_awake:
		sleeper_time_left = SLEEPER_DURATION
	sleeper_buds_awake = awake
	queue_redraw()


func get_fertilizer_bonus(floor_reached: int) -> int:
	if floor_reached < TUBER_FLOOR:
		return 0
	return TUBER_FERTILIZER * sections.filter(
		func(section: Dictionary) -> bool: return section["part_id"] == "tuber"
	).size()


func get_soil_fertilizer_bonus(floor_reached: int) -> int:
	if floor_reached < SOIL_REWARD_FLOOR:
		return 0
	var bonus := 0
	for modifier in SOIL_MODIFIERS:
		if _soil_modifier_is_enabled(modifier["id"]):
			bonus += int(modifier["fertilizer_reward"])
	return bonus


# Stat change if the previewed section were placed.
func _preview_text(parent_index: int, port_index: int, preview: Dictionary) -> String:
	var before := _current_stat_totals()
	var section := preview.duplicate()
	section["parent_index"] = parent_index
	section["planted_floor"] = floors_survived
	section["port_children"] = []
	for _port in ROOT_PARTS[section["part_id"]]["ports"]:
		section["port_children"].append([])
	var children: Array = sections[parent_index]["port_children"][port_index]
	children.append(sections.size())
	sections.append(section)
	var after := _calculate_stat_totals()
	var families_after := count_families()
	sections.pop_back()
	children.pop_back()
	var changes: PackedStringArray = []
	for stat_name in after:
		var change: float = after[stat_name] - before[stat_name]
		if absf(change) >= 0.005:
			changes.append("%s %+.2f" % [stat_name, change])
	for family in families_after:
		if families_after[family] != family_counts.get(family, 0):
			changes.append("%s %s" % [
				RootFamilies.FAMILIES[family]["name"], RootFamilies.progress_text(families_after[family])
			])
	return "  ".join(changes)


func _soil_stat_multiplier_at(position: Vector2, ignore_penalties: bool = false) -> float:
	var multiplier := 1.0
	for feature in soil_features:
		var definition := _soil_modifier_definition(feature["id"])
		if (
			definition.is_empty()
			or definition["kind"] != "stat_field"
			or not _soil_modifier_is_enabled(feature["id"])
			or position.distance_to(feature["position"]) > feature["radius"]
		):
			continue
		if ignore_penalties and definition["stat_multiplier"] < 1.0:
			continue
		multiplier *= definition["stat_multiplier"]
	return multiplier


func get_stat_totals() -> Dictionary:
	return _calculate_stat_totals()


func get_unlocked_skills() -> Array[String]:
	return unlocked_skills.duplicate()


func _update_skill_unlocks(section_index: int) -> void:
	var section: Dictionary = sections[section_index]
	var newly_unlocked: Array[String] = []
	for bubble in SKILL_BUBBLES:
		if unlocked_skills.has(bubble["id"]) or not _is_content_available(bubble):
			continue
		if _section_reaches_bubble(section, bubble):
			unlocked_skills.append(bubble["id"])
			newly_unlocked.append(bubble["name"])

	if not newly_unlocked.is_empty():
		unlocked_skills_changed.emit(unlocked_skills.duplicate())
		placement_message = "Skill unlocked: " + ", ".join(newly_unlocked)


func _section_reaches_bubble(section: Dictionary, bubble: Dictionary) -> bool:
	return _part_overlaps_circle(
		section["part_id"],
		section["position"],
		section["rotation"],
		section.get("flip", false),
		bubble["position"],
		bubble["radius"] * (1.0 + get_meta_effect("skill_reach"))
	)


# Skills reached by any root section. The origin has no body, so it is skipped.
func _skills_reached_by_sections() -> Array[String]:
	var reached: Array[String] = []
	for section_index in range(1, sections.size()):
		for bubble in SKILL_BUBBLES:
			if (
				not reached.has(bubble["id"])
				and _is_content_available(bubble)
				and _section_reaches_bubble(sections[section_index], bubble)
			):
				reached.append(bubble["id"])
	return reached


func reset_prune_for_floor() -> void:
	prune_used_this_floor = false
	queue_redraw()


func _prune_available() -> bool:
	return limited_sections and not prune_used_this_floor and get_meta_effect("prune") > 0.0


# Cut the root under the screen position (map area only).
func _prune_at_screen_position(screen_position: Vector2) -> void:
	if get_meta_effect("prune") <= 0.0 or active_root_drag:
		return
	if not _is_map_screen_position(screen_position):
		placement_message = "Point at a root on the map to cut it."
		queue_redraw()
		return
	var world_position := screen_position / camera_zoom - camera_offset
	for section_index in range(sections.size() - 1, 0, -1):
		var section: Dictionary = sections[section_index]
		if _point_in_polygon(world_position, _part_world_points(
			section["part_id"], section["position"], section["rotation"], section.get("flip", false)
		)):
			_prune_section(section_index)
			return
	placement_message = "Point at a root to cut it."
	queue_redraw()


# Returns the part to stock and drops any bubbles only this root reached.
func _prune_section(section_index: int) -> bool:
	var refusal := _prune_refusal(section_index)
	if not refusal.is_empty():
		placement_message = refusal
		queue_redraw()
		return false

	var section: Dictionary = sections[section_index]
	var part_id: String = section["part_id"]
	var parent_index := int(section.get("parent_index", -1))
	if parent_index >= 0:
		for children in sections[parent_index]["port_children"]:
			children.erase(section_index)
	sections.remove_at(section_index)
	for other in sections:
		if other.has("parent_index") and int(other["parent_index"]) > section_index:
			other["parent_index"] = int(other["parent_index"]) - 1
		for children in other["port_children"]:
			for child_slot in range(children.size()):
				if children[child_slot] > section_index:
					children[child_slot] -= 1

	part_stock[part_id] = int(part_stock.get(part_id, 0)) + 1
	prune_used_this_floor = true
	unlocked_skills = _skills_reached_by_sections()
	unlocked_skills_changed.emit(unlocked_skills.duplicate())
	placement_message = "Pruned %s back into stock." % ROOT_PARTS[part_id]["name"].to_lower()
	queue_redraw()
	return true


func _prune_refusal(section_index: int) -> String:
	if not limited_sections or get_meta_effect("prune") <= 0.0:
		return "Pruning is not available."
	if prune_used_this_floor:
		return "Already pruned a root this floor."
	if section_index <= 0 or section_index >= sections.size():
		return "The origin cannot be pruned."
	var section: Dictionary = sections[section_index]
	if _has_children(section_index):
		return "Only an end root can be pruned."
	if section["part_id"] == "sponge":
		return "Sponges cannot be pruned; their loam would return."
	return ""


func _section_center(section: Dictionary) -> Vector2:
	var definition: Dictionary = ROOT_PARTS[section["part_id"]]
	var local_center: Vector2 = definition.get("center", Vector2.ZERO)
	if not definition.has("center"):
		for port in definition["ports"]:
			local_center += port
		local_center /= float(definition["ports"].size()) * 2.0
	return (
		section["position"]
		+ _transform_local_point(local_center, section["rotation"], section.get("flip", false))
	)


func _draw_endpoints() -> void:
	var part_id_to_place := _selected_part_id()
	for section_index in range(sections.size()):
		var part_id: String = sections[section_index]["part_id"]
		var definition: Dictionary = ROOT_PARTS[part_id]
		var ports: Array = definition["ports"]
		for port_index in range(ports.size()):
			var endpoint := _port_position(section_index, port_index)
			var candidate_rotation := _connection_growth_angle(section_index, port_index)
			if (
				active_root_drag
				and section_index == drag_parent_index
				and port_index == drag_port_index
			):
				candidate_rotation = drag_rotation
			var status := "No roots left in stock this run." if part_id_to_place.is_empty() else _endpoint_error(
				section_index, port_index, part_id_to_place, candidate_rotation
			)
			var marker_color := Color("#d6f5a8") if status.is_empty() else Color("#f0a08d")
			endpoints_layer.draw_circle(endpoint, 11.0, Color(marker_color, 0.2))
			endpoints_layer.draw_arc(endpoint, 11.0, 0.0, TAU, 24, marker_color, 2.0)
			endpoints_layer.draw_circle(endpoint, 3.0, marker_color)
			if part_id == "fork":
				endpoints_layer.draw_string(ThemeDB.fallback_font, endpoint + Vector2(12.0, 4.0), "+50%", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#f0dfa5"))


# The placement rules compare every free port with every root, so each answer is kept
# until something the rules look at changes.
func _endpoint_error(section_index: int, port_index: int, part_id: String, rotation: float) -> String:
	var state := hash([sections, soil_features, soil_options_enabled, part_stock, limited_sections])
	if state != placement_results_state:
		placement_results_state = state
		placement_results.clear()
	var key := [section_index, port_index, part_id, next_flip]
	var known: Array = placement_results.get(key, [])
	if known.is_empty() or known[0] != rotation:
		known = [rotation, _placement_error(
			section_index, port_index, part_id, _port_position(section_index, port_index), rotation, next_flip
		)]
		placement_results[key] = known
	return known[1]


func _draw_placement_preview() -> void:
	var connection: Dictionary
	var rotation: float
	if active_root_drag:
		connection = {
			"section_index": drag_parent_index,
			"port_index": drag_port_index,
			"position": drag_position
		}
		rotation = drag_rotation if drag_has_moved else drag_growth_angle
	else:
		connection = _nearest_connection(
			get_global_mouse_position(),
			(CONNECTION_RADIUS + 8.0) * camera_zoom
		)
		if not connection.is_empty():
			rotation = connection["growth_angle"]

	if connection.is_empty():
		return

	var part_id := _selected_part_id()
	if part_id.is_empty():
		return
	var parent_index: int = connection["section_index"]
	var port_index: int = connection["port_index"]
	var position: Vector2 = connection["position"]
	var state := hash([
		_stat_state(), part_stock, limited_sections, parent_index, port_index, part_id, position, rotation, next_flip
	])
	var is_new := state != preview_state
	if is_new:
		preview_state = state
		preview_status = _placement_error(parent_index, port_index, part_id, position, rotation, next_flip)
	var status := preview_status
	if active_root_drag:
		var anchor_screen := position + camera_offset
		var aim_target := get_global_mouse_position() / camera_zoom
		draw_line(anchor_screen, aim_target, Color("#e8cf82", 0.62), 1.5, true)
		draw_circle(aim_target, 3.0, Color("#f0dfa5", 0.85))
	var preview_section := {
		"part_id": part_id,
		"position": position,
		"rotation": rotation,
		"flip": next_flip
	}
	var fill_color: Color = (
		Color(ROOT_PARTS[part_id]["color"], 0.62)
		if status.is_empty()
		else Color("#f07168", 0.42)
	)
	var outline_color := Color("#d9ffd0") if status.is_empty() else Color("#ff9a88")
	_draw_part_preview(preview_section, fill_color, outline_color)

	var screen_position: Vector2 = position + camera_offset
	var label := "DRAG TO PLACE" if active_root_drag and status.is_empty() else "PREVIEW"
	if not status.is_empty():
		label = "BLOCKED"
	var label_color := Color("#d9ffd0") if status.is_empty() else Color("#ff9a88")
	draw_string(
		ThemeDB.fallback_font,
		screen_position + Vector2(15.0, -14.0),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		70.0,
		11,
		label_color
	)
	if status.is_empty():
		if is_new:
			preview_text = _preview_text(parent_index, port_index, preview_section)
		draw_string(
			ThemeDB.fallback_font,
			screen_position + Vector2(15.0, 2.0),
			preview_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			label_color
		)


# Draws a part that is not placed yet, with an outline showing whether it fits.
func _draw_part_preview(section: Dictionary, color: Color, outline_color: Color) -> void:
	var definition: Dictionary = ROOT_PARTS[section["part_id"]]
	var to_map := Transform2D(0.0, camera_offset) * RootPieceView.section_transform(section)
	var to_screen := Transform2D().scaled(Vector2.ONE * camera_zoom) * to_map
	RootPieceView.draw_part(self, section["part_id"], definition.get("family", ""), definition["body"], to_screen, color, RootPieceView.section_seed(section))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * camera_zoom)
	var outline := to_map * PackedVector2Array(definition["body"])
	outline.append(outline[0])
	draw_polyline(outline, outline_color, 1.5, true)


func _draw_panel(viewport_size: Vector2) -> void:
	if compact_layout:
		_draw_compact_panel(viewport_size)
		return

	_draw_side_shade(viewport_size, Color("#202e32"))

	var font := ThemeDB.fallback_font
	panel_layer.draw_string(font, Vector2(28.0, 40.0), "META-PROGRESSION TREE", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#e8cf82"))
	panel_layer.draw_string(font, Vector2(28.0, 66.0), "Permanent branches grow as you unlock nodes.", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#afc3b9"))
	panel_layer.draw_string(
		font,
		Vector2(28.0, 104.0),
		"RIGHT-DRAG PAN  |  WHEEL ZOOM %d%%" % roundi(camera_zoom * 100.0),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		12,
		Color("#7fa99a")
	)
	panel_layer.draw_string(
		font,
		Vector2(28.0, (SOIL_LINE_Y + camera_offset.y - 8.0) * camera_zoom),
		"SOIL DIVIDER  |  Roots stay below",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		12,
		Color("#efc88e")
	)

	var origin_screen := (ORIGIN_POSITION + camera_offset) * camera_zoom
	panel_layer.draw_string(font, origin_screen + Vector2(-25.0, 28.0), "ORIGIN", HORIZONTAL_ALIGNMENT_LEFT, 70.0, 12, Color("#cce8ae"))

	var panel_left := PANEL_X + 24.0
	panel_layer.draw_string(font, Vector2(panel_left, 42.0), "ROOT SECTIONS", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#e8f2e7"))
	panel_layer.draw_string(font, Vector2(panel_left, 67.0), "Drag from a joint to aim and place a root.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#afc3b9"))
	panel_layer.draw_string(font, Vector2(panel_left, 89.0), "Roots closer to zones add more boost.", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#7fa99a"))
	panel_layer.draw_string(
		font,
		Vector2(panel_left, 115.0),
		"FERTILIZER: %d" % meta_skill_points,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		13,
		Color("#e8cf82")
	)
	var hovered_node := _meta_node_by_id(hovered_meta_node_id)
	if hovered_node.is_empty():
		panel_layer.draw_string(font, Vector2(panel_left, 138.0), "Hover a canopy node to inspect it.", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#7fa99a"))
	else:
		var node_status := "GROWN" if unlocked_meta_nodes.has(hovered_node["id"]) else (
			"AVAILABLE" if _meta_node_is_available(hovered_node) else "LOCKED"
		)
		panel_layer.draw_string(
			font,
			Vector2(panel_left, 138.0),
			"%s  |  %s" % [hovered_node["name"], node_status],
			HORIZONTAL_ALIGNMENT_LEFT,
			310.0,
			11,
			Color("#e8cf82")
		)
	if not meta_save_message.is_empty():
		panel_layer.draw_string(font, Vector2(panel_left, 157.0), meta_save_message, HORIZONTAL_ALIGNMENT_LEFT, 310.0, 10, Color("#f0a08d"))

	var listed_ids := _listed_part_ids()
	for index in range(listed_ids.size()):
		_draw_part_button(index, listed_ids[index], font)

	var selected_id := _selected_part_id()
	var selected_name: String = "NONE IN STOCK" if selected_id.is_empty() else ROOT_PARTS[selected_id]["name"].to_upper()
	var selected_effect: String = "Level up or win runs to find more roots." if selected_id.is_empty() else ROOT_PARTS[selected_id]["effect"]
	var selected_color: Color = Color("#afc3b9") if selected_id.is_empty() else ROOT_PARTS[selected_id]["color"]
	panel_layer.draw_string(font, Vector2(panel_left, 487.0), "SELECTED: " + selected_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, selected_color)
	panel_layer.draw_string(font, Vector2(panel_left, 505.0), selected_effect, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#afc3b9"))
	panel_layer.draw_string(font, Vector2(panel_left, 524.0), "No snapping  |  10 deg joint gap  |  shallow overlaps blocked", HORIZONTAL_ALIGNMENT_LEFT, 312.0, 10, Color("#afc3b9"))
	var flip_key := GameSettings.binding_text("flip_root").to_upper()
	var flip_text := "%s FLIP NEXT: ON" % flip_key if next_flip else "%s FLIP NEXT: OFF" % flip_key
	var flip_color := Color("#e8cf82") if next_flip else Color("#afc3b9")
	panel_layer.draw_string(font, Vector2(panel_left, 544.0), flip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, flip_color)
	panel_layer.draw_string(font, Vector2(panel_left, 562.0), "T-junctions OK  |  bubbles unlock on touch", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#afc3b9"))
	if not placement_message.is_empty():
		panel_layer.draw_string(font, Vector2(panel_left, 580.0), placement_message, HORIZONTAL_ALIGNMENT_LEFT, 310.0, 11, Color("#f0a08d"))
	var select_keys := "%s/%s" % [GameSettings.binding_text("previous_root").to_upper(), GameSettings.binding_text("next_root").to_upper()]
	panel_layer.draw_string(font, Vector2(panel_left, 598.0), "1-9 or %s select  |  Right-drag pans" % select_keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#7fa99a"))
	panel_layer.draw_string(
		font,
		Vector2(panel_left, 619.0),
		"SECTIONS: %d  |  SKILLS: %d / %d" % [sections.size(), unlocked_skills.size(), _available_bubble_count()],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		13,
		Color("#e8f2e7")
	)
	if limited_sections:
		panel_layer.draw_string(
			font,
			Vector2(panel_left, 645.0),
			"SOIL EFFECTS ARE SET IN THE LOBBY",
			HORIZONTAL_ALIGNMENT_LEFT,
			312.0,
			11,
			Color("#afc3b9")
		)
	else:
		panel_layer.draw_string(font, Vector2(panel_left, 645.0), "SOIL MODIFIERS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#afc3b9"))
		for index in range(SOIL_MODIFIERS.size()):
			_draw_soil_toggle(index, _soil_toggle_rect(index), font)


func _draw_compact_panel(viewport_size: Vector2) -> void:
	var panel_top := _compact_panel_top()
	var shade := Color("#0d1516", 0.96)
	HudArt.fade(panel_layer, Vector2(viewport_size.x, panel_top + 8.0), Vector2(0.0, panel_top + 8.0), Vector2(0.0, -44.0), shade, 83)
	panel_layer.draw_rect(Rect2(0.0, panel_top + 8.0, viewport_size.x, COMPACT_PANEL_HEIGHT - 8.0), shade)
	RootArt.frame(panel_layer, Rect2(6.0, panel_top + 5.0, viewport_size.x - 15.0, COMPACT_PANEL_HEIGHT - 12.0), 1.0)

	var font := ThemeDB.fallback_font
	var listed_ids := _listed_part_ids()
	_clamp_palette_scroll(listed_ids.size())
	for index in range(listed_ids.size()):
		if _compact_palette_item_visible(index):
			_draw_palette_tile(index, listed_ids[index], font)
	_draw_palette_scrollbar(listed_ids.size(), viewport_size)

	var selected_id := _selected_part_id()
	var effect_text := "NO ROOTS LEFT IN STOCK THIS RUN" if selected_id.is_empty() else str(ROOT_PARTS[selected_id]["effect"])
	panel_layer.draw_string(
		font,
		Vector2(18.0, panel_top + 148.0),
		effect_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		Color("#afc3b9")
	)
	if limited_sections:
		var status_text := "SOIL EFFECTS SET IN LOBBY"
		var status_color := Color("#afc3b9")
		if not placement_message.is_empty():
			status_text = placement_message
			status_color = Color("#e8f2e7")
		panel_layer.draw_string(
			font,
			Vector2(18.0, panel_top + 163.0),
			status_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			9,
			status_color
		)
		if _prune_available():
			panel_layer.draw_string(
				font,
				Vector2(18.0, panel_top + 175.0),
				"%s: cut end root" % GameSettings.binding_text("prune").to_upper(),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				9,
				Color("#e8cf82")
			)
	else:
		for index in range(SOIL_MODIFIERS.size()):
			_draw_soil_toggle(index, _compact_soil_button_rect(index), font, true)
	var flip_text := "FLIP ON" if next_flip else "FLIP OFF"
	panel_layer.draw_string(
		font,
		Vector2(18.0, panel_top + 189.0),
		"%s  |  STOCK %d  |  SECTIONS %d"
		% [flip_text, _total_part_stock(), sections.size()],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		Color("#e8f2e7")
	)

	_draw_family_tally(font)
	# Drawn last so the popup sits above the rest of the panel.
	if (
		hovered_palette_index >= 0
		and hovered_palette_index < listed_ids.size()
		and _compact_palette_item_visible(hovered_palette_index)
	):
		_draw_palette_popup(hovered_palette_index, listed_ids[hovered_palette_index], font, viewport_size)


func _draw_palette_tile(list_index: int, part_id: String, font: Font) -> void:
	var definition: Dictionary = ROOT_PARTS[part_id]
	var part_color: Color = definition["color"]
	var rect := _compact_part_button_rect(list_index)
	var is_selected := list_index == selected_part_index
	var is_hovered := list_index == hovered_palette_index
	HudArt.card(
		panel_layer, rect, Color("#445d56") if is_hovered else Color("#26322f"),
		part_color if is_selected else Color("#4c5a53"), 2.0 if is_selected else 1.0
	)
	_draw_palette_icon(part_id, Rect2(rect.position + Vector2(8.0, 6.0), Vector2(rect.size.x - 16.0, COMPACT_ICON_HEIGHT)))
	panel_layer.draw_string(
		font,
		rect.position + Vector2(0.0, rect.size.y - 7.0),
		definition["name"].to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER,
		rect.size.x,
		10,
		part_color
	)
	if limited_sections:
		panel_layer.draw_string(
			font,
			rect.position + Vector2(4.0, 12.0),
			"x%d" % int(part_stock.get(part_id, 0)),
			HORIZONTAL_ALIGNMENT_RIGHT,
			rect.size.x - 8.0,
			10,
			Color("#e8f2e7")
		)


func _draw_palette_icon(part_id: String, area: Rect2) -> void:
	RootPieceView.draw_icon(
		panel_layer, part_id, ROOT_PARTS[part_id]["family"], ROOT_PARTS[part_id]["body"], ROOT_PARTS[part_id]["color"], area
	)


func _draw_palette_scrollbar(item_count: int, viewport_size: Vector2) -> void:
	var total_rows := _compact_palette_total_rows(item_count)
	var visible_rows := _compact_palette_visible_rows()
	if total_rows <= visible_rows:
		return
	var top := _compact_panel_top() + COMPACT_PALETTE_TOP
	var bar_x := viewport_size.x - 14.0
	HudArt.card(panel_layer, Rect2(bar_x, top, 4.0, COMPACT_PALETTE_HEIGHT), Color("#2a3a3b"), Color("#2a3a3b"), 1.0, 1.0, 0.0)
	var thumb_height := COMPACT_PALETTE_HEIGHT * visible_rows / float(total_rows)
	var thumb_offset := (COMPACT_PALETTE_HEIGHT - thumb_height) * palette_scroll_row / float(total_rows - visible_rows)
	HudArt.card(panel_layer, Rect2(bar_x, top + thumb_offset, 4.0, thumb_height), Color("#7fa99a"), Color("#7fa99a"), 1.0, 1.0, 0.0)


func _draw_palette_popup(list_index: int, part_id: String, font: Font, viewport_size: Vector2) -> void:
	var definition: Dictionary = ROOT_PARTS[part_id]
	var part_color: Color = definition["color"]
	var joints: int = definition["ports"].size()
	var detail: String = ["no joints", "one joint", "two joints", "three joints"][joints]
	if limited_sections:
		detail += "  |  IN STOCK %d" % int(part_stock.get(part_id, 0))
	var text_width := COMPACT_POPUP_WIDTH - 20.0
	var effect_text := str(definition.get("effect", ""))
	var effect_height := font.get_multiline_string_size(effect_text, HORIZONTAL_ALIGNMENT_LEFT, text_width, 11).y
	var family: Dictionary = RootFamilies.FAMILIES[definition["family"]]
	var joined := int(family_counts.get(definition["family"], 0))
	var gift_heights: Array[float] = []
	var gifts_height := 0.0
	for gift: String in family["gifts"]:
		var height := font.get_multiline_string_size(gift, HORIZONTAL_ALIGNMENT_LEFT, text_width - 14.0, 11).y
		gift_heights.append(height)
		gifts_height += height + 3.0
	var anchor := _compact_part_button_rect(list_index)
	var popup_height := 82.0 + effect_height + gifts_height
	var popup := Rect2(
		clampf(anchor.get_center().x - COMPACT_POPUP_WIDTH * 0.5, 4.0, viewport_size.x - COMPACT_POPUP_WIDTH - 4.0),
		maxf(4.0, anchor.position.y - popup_height - 6.0),
		COMPACT_POPUP_WIDTH,
		popup_height
	)
	HudArt.card(panel_layer, popup, Color("#151f23", 0.97), part_color, 1.5, 1.0, 12.0)
	panel_layer.draw_string(font, popup.position + Vector2(10.0, 20.0), definition["name"].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, text_width, 14, part_color)
	panel_layer.draw_string(font, popup.position + Vector2(10.0, 37.0), detail, HORIZONTAL_ALIGNMENT_LEFT, text_width, 11, Color("#e8f2e7"))
	panel_layer.draw_multiline_string(font, popup.position + Vector2(10.0, 54.0), effect_text, HORIZONTAL_ALIGNMENT_LEFT, text_width, 11, -1, Color("#afc3b9"))
	# What this root's family gives, with the gifts already earned shown brighter.
	var row := popup.position + Vector2(10.0, 62.0 + effect_height)
	var family_text := "%s family, %s joined" % [family["name"], RootFamilies.progress_text(joined)]
	panel_layer.draw_string(font, row, family_text, HORIZONTAL_ALIGNMENT_LEFT, text_width, 12, family["color"])
	row.y += 16.0
	for index in range(family["gifts"].size()):
		var earned := RootFamilies.tier(joined) > index
		var gift_color := Color("#e8f2e7") if earned else Color("#8a9c94")
		panel_layer.draw_string(font, row, str(RootFamilies.STEPS[index]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, family["color"] if earned else gift_color)
		panel_layer.draw_multiline_string(font, row + Vector2(14.0, 0.0), family["gifts"][index], HORIZONTAL_ALIGNMENT_LEFT, text_width - 14.0, 11, -1, gift_color)
		row.y += gift_heights[index] + 3.0


# One row per family with joined roots, in the sky above the map: a pip for each root up
# to the last gift, with larger pips where a gift is earned.
func _draw_family_tally(font: Font) -> void:
	var shown := RootFamilies.FAMILIES.keys().filter(
		func(family_id: String) -> bool: return int(family_counts.get(family_id, 0)) > 0
	)
	if shown.is_empty():
		return
	# Roots can be scrolled under the list, so it needs a backing to stay readable.
	HudArt.card(
		panel_layer, Rect2(8.0, 8.0, 162.0, 12.0 + 17.0 * shown.size()),
		Color(0.05, 0.09, 0.09, 0.86), Color("#4a3a2b"), 1.0, 1.0, 10.0
	)
	var row := Vector2(18.0, 26.0)
	for family_id: String in shown:
		var joined := int(family_counts[family_id])
		var family: Dictionary = RootFamilies.FAMILIES[family_id]
		var earned := RootFamilies.tier(joined) > 0
		var color := Color(family["color"], 1.0 if earned else 0.8)
		panel_layer.draw_string_outline(font, row, family["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color("#08110f"))
		panel_layer.draw_string(font, row, family["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
		for pip in range(1, RootFamilies.STEPS[-1] + 1):
			var size := 9.0 if pip in RootFamilies.STEPS else 6.0
			var center := row + Vector2(70.0 + pip * 13.0, -4.0)
			panel_layer.draw_circle(center, size * 0.5 + 1.5, Color("#08110f"))
			panel_layer.draw_circle(center, size * 0.5, color if pip <= joined else Color("#3a4a48"))
		row.y += 17.0


func _total_part_stock() -> int:
	var total := 0
	for part_id in PART_IDS:
		total += int(part_stock.get(part_id, 0))
	return total


func _compact_panel_top() -> float:
	return get_viewport_rect().size.y - COMPACT_PANEL_HEIGHT


# Roots the player can place. In limited runs a root is listed only while it has stock.
func _listed_part_ids() -> Array[String]:
	var ids: Array[String] = []
	for part_id in PART_IDS:
		var listed := int(part_stock.get(part_id, 0)) > 0 if limited_sections else _is_content_available(ROOT_PARTS[part_id])
		if listed:
			ids.append(part_id)
	return ids


func _selected_part_id() -> String:
	var ids := _listed_part_ids()
	if ids.is_empty():
		return ""
	return ids[clampi(selected_part_index, 0, ids.size() - 1)]


func _clamp_selected_part_index() -> void:
	selected_part_index = clampi(selected_part_index, 0, maxi(0, _listed_part_ids().size() - 1))


func _compact_palette_columns() -> int:
	var usable_width := get_viewport_rect().size.x - COMPACT_MARGIN * 2.0
	return maxi(1, floori((usable_width + COMPACT_TILE_GAP) / (COMPACT_TILE_MIN_WIDTH + COMPACT_TILE_GAP)))


func _compact_tile_width() -> float:
	var columns := _compact_palette_columns()
	var usable_width := get_viewport_rect().size.x - COMPACT_MARGIN * 2.0
	return (usable_width - COMPACT_TILE_GAP * (columns - 1)) / float(columns)


func _compact_palette_visible_rows() -> int:
	return maxi(1, floori((COMPACT_PALETTE_HEIGHT + COMPACT_TILE_GAP) / (COMPACT_TILE_HEIGHT + COMPACT_TILE_GAP)))


func _compact_palette_total_rows(item_count: int) -> int:
	return ceili(item_count / float(_compact_palette_columns()))


func _clamp_palette_scroll(item_count: int) -> void:
	var max_scroll := maxi(0, _compact_palette_total_rows(item_count) - _compact_palette_visible_rows())
	palette_scroll_row = clampi(palette_scroll_row, 0, max_scroll)


func _compact_part_button_rect(list_index: int) -> Rect2:
	var columns := _compact_palette_columns()
	var tile_width := _compact_tile_width()
	var column := list_index % columns
	var row := floori(list_index / float(columns)) - palette_scroll_row
	return Rect2(
		Vector2(
			COMPACT_MARGIN + column * (tile_width + COMPACT_TILE_GAP),
			_compact_panel_top() + COMPACT_PALETTE_TOP + row * (COMPACT_TILE_HEIGHT + COMPACT_TILE_GAP)
		),
		Vector2(tile_width, COMPACT_TILE_HEIGHT)
	)


func _compact_palette_item_visible(list_index: int) -> bool:
	var row := floori(list_index / float(_compact_palette_columns())) - palette_scroll_row
	return row >= 0 and row < _compact_palette_visible_rows()


# Index of the listed root under the pointer, or -1.
func _compact_palette_index_at(mouse_position: Vector2) -> int:
	if not compact_layout or mouse_position.y < _compact_panel_top():
		return -1
	var listed_count := _listed_part_ids().size()
	for index in range(listed_count):
		if _compact_palette_item_visible(index) and _compact_part_button_rect(index).has_point(mouse_position):
			return index
	return -1


func _soil_toggle_rect(index: int) -> Rect2:
	return Rect2(
		Vector2(
			PANEL_X + 24.0 + index * (SOIL_TOGGLE_WIDTH + SOIL_TOGGLE_GAP),
			SOIL_TOGGLE_Y
		),
		Vector2(SOIL_TOGGLE_WIDTH, 44.0)
	)


func _lobby_soil_toggle_rect(index: int) -> Rect2:
	return Rect2(
		Vector2(PANEL_X + 26.0 + index * (SOIL_TOGGLE_WIDTH + 4.0), 358.0),
		Vector2(SOIL_TOGGLE_WIDTH, 100.0)
	)


func _compact_soil_button_rect(index: int) -> Rect2:
	var viewport_width := get_viewport_rect().size.x
	var margin := 8.0
	var gap := 4.0
	var button_width := (viewport_width - margin * 2.0 - gap * (SOIL_MODIFIERS.size() - 1)) / float(SOIL_MODIFIERS.size())
	return Rect2(
		Vector2(margin + index * (button_width + gap), _compact_panel_top() + 150.0),
		Vector2(button_width, 22.0)
	)


func _draw_soil_toggle(index: int, rect: Rect2, font: Font, compact: bool = false) -> void:
	var modifier: Dictionary = SOIL_MODIFIERS[index]
	var modifier_id: String = modifier["id"]
	var enabled := _soil_modifier_is_enabled(modifier_id)
	var accent: Color = modifier["color"] if enabled else Color("#71817a")
	HudArt.card(panel_layer, rect, Color("#40544e") if enabled else Color("#2a3a3b"), accent, 1.0)
	var effect_text: String = modifier["effect_label"]
	if compact:
		panel_layer.draw_string(
			font,
			rect.position + Vector2(0.0, 15.0),
			"%s %s" % [modifier["name"].to_upper(), "ON" if enabled else "OFF"],
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			9,
			accent
		)
		return
	panel_layer.draw_string(
		font,
		rect.position + Vector2(7.0, 17.0),
		"%s %s" % [modifier["name"].to_upper(), "ON" if enabled else "OFF"],
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x - 10.0,
		10,
		accent
	)
	panel_layer.draw_string(
		font,
		rect.position + Vector2(7.0, 34.0),
		effect_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x - 10.0,
		8,
		Color("#afc3b9")
	)


func _part_button_rect(index: int) -> Rect2:
	return Rect2(
		Vector2(
			PANEL_X + 24.0 + (index % 2) * 160.0,
			PALETTE_Y + floorf(index / 2.0) * PALETTE_SPACING
		),
		Vector2(152.0, 36.0)
	)


func _draw_part_button(index: int, part_id: String, font: Font) -> void:
	var definition: Dictionary = ROOT_PARTS[part_id]
	var rect := _part_button_rect(index)
	var is_selected := index == selected_part_index
	HudArt.card(panel_layer, rect, Color("#40544e") if is_selected else Color("#2a3a3b"), definition["color"], 2.0 if is_selected else 1.0)
	panel_layer.draw_string(font, rect.position + Vector2(10.0, 16.0), definition["name"], HORIZONTAL_ALIGNMENT_LEFT, 136.0, 13, definition["color"])
	var joints: int = definition["ports"].size()
	var detail: String = ["no joints", "one joint", "two joints", "three joints"][joints]
	if limited_sections:
		detail += "  |  STOCK %d" % int(part_stock.get(part_id, 0))
	panel_layer.draw_string(font, rect.position + Vector2(10.0, 30.0), detail, HORIZONTAL_ALIGNMENT_LEFT, 136.0, 10, Color("#afc3b9"))

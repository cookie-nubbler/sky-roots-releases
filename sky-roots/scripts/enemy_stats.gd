class_name EnemyStats
extends Resource

enum AttackStyle { MELEE, SILK, ROT }

@export var display_name := "Enemy"
@export var attack_style: AttackStyle = AttackStyle.MELEE
@export_range(1, 999, 1) var max_health: int = 30
@export_range(1.0, 300.0, 1.0) var movement_speed: float = 40.0
@export_range(0, 100, 1) var attack_damage: int = 8
@export_range(0.1, 10.0, 0.1) var attack_interval: float = 2.0
@export_range(0.1, 2.0, 0.05) var windup_duration: float = 0.5
@export_range(24.0, 2000.0, 1.0) var attack_range: float = 32.0
@export_range(0.0, 100.0, 1.0) var dash_distance: float = 0.0
@export_range(1.0, 500.0, 1.0) var projectile_speed: float = 220.0
@export_range(0.0, 1.5, 0.05) var prediction_strength: float = 1.0
@export_range(0.1, 1.0, 0.05) var slow_multiplier: float = 0.55
@export_range(0.1, 5.0, 0.1) var slow_duration: float = 1.5
# The script that moves and draws this bug. Without one it uses attack_style.
@export var behavior: GDScript
# Reinforcements normally drop in from above; these wait in the ground instead.
@export var arrives_buried := false
@export var body_color := Color("#916343")

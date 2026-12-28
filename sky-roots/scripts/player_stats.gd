class_name PlayerStats
extends Resource

@export_group("Combat")
@export_range(1, 999, 1) var attack_damage: int = 20
@export_range(0.1, 3.0, 0.05) var attack_cooldown: float = 0.65

@export_group("Survival")
@export_range(1, 999, 1) var max_health: int = 100

@export_group("Movement")
@export_range(1.0, 800.0, 1.0) var movement_speed: float = 230.0
@export_range(100.0, 3000.0, 50.0) var movement_acceleration: float = 1400.0
@export_range(100.0, 3000.0, 50.0) var movement_friction: float = 1700.0

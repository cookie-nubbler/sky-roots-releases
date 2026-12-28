extends Control

@onready var root_prototype: Node = $RootView/RootViewport/RootSystemPrototype
@onready var top_down_player: TopDownPlayer = $TopDownView/TopDownViewport/TopDownPrototype


func _ready() -> void:
	root_prototype.connect(
		"stat_totals_changed",
		Callable(top_down_player, "apply_root_stat_totals")
	)
	top_down_player.apply_root_stat_totals(root_prototype.get_stat_totals())

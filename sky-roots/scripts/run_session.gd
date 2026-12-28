extends Node

var _prepared_soil_features: Array[Dictionary] = []
var _prepared_soil_options: Dictionary = {}
var _has_prepared_soil_setup := false
var _prepared_zone_centers: Dictionary = {}
var _has_prepared_zone_layout := false


func prepare_soil_setup(features: Array[Dictionary], options: Dictionary) -> void:
	_prepared_soil_features = features.duplicate(true)
	_prepared_soil_options = options.duplicate(true)
	_has_prepared_soil_setup = true


func has_prepared_soil_setup() -> bool:
	return _has_prepared_soil_setup


func take_prepared_soil_setup() -> Dictionary:
	if not _has_prepared_soil_setup:
		return {}
	_has_prepared_soil_setup = false
	return {
		"features": _prepared_soil_features.duplicate(true),
		"options": _prepared_soil_options.duplicate(true)
	}


# Zone centres are chosen in the lobby and kept for every floor of the run.
func prepare_zone_layout(centers: Dictionary) -> void:
	_prepared_zone_centers = centers.duplicate()
	_has_prepared_zone_layout = true


func has_prepared_zone_layout() -> bool:
	return _has_prepared_zone_layout


func take_prepared_zone_layout() -> Dictionary:
	if not _has_prepared_zone_layout:
		return {}
	_has_prepared_zone_layout = false
	return _prepared_zone_centers.duplicate()


func clear_prepared_soil_setup() -> void:
	_prepared_soil_features.clear()
	_prepared_soil_options.clear()
	_has_prepared_soil_setup = false
	_prepared_zone_centers.clear()
	_has_prepared_zone_layout = false

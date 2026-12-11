class_name SurviveTurnsCondition
extends VictoryCondition

@export var target_turns: int = 8:
	set(value):
		target_turns = max(1, value)
		objective_description = "Sobrevivir %d turnos" % target_turns

@export var allow_early_rout_victory: bool = true

func _init() -> void:
	objective_description = "Sobrevivir %d turnos" % target_turns

func is_victory_achieved(map: BattleMap) -> bool:
	if "current_turn" in map and map.current_turn >= target_turns:
		return true

	if allow_early_rout_victory:
		var enemies: Array[Unit] = map.get_units_of_faction(Unit.Faction.ENEMY)
		if enemies.is_empty():
			return true

	return false

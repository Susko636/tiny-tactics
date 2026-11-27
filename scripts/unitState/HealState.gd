class_name UnitStateHeal
extends UnitState

func enter() -> void:
	unit.heal_effect_sprite.show()
	unit.heal_effect_sprite.frame = 0
	unit.heal_effect_sprite.play("heal")

func exit() -> void:
	unit.heal_effect_sprite.hide()

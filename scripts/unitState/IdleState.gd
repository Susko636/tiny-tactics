class_name UnitStateIdle
extends UnitState

func enter() -> void:
	unit.sprite.play("idle")

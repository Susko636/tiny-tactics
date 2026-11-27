class_name UnitStateDead
extends UnitState

signal death_finished

func enter() -> void:
	_play_vanish_effect()

func _play_vanish_effect() -> void:
	var target_visual: CanvasItem = unit.sprite if unit.sprite else unit
	var tween: Tween = unit.create_tween().set_parallel(true)
	
	tween.tween_property(target_visual, "modulate", Color(1.0, 0.2, 0.2, 0.0), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(target_visual, "position:y", target_visual.position.y + 8.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(target_visual, "scale", Vector2(0.8, 1.2), 0.2)
	
	await tween.finished
	death_finished.emit()

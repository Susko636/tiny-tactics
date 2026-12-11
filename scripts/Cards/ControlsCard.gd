class_name ControlsCard
extends Control

signal closed

@onready var cancel_button: Button = $CenterContainer/NinePatchRect/MarginContainer/VBoxContainer/Control/CancelButton

func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	cancel_button.focus_mode = Control.FOCUS_ALL
	cancel_button.pressed.connect(close)
	cancel_button.focus_entered.connect(_on_cancel_focus_changed.bind(true))
	cancel_button.focus_exited.connect(_on_cancel_focus_changed.bind(false))
	cancel_button.mouse_entered.connect(cancel_button.grab_focus)

func open() -> void:
	show()
	cancel_button.grab_focus.call_deferred()

func close() -> void:
	cancel_button.release_focus()
	hide()
	closed.emit()

func _on_cancel_focus_changed(focused: bool) -> void:
	cancel_button.pivot_offset = cancel_button.size * 0.5
	cancel_button.modulate = Color(1.25, 1.18, 0.75, 1.0) if focused else Color.WHITE
	cancel_button.scale = Vector2(1.06, 1.06) if focused else Vector2.ONE

func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("cancelar") or (cancel_button.has_focus() and event.is_action_pressed("aceptar")):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		close()

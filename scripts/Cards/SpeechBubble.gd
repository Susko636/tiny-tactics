class_name SpeechBubble
extends PanelContainer

signal closed

@onready var text_label: Label = $TextLabel
@onready var cancel_button: Button = $Control/CancelButton

var is_waiting_input: bool = false

func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_PASS
	$Control.mouse_filter = Control.MOUSE_FILTER_PASS
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.pressed.connect(close)
	add_to_group("speech_bubble")

func display_text(text: String, screen_pos: Vector2) -> void:
	text_label.text = text
	UISoundManager.play_text_pop_up()
	show()
	
	await get_tree().process_frame
	
	var bubble_size: Vector2 = size
	var vp_size: Vector2 = get_viewport_rect().size
	var padding: float = 16.0
	
	# A la derecha de la celda (64 px de ancho + 12 px de separación)
	var target_x: float = screen_pos.x + 76.0
	if target_x + bubble_size.x > vp_size.x - padding:
		# Si no entra a la derecha (ej. pegado al borde), lo pasa a la izquierda
		target_x = screen_pos.x - bubble_size.x - 12.0
	
	var target_y: float = screen_pos.y + 32.0 - (bubble_size.y * 0.5)
	
	global_position = Vector2(
		clampf(target_x, padding, maxf(padding, vp_size.x - bubble_size.x - padding)),
		clampf(target_y, padding, maxf(padding, vp_size.y - bubble_size.y - padding))
	)
	
	var tween = create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, 0.1)
	
	await tween.finished
	is_waiting_input = true

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not is_waiting_input:
		return
	
	if event.is_action_pressed("aceptar") or event.is_action_pressed("cancelar"):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if not is_waiting_input:
		return
	is_waiting_input = false
	var tween = create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector2(0.5, 0.5), 0.1)
	tween.tween_property(self, "modulate:a", 0.0, 0.1)
	await tween.finished
	hide()
	closed.emit()

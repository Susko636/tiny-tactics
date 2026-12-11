class_name RoosterUI
extends Control

signal confirmed(selected_ids: Array[String])
signal cancelled

const GRID_COLUMNS: int = 5
const GRID_SLOTS: int = 10
const CONFIRM_INDEX: int = 10
const CANCEL_INDEX: int = 11

@onready var count_label: Label = $Dimmer/MarginContainer/NinePatchRect/MarginContainer/VBoxContainer/Header/CountLabel
@onready var cards_grid: GridContainer = %CardsGrid
@onready var confirm_button: Button = $Dimmer/MarginContainer/NinePatchRect/MarginContainer/VBoxContainer/ButtonsBar/ConfirmButton
@onready var cancel_button: Button = $Dimmer/MarginContainer/NinePatchRect/MarginContainer/VBoxContainer/ButtonsBar/CancelButton

var _total_roster: Array[Dictionary] = []
var _selected_ids: Array[String] = []
var _max_active: int = 7

# Índices 0..9 = tarjetas de la grilla (5x2)
# Índice 10 = ConfirmButton (azul), Índice 11 = CancelButton (rojo)
var _focus_index: int = 0

func _ready() -> void:
	hide()
	cancel_button.focus_mode = Control.FOCUS_NONE
	confirm_button.focus_mode = Control.FOCUS_NONE
	cancel_button.pressed.connect(_emit_cancel)
	confirm_button.pressed.connect(_emit_confirm)

	var slots := cards_grid.get_children()
	for i in range(slots.size()):
		var card := _get_card_at(i)
		if card:
			card.card_clicked.connect(_on_card_clicked.bind(i))

func open(total_roster: Array[Dictionary], active_ids: Array[String], max_active: int = 7) -> void:
	_total_roster = total_roster
	_max_active = max_active
	_selected_ids.clear()
	_focus_index = 0

	# Solo el líder (y los que ya estuvieran guardados previamente) arrancan marcados
	for data in _total_roster:
		var uid: String = data.get("id", "")
		if data.get("is_leader", false) or (uid in active_ids and _selected_ids.size() < _max_active):
			if not uid in _selected_ids:
				_selected_ids.append(uid)

	_refresh_grid()
	_update_focus_visuals()
	show()

func _input(event: InputEvent) -> void:
	if not visible:
		return

	get_viewport().set_input_as_handled()

	if _check_dir(event, &"move_left", &"ui_left", KEY_A):
		_move_focus(-1, 0)
	elif _check_dir(event, &"move_right", &"ui_right", KEY_D):
		_move_focus(1, 0)
	elif _check_dir(event, &"move_up", &"ui_up", KEY_W):
		_move_focus(0, -1)
	elif _check_dir(event, &"move_down", &"ui_down", KEY_S):
		_move_focus(0, 1)
	elif event.is_action_pressed(&"aceptar") or event.is_action_pressed(&"ui_accept"):
		_handle_accept()
	elif event.is_action_pressed(&"cancelar") or event.is_action_pressed(&"ui_cancel"):
		_handle_cancel()

func _check_dir(event: InputEvent, custom_action: StringName, ui_action: StringName, fallback_key: Key) -> bool:
	if InputMap.has_action(custom_action) and event.is_action_pressed(custom_action):
		return true
	if event.is_action_pressed(ui_action):
		return true
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == fallback_key:
		return true
	return false

func _move_focus(dx: int, dy: int) -> void:
	var prev_index: int = _focus_index

	if _focus_index < GRID_SLOTS:
		var col: int = _focus_index % GRID_COLUMNS
		var row: int = _focus_index / GRID_COLUMNS

		if dx != 0:
			col = posmod(col + dx, GRID_COLUMNS)
			_focus_index = row * GRID_COLUMNS + col
		elif dy > 0:
			if row == 0:
				_focus_index = GRID_COLUMNS + col
			else:
				# Baja de la fila inferior de tarjetas a los botones (izq -> azul, der -> rojo)
				_focus_index = CONFIRM_INDEX if col < 3 else CANCEL_INDEX
		elif dy < 0 and row == 1:
			_focus_index = col
	else:
		# Está parado sobre los botones inferiores (10 = Confirmar, 11 = Cancelar)
		if dx != 0:
			_focus_index = CANCEL_INDEX if _focus_index == CONFIRM_INDEX else CONFIRM_INDEX
		elif dy < 0:
			_focus_index = 6 if _focus_index == CONFIRM_INDEX else 8

	if _focus_index != prev_index:
		UISoundManager.play_info_card()
		_update_focus_visuals()

func _handle_accept() -> void:
	if _focus_index == CONFIRM_INDEX:
		_emit_confirm()
		return
	if _focus_index == CANCEL_INDEX:
		_emit_cancel()
		return

	if _focus_index >= _total_roster.size():
		return

	var data: Dictionary = _total_roster[_focus_index]
	var uid: String = data.get("id", "")
	if uid == "" or uid in _selected_ids:
		return
	if _selected_ids.size() >= _max_active:
		return

	_selected_ids.append(uid)
	UISoundManager.play_info_card()
	_refresh_grid()
	_update_focus_visuals()

func _handle_cancel() -> void:
	if _focus_index >= GRID_SLOTS:
		_emit_cancel()
		return

	if _focus_index < _total_roster.size():
		var data: Dictionary = _total_roster[_focus_index]
		var uid: String = data.get("id", "")
		# El líder no se puede deseleccionar
		if not data.get("is_leader", false) and uid in _selected_ids:
			_selected_ids.erase(uid)
			UISoundManager.play_info_card()
			_refresh_grid()
			_update_focus_visuals()
			return

	# Si apretás cancelar sobre una carta que ya estaba deseleccionada, lleva el focus al botón rojo
	_focus_index = CANCEL_INDEX
	UISoundManager.play_info_card()
	_update_focus_visuals()

func _on_card_clicked(unit_id: String, slot_index: int) -> void:
	_focus_index = slot_index
	for data in _total_roster:
		if data.get("id", "") == unit_id:
			if data.get("is_leader", false):
				_update_focus_visuals()
				return
			break

	if unit_id in _selected_ids:
		_selected_ids.erase(unit_id)
	elif _selected_ids.size() < _max_active:
		_selected_ids.append(unit_id)

	_refresh_grid()
	_update_focus_visuals()

func _refresh_grid() -> void:
	var slots := cards_grid.get_children()
	for i in range(slots.size()):
		var card := _get_card_at(i)
		if not card:
			continue
		if i < _total_roster.size():
			var data: Dictionary = _total_roster[i]
			card.display_roster_profile(data, data.get("id", "") in _selected_ids)
		else:
			card.display_empty_slot()

	count_label.text = "Activos: %d / %d" % [_selected_ids.size(), _max_active]
	confirm_button.disabled = _selected_ids.is_empty()

func _update_focus_visuals() -> void:
	for i in range(cards_grid.get_child_count()):
		var card := _get_card_at(i)
		if card:
			card.set_focused(i == _focus_index)

	# Resaltado visual cuando el focus está sobre los botones inferiores
	confirm_button.modulate = Color(1.2, 1.15, 0.7, 1.0) if _focus_index == CONFIRM_INDEX else Color.WHITE
	cancel_button.modulate = Color(1.2, 1.15, 0.7, 1.0) if _focus_index == CANCEL_INDEX else Color.WHITE

func _get_card_at(index: int) -> UnitInfoCard:
	if index < 0 or index >= cards_grid.get_child_count():
		return null
	var slot := cards_grid.get_child(index)
	return slot.get_child(0) as UnitInfoCard if slot.get_child_count() > 0 else null

func _emit_confirm() -> void:
	if confirm_button.disabled:
		return
	hide()
	confirmed.emit(_selected_ids.duplicate())

func _emit_cancel() -> void:
	hide()
	cancelled.emit()

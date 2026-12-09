class_name GridCursor
extends Node2D

signal cell_changed(new_cell: Vector2i)
signal accept_pressed(cell: Vector2i)
signal cancel_pressed(cell: Vector2i)

@export_group("Repetición de Movimiento")
@export var initial_delay: float = 0.22 
@export var repeat_delay: float = 0.08 

var cell: Vector2i = Vector2i.ZERO
var bounds: Vector2i = Vector2i(15, 10)
var is_active: bool = true

var _current_dir: Vector2i = Vector2i.ZERO
var _hold_timer: float = 0.0

func _ready() -> void:
	cell = Grid.world_to_grid(position)
	update_visual_position()

func _process(delta: float) -> void:
	if !is_active:
		_reset_repeat()
		return

	if Input.is_key_pressed(KEY_SHIFT):
		_reset_repeat()
		return

	var input_dir: Vector2i = _get_input_direction()
	if input_dir == Vector2i.ZERO:
		_reset_repeat()
		return

	if input_dir != _current_dir:
		_current_dir = input_dir
		_hold_timer = initial_delay
		_try_move(_current_dir)
		return

	_hold_timer -= delta
	if _hold_timer <= 0.0:
		_hold_timer = repeat_delay
		_try_move(_current_dir)

func _unhandled_input(event: InputEvent) -> void:
	if !is_active:
		return

	if event.is_action_pressed("aceptar"):
		accept_pressed.emit(cell)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancelar"):
		cancel_pressed.emit(cell)
		get_viewport().set_input_as_handled()

func _get_input_direction() -> Vector2i:
	if Input.is_action_pressed("mover_der"):
		return Vector2i.RIGHT
	if Input.is_action_pressed("mover_izq"):
		return Vector2i.LEFT
	if Input.is_action_pressed("mover_abajo"):
		return Vector2i.DOWN
	if Input.is_action_pressed("mover_arriba"):
		return Vector2i.UP
	return Vector2i.ZERO

func _reset_repeat() -> void:
	_current_dir = Vector2i.ZERO
	_hold_timer = 0.0

func _try_move(direction: Vector2i) -> void:
	move_to_cell(cell + direction)

func update_visual_position() -> void:
	position = Grid.grid_to_world(cell)
	
func move_to_cell(target_cell: Vector2i) -> void:
	if Grid.is_within_bounds(target_cell, bounds):
		cell = target_cell
		update_visual_position()
		cell_changed.emit(cell)

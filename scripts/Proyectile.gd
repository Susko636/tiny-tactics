class_name Projectile
extends Node2D

signal reached_target

@export_group("Comportamiento de Vuelo")
@export var speed: float = 600.0
@export var arc_height: float = 32.0          # Altura del arco parabólico (0 para tiro recto)
@export var points_to_target: bool = true     # true para flechas (look_at), false si gira suelta
@export var spin_speed: float = 0.0           # Grados/segundo si gira sobre su eje (ej. 720.0 para dinamita)

@export_group("Tipo de Impacto")
@export var triggers_explosion: bool = false  # Activa play_explosion_animation() en la víctima

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var _start_pos: Vector2 = Vector2.ZERO
var _target_pos: Vector2 = Vector2.ZERO
var _duration: float = 0.0
var _elapsed: float = 0.0
var _is_flying: bool = false

func launch(from_pos: Vector2, to_pos: Vector2) -> void:
	global_position = from_pos
	_start_pos = from_pos
	_target_pos = to_pos
	
	var distance: float = from_pos.distance_to(to_pos)
	_duration = maxf(distance / speed, 0.05)
	_elapsed = 0.0
	_is_flying = true

	if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"flight"):
		sprite.play(&"flight")

func _process(delta: float) -> void:
	if !_is_flying:
		return

	_elapsed += delta
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)

	# Interpolación lineal horizontal/base
	var current_base: Vector2 = _start_pos.lerp(_target_pos, t)
	
	# Arco parabólico: 4 * h * t * (1 - t) vale 0 en los extremos y 1 en la mitad
	var height_offset: float = 4.0 * arc_height * t * (1.0 - t)
	var new_pos: Vector2 = current_base + Vector2(0, -height_offset)

	# Orientación visual
	if points_to_target:
		rotation = (new_pos - global_position).angle()
	elif spin_speed != 0.0:
		rotation_degrees += spin_speed * delta

	global_position = new_pos

	if t >= 1.0:
		_is_flying = false
		reached_target.emit()
		queue_free()

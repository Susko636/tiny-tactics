class_name UnitStateAttack
extends UnitState

@export var projectile_scene: PackedScene # Arrow.tscn en arquero, Dynamite.tscn en dinamitero
@export var launch_frame: int = 5 

var action_executed: bool = false

func enter() -> void:
	action_executed = false
	unit.sprite.frame_changed.connect(_on_frame_changed)
	unit.sprite.play(&"attack")

func exit() -> void:
	if unit.sprite.frame_changed.is_connected(_on_frame_changed):
		unit.sprite.frame_changed.disconnect(_on_frame_changed)

func _on_frame_changed() -> void:
	if unit.sprite.frame != launch_frame or action_executed:
		return

	if unit.is_healer:
		return

	action_executed = true

	if projectile_scene and unit.max_range > 1:
		_shoot_projectile()
		return

	if unit.is_explosive:
		_explode_self()

func _shoot_projectile() -> void:
	unit._play_sfx(unit.throw_sfx)

	var proj: Projectile = projectile_scene.instantiate() as Projectile
	unit.get_parent().add_child(proj)
	unit.active_projectile = proj

	var facing: float = -1.0 if unit.sprite.flip_h else 1.0
	var spawn_pos: Vector2 = unit.global_position + Vector2(16.0 * facing, -8.0)
	var target_pos: Vector2 = unit.last_target_world_pos

	if target_pos == Vector2.ZERO:
		target_pos = unit.global_position + Vector2(64.0 * float(unit.max_range) * facing, 0.0)

	proj.launch(spawn_pos, target_pos)

func _explode_self() -> void:
	unit._play_sfx(unit.attack_sfx)
	unit.play_explosion_animation()

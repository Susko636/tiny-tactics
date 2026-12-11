class_name Unit
extends Node2D

signal movement_finished
signal attack_finished
signal damage_taken(remaining_hp: int)
signal defeated

enum Faction { PLAYER, ENEMY, ALLY }

const CELL_CENTER_OFFSET: Vector2 = Vector2(32, 32)

@export_group("Identidad")
@export var character_name: String = "Recluta"
@export var faction: Faction = Faction.PLAYER
@export var is_leader: bool = false
@export var is_healer: bool = false
@export var is_explosive: bool = false
@export var required_missions_cleared: int = 0

@export_group("Estadísticas")
@export var max_hp: int = 10
@export var strength: int = 5
@export var defense: int = 2
@export var move_range: int = 3
@export var min_range: int = 1
@export var max_range: int = 1

@export_group("SFX")
@export var hit_sfx: AudioStream
@export var attack_sfx: AudioStream
@export var throw_sfx: AudioStream

@onready var player_sfx: AudioStreamPlayer = get_node_or_null("PlayerSfx")
@onready var enemy_sfx: AudioStreamPlayer = get_node_or_null("EnemySfx")
@onready var sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var heal_effect_sprite: AnimatedSprite2D = get_node_or_null("HealEffect")
@onready var explosion_effect_sprite: AnimatedSprite2D = get_node_or_null("ExplosionEffect")
@onready var state_machine: UnitStateMachine = $StateMachine

var active_projectile: Projectile = null
var current_hp: int = 10
var grid_coord: Vector2i = Vector2i.ZERO
var last_target_world_pos: Vector2 = Vector2.ZERO
var custom_id: String = ""

var has_acted: bool = false:
	set(value):
		has_acted = value
		modulate = Color(0.5, 0.5, 0.5) if has_acted else Color.WHITE

func _ready() -> void:
	
	current_hp = max_hp
	grid_coord = Grid.world_to_grid(global_position)
	snap_to_grid()
	state_machine.init_machine(self)

func snap_to_grid() -> void:
	global_position = Grid.grid_to_world(grid_coord) + CELL_CENTER_OFFSET

func follow_path(path: Array[Vector2i]) -> void:
	
	if path.is_empty():
		movement_finished.emit()
		return

	state_machine.transition_to(&"walkstate")
	var tween: Tween = create_tween()

	for cell_step in path:
		if sprite and cell_step.x != grid_coord.x:
			sprite.flip_h = cell_step.x < grid_coord.x

		grid_coord = cell_step
		var step_pos: Vector2 = Grid.grid_to_world(cell_step) + CELL_CENTER_OFFSET
		tween.tween_property(self, "global_position", step_pos, 0.18).set_trans(Tween.TRANS_LINEAR)

	await tween.finished
	state_machine.transition_to(&"idlestate")
	movement_finished.emit()

func play_attack_animation(target_world_pos: Vector2) -> void:
	last_target_world_pos = target_world_pos
	active_projectile = null
	sprite.flip_h = target_world_pos.x < global_position.x

	state_machine.transition_to(&"attackstate")
	await sprite.animation_finished

	if is_instance_valid(active_projectile):
		await active_projectile.reached_target
		active_projectile = null

	if !is_explosive:
		_play_sfx(attack_sfx)

	state_machine.transition_to(&"idlestate")
	attack_finished.emit()

func play_explosion_animation() -> void:
	
	explosion_effect_sprite.show()
	explosion_effect_sprite.play(&"explosion")
	await explosion_effect_sprite.animation_finished
	explosion_effect_sprite.hide()

func play_heal_animation() -> void:
	
	state_machine.transition_to(&"healstate")
	await heal_effect_sprite.animation_finished
	
	state_machine.transition_to(&"idlestate")
	attack_finished.emit()
	
func play_death_effect() -> void:
	state_machine.transition_to(&"deadstate")
	await state_machine.states[&"deadstate"].death_finished

func receive_heal(amount: int) -> void:
	current_hp = mini(max_hp, current_hp + amount)
	damage_taken.emit(current_hp)
	await play_heal_animation()

func take_damage(amount: int) -> bool:
	
	current_hp = maxi(0, current_hp - amount)
	damage_taken.emit(current_hp)

	await play_hit_effect()
	_play_sfx(hit_sfx)
	
	var is_dead: bool = current_hp <= 0
	if is_dead:
		defeated.emit()
	return is_dead

func play_hit_effect() -> void:
	
	var target_visual: CanvasItem = sprite if sprite else self
	var original_pos: Vector2 = target_visual.position
	
	target_visual.modulate = Color(2.5, 0.4, 0.4)
	
	var shake_tween: Tween = create_tween()
	shake_tween.tween_property(target_visual, "position", original_pos + Vector2(-4, 0), 0.04)
	shake_tween.tween_property(target_visual, "position", original_pos + Vector2(4, 0), 0.04)
	shake_tween.tween_property(target_visual, "position", original_pos, 0.04)
	
	var color_tween: Tween = create_tween()
	color_tween.tween_property(target_visual, "modulate", Color.WHITE, 0.12)
	
	await shake_tween.finished

func is_distance_in_range(distance: int) -> bool:
	return distance >= min_range and distance <= max_range

func is_valid_action_target(target: Unit) -> bool:
	
	if target == self:
		return false
		
	if is_healer:
		return (target.faction == faction) or (faction == Faction.PLAYER and target.faction == Faction.ALLY)
		
	if faction == Faction.ENEMY:
		return target.faction != Faction.ENEMY
		
	return target.faction == Faction.ENEMY

static func calculate_damage(attacker: Unit, defender: Unit) -> int:
	return maxi(1, attacker.strength - defender.defense)

func _play_sfx(stream: AudioStream) -> void:
	
	if not stream:
		return
	var sfx: AudioStreamPlayer = player_sfx if faction == Faction.PLAYER else enemy_sfx
	sfx.stream = stream
	sfx.play()

func get_profile_data() -> Dictionary:
	return {
		"id": custom_id if custom_id != "" else character_name,
		"character_name": character_name,
		"scene_path": scene_file_path,
		"max_hp": max_hp,
		"strength": strength,
		"defense": defense,
		"move_range": move_range,
		"min_range": min_range,
		"max_range": max_range,
		"is_leader": is_leader,
		"is_healer": is_healer
	}

func apply_profile_data(data: Dictionary) -> void:
	character_name = data.character_name
	max_hp = data.max_hp
	current_hp = data.max_hp
	strength = data.strength
	defense = data.defense
	move_range = data.move_range
	min_range = data.min_range
	max_range = data.max_range
	is_leader = data.is_leader
	is_healer = data.is_healer

func self_destruct() -> void:
	current_hp = 0
	damage_taken.emit(current_hp)
	defeated.emit()

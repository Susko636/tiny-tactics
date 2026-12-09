class_name CombatResolver
extends RefCounted

class CombatResult:
	
	var defender_died: bool = false
	var attacker_died: bool = false

static func execute_combat(attacker: Unit, defender: Unit) -> CombatResult:

	var result: CombatResult = CombatResult.new()
	
	if attacker.is_healer:
		await _apply_heal(attacker, defender)
		return result
	
	result.defender_died = await _apply_strike(attacker, defender)
	if attacker.is_explosive and attacker.max_range == 1:
		attacker.self_destruct()
		result.attacker_died = true

	if result.defender_died or result.attacker_died:
		return result
	
	if is_instance_valid(attacker) and is_instance_valid(defender):
		var diff: Vector2i = attacker.grid_coord - defender.grid_coord
		var distance: int = abs(diff.x) + abs(diff.y)
		
		if distance == defender.max_range and !defender.is_healer:
			result.attacker_died = await _apply_strike(defender, attacker)
			if defender.is_explosive and defender.max_range == 1:
				defender.self_destruct()
				result.defender_died = true
	
	return result

static func _apply_strike(striker: Unit, target: Unit) -> bool:
	
	if !is_instance_valid(striker) or !is_instance_valid(target):
		return false
		
	await striker.play_attack_animation(target.global_position)

	if striker.is_explosive and striker.max_range > 1:
		striker._play_sfx(striker.attack_sfx)
		target.play_explosion_animation()
	
	var damage: int = Unit.calculate_damage(striker, target)
	var is_dead: bool = await target.take_damage(damage)
	
	await striker.get_tree().create_timer(0.25).timeout
	return is_dead
	
static func _apply_heal(healer: Unit, target: Unit) -> void:
	
	if not is_instance_valid(healer) or !is_instance_valid(target):
		return
		
	await healer.play_attack_animation(target.global_position)
	await target.receive_heal(healer.strength)
	await healer.get_tree().create_timer(0.25).timeout

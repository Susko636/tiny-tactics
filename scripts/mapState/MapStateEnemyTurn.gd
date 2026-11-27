class_name MapStateEnemyTurn
extends BattleMapState

func enter() -> void:
	
	map.cursor.is_active = false
	map.overlay_layer.clear()
	map.turn_manager.switch_to_enemy_phase()
	
	await map.get_tree().create_timer(1.0).timeout
	map.reset_faction_actions(Unit.Faction.ENEMY)
	await map.get_tree().create_timer(0.6).timeout

	var enemies: Array[Unit] = map.get_units_of_faction(Unit.Faction.ENEMY)
	for enemy in enemies:
		if is_instance_valid(enemy) and !enemy.has_acted:
			await _process_enemy_turn(enemy)

	_end_enemy_turn()

func _process_enemy_turn(enemy: Unit) -> void:
	
	if !is_instance_valid(enemy):
		return

	map.cursor.move_to_cell(enemy.grid_coord)
	await map.get_tree().create_timer(0.3).timeout

	var player_units: Array[Unit] = map.get_units_of_faction(Unit.Faction.PLAYER)
	if player_units.is_empty():
		enemy.has_acted = true
		return

	var reachable: Dictionary = map.get_reachable_cells(enemy.grid_coord, enemy.move_range, Unit.Faction.ENEMY)
	var attack: Dictionary = _find_attack_opportunity(enemy, reachable, player_units)

	if attack.target:
		await _perform_enemy_attack(enemy, attack.target, attack.destination)
	else:
		await _perform_enemy_approach(enemy, reachable, player_units)

	if is_instance_valid(enemy):
		enemy.has_acted = true
	await map.get_tree().create_timer(0.2).timeout

func _find_attack_opportunity(enemy: Unit, reachable: Dictionary, player_units: Array[Unit]) -> Dictionary:

	for player in player_units:
		var attack_spots: Array[Vector2i] = _get_valid_attack_spots_for_target(player.grid_coord, reachable, enemy)
		if attack_spots.size() > 0:
			return {
				"target": player,
				"destination": attack_spots[0]
			}
	return {"target": null, "destination": Vector2i(-1, -1)}

func _perform_enemy_attack(enemy: Unit, target: Unit, destination: Vector2i) -> void:
	
	map.selected_unit = enemy
	map.unit_original_cell = enemy.grid_coord
	map.unit_destination_cell = destination

	await _move_enemy_to_cell(enemy, destination)

	var result: CombatResolver.CombatResult = await CombatResolver.execute_combat(enemy, target)
	if result.defender_died:
		await map._destroy_unit(target)
	elif result.attacker_died:
		await map._destroy_unit(enemy)

	map.selected_unit = null
	await map.get_tree().create_timer(0.3).timeout

func _perform_enemy_approach(enemy: Unit, reachable: Dictionary, player_units: Array[Unit]) -> void:

	var best_path: Array[Vector2i] = []
	var min_path_len: int = 999999

	for player in player_units:
		var candidate_goals: Array[Vector2i] = [
			player.grid_coord + Vector2i.UP,
			player.grid_coord + Vector2i.DOWN,
			player.grid_coord + Vector2i.LEFT,
			player.grid_coord + Vector2i.RIGHT
		]

		for goal in candidate_goals:
			if !Grid.is_within_bounds(goal, map.map_size):
				continue
			if map.is_cell_blocked_by_physics(goal):
				continue
			if map.units_by_cell.has(goal) and map.units_by_cell[goal] != enemy:
				if map.units_by_cell[goal].faction != enemy.faction:
					continue

			var path: Array[Vector2i] = map.get_path_to_target(enemy.grid_coord, goal, 999, Unit.Faction.ENEMY)
			if path.size() > 0 and path.size() < min_path_len:
				min_path_len = path.size()
				best_path = path

	if best_path.is_empty():
		return

	var target_cell: Vector2i = enemy.grid_coord
	for step in best_path:
		if reachable.has(step):
			var is_cell_free: bool = !map.units_by_cell.has(step) or map.units_by_cell[step] == enemy
			if is_cell_free:
				target_cell = step

	await _move_enemy_to_cell(enemy, target_cell)

func _move_enemy_to_cell(enemy: Unit, destination: Vector2i) -> void:
	
	if destination == enemy.grid_coord:
		return

	var old_cell: Vector2i = enemy.grid_coord
	var path: Array[Vector2i] = map.get_path_to_target(old_cell, destination, enemy.move_range, Unit.Faction.ENEMY)

	if path.size() > 0:
		map.units_by_cell.erase(old_cell)
		map.units_by_cell[destination] = enemy
		await enemy.follow_path(path)
		
func _get_valid_attack_spots_for_target(target_cell: Vector2i, reachable: Dictionary, moving_unit: Unit) -> Array[Vector2i]:

	var spots: Array[Vector2i] = []
	var candidate_spots: Array[Vector2i] = map.get_cells_at_range(target_cell, moving_unit.max_range)
	
	for spot in candidate_spots:
		if reachable.has(spot):
			var is_cell_available: bool = !map.units_by_cell.has(spot) or map.units_by_cell[spot] == moving_unit
			if is_cell_available:
				spots.append(spot)
				
	return spots

func _end_enemy_turn() -> void:
	
	map.turn_manager.switch_to_player_phase()
	await map.get_tree().create_timer(1.0).timeout

	map.check_mission_status()
	map.reset_faction_actions(Unit.Faction.PLAYER)
	
	var leader: Unit = map.get_leader()
	if is_instance_valid(leader):
		map.cursor.move_to_cell(leader.grid_coord)
	
	map.cursor.is_active = true
	map.change_map_state(&"idle")

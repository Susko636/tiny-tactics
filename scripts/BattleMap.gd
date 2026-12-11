class_name BattleMap
extends Node2D

signal unit_action_needed(can_attack: bool, menu_pos: Vector2)
signal combat_forecast_requested(attacker: Unit, defender: Unit)
signal combat_forecast_cleared
signal match_won
signal match_lost
signal phase_changed(phase: StringName)
signal cursor_hovered_unit(unit: Unit)
signal unit_recruited(unit_data: Dictionary)
signal turn_changed(turn: int)

const CELL_SIZE: Vector2 = Vector2(64, 64)

@export var map_size: Vector2i = Vector2i(100, 100)

@onready var turn_manager: TurnManager = $TurnManager
@onready var terrain_layer: TileMapLayer = $GroundBase
@onready var overlay_layer: TileMapLayer = $OverlayLayer
@onready var cursor: GridCursor = $GridCursor
@onready var camera: Camera2D = get_node_or_null("Camera2D")

@export_group("Objetivo de Misión")
@export var victory_condition: VictoryCondition
@export_multiline var level_intro_text: String = ""

var current_state: BattleMapState
var states: Dictionary = {}

var units_by_cell: Dictionary = {}
var selected_unit: Unit = null
var reachable_cells: Dictionary = {}
var attackable_cells: Array[Vector2i] = []
var current_turn: int = 0

var unit_original_cell: Vector2i = Vector2i.ZERO
var unit_destination_cell: Vector2i = Vector2i.ZERO

var triggers_by_cell: Dictionary = {}

func _ready() -> void:
	
	cursor.bounds = map_size
	cursor.cell_changed.connect(_on_cursor_cell_changed)
	cursor.accept_pressed.connect(_on_cursor_accept)
	cursor.cancel_pressed.connect(_on_cursor_cancel)
	_setup_camera_limits()
	_update_camera_to_cell(cursor.cell, true)
	register_units()
	
	turn_manager.phase_changed.connect(_on_turn_phase_changed)
	turn_manager.start_game()
	_init_map_states()
	_register_interactables()

func _input(event: InputEvent) -> void:
#mover a mapIdleState
	if !is_instance_valid(turn_manager) or !turn_manager.is_player_phase():
		return
	if current_state != states.get(&"idle"):
		return
	if !cursor or !cursor.is_active:
		return

	if !Input.is_key_pressed(KEY_SHIFT):
		return

	var step: int = 0
	if event.is_action_pressed(&"ui_right") or (event is InputEventKey and event.is_pressed() and not event.is_echo() and (event.keycode == KEY_RIGHT or event.keycode == KEY_D)):
		step = 1
	elif event.is_action_pressed(&"ui_left") or (event is InputEventKey and event.is_pressed() and not event.is_echo() and (event.keycode == KEY_LEFT or event.keycode == KEY_A)):
		step = -1

	if step != 0:
		get_viewport().set_input_as_handled()
		_cycle_available_unit(step)

func _setup_camera_limits() -> void:

	if !camera:
		return
	
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = map_size.x * 64
	camera.limit_bottom = map_size.y * 64

func is_cell_blocked_by_physics(cell: Vector2i) -> bool:

	var world_center: Vector2 = Grid.grid_to_world(cell) + Vector2(32, 32)
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsPointQueryParameters2D.new()
	query.position = world_center
	query.collision_mask = 1
	query.collide_with_areas = false
	query.collide_with_bodies = true

	return space_state.intersect_point(query, 1).size() > 0

func _is_edge_blocked(from_cell: Vector2i, to_cell: Vector2i) -> bool:

	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if !space_state:
		return false

	var from_pos: Vector2 = Grid.grid_to_world(from_cell) + Vector2(32, 32)
	var to_pos: Vector2 = Grid.grid_to_world(to_cell) + Vector2(32, 32)

	var query := PhysicsRayQueryParameters2D.create(from_pos, to_pos)
	query.collision_mask = 1
	query.collide_with_areas = false
	query.collide_with_bodies = true

	return !space_state.intersect_ray(query).is_empty()

func register_units() -> void:

	units_by_cell.clear()
	
	var containers = ["PlayerSpawn", "NPCs", "Enemys"]
	
	for container_name in containers:
		var container = get_node_or_null(container_name)
		if !container:
			continue
		for node in container.get_children():
			if node is Unit:
				node.grid_coord = Grid.world_to_grid(node.global_position)
				units_by_cell[node.grid_coord] = node
			for sub_child in node.get_children():
				if sub_child is Unit:
					sub_child.grid_coord = Grid.world_to_grid(sub_child.global_position)
					units_by_cell[sub_child.grid_coord] = sub_child

func _on_cursor_cell_changed(new_cell: Vector2i) -> void:
	
	_update_camera_to_cell(new_cell)
	var hovered_unit: Unit = get_unit_at_cell(new_cell)
	cursor_hovered_unit.emit(hovered_unit)

	if is_instance_valid(hovered_unit) and hovered_unit.faction == Unit.Faction.ENEMY:
		show_enemy_threat_range(hovered_unit)
	else:
		clear_enemy_threat_range()

	if current_state:
		current_state.on_cursor_cell_changed(new_cell)

func _update_camera_to_cell(target_cell: Vector2i, instant: bool = false) -> void:

	if !camera:
		return
	var target_pos: Vector2 = Grid.grid_to_world(target_cell) + Vector2(32, 32)
	if instant:
		camera.position = target_pos
		return
	var tween: Tween = create_tween()
	tween.tween_property(camera, "position", target_pos, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
func _on_cursor_accept(selected_cell: Vector2i) -> void:
	if current_state:
		current_state.on_cursor_accept(selected_cell)

func _on_cursor_cancel(selected_cell: Vector2i) -> void:
	if current_state:
		current_state.on_cursor_cancel(selected_cell)

func get_cells_at_range(origin: Vector2i, attack_range: int) -> Array[Vector2i]:

	var cells: Array[Vector2i] = []
	for dx in range(-attack_range, attack_range + 1):
		var dy_abs: int = attack_range - abs(dx)
		if dy_abs == 0:
			var c := origin + Vector2i(dx, 0)
			if Grid.is_within_bounds(c, map_size):
				cells.append(c)
		else:
			var c1 := origin + Vector2i(dx, dy_abs)
			var c2 := origin + Vector2i(dx, -dy_abs)
			if Grid.is_within_bounds(c1, map_size):
				cells.append(c1)
			if Grid.is_within_bounds(c2, map_size):
				cells.append(c2)
	return cells

func has_adjacent_enemy(cell: Vector2i, unit: Unit = selected_unit) -> bool:
	return get_adjacent_enemies(cell, unit).size() > 0

func get_adjacent_enemies(cell: Vector2i, unit: Unit = selected_unit) -> Array[Vector2i]:

	var valid_targets: Array[Vector2i] = []
	if not is_instance_valid(unit):
		return valid_targets
		
	var candidate_cells: Array[Vector2i] = get_cells_at_range(cell, unit.max_range)
	
	for target_cell in candidate_cells:
		if units_by_cell.has(target_cell):
			var occupier: Unit = units_by_cell[target_cell]
			if unit.is_valid_action_target(occupier):
				valid_targets.append(target_cell)
	return valid_targets

func execute_action(action: String) -> void:

	match action:
		"Esperar":
			_finish_unit_turn()
		"Atacar":
			change_map_state(&"attack")
		"Interactuar":
			if selected_unit:
				var trigger = get_adjacent_interaction(selected_unit.grid_coord)
				if trigger:
					await trigger.trigger_interaction(selected_unit)
				change_map_state(&"menu")

func cancel_move() -> void:

	if unit_destination_cell != unit_original_cell:
		units_by_cell.erase(unit_destination_cell)
		units_by_cell[unit_original_cell] = selected_unit

	selected_unit.grid_coord = unit_original_cell
	selected_unit.snap_to_grid()
	cursor.move_to_cell(unit_original_cell)
	change_map_state(&"move")

func _finish_unit_turn() -> void:

	if is_instance_valid(selected_unit):
		units_by_cell.erase(unit_original_cell)
		units_by_cell[unit_destination_cell] = selected_unit
		selected_unit.has_acted = true

	selected_unit = null
	reachable_cells.clear()
	attackable_cells.clear()
	overlay_layer.clear()

	if turn_manager.is_player_phase():
		cursor.move_to_cell(unit_destination_cell)
		cursor.is_active = true
		change_map_state(&"idle")
		check_mission_status()

		if !has_remaining_actions(Unit.Faction.PLAYER):
			change_map_state(&"enemy_turn")
	else:
		change_map_state(&"idle")

func _try_attack_target(target_cell: Vector2i) -> void:

	if !(target_cell in attackable_cells) or !units_by_cell.has(target_cell):
		return

	combat_forecast_cleared.emit()
	cursor.is_active = false
	overlay_layer.clear()

	var target_unit: Unit = units_by_cell[target_cell]
	var result: CombatResolver.CombatResult = await CombatResolver.execute_combat(selected_unit, target_unit)

	if result.defender_died:
		await _destroy_unit(target_unit)
		_finish_unit_turn()
		return

	if result.attacker_died:
		await _destroy_unit(selected_unit)
		selected_unit = null
		reachable_cells.clear()
		attackable_cells.clear()
		
		if turn_manager.is_player_phase():
			cursor.is_active = true
			change_map_state(&"idle")
			if !has_remaining_actions(Unit.Faction.PLAYER):
				change_map_state(&"enemy_turn")
		return

	_finish_unit_turn()

func get_reachable_cells(start: Vector2i, max_range: int, faction: Unit.Faction = Unit.Faction.PLAYER) -> Dictionary:

	var visited: Dictionary = {}
	var queue: Array = []
	queue.append([start, max_range])
	visited[start] = max_range

	var directions: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

	while queue.size() > 0:
		var current = queue.pop_front()
		var current_cell: Vector2i = current[0]
		var moves_left: int = current[1]

		if moves_left <= 0:
			continue

		for dir in directions:
			var neighbor: Vector2i = current_cell + dir

			if !Grid.is_within_bounds(neighbor, map_size):
				continue
			if is_cell_blocked_by_physics(neighbor):
				continue
			if _is_edge_blocked(current_cell, neighbor):
				continue

			if units_by_cell.has(neighbor):
				var occupier: Unit = units_by_cell[neighbor]
				if is_instance_valid(occupier) and occupier.faction != faction:
					continue

			var remaining: int = moves_left - 1
			if !visited.has(neighbor) or remaining > visited[neighbor]:
				visited[neighbor] = remaining
				queue.append([neighbor, remaining])

	return visited

func get_path_to_target(start: Vector2i, target: Vector2i, max_range: int = 0, faction: Unit.Faction = Unit.Faction.PLAYER) -> Array[Vector2i]:

	var range_limit: int = max_range if max_range > 0 else (map_size.x + map_size.y)
	var came_from: Dictionary = {}
	var cost_so_far: Dictionary = {}
	
	cost_so_far[start] = 0
	
	var open_set: Array = []
	open_set.append([0, start])

	var directions: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	var end_cell: Vector2i = start
	var min_h: int = abs(start.x - target.x) + abs(start.y - target.y)

	while open_set.size() > 0:
		open_set.sort_custom(func(a, b): return a[0] < b[0])
		var current: Vector2i = open_set.pop_front()[1]
		var current_cost: int = cost_so_far[current]

		if current == target:
			end_cell = target
			break

		var h_curr: int = abs(current.x - target.x) + abs(current.y - target.y)
		if h_curr < min_h:
			min_h = h_curr
			end_cell = current

		if current_cost >= range_limit:
			continue

		for dir in directions:
			var neighbor: Vector2i = current + dir

			if !Grid.is_within_bounds(neighbor, map_size):
				continue
			if is_cell_blocked_by_physics(neighbor):
				continue
			if _is_edge_blocked(current, neighbor):
				continue

			if units_by_cell.has(neighbor) and neighbor != target:
				var occupier: Unit = units_by_cell[neighbor]
				if is_instance_valid(occupier) and occupier.faction != faction:
					continue

			var new_cost: int = current_cost + 1
			if !cost_so_far.has(neighbor) or new_cost < cost_so_far[neighbor]:
				cost_so_far[neighbor] = new_cost
				var h: int = abs(neighbor.x - target.x) + abs(neighbor.y - target.y)
				var priority: int = new_cost + h
				open_set.append([priority, neighbor])
				came_from[neighbor] = current

	if end_cell == start:
		return []

	var path: Array[Vector2i] = []
	var curr: Vector2i = end_cell
	while curr != start:
		path.append(curr)
		if !came_from.has(curr):
			return []
		curr = came_from[curr]

	path.reverse()
	return path

func draw_overlay(cells: Array, color: Color = Color.WHITE) -> void:
	overlay_layer.clear()
	overlay_layer.modulate = color
	for c in cells:
		overlay_layer.set_cell(c, 0, Vector2i.ZERO)

func has_remaining_actions(faction: Unit.Faction) -> bool:
	for unit in units_by_cell.values():
		if is_instance_valid(unit) and unit.faction == faction and not unit.has_acted:
			return true
	return false

func reset_faction_actions(faction: Unit.Faction) -> void:
	for unit in units_by_cell.values():
		if is_instance_valid(unit) and unit.faction == faction:
			unit.has_acted = false

func get_units_of_faction(faction: Unit.Faction) -> Array[Unit]:

	var result: Array[Unit] = []
	for unit in units_by_cell.values():
		if is_instance_valid(unit) and unit.faction == faction:
			result.append(unit)
	return result

func _destroy_unit(unit: Unit) -> void:

	if !is_instance_valid(unit):
		return
		
	for coord in units_by_cell.keys():
		if units_by_cell[coord] == unit:
			units_by_cell.erase(coord)
			break
	
	await unit.play_death_effect()
	unit.queue_free()
	
	await get_tree().process_frame
	check_mission_status()

func _init_map_states() -> void:

	states[&"idle"] = MapStateIdle.new()
	states[&"move"] = MapStateMove.new()
	states[&"menu"] = MapStateActionMenu.new()
	states[&"attack"] = MapStateAttackTarget.new()
	states[&"enemy_turn"] = MapStateEnemyTurn.new()
	states[&"game_over"] = MapStateGameOver.new()

	for state in states.values():
		state.map = self

	change_map_state(&"idle")

func change_map_state(state_name: StringName) -> void:

	if !states.has(state_name):
		return
	if current_state:
		current_state.exit()
	
	overlay_layer.clear()
	
	current_state = states[state_name]
	current_state.enter()

func check_mission_status() -> void:

	if !victory_condition:
		return

	if victory_condition.is_defeat_achieved(self):
		change_map_state(&"game_over")
		match_lost.emit()
		return

	if victory_condition.is_victory_achieved(self):
		change_map_state(&"game_over")
		match_won.emit()

func get_unit_at_cell(cell: Vector2i) -> Unit:
	return units_by_cell.get(cell, null)

func _on_turn_phase_changed(phase: StringName) -> void:
	
	if turn_manager.is_player_phase():
		current_turn += 1
		turn_changed.emit(current_turn)
		check_mission_status()
		if current_state == states.get(&"game_over"):
			return

	phase_changed.emit(phase)

func get_adjacent_interaction(cell: Vector2i) -> MapInteractionTrigger:

	var neighbors: Array[Vector2i] = [
		cell + Vector2i.UP,
		cell + Vector2i.DOWN,
		cell + Vector2i.LEFT,
		cell + Vector2i.RIGHT
	]
	for n in neighbors:
		if triggers_by_cell.has(n):
			var trigger: MapInteractionTrigger = triggers_by_cell[n]
			if is_instance_valid(trigger) and trigger.is_active:
				return trigger
	return null

func can_unit_interact() -> bool:
	if !selected_unit:
		return false
	return get_adjacent_interaction(selected_unit.grid_coord) != null

func _register_interactables() -> void:

	triggers_by_cell.clear()
	for node in get_tree().get_nodes_in_group("interaction_triggers"):
		if node is MapInteractionTrigger and node.is_active:
			for cell in node.trigger_cells:
				triggers_by_cell[cell] = node

func get_leader() -> Unit:

	var player_units: Array[Unit] = get_units_of_faction(Unit.Faction.PLAYER)
	for unit in player_units:
		if unit.is_leader:
			return unit
	return player_units[0] if !player_units.is_empty() else null

func _cycle_available_unit(step: int) -> void:

	var available: Array[Unit] = []
	for unit in units_by_cell.values():
		if is_instance_valid(unit) and unit.faction == Unit.Faction.PLAYER and !unit.has_acted:
			available.append(unit)

	if available.is_empty():
		return

	available.sort_custom(func(a: Unit, b: Unit) -> bool:
		if a.grid_coord.y == b.grid_coord.y:
			return a.grid_coord.x < b.grid_coord.x
		return a.grid_coord.y < b.grid_coord.y
	)

	var current_index: int = -1
	for i in range(available.size()):
		if available[i].grid_coord == cursor.cell:
			current_index = i
			break

	var target_index: int = 0
	if current_index == -1:
		target_index = 0 if step > 0 else (available.size() - 1)
	else:
		target_index = posmod(current_index + step, available.size())

	cursor.move_to_cell(available[target_index].grid_coord)

func recruit_npc(npc: Unit) -> void:
	var data: Dictionary = npc.get_profile_data()
	unit_recruited.emit(data)

func show_enemy_threat_range(enemy: Unit) -> void:
	# Solo mostramos el rango si estamos en el estado idle y no hay nadie seleccionado
	if current_state != states.get(&"idle") or selected_unit != null:
		return
	
	# Calculamos el rango de movimiento del enemigo
	var cells_dict: Dictionary = get_reachable_cells(enemy.grid_coord, enemy.move_range, enemy.faction)
	var cells: Array = cells_dict.keys()
	
	# Pintamos el overlay en color rojo semi-transparente
	draw_overlay(cells, Color(0.9, 0.2, 0.2, 0.6))

func clear_enemy_threat_range() -> void:
	# Solo limpiamos si estamos en idle y no hay una unidad aliada mostrando su propio overlay
	if current_state == states.get(&"idle") and selected_unit == null:
		overlay_layer.clear()

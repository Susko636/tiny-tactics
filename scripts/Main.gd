class_name Main
extends Node

@export var level_scenes: Array[PackedScene] = []

@onready var scene_container: Node = $SceneContainer
@onready var action_menu: ActionMenu = $UI_Layer/ActionMenu
@onready var combat_hud: CombatHUD = $UI_Layer/CombatHUD
@onready var unit_info_card: UnitInfoCard = $UI_Layer/UnitInfoCard
@onready var speech_bubble: SpeechBubble = $UI_Layer/SpeechBubble
@onready var phase_banner: PhaseBanner = $UI_Layer/PhaseBanner
@onready var pause_menu: PauseMenu = $UI_Layer/PauseMenu
@onready var rooster_ui: RoosterUI = $UI_Layer/Rooster
@onready var turn_label: Label = $UI_Layer/TurnLabel

const MAX_TOTAL_ROSTER: int = 10
const MAX_ACTIVE_ROSTER: int = 7

var next_mission_index: int = 1
var current_level_index: int = 0
var battle_map: BattleMap = null
var game_ended: bool = false
var is_defeat: bool = false
@export var ui_card_info: AudioStream
var total_roster: Array[Dictionary] = []
var active_roster_ids: Array[String] = []
var building_recruit_claims: Dictionary = {}

func _ready() -> void:

	action_menu.action_selected.connect(_on_action_selected)
	action_menu.cancelled.connect(_on_action_cancelled)
	rooster_ui.confirmed.connect(_on_rooster_confirmed)
	rooster_ui.cancelled.connect(_on_rooster_cancelled)

	if scene_container.has_node("BattleMap"):
		scene_container.get_node("BattleMap").queue_free()

	if pause_menu:
		pause_menu.restart_requested.connect(_on_pause_restart_requested)
		pause_menu.main_menu_requested.connect(_on_pause_main_menu_requested)

	load_level(current_level_index)

func load_level(index: int) -> void:
	if index < 0 or index >= level_scenes.size():
		return

	if is_instance_valid(battle_map):
		battle_map.queue_free()
		await battle_map.tree_exited

	current_level_index = index
	battle_map = level_scenes[current_level_index].instantiate() as BattleMap
	scene_container.add_child(battle_map)

	_connect_battle_map_signals(battle_map)
	
	if total_roster.is_empty():
		_register_initial_leader(battle_map)
	if current_level_index == 0:
		_cleanup_already_recruited_npcs(battle_map)
	else:
		_spawn_roster_units(battle_map)

	battle_map.set_process_unhandled_input(false)
	battle_map.cursor.is_active = false

	if battle_map.victory_condition and "objective_description" in battle_map.victory_condition:
		var objective: String = battle_map.victory_condition.objective_description
		if objective != "":
			phase_banner.show_mission_objective(objective)
			await phase_banner.banner_finished

	battle_map.set_process_unhandled_input(true)
	battle_map.cursor.is_active = true
	
	if turn_label:
		turn_label.visible = current_level_index > 0
		_update_turn_label(max(1, battle_map.current_turn))

func _cleanup_already_recruited_npcs(map: BattleMap) -> void:
	var npcs_container := map.get_node_or_null("NPCs")
	if not npcs_container:
		return

	var missions_cleared: int = next_mission_index - 1
	var recruited_ids: Array[String] = []
	for member in total_roster:
		recruited_ids.append(member.get("id", ""))

	for node in npcs_container.get_children():
		if node is Unit:
			var already_recruited: bool = node.get_profile_data().get("id", "") in recruited_ids
			var not_unlocked_yet: bool = missions_cleared < node.required_missions_cleared

			if already_recruited or not_unlocked_yet:
				node.hide()
				map.units_by_cell.erase(node.grid_coord)
				for child in node.get_children():
					if child is MapInteractionTrigger:
						for cell in child.trigger_cells:
							map.triggers_by_cell.erase(cell)
				node.queue_free()

func get_building_recruit_status(building_id: String) -> String:
	if total_roster.size() >= MAX_TOTAL_ROSTER:
		return "full"
	var last_claimed_stage: int = building_recruit_claims.get(building_id, 0)
	if next_mission_index <= last_claimed_stage:
		return "cooldown"
	return "available"

func claim_building_recruit(building_id: String) -> int:
	building_recruit_claims[building_id] = next_mission_index
	return next_mission_index
	
func _connect_battle_map_signals(map: BattleMap) -> void:
	
	map.unit_action_needed.connect(_on_unit_action_needed)
	map.match_won.connect(_on_match_won)
	map.match_lost.connect(_on_match_lost)
	map.combat_forecast_requested.connect(_on_combat_forecast_requested)
	map.combat_forecast_cleared.connect(_on_combat_forecast_cleared)
	map.phase_changed.connect(_on_phase_changed)
	map.cursor_hovered_unit.connect(_on_cursor_hovered_unit)
	map.unit_recruited.connect(_on_unit_recruited)
	map.turn_changed.connect(_on_turn_changed)
	
func _on_unit_action_needed(can_attack: bool, menu_pos: Vector2) -> void:
	
	if not is_instance_valid(battle_map):
		return
	var can_interact: bool = battle_map.can_unit_interact()
	action_menu.open(can_attack, can_interact, menu_pos)

func _on_action_selected(action: String) -> void:
	
	action_menu.close()
	if is_instance_valid(battle_map):
		battle_map.execute_action(action)

func _on_action_cancelled() -> void:
	
	action_menu.close()
	if is_instance_valid(battle_map):
		battle_map.cancel_move()

func _on_combat_forecast_requested(attacker: Unit, defender: Unit) -> void:
	combat_hud.show_forecast(attacker, defender)

func _on_combat_forecast_cleared() -> void:
	combat_hud.clear_forecast()

func _on_cursor_hovered_unit(unit: Unit) -> void:
	
	if unit != null:
		unit_info_card.display_unit(unit)
	else:
		unit_info_card.clear()

func _unhandled_input(event: InputEvent) -> void:
	
	if game_ended and event.is_action_pressed("aceptar"):
		get_viewport().set_input_as_handled()
		if is_defeat:
			game_ended = false
			is_defeat = false
			if phase_banner:
				phase_banner.hide()
			load_level(current_level_index)
		else:
			get_tree().change_scene_to_file("res://levels/main_menu.tscn")

func _on_match_won() -> void:

	unit_info_card.clear()
	if is_instance_valid(battle_map) and battle_map.cursor:
		battle_map.cursor.is_active = false
	battle_map.set_process_unhandled_input(false)

	# Si estamos en el Nivel 0 y llegamos al puente -> Abrir selección de escuadrón
	if current_level_index == 0:
		if next_mission_index < level_scenes.size():
			_set_map_input_enabled(false)
			rooster_ui.open(total_roster, active_roster_ids, MAX_ACTIVE_ROSTER)
		else:
			game_ended = true
			phase_banner.show_end_game_banner("¡CAMPAÑA TERMINADA!", true)
		return

	# Si ganamos una misión (Nivel 1, 2, etc.) -> Volver al Nivel 0
	next_mission_index = current_level_index + 1
	await phase_banner.show_temporary_banner("¡NIVEL SUPERADO!", true, 1.5)
	if next_mission_index < level_scenes.size():
		load_level(0)
	else:
		game_ended = true
		phase_banner.show_end_game_banner("¡CAMPAÑA TERMINADA!", true)

func _on_match_lost() -> void:
	
	unit_info_card.clear()
	
	if is_instance_valid(battle_map) and battle_map.cursor:
		battle_map.cursor.is_active = false
	battle_map.set_process_unhandled_input(false)

	game_ended = true
	is_defeat = true
	phase_banner.show_end_game_banner("DERROTA...", false)

func _on_phase_changed(phase: StringName) -> void:
	
	if phase_banner:
		unit_info_card.clear()
		phase_banner.play_phase_banner(phase)

func _on_pause_restart_requested() -> void:
	load_level(current_level_index)

func _on_pause_main_menu_requested() -> void:
	get_tree().change_scene_to_file("res://levels/main_menu.tscn")

func _on_unit_recruited(data: Dictionary) -> void:
	
	if total_roster.size() >= MAX_TOTAL_ROSTER:
		return

	for member in total_roster:
		if member.id == data.id:
			return

	total_roster.append(data)

func _register_initial_leader(map: BattleMap) -> void:

	var prota_node: Unit = map.find_child("Prota", true, false) as Unit
	if prota_node:
		var leader_data: Dictionary = prota_node.get_profile_data()
		total_roster.insert(0, leader_data)
		active_roster_ids.insert(0, leader_data.id)

func _get_active_roster_data() -> Array[Dictionary]:

	var active_units: Array[Dictionary] = []
	for unit_id in active_roster_ids:
		for profile in total_roster:
			if profile.id == unit_id:
				active_units.append(profile)
				break
	return active_units


func _spawn_roster_units(map: BattleMap) -> void:

	var active_units: Array[Dictionary] = _get_active_roster_data()
	if active_units.is_empty():
		return

	# 1. Instanciar al Líder en LeaderSpawn
	var leader_marker: Node2D = map.find_child("LeaderSpawn", true, false) as Node2D
	if leader_marker:
		var leader_data: Dictionary = active_units[0]
		if leader_data.has("scene_path") and ResourceLoader.exists(leader_data.scene_path):
			var prota_scene: PackedScene = load(leader_data.scene_path)
			var new_prota: Unit = prota_scene.instantiate()
			leader_marker.add_child(new_prota)
			new_prota.apply_profile_data(leader_data)
			
			var cell: Vector2i = Grid.world_to_grid(leader_marker.global_position)
			new_prota.grid_coord = cell
			new_prota.global_position = Grid.grid_to_world(cell) + Vector2(Grid.CELL_SIZE) / 2.0

	# 2. Marcadores Spawn1, Spawn2, etc.
	var spawn_markers: Array[Node2D] = []
	for child in map.find_children("Spawn*", "Node2D", true, false):
		if child is Node2D:
			spawn_markers.append(child)
	
	spawn_markers.sort_custom(func(a, b): return a.name < b.name)

	# 3. Instanciar los reclutas activos (del índice 1 hasta el cupo máximo de 5)
	for i in range(1, active_units.size()):
		var marker_idx: int = i - 1
		if marker_idx >= spawn_markers.size():
			break
		
		var data: Dictionary = active_units[i]
		if !data.has("scene_path") or !ResourceLoader.exists(data.scene_path):
			continue
			
		var packed_scene: PackedScene = load(data.scene_path)
		var new_unit: Unit = packed_scene.instantiate()
		
		var marker: Node2D = spawn_markers[marker_idx]
		marker.add_child(new_unit)
		new_unit.apply_profile_data(data)
		
		var cell: Vector2i = Grid.world_to_grid(marker.global_position)
		new_unit.grid_coord = cell
		new_unit.global_position = Grid.grid_to_world(cell) + Vector2(Grid.CELL_SIZE) / 2.0

	# 4. Registrar en la grilla del BattleMap
	if map.has_method("register_units"):
		map.register_units()
	elif map.has_method("_register_units"):
		map._register_units()

func _on_rooster_confirmed(selected_ids: Array[String]) -> void:
	active_roster_ids = selected_ids
	load_level(next_mission_index)

func _on_rooster_cancelled() -> void:

	_set_map_input_enabled(true)
	if is_instance_valid(battle_map):
		battle_map.change_map_state(&"idle")
		battle_map.cursor.is_active = true
		battle_map.set_process_unhandled_input(true)

func _set_map_input_enabled(enabled: bool) -> void:
	
	if not is_instance_valid(battle_map):
		return
	battle_map.set_process_input(enabled)
	battle_map.set_process_unhandled_input(enabled)
	if battle_map.cursor:
		battle_map.cursor.is_active = enabled
		battle_map.cursor.set_process(enabled)
		battle_map.cursor.set_process_input(enabled)
		battle_map.cursor.set_process_unhandled_input(enabled)

func _on_turn_changed(turn: int) -> void:
	_update_turn_label(turn)

func _update_turn_label(turn: int) -> void:
	if not turn_label or current_level_index <= 0:
		return

	if is_instance_valid(battle_map) and battle_map.victory_condition is SurviveTurnsCondition:
		var target: int = (battle_map.victory_condition as SurviveTurnsCondition).target_turns
		turn_label.text = "Turno: %d / %d" % [turn, target]
	else:
		turn_label.text = "Turno: %d" % turn

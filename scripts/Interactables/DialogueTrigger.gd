class_name DialogueTrigger
extends MapInteractionTrigger

@export_multiline var dialogue_text: String = "¡Hola!"

@export_group("Reclutamiento")
@export var is_recruit_trigger: bool = false
@export var target_npc: Unit

func trigger_interaction(actor: Unit) -> void:
	if !is_active:
		return
	
	var bubble: SpeechBubble = actor.get_tree().get_first_node_in_group("speech_bubble")
	if !bubble:
		bubble = actor.get_node_or_null("/root/Main/UI_Layer/SpeechBubble")
	
	if !bubble:
		return
	
	var target_cell: Vector2i = trigger_cells[0] if !trigger_cells.is_empty() else actor.grid_coord
	var world_pos: Vector2 = Grid.grid_to_world(target_cell)
	var screen_pos: Vector2 = actor.get_viewport().get_canvas_transform() * world_pos
	
	bubble.display_text(dialogue_text, screen_pos)
	await bubble.closed

	if is_recruit_trigger:
		_recruit_npc(actor)

func _recruit_npc(actor: Unit) -> void:
	var map: BattleMap = actor.get_tree().get_first_node_in_group("battle_map")
	if !map:
		map = actor.owner as BattleMap

	var recruit: Unit = target_npc
	if !recruit and get_parent() is Unit:
		recruit = get_parent() as Unit
	elif !recruit and map and "units_by_cell" in map:
		var my_cell: Vector2i = Grid.world_to_grid(global_position)
		recruit = map.units_by_cell.get(my_cell, null)

	if !recruit:
		push_warning("DialogueTrigger: No se encontró NPC para reclutar.")
		return

	map.recruit_npc(recruit)
	#recruit.queue_free()
	is_active = false

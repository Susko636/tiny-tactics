class_name BuildingRecruitTrigger
extends MapInteractionTrigger

@export_group("Reclutamiento de Edificio")
@export var recruit_unit: Unit
@export_multiline var recruit_dialogue: String = "¡Un nuevo recluta se unió desde el cuartel!"

func trigger_interaction(actor: Unit) -> void:
	if !is_active:
		return
	
	var bubble: SpeechBubble = actor.get_tree().get_first_node_in_group("speech_bubble")
	if !bubble:
		bubble = actor.get_node_or_null("/root/Main/UI_Layer/SpeechBubble")

	if bubble and recruit_dialogue != "":
		var target_cell: Vector2i = trigger_cells[0] if !trigger_cells.is_empty() else actor.grid_coord
		var world_pos: Vector2 = Grid.grid_to_world(target_cell)
		var screen_pos: Vector2 = actor.get_viewport().get_canvas_transform() * world_pos
		bubble.display_text(recruit_dialogue, screen_pos)
		await bubble.closed

	if recruit_unit:
		var map: BattleMap = actor.get_tree().get_first_node_in_group("battle_map")
		if !map:
			map = actor.owner as BattleMap
		
		map.recruit_npc(recruit_unit)
		recruit_unit.queue_free()
		is_active = false

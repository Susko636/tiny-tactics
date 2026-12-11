class_name BuildingRecruitTrigger
extends MapInteractionTrigger

@export_group("Reclutamiento de Edificio")
@export var building_id: String = "archery"
@export var recruit_scene: PackedScene
@export_multiline var recruit_dialogue: String = "¡Un arquero está listo para unirse a tu escuadrón!"
@export_multiline var cooldown_dialogue: String = "Ya reclutaste un arquero. Superá otra misión para entrenar uno nuevo."
@export_multiline var full_roster_dialogue: String = "Tu escuadrón ya alcanzó el máximo de reclutas."

func trigger_interaction(actor: Unit) -> void:
	if !is_active or !recruit_scene:
		return

	var main_node: Main = actor.get_tree().root.get_node_or_null("Main") as Main
	if !main_node:
		return

	var status: String = main_node.get_building_recruit_status(building_id)
	var dialogue_to_show: String = recruit_dialogue

	if status == "full":
		dialogue_to_show = full_roster_dialogue
	elif status == "cooldown":
		dialogue_to_show = cooldown_dialogue

	await _show_bubble(actor, dialogue_to_show)

	if status != "available":
		return

	var recruit_number: int = main_node.claim_building_recruit(building_id)
	var new_archer: Unit = recruit_scene.instantiate() as Unit
	if not new_archer:
		return

	new_archer.custom_id = "%s_%d" % [building_id, recruit_number]
	new_archer.faction = Unit.Faction.PLAYER

	var map: BattleMap = actor.get_tree().get_first_node_in_group("battle_map") as BattleMap
	if !map:
		map = actor.owner as BattleMap

	if map:
		map.recruit_npc(new_archer)

	new_archer.queue_free()

func _show_bubble(actor: Unit, text: String) -> void:
	if text == "":
		return
	var bubble: SpeechBubble = actor.get_tree().get_first_node_in_group("speech_bubble")
	if !bubble:
		bubble = actor.get_node_or_null("/root/Main/UI_Layer/SpeechBubble")
	if bubble:
		var target_cell: Vector2i = trigger_cells[0] if !trigger_cells.is_empty() else actor.grid_coord
		var world_pos: Vector2 = Grid.grid_to_world(target_cell)
		var screen_pos: Vector2 = actor.get_viewport().get_canvas_transform() * world_pos
		bubble.display_text(text, screen_pos)
		await bubble.closed

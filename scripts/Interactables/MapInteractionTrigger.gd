class_name MapInteractionTrigger
extends Node2D

@export var is_active: bool = true
@export var trigger_cells: Array[Vector2i] = []

func _ready() -> void:
	# 1. Asegurar que esté en el grupo que busca BattleMap
	if !is_in_group("interaction_triggers"):
		add_to_group("interaction_triggers")
	
	# 2. Si trigger_cells está vacío, lo calculamos de inmediato
	if trigger_cells.is_empty():
		_auto_assign_trigger_cells()

func _auto_assign_trigger_cells() -> void:
	var parent = get_parent()
	
	# Caso 1: Es hijo de una Unit (Lancero, NPC, etc.)
	if parent is Unit:
		var center_cell: Vector2i = Grid.world_to_grid(parent.global_position)
		if "grid_coord" in parent and parent.grid_coord != Vector2i.ZERO:
			center_cell = parent.grid_coord
		
		# La celda del trigger es EXACTAMENTE donde está parado el NPC
		trigger_cells = [center_cell]
		return

	# Caso 2: Estructura o puerta de edificio
	# (Ubicás el nodo del trigger sobre el tile de la puerta)
	var my_cell: Vector2i = Grid.world_to_grid(global_position)
	trigger_cells = [my_cell]
	
func trigger_interaction(_actor: Unit) -> void:
	pass

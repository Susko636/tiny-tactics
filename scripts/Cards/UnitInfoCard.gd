class_name UnitInfoCard
extends Control

signal card_clicked(unit_id: String)

@onready var class_icon: Sprite2D = %IconClass
@onready var name_label: Label = %Name

@onready var hp_progress_bar: TextureProgressBar = %HpProgressBar
@onready var hp_label: Label = %Hp

@onready var atk_value: Label = %Atk
@onready var def_value: Label = %Def
@onready var range_value: Label = %Range

const CLASS_ICONS: Dictionary = {
	"Warrior": preload("res://Assets/Tiny Swords/UI Elements/UI Elements/Human Avatars/Avatars_01.png"),
	"Lancer": preload("res://Assets/Tiny Swords/UI Elements/UI Elements/Human Avatars/Avatars_02.png"),
	"Archer": preload("res://Assets/Tiny Swords/UI Elements/UI Elements/Human Avatars/Avatars_03.png"),
	"Monk": preload("res://Assets/Tiny Swords/UI Elements/UI Elements/Human Avatars/Avatars_04.png"),
	"Prota": preload("res://Assets/Tiny Swords/UI Elements/UI Elements/Human Avatars/Avatars_05.png"),
	"GoblinTorch": preload("res://Assets/Tiny Swords/Enemys/Goblings/Avatar_goblin_torch.png"),
	"GoblinDynamite": preload("res://Assets/Tiny Swords/Enemys/Goblings/Avatar_goblin_dynamite.png"),
	"GoblinKamikaze": preload("res://Assets/Tiny Swords/Enemys/Goblings/Avatar_goblin_barrel.png")
}

var _monitored_unit: Unit = null
var _roster_unit_id: String = ""
var _is_roster_slot: bool = false
var _is_empty_slot: bool = false
var _selected_border: ReferenceRect = null
var _focus_border: ReferenceRect = null

func _ready() -> void:
	gui_input.connect(_on_gui_input)
	_setup_borders()

func _setup_borders() -> void:
	var target_frame: Control = self
	for child in get_children():
		if child is Control and child.size.x > 20.0 and child.size.y > 20.0:
			target_frame = child
			break

	# 1. Marco AMARILLO fijo para unidades seleccionadas en el escuadrón
	_selected_border = ReferenceRect.new()
	_selected_border.editor_only = false
	_selected_border.border_color = Color(1.0, 0.85, 0.1, 1.0)
	_selected_border.border_width = 4.0
	_selected_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selected_border.set_anchors_preset(Control.PRESET_FULL_RECT)
	_selected_border.hide()
	target_frame.add_child(_selected_border)

	# 2. Marco exterior CELESTE para indicar dónde está parado el cursor (focus)
	_focus_border = ReferenceRect.new()
	_focus_border.editor_only = false
	_focus_border.border_color = Color(0.35, 0.92, 1.0, 1.0)
	_focus_border.border_width = 3.0
	_focus_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_border.set_anchors_preset(Control.PRESET_FULL_RECT)
	_focus_border.offset_left = -5.0
	_focus_border.offset_top = -5.0
	_focus_border.offset_right = 5.0
	_focus_border.offset_bottom = 5.0
	_focus_border.hide()
	target_frame.add_child(_focus_border)

func set_focused(focused: bool) -> void:
	if _focus_border:
		_focus_border.visible = focused

func display_unit(unit: Unit) -> void:
	_is_roster_slot = false
	set_focused(false)
	if _selected_border:
		_selected_border.hide()
	modulate = Color.WHITE
	UISoundManager.play_info_card()
	if unit == null:
		clear()
		return

	if _monitored_unit == unit:
		_refresh_stats()
		return

	_disconnect_current_unit()
	_monitored_unit = unit

	if is_instance_valid(_monitored_unit):
		_monitored_unit.damage_taken.connect(_on_unit_damage_taken)
		_monitored_unit.tree_exiting.connect(clear)

	_refresh_display()
	show()

func display_roster_profile(data: Dictionary, is_selected: bool) -> void:
	_disconnect_current_unit()
	_is_roster_slot = true
	_is_empty_slot = false
	_roster_unit_id = data.get("id", "")
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var is_leader: bool = data.get("is_leader", false)
	var base_name: String = data.get("character_name", "Recluta")
	name_label.text = ("★ " + base_name) if is_leader else base_name

	var candidates: Array[String] = [
		str(data.get("node_name", "")),
		str(data.get("unit_class", "")),
		str(data.get("scene_path", "")).get_file().get_basename(),
		base_name
	]
	class_icon.texture = null
	for candidate in candidates:
		if candidate != "":
			_apply_class_icon(candidate)
			if class_icon.texture != null:
				break

	atk_value.text = str(data.get("strength", 0))
	def_value.text = str(data.get("defense", 0))
	range_value.text = str(data.get("min_range", 0))

	var m_hp: int = data.get("max_hp", 10)
	var cur_hp: int = data.get("current_hp", m_hp)
	hp_progress_bar.max_value = float(m_hp)
	hp_progress_bar.value = cur_hp
	hp_label.text = "%d / %d" % [cur_hp, m_hp]

	set_roster_selected(is_selected, is_leader)
	show()

func display_empty_slot() -> void:
	_disconnect_current_unit()
	_is_roster_slot = true
	_is_empty_slot = true
	_roster_unit_id = ""
	mouse_default_cursor_shape = Control.CURSOR_ARROW

	if _selected_border:
		_selected_border.hide()

	name_label.text = "Vacío"
	class_icon.texture = null
	atk_value.text = "-"
	def_value.text = "-"
	range_value.text = "-"
	hp_progress_bar.value = 0
	hp_label.text = "- / -"
	modulate = Color(0.5, 0.5, 0.5, 0.45)
	show()

func set_roster_selected(is_selected: bool, is_leader: bool = false) -> void:
	if !_is_roster_slot or _is_empty_slot:
		return

	var active: bool = is_leader or is_selected
	if _selected_border:
		_selected_border.visible = active

	if active:
		modulate = Color(1.0, 0.96, 0.72, 1.0)
	else:
		modulate = Color(0.75, 0.75, 0.75, 0.95)

func _on_gui_input(event: InputEvent) -> void:
	if !_is_roster_slot or _is_empty_slot:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		UISoundManager.play_info_card()
		card_clicked.emit(_roster_unit_id)

func _apply_class_icon(u_class: String) -> void:
	if CLASS_ICONS.has(u_class):
		class_icon.texture = CLASS_ICONS[u_class]
		return

	var lower_class: String = u_class.to_lower()
	for key in CLASS_ICONS.keys():
		if lower_class.contains(key.to_lower()):
			class_icon.texture = CLASS_ICONS[key]
			return

	const SPANISH_ALIASES: Dictionary = {
		"guerrero": "Warrior",
		"lancero": "Lancer",
		"arquero": "Archer",
		"monje": "Monk"
	}
	for es_key in SPANISH_ALIASES.keys():
		if lower_class.contains(es_key):
			class_icon.texture = CLASS_ICONS[SPANISH_ALIASES[es_key]]
			return

	class_icon.texture = null

func _refresh_display() -> void:
	if not is_instance_valid(_monitored_unit):
		clear()
		return

	name_label.text = _monitored_unit.character_name
	_apply_class_icon(_monitored_unit.get_name())

	atk_value.text = str(_monitored_unit.strength)
	def_value.text = str(_monitored_unit.defense)
	range_value.text = str(_monitored_unit.min_range)

	_refresh_hp_visuals()

func _refresh_stats() -> void:
	if is_instance_valid(_monitored_unit):
		_refresh_hp_visuals()

func _refresh_hp_visuals() -> void:
	var cur_hp: int = _monitored_unit.current_hp
	var m_hp: int = _monitored_unit.max_hp

	hp_progress_bar.max_value = float(m_hp)
	hp_progress_bar.value = cur_hp
	hp_label.text = "%d / %d" % [cur_hp, m_hp]

func _on_unit_damage_taken(_remaining_hp: int) -> void:
	_refresh_hp_visuals()

func _disconnect_current_unit() -> void:
	if is_instance_valid(_monitored_unit):
		if _monitored_unit.damage_taken.is_connected(_on_unit_damage_taken):
			_monitored_unit.damage_taken.disconnect(_on_unit_damage_taken)
		if _monitored_unit.tree_exiting.is_connected(clear):
			_monitored_unit.tree_exiting.disconnect(clear)
	_monitored_unit = null

func clear() -> void:
	_disconnect_current_unit()
	set_focused(false)
	if _selected_border:
		_selected_border.hide()
	hide()

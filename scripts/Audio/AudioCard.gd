class_name AudioCard
extends Control

signal closed

@onready var music_slider: HSlider = $CenterContainer/NinePatchRect/MarginContainer/VBoxContainer/MusicContainer/MusicSlider
@onready var sfx_slider: HSlider = $CenterContainer/NinePatchRect/MarginContainer/VBoxContainer/SFXContainer/SFXSlider
@onready var master_slider: HSlider = $CenterContainer/NinePatchRect/MarginContainer/VBoxContainer/MasterContainer/MasterSlider
@onready var cancel_button: Button = $CenterContainer/NinePatchRect/MarginContainer/VBoxContainer/Control/CancelButton

var master_bus_idx: int
var music_bus_idx: int
var sfx_bus_idx: int

func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	cancel_button.focus_mode = Control.FOCUS_ALL
	cancel_button.pressed.connect(close)
	cancel_button.focus_entered.connect(_on_cancel_focus_changed.bind(true))
	cancel_button.focus_exited.connect(_on_cancel_focus_changed.bind(false))
	cancel_button.mouse_entered.connect(cancel_button.grab_focus)

	_setup_focus_neighbors()

	master_bus_idx = AudioServer.get_bus_index("Master")
	music_bus_idx = AudioServer.get_bus_index("music")
	sfx_bus_idx = AudioServer.get_bus_index("sfx")

	_sync_sliders_with_server()

	master_slider.value_changed.connect(_on_master_changed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)

func _setup_focus_neighbors() -> void:
	master_slider.focus_neighbor_bottom = master_slider.get_path_to(music_slider)
	music_slider.focus_neighbor_top = music_slider.get_path_to(master_slider)
	music_slider.focus_neighbor_bottom = music_slider.get_path_to(sfx_slider)
	sfx_slider.focus_neighbor_top = sfx_slider.get_path_to(music_slider)
	sfx_slider.focus_neighbor_bottom = sfx_slider.get_path_to(cancel_button)
	cancel_button.focus_neighbor_top = cancel_button.get_path_to(sfx_slider)

func _on_cancel_focus_changed(focused: bool) -> void:
	cancel_button.pivot_offset = cancel_button.size * 0.5
	cancel_button.modulate = Color(1.25, 1.18, 0.75, 1.0) if focused else Color.WHITE
	cancel_button.scale = Vector2(1.06, 1.06) if focused else Vector2.ONE

func open() -> void:
	show()
	_sync_sliders_with_server()
	_grab_initial_focus.call_deferred()

func _grab_initial_focus() -> void:
	if master_slider:
		master_slider.grab_focus()

func close() -> void:
	cancel_button.release_focus()
	hide()
	closed.emit()

func _sync_sliders_with_server() -> void:
	if master_bus_idx != -1:
		master_slider.value = db_to_linear(AudioServer.get_bus_volume_db(master_bus_idx))
	if music_bus_idx != -1:
		music_slider.value = db_to_linear(AudioServer.get_bus_volume_db(music_bus_idx))
	if sfx_bus_idx != -1:
		sfx_slider.value = db_to_linear(AudioServer.get_bus_volume_db(sfx_bus_idx))

func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("cancelar") or (cancel_button.has_focus() and event.is_action_pressed("aceptar")):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		close()

func _set_volume(bus_idx: int, linear_val: float) -> void:
	if bus_idx == -1:
		return
	if linear_val <= 0.02:
		AudioServer.set_bus_mute(bus_idx, true)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(linear_val))

func _on_master_changed(val: float) -> void:
	_set_volume(master_bus_idx, val)

func _on_music_changed(val: float) -> void:
	_set_volume(music_bus_idx, val)

func _on_sfx_changed(val: float) -> void:
	_set_volume(sfx_bus_idx, val)

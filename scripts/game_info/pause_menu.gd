extends Control

@onready var resume_button: Button = $CenterContainer/PanelContainer/VBoxContainer/ResumeButton
@onready var pause_button: Button = $CenterContainer/PanelContainer/VBoxContainer/PauseButton
@onready var music_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/MusicSlider
@onready var sfx_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/SFXSlider


func _ready() -> void:
	hide()
	resume_button.pressed.connect(_on_resume_pressed)
	music_slider.value_changed.connect(_on_music_volume_changed)
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	pause_button.pressed.connect(_on_pause_pressed)
	
	pause_button.show()
	
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		visible = not visible
		get_viewport().set_input_as_handled()


func _on_resume_pressed() -> void:
	if GameNetwork.game_paused:
		if multiplayer.get_unique_id() == GameNetwork.lobby_host_id:
			GameNetwork.set_game_paused.rpc_id(1, false)

	hide()
func _on_music_volume_changed(value: float) -> void:
	var bus_index = AudioServer.get_bus_index("Music")
	if bus_index != -1:
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(value / 100.0, 0.0001)))
		AudioServer.set_bus_mute(bus_index, value == 0)


func _on_sfx_volume_changed(value: float) -> void:
	var bus_index = AudioServer.get_bus_index("SFX")
	if bus_index != -1:
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(value / 100.0, 0.0001)))
		AudioServer.set_bus_mute(bus_index, value == 0)
		
func _on_pause_pressed() -> void:
	if multiplayer.get_unique_id() != GameNetwork.lobby_host_id:
		return

	GameNetwork.set_game_paused.rpc_id(1, true)

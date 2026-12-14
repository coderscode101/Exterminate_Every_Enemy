extends Control

@onready var resume_button: Button = $CenterContainer/PanelContainer/VBoxContainer/ResumeButton
@onready var pause_button: Button = $CenterContainer/PanelContainer/VBoxContainer/PauseButton
@onready var music_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/MusicSlider
@onready var sfx_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/SFXSlider
@onready var leave_button: Button = $CenterContainer/PanelContainer/VBoxContainer/LeaveButton

func _ready() -> void:
	hide()
	resume_button.pressed.connect(_on_resume_pressed)
	music_slider.value_changed.connect(_on_music_volume_changed)
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	pause_button.pressed.connect(_on_pause_pressed)
	leave_button.pressed.connect(_on_leave_pressed)
	
	pause_button.visible = GameNetwork.round_started
	
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		var game = get_tree().current_scene

		if game != null:
			var selection = game.get_node_or_null("ClassSelectionScreen")

			if selection != null and selection.visible:
				return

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
	print("Pause button clicked")
	print("My peer ID: ", multiplayer.get_unique_id())
	print("Host ID: ", GameNetwork.lobby_host_id)
	print("Round started: ", GameNetwork.round_started)
	
	if multiplayer.get_unique_id() != GameNetwork.lobby_host_id:
		print("Pause denied: Not host")
		return
	
	var error = GameNetwork.rpc_id(1, "set_game_paused", true)
	print("Pause RPC result: ", error)
	#GameNetwork.set_game_paused.rpc_id(1, true)

func _on_leave_pressed() -> void:
	GameNetwork._return_to_menu()

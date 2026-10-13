extends CharacterBody2D

var char = PlayerCharacter.new() #Do with this what you will

#custom character signals, add or remove as needed
signal health_changed
signal movement_speed_changed
signal character_died
signal character_spawned
signal character_name_changed

#base player stats, add or remove as needed
@export var max_health = char.max_health
@export var curr_health : int = char.curr_health: #set intercepts whenever curr_health is changed and emits a signal
	set(value):
		curr_health = value
		health_changed.emit()

@export var movement_speed : int = char.movement_speed: 
	set(value):
		movement_speed = value
		movement_speed_changed.emit()

@export var char_alive : bool = char.char_alive: #sets initial char state to alive and emits signals when character state changes
	set(value):
		char_alive = value
		if value == true:
			character_spawned.emit()
		else:
			character_died.emit()

@export var player_name : String = char.player_name:
	set(value):
		player_name = value
		character_name_changed.emit()


func _ready() -> void:
	var camera = $Camera2D
	
	print("Player name: ", name)
	print("My peer ID: ", multiplayer.get_unique_id())
	print("Is server: ", multiplayer.is_server())

	var is_local_player = (
		not multiplayer.is_server()
		and int(name) == multiplayer.get_unique_id()
	)

	camera.enabled = is_local_player

	if is_local_player:
		camera.make_current()
		print("Camera activated for player ", name)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

extends Node

var char: CharacterBody2D

var server_input: Vector2 = Vector2.ZERO
var last_input_time: int = 0


func _ready() -> void:
	char = get_parent() as CharacterBody2D


func _physics_process(_delta: float) -> void:
	if multiplayer.is_server():
		_server_move()
	else:
		_client_send_input()


func _server_move() -> void:
	if not char.char_alive or char.is_spectating:
		server_input = Vector2.ZERO
		char.velocity = Vector2.ZERO
		char.animation_direction = Vector2.ZERO
		return

	if Time.get_ticks_msec() - last_input_time > 250:
		server_input = Vector2.ZERO

	var speed_multiplier := 1.0
	for aura: AuraAbility in get_tree().get_nodes_in_group("bard_auras"):
		speed_multiplier = maxf(speed_multiplier, aura.speed_multiplier_for(char))
	char.velocity = server_input * char.movement_speed * speed_multiplier
	char.move_and_slide()

	char.animation_direction = server_input


func _client_send_input() -> void:
	if not char.char_alive or char.is_spectating:
		return

	if int(char.name) != multiplayer.get_unique_id():
		return

	var direction := Vector2.ZERO

	var chat_input = char.get_node_or_null("CanvasLayer/ChatPanel/ChatLayout/ChatInput")
	var is_typing: bool = chat_input != null and chat_input.has_focus()

	if not is_typing:
		direction = Input.get_vector(
			"move_left",
			"move_right",
			"move_up",
			"move_down"
		)

	submit_input.rpc_id(1, direction)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func submit_input(direction: Vector2) -> void:
	if not multiplayer.is_server():
		return

	var sender = multiplayer.get_remote_sender_id()

	if sender != int(char.name):
		return

	if not char.char_alive or char.is_spectating:
		server_input = Vector2.ZERO
		return

	last_input_time = Time.get_ticks_msec()
	server_input = direction.limit_length(1.0)


func _on_player_movement_speed_changed() -> void:
	pass

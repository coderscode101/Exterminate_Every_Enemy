
extends Node

var char: CharacterBody2D
var charAnims: AnimatedSprite2D
var plrSpeed: float

var server_input: Vector2 = Vector2.ZERO
var last_input_time: int = 0


func _ready() -> void:
	char = get_parent() as CharacterBody2D
	charAnims = char.get_node("AnimatedSprite2D")
	plrSpeed = char.movement_speed


func _physics_process(_delta: float) -> void:
	if multiplayer.is_server():
		if not char.char_alive or char.is_spectating:
			server_input = Vector2.ZERO
			char.velocity = Vector2.ZERO
			return

		if Time.get_ticks_msec() - last_input_time > 250:
			server_input = Vector2.ZERO

		char.velocity = server_input * plrSpeed
		char.move_and_slide()

		char.animation_direction = server_input
		updateAnimations(server_input)

	else:
		if not char.char_alive or char.is_spectating:
			return

		updateAnimations(char.animation_direction)

		if int(char.name) == multiplayer.get_unique_id():
			var direction = Vector2.ZERO

			var chat_input = char.get_node_or_null("CanvasLayer/ChatPanel/ChatLayout/ChatInput")

			var is_typing = (chat_input != null and chat_input.has_focus())

			if not is_typing:
				direction = Input.get_vector(
					"move_left",
					"move_right",
					"move_up",
					"move_down"
				)

			submit_input.rpc_id(1, direction)
	if multiplayer.is_server():
		if Time.get_ticks_msec() - last_input_time > 250:
			server_input = Vector2.ZERO

		char.velocity = server_input * plrSpeed
		char.move_and_slide()

		char.animation_direction = server_input
		updateAnimations(server_input)

	else:
		updateAnimations(char.animation_direction)

		
		if int(char.name) == multiplayer.get_unique_id():
			var direction = Vector2.ZERO

			var chat_input = char.get_node_or_null(
				"CanvasLayer/ChatPanel/ChatLayout/ChatInput"
			)

			var is_typing = (
				chat_input != null
				and chat_input.has_focus()
			)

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


func updateAnimations(direction: Vector2) -> void:
	if direction.x < 0:
		charAnims.play("side_walk")
		charAnims.flip_h = true
		char.char_face_direction = "left"
	elif direction.x > 0:
		charAnims.play("side_walk")
		charAnims.flip_h = false
		char.char_face_direction = "right"
	elif direction.y < 0:
		charAnims.play("back_walk")
		char.char_face_direction = "up"
	elif direction.y > 0:
		charAnims.play("front_walk")
		char.char_face_direction = "down"
	else:
		charAnims.pause()


func _on_player_movement_speed_changed() -> void:
	plrSpeed = char.movement_speed

extends CharacterBody2D
var last_input_time: int = 0
var char = KnightCharacter.new()
var can_attack = true
var special_ability = null

#custom character signals, add or remove as needed
signal health_changed
signal movement_speed_changed
signal character_died
signal character_spawned
signal character_name_changed
signal face_direction_changed

#base player stats, add or remove as needed
@export var max_health = char.max_health
@export var curr_health : int = char.curr_health: #set intercepts whenever curr_health is changed and emits a signal
	set(value):
		curr_health = value
		health_changed.emit()
		#ability to die when under 0 health
		if curr_health <= 0 and char_alive:
			char_alive = false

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

@export var char_face_direction : String = "": 
	set(value):
		char_face_direction = value
		face_direction_changed.emit()
		
@export var username: String = "":
	set(value):
		username = value

		if is_node_ready():
			username_label.text = username
		
@export var animation_direction: Vector2 = Vector2.ZERO

@onready var basic_attack_anim = $white_slash
@onready var player_hurtbox = $Hurtbox
@onready var player_hitbox = $Hitbox
@onready var hitbox_collision = $Hitbox/CollisionShape2D
@onready var health_ui : CanvasLayer = $CanvasLayer
@onready var lobby_id_label: Label = $CanvasLayer/LobbyId
@onready var username_label : Label = $Username

@onready var chat_history: RichTextLabel = $CanvasLayer/ChatPanel/ChatLayout/ChatHistory
@onready var chat_input: LineEdit = $CanvasLayer/ChatPanel/ChatLayout/ChatInput

var is_local_player_chat := false

func _ready() -> void:
	player_hurtbox.damage_received.connect(_on_damage_received)
	username_label.text = username
	var camera = $Camera2D
	
	print("Player name: ", name)
	print("My peer ID: ", multiplayer.get_unique_id())
	print("Is server: ", multiplayer.is_server())

	var is_local_player = (
		not multiplayer.is_server()
		and int(name) == multiplayer.get_unique_id()
	)
	
	
	is_local_player_chat = is_local_player

	if is_local_player_chat:
		chat_input.text_submitted.connect(_on_chat_submitted)
		GameNetwork.chat_message_received.connect(_on_chat_received)
		chat_input.focus_mode = Control.FOCUS_ALL

	
	health_ui.visible = is_local_player

	camera.enabled = is_local_player

	if is_local_player:
		camera.make_current()
		lobby_id_label.text = "Lobby ID: " + GameNetwork.lobby_id
		print("Camera activated for player ", name)

	equip_special_ability()
	
# Called every frame. 'delta' is the elapsed time since the previous frame.

func _process(delta: float) -> void:
	if not int(name) == multiplayer.get_unique_id():
			return
			
	if is_local_player_chat and chat_input.has_focus():
		return
	
	if (Input.is_action_just_pressed("basic_attack") 
		or Input.is_action_just_pressed("basic_ability")) and can_attack:
		if multiplayer.is_server():
			basic_atk.rpc()
		else:
			submit_atk.rpc_id(1)
	
	if Input.is_action_just_pressed("special_ability") and special_ability != null and special_ability.can_use:
		if multiplayer.is_server():
			special_atk.rpc(get_face_vector())
		else:
			submit_special.rpc_id(1)

func equip_special_ability() -> void:
	if special_ability != null:
		special_ability.queue_free()
		special_ability = null
 
	if char.special_ability_scene == null:
		return
 
	special_ability = char.special_ability_scene.instantiate()
	add_child(special_ability)
 

func get_face_vector() -> Vector2:
	if char_face_direction == "up":
		return Vector2.UP
	elif char_face_direction == "down":
		return Vector2.DOWN
	elif char_face_direction == "left":
		return Vector2.LEFT
	else:
		return Vector2.RIGHT

func updateFaceDirection(direction: float):
	if direction < 0: #left
		char_face_direction = "left"
	elif direction > 0 and direction <= 1: #right
		char_face_direction = "right"
	elif direction >= 2 and direction <3: #up
		char_face_direction = "up"
	elif direction > 3 and direction <=4: #down
		char_face_direction = "down"


func _on_white_slash_animation_finished() -> void:
	basic_attack_anim.visible = false
	
	#reset static basic attack visual and hitbox position
	hitbox_collision.position = Vector2.ZERO
	basic_attack_anim.position = Vector2.ZERO
	
	
	# Turn OFF the attack zone when the animation frames end
	if hitbox_collision:
		hitbox_collision.set_deferred("disabled", true)
		hitbox_collision.position = Vector2(0,0)
	
# Receives damage details from any enemy Hitbox when hit

func _on_damage_received(amount: int, dealer: Hitbox) -> void:
	curr_health -= amount

# Handles player death
func _on_character_died() -> void:
	queue_free()

@rpc("any_peer", "call_remote", "reliable")
func submit_atk() -> void:
	#print("reached submit atk")
	if not multiplayer.is_server():
		return

	var sender = multiplayer.get_remote_sender_id()

	if sender != int(name):
		return
	
	basic_atk.rpc()

@rpc("authority", "call_local", "reliable")
func basic_atk() -> void:
	if not can_attack:
		return
	
	can_attack = false
	
	#Attack position based on face direction
	if char_face_direction == "up":
		hitbox_collision.position = Vector2(0, -15)
		basic_attack_anim.position = Vector2(0, -20)
		basic_attack_anim.rotation_degrees = 270
	elif char_face_direction == "down":
		hitbox_collision.position = Vector2(0, 15)
		basic_attack_anim.position = Vector2(0, 20)
		basic_attack_anim.rotation_degrees = 90
	elif char_face_direction == "left":
		hitbox_collision.position = Vector2(-15, 0)
		basic_attack_anim.position = Vector2(-15, 0)
		basic_attack_anim.rotation_degrees = 180
	else:
		hitbox_collision.position = Vector2(15, 0)
		basic_attack_anim.position = Vector2(15, 0)
		basic_attack_anim.rotation_degrees = 0
	
	basic_attack_anim.visible = true
	basic_attack_anim.play("default")
	
	# Turns ON the attack zone at the same time as visual slash
	if hitbox_collision:
		hitbox_collision.set_deferred("disabled", false)
	
	await get_tree().create_timer(1).timeout
	can_attack = true

@rpc("any_peer", "call_remote", "reliable")
func submit_special() -> void:
	if not multiplayer.is_server():
		return
 
	var sender = multiplayer.get_remote_sender_id()
 
	if sender != int(name):
		return
 
	if special_ability == null or not special_ability.can_use:
		return
 
	special_atk.rpc(get_face_vector())
 
@rpc("authority", "call_local", "reliable")
func special_atk(direction: Vector2) -> void:
	if special_ability == null:
		return
 
	special_ability.activate(get_face_vector())

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_local_player_chat:
		return

	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		if not chat_input.has_focus():
			chat_input.grab_focus()
			get_viewport().set_input_as_handled()

func _on_chat_submitted(message: String) -> void:
	if not is_local_player_chat:
		return

	message = message.strip_edges()

	chat_input.clear()
	chat_input.release_focus()

	if message.is_empty():
		return

	if message.length() > GameNetwork.MAX_CHAT_LENGTH:
		_on_chat_received(
			0,
			"system",
			"Message is too long (maximum 200 characters)."
		)
		return

	GameNetwork.submit_chat_message.rpc_id(1, message)

func _on_chat_received(sender_id: int, username: String, message: String) -> void:
	if not is_local_player_chat:
		return

	if sender_id == 0:
		chat_history.add_text("[System] " + message + "\n")
	else:
		chat_history.add_text(
			"[" + username + "] " + message + "\n"
		)

func _exit_tree() -> void:
	if GameNetwork.chat_message_received.is_connected(_on_chat_received):
		GameNetwork.chat_message_received.disconnect(_on_chat_received)

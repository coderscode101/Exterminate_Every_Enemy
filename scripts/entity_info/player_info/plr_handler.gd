extends CharacterBody2D
var last_input_time: int = 0
var char = KnightCharacter.new()
var can_attack = true
var special_ability = null
const BASIC_ATTACK_COOLDOWN: float = 1.0
var basic_cooldown_left: float = 0.0
var ability_cooldown_left: float = 0.0
var ability_cooldown_duration: float = 0.0
@export var heal_amount: int = 5
@export var heal_interval: float = 1.0
@export var heal_delay: float = 5.0

var time_since_damage: float = 0.0
var heal_elapsed: float = 0.0

const RESPAWN_HEALTH_PERCENT: float = 0.5

@export var death_sound_stream: AudioStream = preload("res://assets/music/player_death.wav")
var death_sound_played: bool = false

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

@export var auto_spectate_on_death: bool = true

@export var is_spectating: bool = false:
	set(value):
		if is_spectating == value:
			return

		is_spectating = value

		if is_node_ready():
			_apply_spectator_state()

var spectated_player_id: int = -1

@onready var basic_attack_anim = $white_slash
@onready var player_hurtbox = $Hurtbox
@onready var player_hitbox = $Hitbox
@onready var hitbox_collision = $Hitbox/CollisionShape2D
@onready var health_ui : CanvasLayer = $CanvasLayer
@onready var lobby_id_label: Label = $CanvasLayer/LobbyId
@onready var username_label : Label = $Username

@onready var chat_history: RichTextLabel = $CanvasLayer/ChatPanel/ChatLayout/ChatHistory
@onready var chat_input: LineEdit = $CanvasLayer/ChatPanel/ChatLayout/ChatInput

@onready var announcement_label: Label = \
	$CanvasLayer/DeathAnnouncement/AnnouncementLabel

@onready var announcement_timer: Timer = \
	$CanvasLayer/AnnouncementTimer

@onready var attack_cooldown_bar: ProgressBar = $CanvasLayer/CooldownDisplay/AttackColumn/AttackCooldown
@onready var ability_cooldown_bar: ProgressBar = $CanvasLayer/CooldownDisplay/AbilityColumn/AbilityCooldown
@onready var ability_cooldown_column: VBoxContainer = $CanvasLayer/CooldownDisplay/AbilityColumn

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
	$CanvasLayer/DeathAnnouncement.visible = false

	camera.enabled = is_local_player

	if is_local_player:
		camera.make_current()
		lobby_id_label.text = "Lobby ID: " + GameNetwork.lobby_id
		print("Camera activated for player ", name)
		
		GameNetwork.announcement_received.connect(
			_on_announcement_received
		)
		announcement_timer.timeout.connect(
			_on_announcement_timeout
		)
	character_died.connect(play_death_sound)
	character_spawned.connect(_reset_death_sound)
	equip_special_ability()
	_update_cooldown_display()
	_apply_spectator_state()


# Called every frame. 'delta' is the elapsed time since the previous frame.

func _process(delta: float) -> void:
	basic_cooldown_left = maxf(0.0, basic_cooldown_left - delta)
	ability_cooldown_left = maxf(0.0, ability_cooldown_left - delta)

	if is_local_player_chat:
		_update_cooldown_display()

	if not is_local_player_chat:
		return

	if is_spectating:
		var target = get_parent().get_node_or_null(str(spectated_player_id))

		if (target == null or not target.char_alive or target.is_spectating):
			_update_spectator_camera()

		if chat_input.has_focus():
			return

		if Input.is_action_just_pressed("move_right"):
			_cycle_spectator_target(1)

		elif Input.is_action_just_pressed("move_left"):
			_cycle_spectator_target(-1)

		return

	if not char_alive:
		return

	if chat_input.has_focus():
		return

	if (Input.is_action_just_pressed("basic_attack") 
		or Input.is_action_just_pressed("basic_ability")) and can_attack:
		if multiplayer.is_server():
			basic_atk.rpc()
		else:
			submit_atk.rpc_id(1)
	
	if Input.is_action_just_pressed("special_ability") and special_ability != null and special_ability.can_use:
		var aim := get_aim_vector()
		if multiplayer.is_server():
			special_atk.rpc(aim)
		else:
			submit_special.rpc_id(1, aim)
			
func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return

	if not char_alive or is_spectating:
		return

	if curr_health >= max_health:
		heal_elapsed = 0.0
		return

	time_since_damage += delta

	if time_since_damage < heal_delay:
		return

	heal_elapsed += delta

	if heal_elapsed >= heal_interval:
		heal_elapsed -= heal_interval
		curr_health = mini(curr_health + heal_amount, max_health)
func equip_special_ability() -> void:
	if special_ability != null:
		special_ability.queue_free()
		special_ability = null
 
	if char.special_ability_scene == null:
		return
		
	ability_cooldown_left = 0.0
	ability_cooldown_duration = 0.0
	
	special_ability = char.special_ability_scene.instantiate()
	add_child(special_ability)
	
	ability_cooldown_duration = maxf(0.0, float(special_ability.get("cooldown")))
 

func get_face_vector() -> Vector2:
	if char_face_direction == "up":
		return Vector2.UP
	elif char_face_direction == "down":
		return Vector2.DOWN
	elif char_face_direction == "left":
		return Vector2.LEFT
	else:
		return Vector2.RIGHT

# Direction from the player to the mouse cursor
func get_aim_vector() -> Vector2:
	var aim := get_global_mouse_position() - global_position
	if aim.length() < 1.0:
		return get_face_vector()
	return aim.normalized()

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
	if not multiplayer.is_server():
		return

	if not char_alive:
		return

	if amount <= 0:
		return

	# Restart the healing delay after taking damage
	time_since_damage = 0.0
	heal_elapsed = 0.0

	curr_health -= amount

# Handles player death
func _on_character_died() -> void:
	if not multiplayer.is_server():
		return

	can_attack = false

	if auto_spectate_on_death:
		is_spectating = true

	GameNetwork.announce_player_death(username)

# Brings a dead player back with 50% health
func respawn() -> void:
	if not multiplayer.is_server():
		return
 
	if char_alive:
		return
 
	time_since_damage = 0.0
	heal_elapsed = 0.0
 
	curr_health = int(max_health * RESPAWN_HEALTH_PERCENT)
	char_alive = true
	is_spectating = false
	can_attack = true
 
 
func heal_percent(percent: float) -> void:
	if not multiplayer.is_server() or not char_alive:
		return
 
	curr_health = mini(curr_health + int(max_health * percent), max_health)
 
func _reset_death_sound() -> void:
	death_sound_played = false
	
func play_death_sound() -> void:
	if death_sound_played:
		return
	death_sound_played = true
 
	if death_sound_stream == null:
		return
 
	if is_local_player_chat:
		var own_sound := AudioStreamPlayer.new()
		own_sound.stream = death_sound_stream
		own_sound.finished.connect(own_sound.queue_free)
		get_tree().current_scene.add_child(own_sound)
		own_sound.play()
	else:
		var other_sound := AudioStreamPlayer2D.new()
		other_sound.stream = death_sound_stream
		other_sound.finished.connect(other_sound.queue_free)
		get_tree().current_scene.add_child(other_sound)
		other_sound.global_position = global_position
		other_sound.play()

@rpc("any_peer", "call_remote", "reliable")
func submit_atk() -> void:
	#print("reached submit atk")
	if not multiplayer.is_server():
		return

	var sender = multiplayer.get_remote_sender_id()

	if sender != int(name):
		return
	
	if not char_alive or is_spectating:
		return

	basic_atk.rpc()

@rpc("authority", "call_local", "reliable")
func basic_atk() -> void:
	if not char_alive or is_spectating:
		return
		
	if not can_attack:
		return
	
	can_attack = false
	basic_cooldown_left = BASIC_ATTACK_COOLDOWN
	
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
	
	await get_tree().create_timer(BASIC_ATTACK_COOLDOWN).timeout
	can_attack = char_alive and not is_spectating


@rpc("any_peer", "call_remote", "reliable")
func submit_special(direction: Vector2) -> void:
	if not multiplayer.is_server():
		return
 
	var sender = multiplayer.get_remote_sender_id()
 
	if sender != int(name):
		return

	if not char_alive or is_spectating:
		return

	if special_ability == null or not special_ability.can_use:
		return

	if not direction.is_finite() or direction.length() < 0.1:
		direction = get_face_vector()
 
	special_atk.rpc(direction.normalized())


@rpc("authority", "call_local", "reliable")
func special_atk(direction: Vector2) -> void:
	if not char_alive or is_spectating:
		return
	
	if special_ability == null:
		return
 
	if not special_ability.can_use:
		return

	special_ability.activate(direction)
	ability_cooldown_left = ability_cooldown_duration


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

	chat_history.add_text("[" + username + "] " + message + "\n")

func _exit_tree() -> void:
	if GameNetwork.chat_message_received.is_connected(_on_chat_received):
		GameNetwork.chat_message_received.disconnect(_on_chat_received)
	if GameNetwork.announcement_received.is_connected(_on_announcement_received):
		GameNetwork.announcement_received.disconnect(_on_announcement_received)

func _on_announcement_received(message: String) -> void:
	if not is_local_player_chat:
		return

	announcement_label.text = message
	$CanvasLayer/DeathAnnouncement.visible = true
	announcement_timer.start()


func _on_announcement_timeout() -> void:
	$CanvasLayer/DeathAnnouncement.visible = false
	
func _apply_spectator_state() -> void:
	var character_present := char_alive and not is_spectating

	$AnimatedSprite2D.visible = character_present
	$Username.visible = character_present
	$ProgressBar.visible = character_present

	$white_slash.visible = false

	if not character_present:
		can_attack = false
	else:
		can_attack = true

	if multiplayer.is_server():
		$CollisionShape2D.set_deferred("disabled", not character_present)
		$Hurtbox.set_deferred("monitoring", character_present)
		$Hurtbox/CollisionShape2D.set_deferred("disabled", not character_present)
		$Hitbox/CollisionShape2D.set_deferred("disabled", true)

	if is_local_player_chat:
		_update_spectator_camera()

func _get_spectator_targets() -> Array[Node]:
	var targets: Array[Node] = []

	var players = get_parent()

	for player in players.get_children():
		if player == self:
			continue

		if not player.char_alive:
			continue

		if player.is_spectating:
			continue

		targets.append(player)

	return targets
	
func _watch_player(player: Node) -> void:
	var camera: Camera2D = player.get_node("Camera2D")

	var previous_camera: Camera2D = get_viewport().get_camera_2d()

	if previous_camera != null and previous_camera != camera:
		previous_camera.enabled = false

	camera.enabled = true
	camera.make_current()

	spectated_player_id = int(player.name)
	
func _cycle_spectator_target(direction: int) -> void:
	var targets = _get_spectator_targets()

	if targets.is_empty():
		_clear_spectator_camera()
		return

	var current_index := -1

	for i in range(targets.size()):
		if int(targets[i].name) == spectated_player_id:
			current_index = i
			break

	var next_index: int

	if current_index == -1:
		next_index = 0
	else:
		next_index = posmod(current_index + direction, targets.size())

	_watch_player(targets[next_index])

func _clear_spectator_camera() -> void:
	var previous_camera = get_viewport().get_camera_2d()

	if previous_camera != null and previous_camera != $Camera2D:
		previous_camera.enabled = false

	spectated_player_id = -1

	$Camera2D.enabled = true
	$Camera2D.make_current()
	
func _update_spectator_camera() -> void:
	if not is_local_player_chat:
		return

	if not is_spectating:
		_clear_spectator_camera()
		return

	var targets = _get_spectator_targets()

	if targets.is_empty():
		_clear_spectator_camera()
		return

	for player in targets:
		if int(player.name) == spectated_player_id:
			_watch_player(player)
			return

	_watch_player(targets[0])

func _update_cooldown_display() -> void:
	attack_cooldown_bar.value = 1.0 - basic_cooldown_left / BASIC_ATTACK_COOLDOWN

	ability_cooldown_column.visible = special_ability != null

	if ability_cooldown_duration > 0.0:
		ability_cooldown_bar.value = 1.0 - ability_cooldown_left / ability_cooldown_duration
	else:
		ability_cooldown_bar.value = 1.0

extends CharacterBody2D

var last_input_time: int = 0
var char = PlayerCharacter.create(PlayerCharacter.DEFAULT_CLASS)
var can_attack: bool = true
var kills: int = 0
var damage_dealt: int = 0

# Attack nodes are instanced from the character class (see _apply_class)
var basic_attack = null
var special_ability = null

# The class's AnimatedSprite2D (swapped when the class changes)
var sprite: AnimatedSprite2D

var basic_cooldown_left: float = 0.0
var basic_cooldown_duration: float = 0.0
var ability_cooldown_left: float = 0.0
var ability_cooldown_duration: float = 0.0

@export var heal_amount: int = 5
@export var heal_interval: float = 1.0
@export var heal_delay: float = 10.0

var time_since_damage: float = 0.0
var heal_elapsed: float = 0.0

const RESPAWN_HEALTH_PERCENT: float = 0.5

@export var walk_sound_stream: AudioStream = preload("res://assets/music/walk_steps.wav")
var walk_sound: AudioStreamPlayer2D

@export var death_sound_stream: AudioStream = preload("res://assets/music/player_death.wav")
var death_sound_played: bool = false
@export var respawn_sound_stream: AudioStream = preload("res://assets/music/Respawn sound.mp3")

#custom character signals, add or remove as needed
signal health_changed
signal movement_speed_changed
signal character_died
signal character_spawned
signal character_name_changed
signal face_direction_changed
signal class_changed
signal status_changed(status_name: String, active: bool)

# Which class this player is. Set it on the server; sync it with the
# MultiplayerSynchronizer so every peer swaps sprite/stats/attacks.
@export var class_id: String = PlayerCharacter.DEFAULT_CLASS:
	set(value):
		if class_id == value:
			return
		class_id = value
		if is_node_ready():
			_apply_class()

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

@onready var player_hurtbox = $Hurtbox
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
@onready var attack_cooldown_column: VBoxContainer = $CanvasLayer/CooldownDisplay/AttackColumn
@onready var ability_cooldown_bar: ProgressBar = $CanvasLayer/CooldownDisplay/AbilityColumn/AbilityCooldown
@onready var ability_cooldown_column: VBoxContainer = $CanvasLayer/CooldownDisplay/AbilityColumn

var is_local_player_chat := false

func _ready() -> void:
	add_to_group("players")
	sprite = $AnimatedSprite2D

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

	_apply_class()

	character_died.connect(play_death_sound)
	character_spawned.connect(_reset_death_sound)
	_setup_walk_sound()

	_update_cooldown_display()
	_apply_spectator_state()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	basic_cooldown_left = maxf(0.0, basic_cooldown_left - delta)
	ability_cooldown_left = maxf(0.0, ability_cooldown_left - delta)

	# Animations run on every peer from the synced animation_direction
	if char_alive and not is_spectating:
		_update_animations(animation_direction)

	_update_walk_sound()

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

	# Basic attack: uses the direction the player is facing
	if (Input.is_action_just_pressed("basic_attack")
		or Input.is_action_just_pressed("basic_ability")) \
		and can_attack \
		and basic_attack != null \
		and basic_attack.can_use:

		var face := get_face_vector()
		if multiplayer.is_server():
			basic_atk.rpc(face)
		else:
			submit_atk.rpc_id(1, face)

	# Special ability: uses the mouse aim
	if Input.is_action_just_pressed("special_ability") \
		and can_attack \
		and special_ability != null \
		and special_ability.can_use:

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


# ---------- Class setup ----------

# Swaps stats, sprite and attacks to match class_id
func _apply_class() -> void:
	print("Applying class ", class_id, " to player ", name)
	
	var new_char = PlayerCharacter.create(class_id)
	if new_char == null:
		push_warning("Unknown class_id: " + class_id)
		return

	char = new_char

	max_health = char.max_health
	movement_speed = char.movement_speed

	# Health is server-authoritative; clients get it through sync
	if multiplayer.is_server():
		curr_health = max_health

	_swap_sprite()
	equip_attacks()
	_update_cooldown_display()

	if sprite != null:
		sprite.visible = char_alive and not is_spectating

	class_changed.emit()


func _swap_sprite() -> void:
	if char.animated_sprite == null:
		return

	var new_sprite = char.animated_sprite.instantiate()
	if not new_sprite is AnimatedSprite2D:
		push_warning("Class sprite scene root must be an AnimatedSprite2D")
		new_sprite.free()
		return

	var old := sprite
	var index := -1

	if old != null:
		index = old.get_index()
		new_sprite.position = old.position
		remove_child(old)
		old.queue_free()

	# Same name as before so $AnimatedSprite2D keeps working
	new_sprite.name = "AnimatedSprite2D"
	add_child(new_sprite)
	if index >= 0:
		move_child(new_sprite, index)

	sprite = new_sprite

# ---------- Walking ----------
func _setup_walk_sound() -> void:
	# the headless server has no speakers
	if multiplayer.is_server() or walk_sound_stream == null:
		return

	walk_sound = AudioStreamPlayer2D.new()
	walk_sound.stream = walk_sound_stream
	walk_sound.volume_db = -6.0
	add_child(walk_sound)

	# when the clip ends and the player is still walking, play it again
	walk_sound.finished.connect(_update_walk_sound)


# Starts the walk sound while moving and stops it as soon as the movement ends
func _update_walk_sound() -> void:
	if walk_sound == null:
		return

	if _is_walking():
		if not walk_sound.playing:
			walk_sound.play()
	elif walk_sound.playing:
		walk_sound.stop()


func _is_walking() -> bool:
	if not char_alive or is_spectating:
		return false

	# Your own character: read the keys directly so there is no network delay
	if is_local_player_chat:
		if chat_input.has_focus():
			return false
		return Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO

	# Other players: use the movement the server sends
	return animation_direction != Vector2.ZERO


# ---------- Animations ----------

func _update_animations(direction: Vector2) -> void:
	if sprite == null:
		return

	if direction.x < 0:
		_play_anim("side_walk")
		sprite.flip_h = true
		_set_face("left")
	elif direction.x > 0:
		_play_anim("side_walk")
		sprite.flip_h = false
		_set_face("right")
	elif direction.y < 0:
		_play_anim("back_walk")
		_set_face("up")
	elif direction.y > 0:
		_play_anim("front_walk")
		_set_face("down")
	else:
		sprite.pause()


# Only plays animations the class's sprite actually has
func _play_anim(anim_name: String) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)


func _set_face(dir: String) -> void:
	if char_face_direction != dir:
		char_face_direction = dir


# ---------- Attack setup ----------

func equip_attacks() -> void:
	basic_attack = _instance_attack(char.basic_attack_scene, basic_attack)
	basic_cooldown_left = 0.0
	basic_cooldown_duration = _get_lockout(basic_attack)

	special_ability = _instance_attack(char.special_ability_scene, special_ability)
	ability_cooldown_left = 0.0
	ability_cooldown_duration = _get_lockout(special_ability)


# Kept so existing calls still work
func equip_special_ability() -> void:
	special_ability = _instance_attack(char.special_ability_scene, special_ability)
	ability_cooldown_left = 0.0
	ability_cooldown_duration = _get_lockout(special_ability)


func _instance_attack(scene: PackedScene, old: Node) -> Node:
	if old != null:
		old.queue_free()

	if scene == null:
		return null

	var node := scene.instantiate()
	add_child(node)
	return node


# How long an attack blocks reuse; drives the cooldown bars
func _get_lockout(attack: Node) -> float:
	if attack == null:
		return 0.0
	if attack.has_method("get_lockout"):
		return maxf(0.0, float(attack.get_lockout()))

	var cd = attack.get("cooldown")
	if cd == null:
		return 0.0

	return maxf(0.0, float(cd))


func _cancel_attack(attack: Node) -> void:
	if attack != null and attack.has_method("cancel"):
		attack.cancel()


func _sanitize_direction(direction: Vector2) -> Vector2:
	if not direction.is_finite() or direction.length() < 0.1:
		return get_face_vector()
	return direction.normalized()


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
	elif direction >= 2 and direction < 3: #up
		char_face_direction = "up"
	elif direction > 3 and direction <= 4: #down
		char_face_direction = "down"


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
	if death_sound_played:
		play_respawn_sound()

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

func play_respawn_sound() -> void:
	if multiplayer.is_server() or respawn_sound_stream == null:
		return

	if is_local_player_chat:
		var own_sound := AudioStreamPlayer.new()
		own_sound.stream = respawn_sound_stream
		own_sound.finished.connect(own_sound.queue_free)
		get_tree().current_scene.add_child(own_sound)
		own_sound.play()
	else:
		var other_sound := AudioStreamPlayer2D.new()
		other_sound.stream = respawn_sound_stream
		other_sound.finished.connect(other_sound.queue_free)
		get_tree().current_scene.add_child(other_sound)
		other_sound.global_position = global_position
		other_sound.play()

func set_status_visual(status_name: String, active: bool) -> void:
	if multiplayer.is_server():
		show_status.rpc(status_name, active)


@rpc("authority", "call_local", "reliable")
func show_status(status_name: String, active: bool) -> void:
	status_changed.emit(status_name, active)


# ---------- Basic attack ----------

@rpc("any_peer", "call_remote", "reliable")
func submit_atk(direction: Vector2) -> void:
	if not multiplayer.is_server():
		return

	var sender = multiplayer.get_remote_sender_id()

	if sender != int(name):
		return

	if not char_alive or is_spectating or not can_attack:
		return

	if basic_attack == null or not basic_attack.can_use:
		return

	basic_atk.rpc(_sanitize_direction(direction))


@rpc("authority", "call_local", "reliable")
func basic_atk(direction: Vector2) -> void:
	if not char_alive or is_spectating or not can_attack:
		return

	if basic_attack == null or not basic_attack.can_use:
		return

	basic_attack.activate(direction)
	basic_cooldown_left = basic_cooldown_duration


# ---------- Special ability ----------

@rpc("any_peer", "call_remote", "reliable")
func submit_special(direction: Vector2) -> void:
	if not multiplayer.is_server():
		return

	var sender = multiplayer.get_remote_sender_id()

	if sender != int(name):
		return

	if not char_alive or is_spectating or not can_attack:
		return

	if special_ability == null or not special_ability.can_use:
		return

	special_atk.rpc(_sanitize_direction(direction))


@rpc("authority", "call_local", "reliable")
func special_atk(direction: Vector2) -> void:
	if not char_alive or is_spectating or not can_attack:
		return

	if special_ability == null or not special_ability.can_use:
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

	if sprite != null:
		sprite.visible = character_present

	$Username.visible = character_present
	$ProgressBar.visible = character_present

	# Stop any slash / bolt / fireball that's mid-flight
	if not character_present:
		_cancel_attack(basic_attack)
		_cancel_attack(special_ability)
		can_attack = false
	else:
		can_attack = true

	if multiplayer.is_server():
		$CollisionShape2D.set_deferred("disabled", not character_present)
		$Hurtbox.set_deferred("monitoring", character_present)
		$Hurtbox/CollisionShape2D.set_deferred("disabled", not character_present)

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
	attack_cooldown_column.visible = basic_attack != null

	if basic_cooldown_duration > 0.0:
		attack_cooldown_bar.value = 1.0 - basic_cooldown_left / basic_cooldown_duration
	else:
		attack_cooldown_bar.value = 1.0

	ability_cooldown_column.visible = special_ability != null

	if special_ability is HealingAuraAbility:
		ability_cooldown_bar.value = special_ability.charge_left / special_ability.duration
	elif ability_cooldown_duration > 0.0:
		ability_cooldown_bar.value = 1.0 - ability_cooldown_left / ability_cooldown_duration
	else:
		ability_cooldown_bar.value = 1.0

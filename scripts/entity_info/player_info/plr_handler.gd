extends CharacterBody2D

var last_input_time: int = 0
var char = PlayerCharacter.create(PlayerCharacter.DEFAULT_CLASS)
var can_attack: bool = true
var is_dashing: bool = false
var kills: int = 0
var damage_dealt: int = 0
var heals_given: int = 0

var basic_attack = null
var special_ability = null

var sprite: AnimatedSprite2D

@export var basic_cooldown_left: float = 0.0
var basic_cooldown_duration: float = 0.0
@export var ability_cooldown_left: float = 0.0
var ability_cooldown_duration: float = 0.0

@export var heal_amount: int = 5
@export var heal_interval: float = 1.0
@export var heal_delay: float = 10.0

var time_since_damage: float = 0.0
var heal_elapsed: float = 0.0

const RESPAWN_HEALTH_PERCENT: float = 0.5
const LOBBY_RESPAWN_DELAY: float = 5.0

@export var walk_sound_stream: AudioStream = preload("res://assets/music/walk_steps.wav")
var walk_sound: AudioStreamPlayer2D

@export var death_sound_stream: AudioStream = preload("res://assets/music/player_death.wav")
var death_sound_played: bool = false
@export var respawn_sound_stream: AudioStream = preload("res://assets/music/Respawn sound.mp3")

signal health_changed
signal movement_speed_changed
signal character_died
signal character_spawned
signal character_name_changed
signal face_direction_changed
signal class_changed
signal status_changed(status_name: String, active: bool)

@export var class_id: String = PlayerCharacter.DEFAULT_CLASS:
	set(value):
		if class_id == value:
			return
		class_id = value
		if is_node_ready():
			_apply_class()

@export var max_health = char.max_health:
	set(value):
		if max_health == value:
			return
		max_health = value
		health_changed.emit()

@export var curr_health : int = char.curr_health:
	set(value):
		if curr_health != value:
			curr_health = value
			health_changed.emit()
		if curr_health <= 0 and char_alive:
			char_alive = false

@export var movement_speed : int = char.movement_speed:
	set(value):
		movement_speed = value
		movement_speed_changed.emit()

@export var char_alive : bool = char.char_alive:
	set(value):
		if char_alive == value:
			return
		char_alive = value
		if char_alive:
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
@export var is_selecting_class: bool = false:
	set(value):
		if is_selecting_class == value:
			return

		is_selecting_class = value

		if is_node_ready():
			_apply_spectator_state()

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
@onready var hud_health_bar = $CanvasLayer/ProgressBar
@onready var hud_health_label: Label = $CanvasLayer/Label
@onready var lobby_id_label: Label = $CanvasLayer/LobbyId
@onready var pass_host_button: MenuButton = $CanvasLayer/PassHostButton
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
		pass_host_button.about_to_popup.connect(_populate_host_menu)
		pass_host_button.get_popup().id_pressed.connect(_on_host_transfer_selected)
		GameNetwork.lobby_host_changed.connect(_update_host_menu_visibility)
		_update_host_menu_visibility(GameNetwork.lobby_host_id)
		print("Camera activated for player ", name)

		GameNetwork.announcement_received.connect(
			_on_announcement_received
		)
		announcement_timer.timeout.connect(
			_on_announcement_timeout
		)

	_apply_class(false)

	character_died.connect(play_death_sound)
	character_spawned.connect(_reset_death_sound)
	_setup_walk_sound()

	_apply_spectator_state()


func _process(delta: float) -> void:
	basic_cooldown_left = maxf(0.0, basic_cooldown_left - delta)
	ability_cooldown_left = maxf(0.0, ability_cooldown_left - delta)

	if char_alive and not is_spectating:
		_update_animations(animation_direction)

	_update_walk_sound()

	if not is_local_player_chat:
		return

	if is_spectating:
		if _get_spectated_player() == null:
			_update_spectator_camera()

		if not chat_input.has_focus():
			if Input.is_action_just_pressed("move_right"):
				_cycle_spectator_target(1)
			elif Input.is_action_just_pressed("move_left"):
				_cycle_spectator_target(-1)

		_update_cooldown_display()
		return

	_update_cooldown_display()

	if not char_alive or is_selecting_class:
		return

	if chat_input.has_focus():
		return

	if (Input.is_action_just_pressed("basic_attack")
		or Input.is_action_just_pressed("basic_ability")) \
		and can_attack \
		and basic_attack != null \
		and basic_attack.can_use:

		var aim := get_aim_vector()
		if multiplayer.is_server():
			basic_atk.rpc(aim)
		else:
			submit_atk.rpc_id(1, aim)

	if Input.is_action_just_pressed("special_ability") \
		and can_attack \
		and special_ability != null \
		and special_ability.can_use:

		var aim := get_aim_vector()
		if multiplayer.is_server():
			_dispatch_special(aim)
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
		restore_health(heal_amount)


func _apply_class(reset_cooldowns: bool = true) -> void:
	print("Applying class ", class_id, " to player ", name)
	
	var new_char = PlayerCharacter.create(class_id)
	if new_char == null:
		push_warning("Unknown class_id: " + class_id)
		return

	char = new_char
	_refresh_walk_sound()
	
	max_health = char.max_health
	movement_speed = char.movement_speed

	if multiplayer.is_server():
		curr_health = max_health

	_swap_sprite()
	if reset_cooldowns:
		basic_cooldown_left = 0.0
		ability_cooldown_left = 0.0
	equip_attacks()
	_update_cooldown_display()

	if sprite != null:
		sprite.visible = char_alive and not is_spectating and not is_selecting_class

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

	new_sprite.name = "AnimatedSprite2D"
	add_child(new_sprite)
	if index >= 0:
		move_child(new_sprite, index)

	sprite = new_sprite

# Each class has its own footstep sound (char.walk_sound_stream).
# The exported walk_sound_stream above is only the fallback.
func _class_walk_stream() -> AudioStream:
	if char != null and char.walk_sound_stream != null:
		return char.walk_sound_stream
	return walk_sound_stream


# Called when the class changes: swap the footstep sound
func _refresh_walk_sound() -> void:
	if walk_sound == null:
		return

	var stream: AudioStream = _class_walk_stream()
	if walk_sound.stream == stream:
		return

	walk_sound.stop()
	walk_sound.stream = stream

func _setup_walk_sound() -> void:
	if multiplayer.is_server() or _class_walk_stream() == null:
		return

	walk_sound = AudioStreamPlayer2D.new()
	walk_sound.bus = "SFX"
	walk_sound.stream = _class_walk_stream()
	walk_sound.volume_db = -6.0
	add_child(walk_sound)

	walk_sound.finished.connect(_update_walk_sound)


func _update_walk_sound() -> void:
	if walk_sound == null:
		return

	if _is_walking():
		if not walk_sound.playing:
			walk_sound.play()
	elif walk_sound.playing:
		walk_sound.stop()


func _is_walking() -> bool:
	if not char_alive or is_spectating or is_selecting_class:
		return false

	if is_local_player_chat:
		if chat_input.has_focus():
			return false
		return Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO

	return animation_direction != Vector2.ZERO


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


func _play_anim(anim_name: String) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)


func _set_face(dir: String) -> void:
	if char_face_direction != dir:
		char_face_direction = dir


func equip_attacks() -> void:
	basic_attack = _instance_attack(char.basic_attack_scene, basic_attack)
	basic_cooldown_duration = _get_lockout(basic_attack)

	equip_special_ability()


func equip_special_ability() -> void:
	special_ability = _instance_attack(char.special_ability_scene, special_ability)
	ability_cooldown_duration = _get_lockout(special_ability)
	if special_ability is AuraAbility and not multiplayer.is_server():
		_request_aura_state.call_deferred()


func _request_aura_state() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not special_ability is AuraAbility:
		return
	if not multiplayer.has_multiplayer_peer():
		return
	if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		request_aura_state.rpc_id(1)


func _instance_attack(scene: PackedScene, old: Node) -> Node:
	if old != null:
		old.queue_free()

	if scene == null:
		return null

	var node := scene.instantiate()
	add_child(node)
	return node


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


func get_aim_vector() -> Vector2:
	var aim := get_global_mouse_position() - global_position
	if aim.length() < 1.0:
		return get_face_vector()
	return aim.normalized()


func updateFaceDirection(direction: float):
	if direction < 0:
		char_face_direction = "left"
	elif direction > 0 and direction <= 1:
		char_face_direction = "right"
	elif direction >= 2 and direction < 3:
		char_face_direction = "up"
	elif direction > 3 and direction <= 4:
		char_face_direction = "down"


func _on_damage_received(amount: int, dealer: Hitbox) -> void:
	if not multiplayer.is_server():
		return

	if get_tree().paused:
		return

	if not char_alive:
		return
		
	if is_dashing:
		return
		
	if amount <= 0:
		return

	if dealer.get_parent() is Enemy or dealer.is_in_group("enemy_attacks"):
		amount = maxi(1, roundi(amount * GameNetwork.get_difficulty_multiplier()))

	time_since_damage = 0.0
	heal_elapsed = 0.0

	curr_health -= amount

func _on_character_died() -> void:
	if not multiplayer.is_server():
		return

	if auto_spectate_on_death:
		is_spectating = true

	GameNetwork.announce_player_death(username)

	if get_tree().current_scene.scene_file_path == GameNetwork.LOBBY_SCENE:
		await get_tree().create_timer(LOBBY_RESPAWN_DELAY, false).timeout

		if not is_inside_tree() or is_queued_for_deletion():
			return

		if GameNetwork.round_started or char_alive:
			return

		respawn()
		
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


func restore_health(amount: int) -> int:
	if not multiplayer.is_server() or not char_alive or amount <= 0:
		return 0

	var restored := mini(amount, maxi(0, max_health - curr_health))
	curr_health += restored
	return restored


func heal_percent(percent: float) -> void:
	restore_health(int(max_health * percent))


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
		own_sound.bus = "SFX"
		own_sound.stream = death_sound_stream
		own_sound.finished.connect(own_sound.queue_free)
		get_tree().current_scene.add_child(own_sound)
		own_sound.play()
	else:
		var other_sound := AudioStreamPlayer2D.new()
		other_sound.bus = "SFX"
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
		own_sound.bus = "SFX"
		own_sound.stream = respawn_sound_stream
		own_sound.finished.connect(own_sound.queue_free)
		get_tree().current_scene.add_child(own_sound)
		own_sound.play()
	else:
		var other_sound := AudioStreamPlayer2D.new()
		other_sound.bus = "SFX"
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

	_dispatch_special(_sanitize_direction(direction))


func _dispatch_special(direction: Vector2) -> void:
	if special_ability is AuraAbility:
		special_ability.activate(direction)
	else:
		special_atk.rpc(direction)


@rpc("authority", "call_local", "reliable")
func special_atk(direction: Vector2) -> void:
	if not char_alive or is_spectating or not can_attack:
		return

	if special_ability == null or special_ability is AuraAbility or not special_ability.can_use:
		return

	special_ability.activate(direction)
	ability_cooldown_left = ability_cooldown_duration


@rpc("any_peer", "call_remote", "reliable")
func request_aura_state() -> void:
	if not multiplayer.is_server() or not special_ability is AuraAbility:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender > 1:
		sync_aura_state.rpc_id(sender, special_ability.speed_active, ability_cooldown_left, false)


@rpc("authority", "call_local", "reliable")
func sync_aura_state(speed_active: bool, cooldown_left: float, play_sound: bool) -> void:
	if special_ability is AuraAbility:
		ability_cooldown_left = cooldown_left
		special_ability.apply_mode_change(speed_active, play_sound)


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

	if GameNetwork.lobby_host_changed.is_connected(_update_host_menu_visibility):
		GameNetwork.lobby_host_changed.disconnect(_update_host_menu_visibility)


func _update_host_menu_visibility(host_id: int) -> void:
	pass_host_button.visible = host_id == int(name)
	if not pass_host_button.visible:
		pass_host_button.get_popup().hide()


func _populate_host_menu() -> void:
	var menu := pass_host_button.get_popup()
	menu.clear()
	var connected_peers := multiplayer.get_peers()
	for player in get_parent().get_children():
		var peer_id := int(player.name)
		if player == self or player.is_queued_for_deletion() or not connected_peers.has(peer_id):
			continue
		var display_name: String = player.username.strip_edges()
		menu.add_item(display_name if not display_name.is_empty() else "Player %d" % peer_id, peer_id)

	if menu.item_count == 0:
		menu.add_item("No other players")
		menu.set_item_disabled(0, true)


func _on_host_transfer_selected(peer_id: int) -> void:
	GameNetwork.request_host_transfer.rpc_id(1, peer_id)


func _on_announcement_received(message: String) -> void:
	if not is_local_player_chat:
		return

	announcement_label.text = message
	$CanvasLayer/DeathAnnouncement.visible = true
	announcement_timer.start()


func _on_announcement_timeout() -> void:
	$CanvasLayer/DeathAnnouncement.visible = false


func _apply_spectator_state() -> void:
	var character_present := char_alive and not is_spectating and not is_selecting_class

	if sprite != null:
		sprite.visible = character_present

	$Username.visible = character_present
	$ProgressBar.visible = character_present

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
		_update_cooldown_display()


func _get_spectator_targets() -> Array[Node]:
	var targets: Array[Node] = []

	var players = get_parent()

	for player in players.get_children():
		if player == self or player.is_queued_for_deletion():
			continue

		if not player.char_alive:
			continue

		if player.is_spectating:
			continue

		targets.append(player)

	return targets


func _get_spectated_player() -> Node:
	var player = get_parent().get_node_or_null(str(spectated_player_id))
	if player == null or player.is_queued_for_deletion() or not player.char_alive or player.is_spectating:
		return null
	return player


func _watch_player(player: Node) -> void:
	var camera: Camera2D = player.get_node("Camera2D")

	var previous_camera: Camera2D = get_viewport().get_camera_2d()

	if previous_camera != null and previous_camera != camera:
		previous_camera.enabled = false

	camera.enabled = true
	camera.make_current()

	spectated_player_id = int(player.name)
	_set_hud_health_source(player)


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
	_set_hud_health_source(null if is_spectating else self)


func _set_hud_health_source(player: Node) -> void:
	hud_health_bar.set_health_source(player)
	hud_health_bar.visible = player != null
	hud_health_label.visible = player != null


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
	var player = _get_spectated_player() if is_spectating else self
	attack_cooldown_column.visible = player != null and player.basic_attack != null
	ability_cooldown_column.visible = player != null and player.special_ability != null

	if player == null:
		return

	if player.basic_cooldown_duration > 0.0:
		attack_cooldown_bar.value = 1.0 - player.basic_cooldown_left / player.basic_cooldown_duration
	else:
		attack_cooldown_bar.value = 1.0

	if player.ability_cooldown_duration > 0.0:
		ability_cooldown_bar.value = 1.0 - player.ability_cooldown_left / player.ability_cooldown_duration
	else:
		ability_cooldown_bar.value = 1.0
		

@rpc("authority", "call_local", "reliable")
func spawn_poison_trail(from: Vector2, to: Vector2, duration: float, tick_damage: int, interval: float, width: float) -> void:
	var trail := PoisonTrail.new()
	trail.setup(from, to, duration, tick_damage, interval, width)
	get_tree().current_scene.add_child(trail)

extends Node

const INPUT_TIMEOUT_MS: int = 250
const MOVING_INPUT_HEARTBEAT_MS: int = 100
const IDLE_INPUT_HEARTBEAT_MS: int = 1000
const NETWORK_SNAP_DISTANCE_SQUARED: float = 96.0 * 96.0

var char: CharacterBody2D

var server_input: Vector2 = Vector2.ZERO
var last_input_time: int = 0
var last_sent_direction: Vector2 = Vector2.ZERO
var last_sent_input_time: int = -IDLE_INPUT_HEARTBEAT_MS

var snapshot_position: Vector2
var interpolation_origin: Vector2
var interpolation_progress: float = 1.0
var was_inactive: bool = false

@onready var chat_input: LineEdit = $"../CanvasLayer/ChatPanel/ChatLayout/ChatInput"
@onready var synchronizer: MultiplayerSynchronizer = $"../MultiplayerSynchronizer"


func _ready() -> void:
	char = get_parent() as CharacterBody2D
	set_process(not multiplayer.is_server())
	if not multiplayer.is_server():
		snapshot_position = char.position
		interpolation_origin = char.position
		synchronizer.synchronized.connect(_on_synchronized)


func _on_synchronized() -> void:
	var received_position := char.position
	var distance_squared := snapshot_position.distance_squared_to(received_position)
	var snap := distance_squared > NETWORK_SNAP_DISTANCE_SQUARED
	if snap or not char.char_alive or char.is_spectating or char.is_selecting_class:
		snapshot_position = received_position
		interpolation_progress = 1.0
		return

	char.position = interpolation_origin.lerp(snapshot_position, interpolation_progress)
	if received_position.is_equal_approx(snapshot_position):
		return
	interpolation_origin = char.position
	snapshot_position = received_position
	interpolation_progress = 0.0


func _process(delta: float) -> void:
	var inactive: bool = not char.char_alive or char.is_spectating or char.is_selecting_class
	if inactive or was_inactive:
		char.position = snapshot_position
		interpolation_progress = 1.0
		was_inactive = inactive
		return
	if interpolation_progress < 1.0:
		var duration := maxf(synchronizer.replication_interval, 0.001)
		interpolation_progress = minf(1.0, interpolation_progress + delta / duration)
		char.position = interpolation_origin.lerp(snapshot_position, interpolation_progress)


func _physics_process(_delta: float) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if multiplayer.is_server():
		_server_move()
	else:
		_client_send_input()


func _server_move() -> void:
	if not char.char_alive or char.is_spectating or char.is_selecting_class or char.is_dashing:
		server_input = Vector2.ZERO
		char.velocity = Vector2.ZERO
		char.animation_direction = Vector2.ZERO
		return

	if Time.get_ticks_msec() - last_input_time > INPUT_TIMEOUT_MS:
		server_input = Vector2.ZERO

	var speed_multiplier := 1.0
	if not server_input.is_zero_approx() and get_tree().has_group("speed_auras"):
		for aura: AuraAbility in get_tree().get_nodes_in_group("speed_auras"):
			speed_multiplier = maxf(speed_multiplier, aura.speed_multiplier_for(char))
	char.velocity = server_input * char.movement_speed * speed_multiplier
	char.move_and_slide()

	char.animation_direction = server_input


func _client_send_input() -> void:
	if int(char.name) != multiplayer.get_unique_id():
		return

	if not char.char_alive or char.is_spectating or char.is_selecting_class:
		last_sent_direction = Vector2.ZERO
		last_sent_input_time = -IDLE_INPUT_HEARTBEAT_MS
		return

	var direction := Vector2.ZERO
	if not chat_input.has_focus():
		direction = Input.get_vector(
			"move_left",
			"move_right",
			"move_up",
			"move_down"
		)

	var now := Time.get_ticks_msec()
	var heartbeat_ms := MOVING_INPUT_HEARTBEAT_MS
	if direction.is_zero_approx():
		heartbeat_ms = IDLE_INPUT_HEARTBEAT_MS
	var direction_changed := not direction.is_equal_approx(last_sent_direction)
	if not direction_changed and now - last_sent_input_time < heartbeat_ms:
		return
	if rpc_id(1, &"submit_input", direction) != OK:
		return
	last_sent_direction = direction
	last_sent_input_time = now


@rpc("any_peer", "call_remote", "unreliable_ordered")
func submit_input(direction: Vector2) -> void:
	if not multiplayer.is_server():
		return

	var sender = multiplayer.get_remote_sender_id()

	if sender != int(char.name):
		return

	if not char.char_alive or char.is_spectating or char.is_selecting_class or char.is_dashing:
		server_input = Vector2.ZERO
		return

	last_input_time = Time.get_ticks_msec()
	server_input = direction.limit_length(1.0)


func _on_player_movement_speed_changed() -> void:
	pass

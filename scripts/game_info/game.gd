
extends Node2D

const PLAYER_SCENE : Resource = preload("res://scenes/player.tscn")
const MAX_SPAWN_ATTEMPTS := 10

@onready var players = $Players

var spawn_request_running := false
@onready var start_round_button: Button = get_node_or_null("CanvasLayer/StartRoundButton") as Button

var start_round_requested := false


func _ready() -> void:
	print("CURRENT SCENE: ", scene_file_path)
	print("SCENE NODE: ", name)
	print("BUTTON EXISTS: ", start_round_button != null)

	if start_round_button == null:
		push_error("StartRoundButton missing from running scene!")
	else:
		start_round_button.hide()
		start_round_button.disabled = true

	multiplayer.connected_to_server.connect(_on_connected_to_server)
	$MultiplayerSpawner.spawned.connect(_on_replication_spawned)

	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		request_spawn_until_present()
		
func _on_replication_spawned(player: Node) -> void:
	print("MultiplayerSpawner created player ", player.name, " on peer ", multiplayer.get_unique_id())


func _on_connected_to_server() -> void:
	print("Successfully connected to lobby! Local peer: ", multiplayer.get_unique_id())
	request_spawn_until_present()


func request_spawn_until_present() -> void:
	if spawn_request_running:
		return
	spawn_request_running = true

	for attempt in range(MAX_SPAWN_ATTEMPTS):
		if not is_inside_tree() or not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
			spawn_request_running = false
			return

		var local_id = multiplayer.get_unique_id()
		
		if local_id > 1 and players.has_node(str(local_id)):
			print("Local player successfully spawned: ", local_id)
			GameNetwork.submit_username.rpc_id(1,GameNetwork.username)
			spawn_request_running = false
			return

		print("Requesting player spawn for peer ", local_id, " (attempt ", attempt + 1, ")")
		GameNetwork.player_game_ready.rpc_id(1)
		await get_tree().create_timer(1.0).timeout

	spawn_request_running = false
	push_error("Player did not replicate after %d requests. Inspect server logs and client MultiplayerSpawner errors." % MAX_SPAWN_ATTEMPTS)


func spawn_player(peer_id: int) -> bool:
	if not multiplayer.is_server():
		return false

	var player_name = str(peer_id)

	if players.has_node(player_name):
		return true

	var player = PLAYER_SCENE.instantiate()
	player.name = player_name

	player.position = Vector2(
		-12 + players.get_child_count() * 24,
		-48
	)
	
	players.add_child(player)

	print("Spawned player: ", peer_id)
	return true

func _process(_delta: float) -> void:
	if multiplayer.is_server():
		return
	if start_round_button == null:
		return
	
	var is_host: bool = (
	multiplayer.has_multiplayer_peer()
	and GameNetwork.lobby_host_id > 1
	and multiplayer.get_unique_id() == GameNetwork.lobby_host_id
	)

	var can_start: bool = (
	is_host
	and not GameNetwork.round_started
	and not start_round_requested
	)

	start_round_button.visible = can_start
	start_round_button.disabled = not can_start

	if Input.is_action_just_pressed("ui_accept"):
		print("MY PEER ID: ", multiplayer.get_unique_id())

		for player in $Players.get_children():
			print(
				"PLAYER NODE: ", player.name,
				" MATCHES ME: ",
				player.name == str(multiplayer.get_unique_id())
			)
			
func remove_player(peer_id: int) -> void:
	if not multiplayer.is_server():
		return

	var player = players.get_node_or_null(str(peer_id))

	if player:
		player.queue_free()


func _on_start_round_button_pressed() -> void:
	if start_round_requested:
		return

	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		return

	if multiplayer.get_unique_id() != GameNetwork.lobby_host_id:
		return

	start_round_requested = true

	start_round_button.disabled = true
	start_round_button.hide()

	GameNetwork.request_start_round.rpc_id(1)

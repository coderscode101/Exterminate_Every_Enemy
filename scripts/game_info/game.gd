extends Node2D

const PLAYER_SCENE : Resource = preload("res://scenes/player.tscn")
const MAX_SPAWN_ATTEMPTS := 10

@onready var players = $Players
@onready var class_selection_screen = get_node_or_null("ClassSelectionScreen")
@onready var class_selection = get_node_or_null("ClassSelectionScreen/ClassSelection")

var spawn_request_running := false
var selected_class_id: String = ""
var connected_to_lobby: bool = false
@onready var start_round_button: Button = get_node_or_null("CanvasLayer/StartRoundButton") as Button

var start_round_requested := false


func _ready() -> void:
	print("CURRENT SCENE: ", scene_file_path)
	print("SCENE NODE: ", name)

	if start_round_button != null:
		start_round_button.hide()
		start_round_button.disabled = true

	multiplayer.connected_to_server.connect(_on_connected_to_server)
	$MultiplayerSpawner.spawned.connect(_on_replication_spawned)

	if GameNetwork.running_dedicated_server:
		if class_selection_screen != null:
			class_selection_screen.hide()
		return

	if class_selection_screen == null:
		if scene_file_path == GameNetwork.ROUND_GAME_SCENE:
			call_deferred("request_spawn_until_present", true)
		return

	class_selection_screen.show()
	class_selection.class_selected.connect(_on_class_selected)


func _on_class_selected(class_id: String) -> void:
	if not selected_class_id.is_empty():
		return

	selected_class_id = class_id
	GameNetwork.selected_class_id = class_id
	
	print("Class selected: ", selected_class_id)

	if connected_to_lobby:
		GameNetwork.register_player_class.rpc_id(1, class_id)
		request_spawn_until_present()

func _on_replication_spawned(player: Node) -> void:
	print("MultiplayerSpawner created player ", player.name)

	if GameNetwork.running_dedicated_server:
		return

	if player.name == str(multiplayer.get_unique_id()):
		print("Player spawned!")

		if class_selection_screen != null:
			class_selection_screen.hide()


func _on_connected_to_server() -> void:
	connected_to_lobby = true

	print("Successfully connected to lobby! Local peer: ", multiplayer.get_unique_id())

	if scene_file_path == GameNetwork.ROUND_GAME_SCENE:
		request_spawn_until_present(true)
	elif not selected_class_id.is_empty():
		GameNetwork.register_player_class.rpc_id(1, selected_class_id)
		request_spawn_until_present()
	

func request_spawn_until_present(skip_selection: bool = false) -> void:
	if not skip_selection:
		if selected_class_id.is_empty() or not connected_to_lobby:
			return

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
			GameNetwork.submit_username.rpc_id(1, GameNetwork.username)
			spawn_request_running = false
			return

		print("Requesting player spawn for peer ", local_id, " (attempt ", attempt + 1, ")")

		# Send the chosen class first so the server has it before spawning
		if not selected_class_id.is_empty():
			GameNetwork.submit_class.rpc_id(1, selected_class_id)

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

	# Use the class this peer picked (falls back to the default)
	player.class_id = GameNetwork.player_classes.get(peer_id, PlayerCharacter.DEFAULT_CLASS)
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

	var can_show: bool = (
		is_host
		and players.has_node(str(multiplayer.get_unique_id()))
		and (class_selection_screen == null or not class_selection_screen.visible)
		and not GameNetwork.round_started
		and not start_round_requested
	)

	var can_start: bool = (
		can_show
		and GameNetwork.all_players_in_lobby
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

	if not GameNetwork.all_players_in_lobby:
		return

	start_round_requested = true

	start_round_button.disabled = true
	start_round_button.hide()

	GameNetwork.request_start_round.rpc_id(1)


extends Node2D

const PLAYER_SCENE : Resource = preload("res://scenes/player.tscn")
const MAX_SPAWN_ATTEMPTS := 10

@onready var players = $Players
@onready var game_result_panel: PanelContainer = $CanvasLayer/GameResultPanel
var spawn_request_running := false
var result_shown: bool = false
var start_round_requested := false
@onready var result_label: Label = $CanvasLayer/GameResultPanel/VBoxContainer/ResultLabel
@onready var round_manager: RoundManager = $RoundManager


func _ready() -> void:
	game_result_panel.hide()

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
	
	var selected_class = GameNetwork.player_classes.get(peer_id, PlayerCharacter.DEFAULT_CLASS)
	player.class_id = selected_class

	player.position = Vector2(-12 + players.get_child_count() * 24,-48)

	players.add_child(player)

	print("Spawned player: ", peer_id)
	return true
	
func _process(_delta: float) -> void:
	if result_shown:
		return

	if round_manager.game_won:
		show_game_result(true)
		
		
func remove_player(peer_id: int) -> void:
	if not multiplayer.is_server():
		return

	var player = players.get_node_or_null(str(peer_id))

	if player:
		player.queue_free()


func show_game_result(victory: bool) -> void:
	if result_shown:
		return

	result_shown = true
	game_result_panel.show()

	if victory:
		result_label.text = "VICTORY!"
		print("Game Victory!")
	else:
		result_label.text = "GAME LOST!"
		print("Game Lost!")

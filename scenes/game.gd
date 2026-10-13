
extends Node2D

const PLAYER_SCENE = preload("res://scenes/player.tscn")

@onready var players = $Players


func _ready() -> void:
	if not multiplayer.is_server():
		await get_tree().process_frame
		GameNetwork.player_game_ready.rpc_id(1)


func spawn_player(peer_id: int) -> void:
	if not multiplayer.is_server():
		return

	var player_name = str(peer_id)

	if players.has_node(player_name):
		return

	var player = PLAYER_SCENE.instantiate()
	player.name = player_name

	player.position = Vector2(
		-12 + players.get_child_count() * 24,
		-48
	)
	
	players.add_child(player)

	print("Spawned player: ", peer_id)

func _process(_delta: float) -> void:
	if multiplayer.is_server():
		return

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

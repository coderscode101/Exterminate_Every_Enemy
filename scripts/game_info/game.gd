
extends Node2D

const PLAYER_SCENE : Resource = preload("res://scenes/player.tscn")
const SLIME_SCENE : Resource = preload("res://scenes/big_slime.tscn")
const ZOMBIE_SCENE : Resource = preload("res://scenes/zombie.tscn")

@onready var players = $Players
@onready var enemies = $Enemies
@onready var enemy_spawner: MultiplayerSpawner = $EnemySpawner

var spawn_request_running := false
const MAX_SPAWN_ATTEMPTS := 10


func _ready() -> void:
	enemy_spawner.spawn_function = create_enemy

	multiplayer.connected_to_server.connect(_on_connected_to_server)
	$MultiplayerSpawner.spawned.connect(_on_replication_spawned)

	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		request_spawn_until_present()

	if multiplayer.multiplayer_peer is WebSocketMultiplayerPeer and multiplayer.is_server():
		spawn_big_slime()
		spawn_zombie()
	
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

func spawn_big_slime() -> void:
	if not multiplayer.is_server():
		return

	if not multiplayer.multiplayer_peer is WebSocketMultiplayerPeer:
		return

	enemy_spawner.spawn({
		"type" : "slime",
		"size": BigSlime.SlimeSize.BIG,
		"position": Vector2(50, 0)
	})

func spawn_zombie() -> void:
	if not multiplayer.is_server():
		return

	enemy_spawner.spawn({
		"type": "zombie",
		"position": Vector2(200, 100)
	})

func create_enemy(data: Dictionary) -> Node:
	var enemy: Enemy

	match data["type"]:
		"slime":
			var slime: BigSlime = SLIME_SCENE.instantiate()
			slime.slime_size = data["size"]
			enemy = slime

		"zombie":
			enemy = ZOMBIE_SCENE.instantiate()

		_:
			push_error("Unknown enemy type")
			return null

	enemy.position = data["position"]

	return enemy

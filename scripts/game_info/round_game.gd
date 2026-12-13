
extends Node2D

const PLAYER_SCENE : Resource = preload("res://scenes/player.tscn")
const MAX_SPAWN_ATTEMPTS := 10

@onready var players = $Players
@onready var round_manager: RoundManager = $RoundManager
@onready var battle_music: AudioStreamPlayer2D = $AudioStreamPlayer2D
# Battle RPG Theme by Cleyton Kauffman (CC0), https://opengameart.org/content/boss-battle-theme
@onready var boss_music: AudioStreamPlayer2D = $BossMusic
@onready var result_panel: Control = $CanvasLayer/GameResultPanel
var spawn_request_running := false
var start_round_requested := false


func _ready() -> void:
	get_tree().paused = false
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	$MultiplayerSpawner.spawned.connect(_on_replication_spawned)

	if not GameNetwork.running_dedicated_server:
		round_manager.boss_round_changed.connect(_update_round_music)
		result_panel.visibility_changed.connect(_update_round_music)
		_update_round_music()

	if multiplayer.get_peers().has(1):
		request_spawn_until_present()
	

func _update_round_music() -> void:
	if not is_inside_tree():
		return

	var boss_active := round_manager.boss_round_active and not result_panel.visible
	if boss_active == boss_music.playing:
		return

	battle_music.stream_paused = boss_active
	if boss_active:
		boss_music.play()
	else:
		boss_music.stop()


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

	var rejoin_state: Dictionary = GameNetwork.get_rejoin_state(peer_id)
	if not rejoin_state.is_empty():
		player.username = rejoin_state["username"]
		player.position = rejoin_state["position"]
		player.kills = rejoin_state["kills"]
		player.damage_dealt = rejoin_state["damage_dealt"]
		player.heals_given = rejoin_state["heals_given"]
		player.set_block_signals(true)
		player.char_alive = rejoin_state["char_alive"]
		player.is_spectating = rejoin_state["is_spectating"]
		player.set_block_signals(false)

	players.add_child(player)
	if not rejoin_state.is_empty():
		player.curr_health = rejoin_state["curr_health"]
		if not player.char_alive:
			var previous_peer_id: int = rejoin_state["peer_id"]
			var round_already_revived: bool = (
				round_manager.current_round >= rejoin_state["round"]
				and not round_manager.died_this_round.has(previous_peer_id)
			)
			if round_already_revived:
				player.respawn()
			else:
				round_manager.died_this_round.erase(previous_peer_id)
				round_manager.died_this_round.append(peer_id)

	if round_manager.boss_round_active and multiplayer.get_peers().has(peer_id):
		round_manager.sync_boss_round.rpc_id(peer_id, true)

	print("Spawned player: ", peer_id)
	return true


func get_player_rejoin_state(peer_id: int) -> Dictionary:
	var player = players.get_node_or_null(str(peer_id))
	if player == null:
		return {}

	return {
		"peer_id": peer_id,
		"username": player.username,
		"position": player.position,
		"kills": player.kills,
		"damage_dealt": player.damage_dealt,
		"heals_given": player.heals_given,
		"curr_health": player.curr_health,
		"char_alive": player.char_alive,
		"is_spectating": player.is_spectating,
		"round": round_manager.last_round_started
	}


func remove_player(peer_id: int) -> void:
	if not multiplayer.is_server():
		return

	var player = players.get_node_or_null(str(peer_id))

	if player:
		player.queue_free()

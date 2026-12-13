
extends Node
const LOBBY_SCENE := "res://scenes/game.tscn"
const ROUND_GAME_SCENE := "res://scenes/round_game.tscn"
var lobby_host_id: int = 0
var round_started: bool = false
var game_paused: bool = false
var selected_difficulty: int = 1
var selected_class_id: String = ""

signal chat_message_received(sender_id: int, username: String, message: String)
signal announcement_received(message: String)

const MAX_CHAT_LENGTH := 200
const CHAT_COOLDOWN_MS := 500
const BOSS_DEATH_MSEC_DURATION := 5000

# peer_id -> class_id (server only)
var player_classes: Dictionary = {}


const DEATH_MESSAGES: Array[String] = [
	"has died!",
	"could not keep living!",
	"was unprepared for battle!",
	"met an unfortunate end!",
	"fell in battle!",
	"ran out of luck!",
	"went back to playing league"
]

var chat_filter = preload("res://scripts/game_info/bad_words_filter.gd").new()
var last_chat_times: Dictionary = {}
var boss_death_msec_end := 0


var lobby_token: String = ""
var server_ip: String = "exterminateeveryenemy.online"

var active_players: Dictionary = {}
var shutting_down := false
var joining_lobby := false
var lobby_id: String = ""
var username : String = ""
var running_dedicated_server: bool = false
var all_players_in_lobby: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)


func connect_to_lobby(ip: String, port: int) -> void:
	if joining_lobby:
		return
	joining_lobby = true
	lobby_id = str(port)
	lobby_host_id = 0
	round_started = false
	
	
	var scene_error = get_tree().change_scene_to_file(LOBBY_SCENE)
	if scene_error != OK:
		joining_lobby = false
		push_error("Could not load game scene: %s" % scene_error)
		return

	await get_tree().scene_changed
	var game = get_tree().current_scene
	if game == null or not game.has_node("MultiplayerSpawner"):
		joining_lobby = false
		push_error("Game scene loaded without MultiplayerSpawner")
		get_tree().change_scene_to_file("res://scenes/client_menu.tscn")
		return

	print("Game scene and MultiplayerSpawner ready; connecting to ", ip, ":", port)
	var ws_peer = WebSocketMultiplayerPeer.new()
	var error = ws_peer.create_client("wss://" + ip + "/ws/" + str(port) + "/")
	if error != OK:
		joining_lobby = false
		push_error("Could not initiate WebSocket connection: %s" % error)
		get_tree().change_scene_to_file("res://scenes/client_menu.tscn")
		return

	multiplayer.multiplayer_peer = ws_peer
	joining_lobby = false
	print("Connecting to lobby on port ", port)


func _on_connection_failed() -> void:
	print("Could not connect to lobby.")
	_return_to_menu()


func _on_server_disconnected() -> void:
	print("Disconnected from lobby server.")
	_return_to_menu()


func _return_to_menu() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	joining_lobby = false
	get_tree().call_deferred("change_scene_to_file", "res://scenes/client_menu.tscn")


func set_server_lobby(token: String) -> void:
	lobby_token = token
	active_players.clear()
	last_chat_times.clear()
	shutting_down = false

	lobby_host_id = 0
	round_started = false
	all_players_in_lobby = false
	
	

@rpc("any_peer", "call_remote", "reliable")
func player_game_ready() -> void:
	if not multiplayer.is_server():
		return

	var peer_id: int = multiplayer.get_remote_sender_id()

	print("Spawn request received from peer ", peer_id)

	if peer_id <= 1 or not multiplayer.get_peers().has(peer_id):
		return

	# Assign first ready player as provisional host
	if lobby_host_id == 0 and not round_started:
		lobby_host_id = peer_id
		print("Lobby host assigned: ", lobby_host_id)
		sync_lobby_host.rpc(lobby_host_id)
	else:
		sync_lobby_host.rpc_id(peer_id, lobby_host_id)

	set_difficulty.rpc_id(peer_id, selected_difficulty)

	var game = get_tree().current_scene
	

	if game == null or not game.has_method("spawn_player"):
		push_warning("Spawn requested before server game scene was ready")
		return

	if active_players.has(peer_id) and game.get_node_or_null("Players/" + str(peer_id)):
		return

	if game.spawn_player(peer_id):
		active_players[peer_id] = true
		update_lobby_status()


@rpc("authority", "call_remote", "reliable")
func sync_lobby_host(host_id: int) -> void:
	lobby_host_id = host_id

	print("Lobby host updated: ", lobby_host_id)
	print("My peer ID: ", multiplayer.get_unique_id())



@rpc("any_peer","call_remote","reliable")
func submit_username(username : String) -> void:
	print("Trying to change username")
	if not multiplayer.is_server():
		return
	
	var peer_id = multiplayer.get_remote_sender_id()
	
	if peer_id <= 1 or not multiplayer.get_peers().has(peer_id):
		return
	
	var game = get_tree().current_scene
	
	if game == null:
		return
	
	var player = game.get_node_or_null("Players/" + str(peer_id))
	
	if player == null:
		print("Player not found ", peer_id)
		return
	
	player.username = username

func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return

	active_players.erase(peer_id)
	last_chat_times.erase(peer_id)
	update_lobby_status()

	var game = get_tree().current_scene

	if game and game.has_method("remove_player"):
		game.remove_player(peer_id)

	if multiplayer.get_peers().is_empty() and not shutting_down:
		shutting_down = true
		close_empty_lobby()


func close_empty_lobby() -> void:
	if lobby_token.is_empty():
		return

	var game = get_tree().current_scene
	if game:
		var results = game.get_node_or_null("MatchResultController")
		if results and results.saving_win:
			await results.win_save_finished

	var http = HTTPRequest.new()
	add_child(http)

	var url = (
		"https://" + server_ip
		+ "/php_files/matchmaker.php?action=close_lobby&token="
		+ lobby_token.uri_encode()
	)

	var error = http.request(url)

	if error == OK:
		var result = await http.request_completed
		print("Lobby cleanup HTTP result: ", result[1])
	else:
		print("Could not start lobby cleanup: ", error)

	http.queue_free()
	get_tree().quit()
	

# Called by a client when they submit a chat message.
@rpc("any_peer", "call_remote", "reliable")
func submit_chat_message(message: String) -> void:
	
	if not multiplayer.is_server():
		return

	var sender_id = multiplayer.get_remote_sender_id()

	if sender_id <= 1:
		return

	if not multiplayer.get_peers().has(sender_id):
		return

	if not active_players.has(sender_id):
		return
		
	var game = get_tree().current_scene
	
	if game == null:
		return
	
	var player = game.get_node_or_null("Players/" + str(sender_id))
	
	if player == null:
		print("Player not found ", sender_id)
		return
	
	var player_username = player.username

	message = message.strip_edges()

	if message.is_empty():
		return

	if message.length() > MAX_CHAT_LENGTH:
		return

	var current_time = Time.get_ticks_msec()
	var previous_time = int(last_chat_times.get(sender_id, 0))

	if current_time - previous_time < CHAT_COOLDOWN_MS:
		return

	last_chat_times[sender_id] = current_time

	if not chat_filter.is_word_ok(message):
		send_chat_error.rpc_id(
			sender_id,
			"Message blocked by chat filter."
		)
		return

	receive_chat_message.rpc(sender_id, player_username, message)


@rpc("authority", "call_remote", "reliable")
func receive_chat_message(sender_id: int, username: String, message: String) -> void:
	chat_message_received.emit(sender_id, username, message)

@rpc("authority", "call_remote", "reliable")
func send_chat_error(error_message: String) -> void:
	chat_message_received.emit(0, "System", error_message)
	
func announce(message: String, also_send_to_chat: bool = true, sender_name: String = "System") -> void:
	if not multiplayer.is_server():
		return

	receive_announcement.rpc(message)

	if also_send_to_chat:
		receive_chat_message.rpc(0, sender_name, message)


func announce_boss_death(message: String, boss_name: String) -> void:
	if not multiplayer.is_server():
		return

	boss_death_msec_end = Time.get_ticks_msec() + BOSS_DEATH_MSEC_DURATION
	announce(message, true, boss_name)


func get_boss_death_banner_time_left() -> float:
	return maxf(0.0, (boss_death_msec_end - Time.get_ticks_msec()) / 1000.0)


@rpc("authority", "call_local", "reliable")
func receive_announcement(message: String) -> void:
	announcement_received.emit(message)
	
func announce_player_death(player_username: String) -> void:
	if not multiplayer.is_server():
		return

	var display_name = player_username.strip_edges()

	if display_name.is_empty():
		display_name = "A player"

	var message = display_name + " " + DEATH_MESSAGES.pick_random()

	announce(message, true)



@rpc("any_peer", "call_remote", "reliable")
func request_start_round() -> void:
	if not multiplayer.is_server():
		return

	var sender_id: int = multiplayer.get_remote_sender_id()

	# Only the host can start
	if sender_id != lobby_host_id:
		print("Start Round denied for peer ", sender_id)
		return

	if not everyone_in_lobby():
		print("Cannot start: A player is still selecting a class.")
		return

	# Prevent starting twice
	if round_started:
		return

	if not multiplayer.get_peers().has(sender_id):
		return

	round_started = true

	print("Host started the game!")

	load_round_scene.rpc()

@rpc("any_peer", "call_remote", "reliable")
func request_play_again(back_to_lobby: bool) -> void:
	if not multiplayer.is_server():
		return

	var sender_id: int = multiplayer.get_remote_sender_id()

	# Only the original lobby host can replay
	if sender_id != lobby_host_id:
		return

	if not round_started:
		return

	var game = get_tree().current_scene

	if game == null or game.scene_file_path != ROUND_GAME_SCENE:
		return

	var result_panel = game.get_node_or_null(
        "CanvasLayer/GameResultPanel"
	)

	# Only allow replay when the match has ended
	if result_panel == null or not result_panel.visible:
		return

	if back_to_lobby:
		load_lobby_scene.rpc()
	else:
		load_round_scene.rpc()


@rpc("authority", "call_local", "reliable")
func load_lobby_scene() -> void:
	round_started = false
	active_players.clear()
	all_players_in_lobby = false
	get_tree().paused = false

	var error = get_tree().change_scene_to_file(LOBBY_SCENE)
	if error != OK:
		push_error("Failed to load lobby")


@rpc("authority", "call_local", "reliable")
func load_round_scene() -> void:
	round_started = true

	# Unpause before loading the new match
	get_tree().paused = false

	print("Loading round game on peer ", multiplayer.get_unique_id())

	var error = get_tree().change_scene_to_file(
		ROUND_GAME_SCENE
	)

	if error != OK:
		push_error("Failed to load round game")
		
func _on_peer_connected(peer_id: int) -> void:
	if not multiplayer.is_server() or round_started:
		return

	update_lobby_status()


func everyone_in_lobby() -> bool:
	var peers = multiplayer.get_peers()

	if peers.is_empty():
		return false

	for peer_id in peers:
		if not active_players.has(peer_id):
			return false

	return true

func update_lobby_status() -> void:
	if not multiplayer.is_server():
		return

	all_players_in_lobby = everyone_in_lobby()
	sync_lobby_status.rpc(all_players_in_lobby)

@rpc("authority", "call_remote", "reliable")
func sync_lobby_status(status: bool) -> void:
	all_players_in_lobby = status


@rpc("any_peer", "call_remote", "reliable")
func submit_class(class_id: String) -> void:
	if not multiplayer.is_server() or round_started:
		return

	if not PlayerCharacter.is_valid_class(class_id):
		return

	var peer_id := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(peer_id):
		return

	var game = get_tree().current_scene
	if game == null or game.scene_file_path != LOBBY_SCENE:
		return

	var player = game.get_node_or_null("Players/" + str(peer_id))
	if player != null and not game.is_near_class_change_box(player):
		return

	player_classes[peer_id] = class_id
	if player != null:
		player.class_id = class_id


@rpc("any_peer", "call_remote", "reliable")
func submit_difficulty(difficulty: int) -> void:
	if not multiplayer.is_server() or round_started:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= 1 or peer_id != lobby_host_id:
		return
	if difficulty < 0 or difficulty > 2:
		return
	set_difficulty.rpc(difficulty)


@rpc("authority", "call_local", "reliable")
func set_difficulty(difficulty: int) -> void:
	selected_difficulty = difficulty
	print("Selected difficulty: ", selected_difficulty)


func get_difficulty_multiplier() -> float:
	match selected_difficulty:
		0:
			return 0.75
		1:
			return 1.0
		2:
			return 1.5
		_:
			return 1.0
			
func set_game_paused(paused: bool) -> void:
	game_paused = paused
	get_tree().paused = paused
	print("Game paused: ", game_paused)

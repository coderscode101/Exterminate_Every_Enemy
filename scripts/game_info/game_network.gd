
extends Node
const LOBBY_SCENE := "res://scenes/game.tscn"
const ROUND_GAME_SCENE := "res://scenes/round_game.tscn"
const CLIENT_MENU_SCENE := "res://scenes/client_menu.tscn"
const REJOIN_FILE := "user://lobby_rejoin.cfg"
const REJOIN_DIRECTORY := "user://lobby_rejoins"
const REJOIN_GRACE_SECONDS := 60.0
const HEARTBEAT_SECONDS := 2.0
const REJOIN_WAIT_SECONDS := 5.0
const DIFFICULTY_NAMES: Array[String] = ["Easy", "Normal", "Hard"]
var lobby_host_id: int = 0
var round_started: bool = false
var game_paused: bool = false
var selected_difficulty: int = 1
var selected_class_id: String = ""

signal chat_message_received(sender_id: int, username: String, message: String)
signal announcement_received(message: String)
signal lobby_host_changed(host_id: int)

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
var lobby_join_error: String = ""
var username : String = ""
var running_dedicated_server: bool = false
var all_players_in_lobby: bool = false
var rejoin_credentials := ConfigFile.new()
var session_rejoin_tokens: Dictionary[String, String] = {}
var peer_rejoin_tokens: Dictionary[int, String] = {}
var match_roster: Dictionary[String, Dictionary] = {}
var empty_lobby_timer: SceneTreeTimer

@onready var scene_multiplayer := multiplayer as SceneMultiplayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rejoin_credentials.load(REJOIN_FILE)
	scene_multiplayer.auth_callback = _receive_lobby_auth
	scene_multiplayer.auth_timeout = 10.0
	scene_multiplayer.peer_authenticating.connect(_on_peer_authenticating)
	scene_multiplayer.peer_authentication_failed.connect(_on_lobby_auth_failed)
	multiplayer.connected_to_server.connect(_on_lobby_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)


func connect_to_lobby(port: int) -> void:
	if joining_lobby:
		return
	joining_lobby = true
	lobby_join_error = ""
	lobby_id = str(port)
	lobby_host_id = 0
	round_started = false

	var ws_peer = WebSocketMultiplayerPeer.new()
	var error = ws_peer.create_client("wss://" + server_ip + "/ws/" + str(port) + "/")
	if error != OK:
		_on_connection_failed()
		return

	multiplayer.multiplayer_peer = ws_peer
	print("Connecting to lobby on port ", port)


func has_rejoin_token(port: int) -> bool:
	return not _get_rejoin_tokens(str(port)).is_empty()


func _rejoin_folder(code: String) -> String:
	return REJOIN_DIRECTORY.path_join(username.sha256_text()).path_join(code)


func _get_rejoin_tokens(code: String) -> Array[String]:
	var folder := _rejoin_folder(code)
	if session_rejoin_tokens.has(folder):
		return [session_rejoin_tokens[folder]]

	var credentials: Dictionary = rejoin_credentials.get_value(username.sha256_text(), code, {})
	var previous_token: String = credentials.get("token", "")
	var tokens: Array[String] = []
	if not previous_token.is_empty():
		tokens.append(previous_token)

	if DirAccess.dir_exists_absolute(folder):
		for filename in DirAccess.get_files_at(folder):
			var saved_token := FileAccess.get_file_as_string(folder.path_join(filename))
			if saved_token.length() == 64 and not tokens.has(saved_token):
				tokens.append(saved_token)
	return tokens


func _save_rejoin_token(token: String) -> void:
	var folder := _rejoin_folder(lobby_id)
	session_rejoin_tokens[folder] = token
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(folder.path_join(token.sha256_text()), FileAccess.WRITE)
	if file:
		file.store_string(token)


func _on_peer_authenticating(peer_id: int) -> void:
	if multiplayer.is_server():
		var ws_peer := multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
		if ws_peer and ws_peer.get_peer(peer_id):
			ws_peer.get_peer(peer_id).heartbeat_interval = HEARTBEAT_SECONDS
		return

	if peer_id != 1 or not joining_lobby:
		return
	var tokens := _get_rejoin_tokens(lobby_id)
	var token := "" if tokens.is_empty() else tokens[0]
	scene_multiplayer.send_auth(peer_id, JSON.stringify({"token": token, "tokens": tokens}).to_utf8_buffer())


func _receive_lobby_auth(peer_id: int, data: PackedByteArray) -> void:
	if multiplayer.is_server():
		var request = JSON.parse_string(data.get_string_from_utf8())
		if request is Dictionary:
			var tokens = request.get("tokens", [request.get("token", "")])
			if tokens is Array:
				_admit_lobby_peer(peer_id, tokens)
	elif peer_id == 1 and joining_lobby:
		_enter_admitted_scene(data)


func _admit_lobby_peer(peer_id: int, tokens: Array) -> void:
	if peer_rejoin_tokens.has(peer_id):
		return
	var token := ""
	var returning_player := tokens.any(func(candidate): return candidate is String and match_roster.has(candidate))
	if round_started and not shutting_down:
		token = _available_rejoin_token(tokens)
		if token.is_empty() and returning_player:
			await get_tree().create_timer(REJOIN_WAIT_SECONDS).timeout
			if not scene_multiplayer.get_authenticating_peers().has(peer_id) or peer_rejoin_tokens.has(peer_id):
				return
			token = _available_rejoin_token(tokens)
	if shutting_down or (round_started and token.is_empty()):
		var message := "This match is in progress. Only players who started it can rejoin."
		if shutting_down:
			message = "This lobby has closed."
		elif returning_player:
			message = "Your previous connection is still active."
		scene_multiplayer.send_auth(peer_id, JSON.stringify({"error": message}).to_utf8_buffer())
		return
	if not round_started:
		token = Crypto.new().generate_random_bytes(32).hex_encode()
	peer_rejoin_tokens[peer_id] = token
	var response := {"token": token, "round_started": round_started}
	if scene_multiplayer.send_auth(peer_id, JSON.stringify(response).to_utf8_buffer()) == OK:
		scene_multiplayer.complete_auth(peer_id)


func _available_rejoin_token(tokens: Array) -> String:
	var connected_tokens := peer_rejoin_tokens.values()
	for token in tokens:
		if token is String and match_roster.has(token) and not connected_tokens.has(token):
			return token
	return ""


func _enter_admitted_scene(data: PackedByteArray) -> void:
	var response = JSON.parse_string(data.get_string_from_utf8())
	if not response is Dictionary or not response.has("token"):
		lobby_join_error = response.get("error", "Could not join lobby.") if response is Dictionary else "Could not join lobby."
		_return_to_menu.call_deferred()
		return

	round_started = response["round_started"]
	var next_scene := ROUND_GAME_SCENE if round_started else LOBBY_SCENE
	var connecting_peer := multiplayer.multiplayer_peer
	if get_tree().change_scene_to_file(next_scene) != OK:
		_on_connection_failed.call_deferred()
		return

	await get_tree().scene_changed
	if not joining_lobby or connecting_peer != multiplayer.multiplayer_peer:
		return

	_save_rejoin_token(response["token"])
	if scene_multiplayer.complete_auth(1) != OK:
		_on_connection_failed()


func _on_lobby_connected() -> void:
	joining_lobby = false


func _on_lobby_auth_failed(peer_id: int) -> void:
	if running_dedicated_server:
		peer_rejoin_tokens.erase(peer_id)
	elif peer_id == 1 and joining_lobby:
		_on_connection_failed.call_deferred()


func _on_connection_failed() -> void:
	print("Could not connect to lobby.")
	if lobby_join_error.is_empty():
		lobby_join_error = "Could not connect to lobby."
	_return_to_menu()


func _on_server_disconnected() -> void:
	print("Disconnected from lobby server.")
	if lobby_join_error.is_empty():
		lobby_join_error = "Disconnected from lobby. Use the lobby code to rejoin."
	_return_to_menu()


func _return_to_menu() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	joining_lobby = false
	round_started = false
	get_tree().paused = false
	game_paused = false
	get_tree().call_deferred("change_scene_to_file", CLIENT_MENU_SCENE)


func set_server_lobby(token: String) -> void:
	lobby_token = token
	active_players.clear()
	peer_rejoin_tokens.clear()
	match_roster.clear()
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

	if lobby_host_id > 1:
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
		if lobby_host_id == 0:
			_set_lobby_host(peer_id)
		update_lobby_status()
		var results = game.get_node_or_null("MatchResultController")
		if results:
			results.send_existing_result(peer_id)


@rpc("authority", "call_remote", "reliable")
func sync_lobby_host(host_id: int) -> void:
	if lobby_host_id == host_id:
		return
	lobby_host_id = host_id
	lobby_host_changed.emit(host_id)


func _set_lobby_host(host_id: int) -> void:
	sync_lobby_host(host_id)
	sync_lobby_host.rpc(host_id)


func _is_eligible_lobby_host(peer_id: int) -> bool:
	if peer_id <= 1 or not active_players.has(peer_id) or not multiplayer.get_peers().has(peer_id):
		return false

	var game := get_tree().current_scene
	if game == null:
		return false

	var player := game.get_node_or_null("Players/" + str(peer_id))
	return player != null and not player.is_queued_for_deletion()


func _elect_lobby_host() -> void:
	for peer_id: int in active_players:
		if _is_eligible_lobby_host(peer_id):
			_set_lobby_host(peer_id)
			return
	_set_lobby_host(0)


@rpc("any_peer", "call_remote", "reliable")
func request_host_transfer(target_peer_id: int) -> void:
	if not multiplayer.is_server():
		return

	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != lobby_host_id or target_peer_id == sender_id:
		return
	if not _is_eligible_lobby_host(sender_id) or not _is_eligible_lobby_host(target_peer_id):
		return

	_set_lobby_host(target_peer_id)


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

	var game = get_tree().current_scene
	var token: String = peer_rejoin_tokens.get(peer_id, "")
	if match_roster.has(token) and game and game.has_method("get_player_rejoin_state"):
		var state: Dictionary = game.get_player_rejoin_state(peer_id)
		if not state.is_empty():
			match_roster[token]["state"] = state

	peer_rejoin_tokens.erase(peer_id)
	player_classes.erase(peer_id)
	active_players.erase(peer_id)
	last_chat_times.erase(peer_id)
	if lobby_host_id == peer_id:
		_elect_lobby_host()
	update_lobby_status()

	if game and game.has_method("remove_player"):
		game.remove_player(peer_id)

	if not multiplayer.get_peers().is_empty() or shutting_down:
		return
	if round_started:
		var timer := get_tree().create_timer(REJOIN_GRACE_SECONDS)
		empty_lobby_timer = timer
		await timer.timeout
		if timer != empty_lobby_timer or not multiplayer.get_peers().is_empty():
			return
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

	# Only the current lobby host can replay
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
	if multiplayer.is_server():
		_cancel_pending_joins()
		match_roster.clear()
	round_started = false
	active_players.clear()
	all_players_in_lobby = false
	game_paused = false
	get_tree().paused = false

	var error = get_tree().change_scene_to_file(LOBBY_SCENE)
	if error != OK:
		push_error("Failed to load lobby")


@rpc("authority", "call_local", "reliable")
func load_round_scene() -> void:
	if multiplayer.is_server():
		_cancel_pending_joins()
		match_roster.clear()
		for peer_id in multiplayer.get_peers():
			var token := peer_rejoin_tokens[peer_id]
			match_roster[token] = {
				"peer_id": peer_id,
				"class_id": player_classes.get(peer_id, PlayerCharacter.DEFAULT_CLASS),
				"state": {}
			}
		active_players.clear()
	round_started = true
	all_players_in_lobby = false

	# Unpause before loading the new match
	game_paused = false
	get_tree().paused = false

	print("Loading round game on peer ", multiplayer.get_unique_id())

	var error = get_tree().change_scene_to_file(
		ROUND_GAME_SCENE
	)

	if error != OK:
		push_error("Failed to load round game")
		
func _on_peer_connected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	empty_lobby_timer = null
	if round_started:
		var token := peer_rejoin_tokens[peer_id]
		var member := match_roster[token]
		member["peer_id"] = peer_id
		player_classes[peer_id] = member["class_id"]
	update_lobby_status()


func _cancel_pending_joins() -> void:
	for peer_id in scene_multiplayer.get_authenticating_peers():
		peer_rejoin_tokens.erase(peer_id)
		scene_multiplayer.disconnect_peer(peer_id)


func get_rejoin_state(peer_id: int) -> Dictionary:
	var member: Dictionary = match_roster.get(peer_rejoin_tokens.get(peer_id, ""), {})
	return member.get("state", {})


func everyone_in_lobby() -> bool:
	var peers = multiplayer.get_peers()

	if peers.is_empty():
		return false

	var game = get_tree().current_scene

	if game == null:
		return false

	for peer_id in peers:
		if not active_players.has(peer_id):
			return false

		var player = game.get_node_or_null("Players/" + str(peer_id))

		if player == null:
			return false

		if player.is_selecting_class:
			return false

	return true
func update_lobby_status() -> void:
	if not multiplayer.is_server() or round_started:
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
	if difficulty < 0 or difficulty >= DIFFICULTY_NAMES.size():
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


@rpc("any_peer", "call_remote", "reliable")
func set_game_paused(value: bool) -> void:
	var sender = multiplayer.get_remote_sender_id()

	print("Pause RPC received: ", value)
	print("Sender: ", sender)
	print("Is server: ", multiplayer.is_server())

	if multiplayer.is_server():
		if sender != lobby_host_id or sender <= 1:
			print("Pause denied: Invalid host")
			return

		if not round_started:
			print("Pause denied: Round not started")
			return

		var game = get_tree().current_scene
		if game == null or game.scene_file_path != ROUND_GAME_SCENE:
			print("Pause denied: Wrong scene")
			return

		var result = game.get_node_or_null("CanvasLayer/GameResultPanel")
		if result != null and result.visible:
			print("Pause denied: Match ended")
			return

		set_game_paused.rpc(value)

	elif sender != 1:
		return

	game_paused = value

	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.paused = value
		enemy.velocity = Vector2.ZERO

	get_tree().paused = value

	print("Game paused: ", get_tree().paused)
	
	
@rpc("any_peer", "call_remote", "reliable")
func set_class_selecting(value: bool) -> void:
	var sender = multiplayer.get_remote_sender_id()

	if not multiplayer.is_server():
		return

	if round_started:
		return

	if not multiplayer.get_peers().has(sender):
		return

	var game = get_tree().current_scene

	if game == null or game.scene_file_path != LOBBY_SCENE:
		return

	var player = game.get_node_or_null("Players/" + str(sender))

	if player == null:
		return

	if value and not game.is_near_class_change_box(player):
		return

	player.is_selecting_class = value
	update_lobby_status()

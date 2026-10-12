
extends Node

var lobby_token: String = ""
var server_ip: String = "54.227.17.49"

var active_players: Dictionary = {}
var shutting_down := false


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func set_server_lobby(token: String) -> void:
	lobby_token = token
	active_players.clear()
	shutting_down = false


# Called by a client when game.tscn is loaded.
@rpc("any_peer", "call_remote", "reliable")
func player_game_ready() -> void:
	if not multiplayer.is_server():
		return

	var peer_id = multiplayer.get_remote_sender_id()

	if peer_id <= 1:
		return

	if active_players.has(peer_id):
		return

	active_players[peer_id] = true

	var game = get_tree().current_scene

	if game:
		game.spawn_player(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return

	active_players.erase(peer_id)

	var game = get_tree().current_scene

	if game and game.has_method("remove_player"):
		game.remove_player(peer_id)

	if multiplayer.get_peers().is_empty() and not shutting_down:
		shutting_down = true
		close_empty_lobby()


func close_empty_lobby() -> void:
	if lobby_token.is_empty():
		return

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

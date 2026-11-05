
extends Node

var peer = WebSocketMultiplayerPeer.new()
var current_port: int = 8080
var lobby_token: String = ""


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--port="):
			current_port = int(argument.get_slice("=", 1))

		if argument.begins_with("--token="):
			lobby_token = argument.get_slice("=", 1)

	start_websocket_server(current_port)


func start_websocket_server(port: int) -> void:
	var error = peer.create_server(port, "*")

	if error != OK:
		push_error("Could not start server on port " + str(port))
		get_tree().quit(1)
		return

	multiplayer.multiplayer_peer = peer

	GameNetwork.set_server_lobby(lobby_token)
	GameNetwork.running_dedicated_server = true

	print("Dedicated server started on port: ", port)

	# The server now loads the multiplayer game itself.
	get_tree().change_scene_to_file("res://scenes/game.tscn")

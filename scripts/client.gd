extends Node

var peer: WebSocketMultiplayerPeer
@onready var http_request = $HTTPRequest

const SERVER_IP = "54.227.17.49"

func _ready():
	http_request.request_completed.connect(_on_http_response)
	
	$CreateLobbyButton.pressed.connect(create_new_online_lobby)
	$JoinLobbyButton.pressed.connect(_on_join_pressed)

	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)

func _on_join_pressed():
	join_lobby_by_port($JoinLobbyButton/JoinToken.text.strip_edges())


func _on_connected():
	print("Successfully connected to lobby!")
	
	get_tree().change_scene_to_file(
		"res://scenes/game.tscn"
	)


func _on_connection_failed():
	print("Could not connect to lobby.")

func create_new_online_lobby():
	var url = "https://" + SERVER_IP + "/php_files/matchmaker.php?action=create_lobby"
	http_request.set_tls_options(TLSOptions.client_unsafe())

	var err = http_request.request(url)
	print("HTTP request start result: ", err)


func _on_http_response(result, response_code, headers, body):
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		print("Matchmaker request failed.")
		return

	var response = JSON.parse_string(body.get_string_from_utf8())

	if not response is Dictionary:
		print("Invalid matchmaker response.")
		return

	if response.has("error"):
		print("Lobby error: ", response["error"])
		return

	if response.get("status") == "created":
		print("Lobby created! Share this lobby key: ", response["port"])
		join_websocket_lobby(response["ip"], int(response["port"]))

	elif response.get("status") == "found":
		print("Lobby found. Connecting...")
		join_websocket_lobby(response["ip"], int(response["port"]))


func join_lobby_by_port(port_text: String):
	if not port_text.is_valid_int():
		print("Invalid port number.")
		return

	var port = int(port_text)

	if port < 8080 or port > 8100:
		print("Port must be between 8080 and 8100.")
		return

	join_websocket_lobby(SERVER_IP, port)


func join_websocket_lobby(ip: String, port: int):
	var peer = WebSocketMultiplayerPeer.new()

	var url = "ws://" + ip + ":" + str(port)
	var error = peer.create_client(url)

	if error != OK:
		print("Failed to initiate connection: ", error)
		return
	
	multiplayer.multiplayer_peer = peer
	print("Connecting to lobby on port ", port)
	

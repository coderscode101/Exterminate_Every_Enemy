extends Node

@onready var http_request = $HTTPRequest
@onready var error_label = $ErrorLabel
@onready var button_sound: AudioStreamPlayer = $ButtonSound
const SERVER_IP = "exterminateeveryenemy.online"

func _ready():
	http_request.request_completed.connect(_on_http_response)
	error_label.text = GameNetwork.lobby_join_error
	$JoinLobbyButton/JoinToken.text = GameNetwork.lobby_id

	$CreateLobbyButton.pressed.connect(create_new_online_lobby)
	$JoinLobbyButton.pressed.connect(_on_join_pressed)

func _on_join_pressed():
	button_sound.play()
	join_lobby_by_port($JoinLobbyButton/JoinToken.text.strip_edges())

func create_new_online_lobby():
	button_sound.play()
	var url = "https://" + SERVER_IP + "/php_files/matchmaker.php?action=create_lobby"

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
		error_label.text= "Lobby error: " + response["error"]
		return

	if response.get("status") == "created":
		print("Lobby created! Share this lobby key: ", response["port"])
		await get_tree().create_timer(1.5).timeout
		GameNetwork.connect_to_lobby(int(response["port"]))

	elif response.get("status") == "found":
		print("Lobby found. Connecting...")
		GameNetwork.connect_to_lobby(int(response["port"]))
		
	elif response.get("status") == "not found":
		print("Lobby not found.")
		error_label.text= "Lobby not found."
		
	elif response.get("status") == "running":
		print("Lobby already in progress. Cannot connect")
		error_label.text = "Lobby already in progress. Cannot connect."

	elif response.get("status") == "full":
		print("Lobby full. Cannot connect.")
		error_label.text= "Lobby full. Cannot connect."

func join_lobby_by_port(port_text: String):
	var port = int(port_text)
	if GameNetwork.has_rejoin_token(port):
		GameNetwork.connect_to_lobby(port)
		return
	
	var url = "https://" + SERVER_IP + "/php_files/matchmaker.php?action=find_lobby&port=" + port_text

	var err = http_request.request(url)
	print("Server Response: ", err)

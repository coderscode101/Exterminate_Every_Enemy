extends Control
var username : String
var password : String

@onready var button : Button = $"%Login Button"
@onready var login_message : Label = $"%Login Message"
@onready var http_request : HTTPRequest = $HTTPRequest

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	http_request.request_completed.connect(on_request_completed)

#Signal used to see if a user typing to confirm their username
func typing_username(new_text: String) -> void:
	username = new_text
	update_button()

#Signal used to see if a user typing to confirm their passsword
func typing_password(new_text: String) -> void:
	password = new_text
	update_button()

#checks if username and password have some input within them
#before user can hit login
func update_button() -> void:
	if not username.strip_edges().is_empty() and not password.strip_edges().is_empty():
		button.disabled = false
	else:
		button.disabled = true

#Signal used to see if the user pressed the login button
#and makes a create user attempt
func button_pressed() -> void:
	#Sends request to server and sees if their a error
	http_request.set_tls_options(TLSOptions.client_unsafe())
	var error = http_request.request(
		"https://44.222.228.175/php_files/login.php",
		["Content-Type: application/json"],
		HTTPClient.METHOD_POST,
		JSON.stringify({
			"username" : username,
			"password" : password
		})
	)
	
	if error != OK:
		print("Request failed to start")
	else:
		print("Sending information to login.php")

#Once a request is completed, we handle the infomration it give back
func on_request_completed(result : int, response_code : int, headers : PackedStringArray, body : PackedByteArray):	
	var response_text = body.get_string_from_utf8()

	print("Result: ", result)
	print("Response code: ", response_code)
	print("Server response: ", response_text)

	var json = JSON.parse_string(response_text)

	if json == null:
		print("Invalid response from server")
		return

	match response_code:
		200:
			if json["success"]:
				print("Account created successfully")
				login_message.text = json['message']
				GameNetwork.username = json["username"]
				get_tree().change_scene_to_file("res://scenes/client_menu.tscn")
		409:
			print("Username or password is wrong")
			login_message.text = json['message']

		500:
			print("Database error: ", json["message"])

		_:
			print("Unexpected response: ", response_code)
		


func link_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/sign_up.tscn")

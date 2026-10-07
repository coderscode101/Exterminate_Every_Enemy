extends Control
var username : String
var password : String
var confirmed_password : String
var filter_script : Resource = preload("res://scripts/bad_words_filter.gd")
var filter 

@onready var username_message : Label = $"VBoxContainer/Username Message"
@onready var password_matches_message : Label = $"VBoxContainer/Password Matches Message"
@onready var valid_password_message : Label = $"VBoxContainer/Valid Password Message"
@onready var button : Button = $"VBoxContainer/Sign Up Button"
@onready var http_request: HTTPRequest = $HTTPRequest

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	http_request.request_completed.connect(on_request_completed)
	filter = filter_script.new()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

# Checks when username is being typed into
func typing_username(new_text: String) -> void:
	username = new_text
	if valid_username(username):
		username_message.visible = false
	else:
		username_message.visible = true
	update_signup_button()

#Signal used to see if a user typing in their password
#and if they wrote a valid password
func typing_password(new_text: String) -> void:
	password = new_text
	if password != confirmed_password:
		password_matches_message.visible = true
		
	if valid_password(password):
		valid_password_message.visible = false
	else:
		valid_password_message.visible = true
	
	update_signup_button()

#Signal used to see if a user typing to confirm their passsword
#and if there confirmed password matches the normal password
func typing_confirmed_password(new_text: String) -> void:
	confirmed_password = new_text
	if password == confirmed_password:
		password_matches_message.visible = false
	else:
		password_matches_message.visible = true
		
	update_signup_button()

func button_pressed() -> void:
	var error = http_request.request(
		"http://34.228.196.109/signup.php",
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
		print("Sending information to signup.php")

#checks if the password matches a valid fomrat
func valid_password(password : String) -> bool:
	if password.length() < 8 or password.length() > 32:
		return false
	
	#Regex allows us to use irrgeular expressions to find out
	#what a string contains to see if its a valid password
	var regex : RegEx = RegEx.new()
	#Password contains lowercase, uppercase, number, and specail character 
	var pattern :String = "^(?=.*[a-z])(?=.*[A-Z])(?=.*[0-9])(?=.*[\\W_]).+$"
	
	regex.compile(pattern)
	var result = regex.search(password)
	
	return result != null

func valid_username(username: String) -> bool:
	if username.strip_edges().is_empty() or username.length() < 4 or username.length() > 32 or not filter.is_word_ok(username):
		return false

	return true
	
func update_signup_button() -> void:
	if valid_username(username) and valid_password(password) and password == confirmed_password:
		button.disabled = false
	else:
		button.disabled = true
	
func on_request_completed(result : int, response_code : int, headers : PackedStringArray, body : PackedByteArray):
	var response_text = body.get_string_from_utf8()

	print("Result: ", result)
	print("Response code: ", response_code)
	print("Server response: ", response_text)
	
	var json = JSON.parse_string(response_text)
	
	if json == null:
		print("Invalid response from server")
		return
	
	if response_code == 200 and json["success"]:
		print("Account created successfully")
		print(json["message"])
	else:
		print("Sign up Error ", json["message"])
	

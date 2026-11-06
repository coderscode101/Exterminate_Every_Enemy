extends Control
var username : String
var password : String
var confirmed_password : String
var filter_script : Resource = preload("res://scripts/game_info/bad_words_filter.gd")
var filter 

@onready var username_message : Label = $"%Username Message"
@onready var password_matches_message : Label = $"%Password Matches Message"
@onready var valid_password_message : Label = $"%Valid Password Message"
@onready var signup_message : Label = $"%Sign Up Message"
@onready var button : Button = $"%Sign Up Button"
@onready var http_request: HTTPRequest = $HTTPRequest

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#connects a signal to on_request_completed so it triggers 
	#when a http_request is completed
	http_request.request_completed.connect(on_request_completed)
	filter = filter_script.new()

#Signal used to see if a user typing in their username
#and if they wrote a valid password
func typing_username(new_text: String) -> void:
	username = new_text

	var missing = get_username_requirements(username)

	username_message.visible = not missing.is_empty()

	if not missing.is_empty():
		username_message.text = "Username needs:\n• " + "\n• ".join(missing)

	update_signup_button()


#Signal used to see if a user typing in their password
#and if they wrote a valid password
func typing_password(new_text: String) -> void:
	password = new_text

	var missing = get_password_requirements(password)

	valid_password_message.visible = not missing.is_empty()

	if not missing.is_empty():
		valid_password_message.text = "Password needs:\n• " + "\n• ".join(missing)

	password_matches_message.visible = (not confirmed_password.is_empty() and password != confirmed_password)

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

#Signal used to see if the user pressed the sign up button
#and makes a create user attempt
func button_pressed() -> void:
	#Sends request to server and sees if their a error
	var error = http_request.request(
		"https://exterminateeveryenemy.online/php_files/signup.php",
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

#checks if the username matches a valid format
func valid_username(username: String) -> bool:
	if username.strip_edges().is_empty() or username.length() < 3 or username.length() > 32 or not filter.is_word_ok(username):
		return false

	return true
	
#updates if sign up button disabled or not
#based on if the username and password are valid
func update_signup_button() -> void:
	if valid_username(username) and valid_password(password) and password == confirmed_password:
		button.disabled = false
	else:
		button.disabled = true
	
#Once a request is completed, we handle the infomration it give back
func on_request_completed(result : int, response_code : int, headers : PackedStringArray, body : PackedByteArray):	
	var response_text = body.get_string_from_utf8()

	print("Result: ", result)
	print("Response code: ", response_code)
	print("Server response: ", response_text)

	var json = JSON.parse_string(response_text)

	if json == null:
		signup_message.text = "Invalid response from server"
		print("Invalid response from server")
		return

	match response_code:
		#If everything meets all standards signin is successful
		200:
			if json["success"]:
				signup_message.text = json["message"]
				print("Account created successfully")
				await get_tree().create_timer(2.0).timeout
				get_tree().change_scene_to_file("res://scenes/login.tscn")
				
		#If username and password werent put request is sent back
		400:
			signup_message.text = json["message"]
			print("Bad request: ", json["message"])

		#If username already in the database it tells the user
		409:
			signup_message.text = json["message"]
			print("Username already exists")

		#If an error is caught by the database
		500:
			signup_message.text = "Server error. Please try again."
			print("Database error: ", json["message"])

		_:
			signup_message.text = "Unexpected server error"
			print("Unexpected response: ", response_code)
		

func link_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/login.tscn")


func get_password_requirements(value: String) -> PackedStringArray:
	var missing = PackedStringArray()

	if value.length() < 8 or value.length() > 32:
		missing.append("8-32 characters")

	if RegEx.create_from_string("[a-z]").search(value) == null:
		missing.append("lowercase")

	if RegEx.create_from_string("[A-Z]").search(value) == null:
		missing.append("uppercase")

	if RegEx.create_from_string("[0-9]").search(value) == null:
		missing.append("number")

	if RegEx.create_from_string("[\\W_]").search(value) == null:
		missing.append("symbol")

	return missing


func get_username_requirements(value: String) -> PackedStringArray:
	var missing = PackedStringArray()

	if value.strip_edges().is_empty():
		missing.append("Enter a username")
	else:
		if value.length() < 3 or value.length() > 32 :
			missing.append("3-32 characters")

		if not filter.is_word_ok(value):
			missing.append("Remove inappropriate words")

	return missing

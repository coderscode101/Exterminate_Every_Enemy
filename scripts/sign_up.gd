extends Control
var username : String
var password : String
var confirmed_password : String

@onready var password_matches_message : Label = $"VBoxContainer/Password Matches Message"
@onready var valid_password_message : Label = $"VBoxContainer/Valid Password Message"
@onready var button : Button = $"VBoxContainer/Sign Up Button"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
		
	

# Checks when username is being typed into
func typing_username(new_text: String) -> void:
	username = new_text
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
	pass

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

func update_signup_button() -> void:
	if not username.strip_edges().is_empty() and valid_password(password) and password == confirmed_password:
		button.disabled = false
	else:
		button.disabled = true
	

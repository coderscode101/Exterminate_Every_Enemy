extends Control
var username : String
var password : String
var confirmed_password : String

@onready var username_input_field : LineEdit = $"VBoxContainer/Username Input"
@onready var password_input_field : LineEdit = $"VBoxContainer/Password Input"
@onready var confirmed_password_input_field : LineEdit = $"VBoxContainer/Confirm Password Input"
@onready var password_matches_message : Label = $"VBoxContainer/Password Matches Message"
@onready var valid_password_message : Label = $"VBoxContainer/Valid Password Message"
@onready var button : Button = $"VBoxContainer/Sign Up Button"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if valid_password(password) and confirmed_password == password:
		button.disabled = false
		print("Disabled")
	else:
		button.disabled = true
		print("Not")
	

# Checks when username is being typed into
func typing_username(toggled_on: bool) -> void:
	username = username_input_field.text

#Signal used to see if a user typing in their password
#and if they wrote a valid password
func typing_password(toggled_on: bool) -> void:
	password = password_input_field.text
	if password != confirmed_password:
		password_matches_message.visible = true
		
	if valid_password(password):
		valid_password_message.visible = false

#Signal used to see if a user typing to confirm their passsword
#and if there confirmed password matches the normal password
func typing_confirm_password(toggled_on: bool) -> void:
	var confirmed_password = confirmed_password_input_field.text
	if password == confirmed_password:
		password_matches_message.visible = false

func button_pressed() -> void:
	pass

#checks if the password matches a valid fomrat		
func valid_password(password : String) -> bool:
	if password.length() < 8 and password.length() > 32:
		return false
	
	#Regex allows us to use irrgeular expressions to find out
	#what a string contains to see if its a valid password
	var regex : RegEx = RegEx.new()
	#Password contains lowercase, uppercase, number, and specail character 
	var pattern :String = "^(?=.*[a-z])(?=.*[A-Z])(?=.*[0-9])(?=.*[\\W_]).+$"
	
	regex.compile(pattern)
	var result = regex.search(password)
	
	return result != null

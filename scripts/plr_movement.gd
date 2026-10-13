extends Node

var char : CharacterBody2D
var charAnims
var plrSpeed

func _ready() -> void:
	char = get_parent() as CharacterBody2D
	charAnims = char.get_node("AnimatedSprite2D")
	plrSpeed = char.movement_speed


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void: 
	#get axis returns a number -1 to 1 depending on the inputs
	var direction_x = Input.get_axis("move_left", "move_right")
	var direction_y = Input.get_axis("move_up", "move_down")
	if Input.is_action_pressed("move_down"):
		print("S pressed! Y direction: ", direction_y)
		print("Player Y velocity: ", char.velocity.y)
	
	#Updates player velocity based on if the player is inputting a left or right move input and slows the
	#player down to 0 if not
	if direction_x != 0:
		char.velocity.x = direction_x * plrSpeed
	else:
		char.velocity.x = move_toward(char.velocity.x, 0, plrSpeed)
		
	#Updates player velocity based on if the player is inputting an up or down move input and slows the
	#player down to 0 if not
	if direction_y != 0:
		char.velocity.y = direction_y * plrSpeed
	else:
		char.velocity.y = move_toward(char.velocity.y, 0, plrSpeed)
		
	char.move_and_slide() #Called to move the player and slide along collidable object if moving input keeps being detected
	
	#update anims based on direction plr is walking, horizontal movement takes precident
	if direction_x != 0: updateAnimations(direction_x)
	else: updateAnimations(direction_y + 3)
	
# -1 to 1 are horizontal directions, 2 to 4 are vertical directions, 0 and 3 are stationary
func updateAnimations(direction: float)	: 	
	if direction < 0: #left
		charAnims.play("side_walk")
		charAnims.flip_h = true
	elif direction > 0 and direction <= 1: #right
		charAnims.play("side_walk")
		charAnims.flip_h = false
	elif direction >= 2 and direction <3: #up
		charAnims.play("back_walk")
	elif direction > 3 and direction <=4: #down
		charAnims.play("front_walk")
	else:
		charAnims.pause()


func _on_player_movement_speed_changed() -> void:
	plrSpeed = char.movement_speed

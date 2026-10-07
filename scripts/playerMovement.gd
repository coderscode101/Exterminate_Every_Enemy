extends CharacterBody2D

const plrCharStats = preload("res://scripts/plrCharStats.gd")

var stats = plrCharStats.new()

var plrSpeed = stats.baseMovementSpeed

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void: 
	#get axis returns a number -1 to 1 depending on the inputs
	var direction_x = Input.get_axis("move_left", "move_right")
	var direction_y = Input.get_axis("move_up", "move_down")
	
	#Updates player velocity based on if the player is inputting a left or right move input and slows the
	#player down to 0 if not
	if direction_x != 0:
		velocity.x = direction_x * plrSpeed
	else:
		velocity.x = move_toward(velocity.x, 0, plrSpeed)
		
	#Updates player velocity based on if the player is inputting an up or down move input and slows the
	#player down to 0 if not
	if direction_y != 0:
		velocity.y = direction_y * plrSpeed
	else:
		velocity.y = move_toward(velocity.y, 0, plrSpeed)
		
	move_and_slide() #Called to move the player and slide along collide object if moving input keeps being detected

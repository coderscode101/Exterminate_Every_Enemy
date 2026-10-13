extends CharacterBody2D

var char = ShellEnemy.new() #Do with this what you will

#custom character signals, add or remove as needed
signal health_changed
signal movement_speed_changed
signal character_died
signal character_spawned
signal character_name_changed

#base player stats, add or remove as needed
@export var max_health = char.max_health
@export var curr_health : int = char.curr_health: #set intercepts whenever curr_health is changed and emits a signal
	set(value):
		curr_health = value
		health_changed.emit()
		#ability to die under 0 health
		if curr_health <= 0 and char_alive:
			char_alive = false

@export var movement_speed : int = char.movement_speed: 
	set(value):
		movement_speed = value
		movement_speed_changed.emit()

@export var char_alive : bool = char.char_alive: #sets initial char state to alive and emits signals when character state changes
	set(value):
		char_alive = value
		if value == true:
			character_spawned.emit()
		else:
			character_died.emit()

@onready var enemy_hurtbox = $Hurtbox
@onready var enemy_hitbox = $Hitbox

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Listens for PlayerHitbox overlaps hitting this enemy
	if enemy_hurtbox:
		enemy_hurtbox.damage_received.connect(_on_damage_received)
	
	if enemy_hitbox:
		enemy_hitbox.damage = 10
		enemy_hitbox.crit_chance = 0.0
		
	# Connects your character_died signal to cleanly delete the enemy node
	character_died.connect(_on_character_died)
	
	# Ensure the enemy's attack hitbox is always awake so it can hurt the player on contact
	if enemy_hitbox and enemy_hitbox.has_node("CollisionShape2D"):
		enemy_hitbox.get_node("CollisionShape2D").disabled = false

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

# Receives and processes damage details whenever the player's slash collides with this enemy
func _on_damage_received(amount: int, dealer: Hitbox) -> void:
	curr_health -= amount


# remove from game when dead
func _on_character_died() -> void:
	queue_free()

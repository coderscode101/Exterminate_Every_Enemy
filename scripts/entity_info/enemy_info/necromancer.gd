class_name Necromancer
extends Enemy

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	max_health = 50
	speed = 35
	damage = 10
	stop_distance = 5
	
	super._ready()

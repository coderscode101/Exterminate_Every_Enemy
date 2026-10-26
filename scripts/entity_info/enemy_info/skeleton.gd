class_name Skeleton
extends Enemy

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	max_health = 50
	speed = 75
	damage = 6
	stop_distance = 5
	
	super._ready()

class_name BigSlime
extends Enemy

enum SlimeSize {
	SMALL,
	MEDIUM,
	BIG
}

var slime_size : SlimeSize = SlimeSize.BIG

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	max_health = 50
	speed = 50
	damage = 10
	stop_distance = 5
	
	super._ready()

func spawn_slime() -> void:
	match slime_size:
		
		SlimeSize.SMALL:
			max_health = 20
			speed = 100
			damage = 5
			scale = Vector2(0.5,0.5)
			
		SlimeSize.MEDIUM:
			max_health = 30
			speed = 80
			damage = 10
			scale = Vector2(0.75,0.75)
			
		SlimeSize.BIG:
			max_health = 50
			speed = 50
			damage = 20
			scale = Vector2(1.5,1.5)
			
	current_health = max_health

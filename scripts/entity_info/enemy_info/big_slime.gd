class_name BigSlime
extends Enemy

enum SlimeSize {
	SMALL,
	MEDIUM,
	BIG,
	NULL
}

var slime_size : SlimeSize = SlimeSize.BIG
const SLIME_SCENE : Resource = preload("res://scenes/big_slime.tscn")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	spawn_slime()
	stop_distance = 0
	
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

func die() -> void:
	var new_slime_size : SlimeSize 
	
	match slime_size:
		SlimeSize.BIG:
			new_slime_size = SlimeSize.MEDIUM
		
		SlimeSize.MEDIUM:
			new_slime_size = SlimeSize.SMALL
		
		SlimeSize.SMALL:
			new_slime_size = SlimeSize.NULL
	
	if new_slime_size != SlimeSize.NULL:
		for i in range(2):
			var slime: BigSlime = SLIME_SCENE.instantiate()
			slime.slime_size = new_slime_size

			# Spawn on opposite sides of the dead slime
			var offset = Vector2(-20, 0) if i == 0 else Vector2(20, 0)

			get_parent().add_child(slime)
			slime.global_position = global_position + offset
		
		super.die()
	

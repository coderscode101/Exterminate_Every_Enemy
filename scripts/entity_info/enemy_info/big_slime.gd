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
	set_up_slime()
	stop_distance = 0
	
	super._ready()
	if animation_sprite.sprite_frames.has_animation("idle"):
		animation_sprite.play("idle")

#sets the stats for different slime sizes
func set_up_slime() -> void:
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
	
#When slime dies function finds whats the next slide the slime will be 
#and spawn those slimes
func on_death_finished() -> void:
	if not multiplayer.is_server():
		return

	var new_slime_size: SlimeSize = SlimeSize.NULL

	match slime_size:
		SlimeSize.BIG:
			new_slime_size = SlimeSize.MEDIUM

		SlimeSize.MEDIUM:
			new_slime_size = SlimeSize.SMALL

		SlimeSize.SMALL:
			new_slime_size = SlimeSize.NULL

	if new_slime_size == SlimeSize.NULL:
		return

	var spawner: MultiplayerSpawner = get_tree().current_scene.get_node("EnemySpawner")

	#spawns to slimes slightly of the original to match slit animation
	for i in range(2):
		var offset = Vector2(-20, 0) if i == 0 else Vector2(20, 0)

		spawner.spawn({
			"type" : "slime",
			"size": new_slime_size,
			"position": position + offset
		})

class_name Skeleton
extends Enemy

@onready var attack_anim: AnimatedSprite2D = $SkeletonAttack
@onready var hitbox_collision: CollisionShape2D = $Hitbox/CollisionShape2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	max_health = 50
	speed = 85
	damage = 5
	attack_range = 12.0
	
	super._ready()


@rpc("authority", "call_local", "reliable")
func attack(direction: Vector2) -> void:	
	#Makes sure when enemy cant move when attack
	can_attack = false
	is_attacking = true
	
	var facing: Vector2
	
	#finds what direction do to the attack
	if abs(direction.x) > abs(direction.y):
		facing = Vector2.RIGHT if direction.x >= 0 else Vector2.LEFT
	else:
		facing = Vector2.DOWN if direction.y >= 0 else Vector2.UP
		
	#moves attack to the correct position
	hitbox_collision.position = facing * attack_offset
	attack_anim.position = facing * attack_offset
	attack_anim.rotation_degrees = rad_to_deg(facing.angle())
	
	#Make animation show
	attack_anim.visible = true
	attack_anim.stop()
	attack_anim.play("default")
	
	if multiplayer.is_server():
		hitbox_collision.set_deferred("disabled", false)
		
	await attack_anim.animation_finished
		
	if multiplayer.is_server():
		hitbox_collision.set_deferred("disabled", true)
		
	attack_anim.visible = false
	
	hitbox_collision.position = Vector2.ZERO
	attack_anim.position = Vector2.ZERO
	
	is_attacking = false
	
	if is_dead:
		return
		
	#cooldown is set to wait for enemies next attack
	if multiplayer.is_server():
		await get_tree().create_timer(attack_cooldown).timeout
		
		if not is_dead:
			can_attack = true

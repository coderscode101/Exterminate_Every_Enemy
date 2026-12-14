class_name Bear
extends Enemy
# Bear: a very fast melee enemy.
# Enemy.chase_player already runs at the closest alive player (it picks the target again
# every frame) and calls attack() once the player is inside attack_range.

@onready var attack_anim: AnimatedSprite2D = $BearAttack
@onready var hitbox_collision: CollisionShape2D = $Hitbox/CollisionShape2D


func _ready() -> void:
	max_health = 80
	speed = 170          # the zombie is 50, the squirrel 130, a player 200
	damage = 15
	attack_range = 26.0  # distance at which the bear swipes
	attack_offset = 24.0 # how far in front of the bear the swipe lands (the bear is bigger)
	attack_cooldown = 1.2

	super._ready()


@rpc("authority", "call_local", "reliable")
func attack(direction: Vector2) -> void:
	# the bear can't move while it swipes
	can_attack = false
	is_attacking = true

	var facing: Vector2

	# picks which of the four directions to swipe
	if abs(direction.x) > abs(direction.y):
		facing = Vector2.RIGHT if direction.x >= 0 else Vector2.LEFT
	else:
		facing = Vector2.DOWN if direction.y >= 0 else Vector2.UP

	# moves the swipe to the correct position
	hitbox_collision.position = facing * attack_offset
	attack_anim.position = facing * attack_offset
	attack_anim.rotation_degrees = rad_to_deg(facing.angle())

	attack_anim.visible = true
	attack_anim.stop()
	attack_anim.play("default")

	# only the server's hitbox hurts players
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

	# wait before the next swipe
	if multiplayer.is_server():
		await get_tree().create_timer(attack_cooldown).timeout

		if not is_dead:
			can_attack = true

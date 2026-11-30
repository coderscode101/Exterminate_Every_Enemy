class_name Squirrel
extends Enemy
# Squirrel: runs fast at the closest player, bites when it is close
# and throws acorns while it runs in.

const ACORN_SCENE: PackedScene = preload("res://scenes/acorn.tscn")

@export var throw_range: float = 130.0        # starts throwing inside this distance
@export var throw_min_distance: float = 35.0  # closer than this it just runs in and bites
@export var throw_cooldown: float = 2.5
@export var acorn_damage: int = 6

var can_throw: bool = true

@onready var attack_anim: AnimatedSprite2D = $SquirrelAttack
@onready var hitbox_collision: CollisionShape2D = $Hitbox/CollisionShape2D


func _ready() -> void:
	max_health = 30
	speed = 130
	damage = 8
	attack_range = 14.0
	attack_cooldown = 1.0

	super._ready()


# Same idea as Enemy.chase_player, plus the acorn throw.
# `target` is the closest alive player (Enemy picks it again every frame).
func chase_player() -> void:
	if is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var distance: float = global_position.distance_to(target.global_position)
	var direction: Vector2 = global_position.direction_to(target.global_position)
	var separation: Vector2 = get_separation_force()

	if distance <= attack_range:
		# close enough to bite
		velocity = separation * speed

		if can_attack and multiplayer.is_server():
			attack.rpc(direction)
	else:
		# run quickly toward the closest player
		var movement_direction: Vector2 = (direction + separation).limit_length(1.0)
		velocity = movement_direction * speed * get_slow_multiplier()
		update_anims(direction)

		# throw an acorn while running in
		if can_throw and multiplayer.is_server() \
				and distance <= throw_range and distance >= throw_min_distance:
			throw_acorn.rpc(direction)

	move_and_slide()


@rpc("authority", "call_local", "reliable")
func attack(direction: Vector2) -> void:
	# the squirrel can't move while it bites
	can_attack = false
	is_attacking = true

	var facing: Vector2

	# picks which of the four directions to bite
	if abs(direction.x) > abs(direction.y):
		facing = Vector2.RIGHT if direction.x >= 0 else Vector2.LEFT
	else:
		facing = Vector2.DOWN if direction.y >= 0 else Vector2.UP

	# moves the bite to the correct position
	hitbox_collision.position = facing * attack_offset
	attack_anim.position = facing * attack_offset
	attack_anim.rotation_degrees = rad_to_deg(facing.angle())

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

	# wait before the next bite
	if multiplayer.is_server():
		await get_tree().create_timer(attack_cooldown).timeout

		if not is_dead:
			can_attack = true


# Runs on the server and every client: each screen creates its own acorn.
# Only the server's acorn can hurt (see Acorn).
@rpc("authority", "call_local", "reliable")
func throw_acorn(direction: Vector2) -> void:
	can_throw = false

	var acorn: Acorn = ACORN_SCENE.instantiate()
	acorn.launch(direction, acorn_damage)
	get_tree().current_scene.add_child(acorn)
	acorn.global_position = global_position + direction.normalized() * 8.0

	if multiplayer.is_server():
		await get_tree().create_timer(throw_cooldown).timeout

		if not is_dead:
			can_throw = true

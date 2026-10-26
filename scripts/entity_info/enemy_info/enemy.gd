class_name Enemy
extends CharacterBody2D

signal died

var max_health : int
var current_health : int
var speed : int
var damage : int
var stop_distance : float
var face_direction : String

var is_dead : bool = false
var target : CharacterBody2D = null

@onready var hurtbox : Hurtbox = $Hurtbox
@onready var hitbox : Hitbox = $Hitbox
@onready var animation_sprite : AnimatedSprite2D = $AnimatedSprite2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	current_health = max_health
	hurtbox.damage_received.connect(take_damage)
	
	if hitbox:
		hitbox.damage = damage
		
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		return
	
	target = find_nearest_player()
	
	if target == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	
	chase_player()

func chase_player() -> void:	
	var distance = global_position.distance_to(target.global_position)

	#checks when the enemy should stop chasing (this is mainly for ranged enemies)
	if distance > stop_distance:
		var direction = global_position.direction_to(target.global_position)
		velocity = direction * speed
		update_anims(direction)
	else:
		velocity = Vector2.ZERO
		update_anims(Vector2.ZERO)

	move_and_slide()
	

func update_anims(direction : Vector2) -> void:
	if direction.x < 0:
		if animation_sprite.sprite_frames.has_animation("side_walk"):
			animation_sprite.play("side_walk")
			animation_sprite.flip_h = true
		face_direction = "left"
	elif direction.x > 0:
		if animation_sprite.sprite_frames.has_animation("side_walk"):
			animation_sprite.play("side_walk")
			animation_sprite.flip_h = false
		face_direction = "right"
	elif direction.y < 0:
		if animation_sprite.sprite_frames.has_animation("back_walk"):
			animation_sprite.play("side_walk")
		face_direction = "up"
	elif direction.y > 0:
		if animation_sprite.sprite_frames.has_animation("front_walk"):
			animation_sprite.play("front_walk")
		face_direction = "down"
	else:
		animation_sprite.pause()

func take_damage(amount: int, dealer: Hitbox) -> void:
	if not multiplayer.is_server() or is_dead:
		return

	if dealer.get_parent() is Enemy:
		return

	current_health -= amount

	print("Enemy taking damage: ", name)
	print("Health remaining: ", current_health)

	if current_health <= 0:
		die()
		
func find_nearest_player() -> CharacterBody2D:
	var game = get_tree().current_scene

	if game == null:
		return null

	var players = game.get_node_or_null("Players")

	if players == null:
		return null

	var nearest_player: CharacterBody2D = null
	var nearest_distance: float = INF

	#finds the nearest alive player
	for player in players.get_children():
		if not player is CharacterBody2D:
			continue

		if player.get("char_alive") == false:
			continue

		var distance = global_position.distance_squared_to(player.global_position)

		if distance < nearest_distance:
			nearest_distance = distance
			nearest_player = player

	return nearest_player

func die() -> void:
	if is_dead or not multiplayer.is_server():
		return

	play_death_animation.rpc()

	if animation_sprite.sprite_frames.has_animation("die"):
		await animation_sprite.animation_finished

	on_death_finished()
	died.emit()
	queue_free()

@rpc("authority", "call_local", "reliable")
func play_death_animation() -> void:
	is_dead = true
	velocity = Vector2.ZERO

	#disables hurt and hit boxes so damages dont take or do damage
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	hitbox.set_deferred("monitoring", false)
	hitbox.set_deferred("monitorable", false)

	#disables collision so players dont walk into dead enemies
	var collision = get_node_or_null("CollisionShape2D")
	if collision:
		collision.set_deferred("disabled", true)

	if animation_sprite.sprite_frames.has_animation("die"):
		animation_sprite.play("die")
	
	died.emit()

func on_death_finished() -> void:
	pass

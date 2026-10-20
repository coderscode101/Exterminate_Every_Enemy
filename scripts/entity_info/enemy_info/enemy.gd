class_name Enemy
extends CharacterBody2D


var max_health : int
var current_health : int
var speed : int
var damage : int
var stop_distance : float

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
	target = find_nearest_player()
	
	if target == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	
	chase_player()

func chase_player() -> void:	
	var distance = global_position.distance_to(target.global_position)

	if distance > stop_distance:
		var direction = global_position.direction_to(target.global_position)
		velocity = direction * speed
	else:
		velocity = Vector2.ZERO

	move_and_slide()
	
func take_damage(amount: int, dealer: Hitbox) -> void:
	current_health -= amount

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
	if is_dead:
		return

	is_dead = true
	velocity = Vector2.ZERO
	
	if animation_sprite.sprite_frames.has_animation("die"):
		animation_sprite.play("die")
		await animation_sprite.animation_finished
		
	queue_free()

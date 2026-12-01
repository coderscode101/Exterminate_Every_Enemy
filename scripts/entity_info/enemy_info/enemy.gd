class_name Enemy
extends CharacterBody2D

signal health_changed

signal status_changed(status_name: String, active: bool)

@export var max_health : int
@export var curr_health : int:
	set(value):
		curr_health = value
		health_changed.emit()

var speed : int
var damage : int
var face_direction : String
var stop_distance : float = 0

var is_dead : bool = false
var target : CharacterBody2D = null

var attack_range: float = 0.0
var attack_cooldown: float = 1.5
var attack_offset: float = 20.0
var can_attack: bool = true
var is_attacking: bool = false

var knockback_resistance: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
const KNOCKBACK_DECAY: float = 600.0

@onready var hurtbox : Hurtbox = $Hurtbox
@onready var hitbox : Hitbox = $Hitbox
@onready var animation_sprite : AnimatedSprite2D = $AnimatedSprite2D
@export var death_sound_stream: AudioStream = preload("res://assets/music/Enemies death sound.mp3")

var _active_slows: Dictionary = {}
var is_slowed: bool = false
var death_sound: AudioStreamPlayer2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	add_to_group("enemies")
	curr_health = max_health
	hurtbox.damage_received.connect(take_damage)
	
	if hitbox:
		hitbox.damage = damage

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		return

	if update_knockback(delta):
		return

	target = find_nearest_player()
	
	if target == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	
	chase_player()

@export var minimum_distance := 32
@export var separation_strength := 1.5

func get_separation_force() -> Vector2:
	var separation := Vector2.ZERO

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == self or enemy.is_dead:
			continue

		var offset = global_position - enemy.global_position
		var distance = offset.length()

		# Only separate if they are inside the minimum distance
		if distance > 0 and distance < minimum_distance:
			# Gets stronger the closer they are
			var closeness = 1.0 - (distance / minimum_distance)
			separation += offset.normalized() * closeness

	return separation * separation_strength


func chase_player() -> void:
	if is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		return
		
	var distance = global_position.distance_to(target.global_position)
	var direction = global_position.direction_to(target.global_position)
	var separation = get_separation_force()
	
	
	#Sees if enemy is in attacking range
	if attack_range > 0.0 and distance <= attack_range:
		velocity = separation * speed
		
		if can_attack:
			attack.rpc(direction)
			
	#checks when the enemy should stop chasing (this is mainly for ranged enemies)
	elif distance > stop_distance:
		var movement_direction = (direction + separation).limit_length(1.0)

		velocity = movement_direction * speed * get_slow_multiplier()
		update_anims(direction)
	else:
		velocity = separation * speed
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
			animation_sprite.play("back_walk")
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

	var attacker = dealer.get_parent()
	if attacker is Enemy or dealer.is_in_group("enemy_attacks"):
		return

	var applied_damage := mini(amount, curr_health)
	curr_health -= amount
	var killed := curr_health <= 0
	if applied_damage > 0 and attacker != null and attacker.is_in_group("players"):
		attacker.damage_dealt += applied_damage
		if killed:
			attacker.kills += 1

	print("Enemy taking damage: ", name)
	print("Health remaining: ", curr_health)

	if killed:
		die()
	
	apply_knockback(dealer)

func apply_knockback(dealer: Hitbox) -> void:
	if dealer.knockback_distance <= 0.0:
		return
	
	var distance: float = dealer.knockback_distance * (1.0 - knockback_resistance)
	if distance <= 0.0:
		return
	
	var attacker := dealer.get_parent() as Node2D
	if attacker == null:
		return
	
	var direction: Vector2 = attacker.global_position.direction_to(global_position)
	
	# starting speed needed to slide exactly x distance pixels while slowing down
	knockback_velocity = direction * sqrt(2.0 * KNOCKBACK_DECAY * distance)
 
# Moves the enemy along the knockback push. Returns true while a push is active.
func update_knockback(delta: float) -> bool:
	if knockback_velocity == Vector2.ZERO:
		return false
	
	velocity = knockback_velocity
	move_and_slide()
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)
	return true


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
	announce_boss_death()

	if animation_sprite.sprite_frames.has_animation("die"):
		await animation_sprite.animation_finished
		
	on_death_finished()
	queue_free()
	
	
@rpc("authority", "call_local", "reliable")
func play_death_animation() -> void:
	is_dead = true
	velocity = Vector2.ZERO
	
	# Play death sound on all clients
	play_death_sound()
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
	
func play_death_sound() -> void:
	var player := AudioStreamPlayer2D.new()
	player.stream = death_sound_stream
	player.global_position = global_position
	player.finished.connect(player.queue_free)
	get_tree().current_scene.add_child(player)
	player.play()
	
	
func announce_boss_death() -> void:
	pass


func on_death_finished() -> void:
	pass

@rpc("authority", "call_local", "reliable")
func attack(direction : Vector2) -> void:
	pass

func add_slow(source_id: int, multiplier: float) -> void:
	_active_slows[source_id] = clampf(multiplier, 0.0, 1.0)
	_update_slow_status()

func remove_slow(source_id: int) -> void:
	_active_slows.erase(source_id)
	_update_slow_status()

# Shows the slow icon only while at least one slow is active
func _update_slow_status() -> void:
	var slowed: bool = not _active_slows.is_empty()

	if slowed == is_slowed:
		return

	is_slowed = slowed
	set_status_visual("slow", slowed)

# Server only: shows or hides a status icon next to the health bar on every screen.
# Other effects use the same call, for example set_status_visual("burn", true)
func set_status_visual(status_name: String, active: bool) -> void:
	if multiplayer.is_server():
		show_status.rpc(status_name, active)

@rpc("authority", "call_local", "reliable")
func show_status(status_name: String, active: bool) -> void:
	status_changed.emit(status_name, active)

func get_slow_multiplier() -> float:
	var multiplier: float = 1.0
	for value in _active_slows.values():
		multiplier = minf(multiplier, float(value))
	return multiplier

class_name Enemy
extends CharacterBody2D

signal health_changed

signal status_changed(status_name: String, active: bool)

@export var max_health : int
@export var curr_health : int:
	set(value):
		if curr_health == value:
			return
		curr_health = value
		health_changed.emit()

enum WalkPose {
	IDLE,
	LEFT,
	RIGHT,
	UP,
	DOWN
}

@export var walk_pose: WalkPose = WalkPose.IDLE:
	set(value):
		if walk_pose == value:
			return
		walk_pose = value
		if is_node_ready() and not is_dead:
			_apply_walk_pose()

var speed : int
var damage : int
var stop_distance : float = 0

var is_dead : bool = false
var target : CharacterBody2D = null
var paused: bool = false

var attack_range: float = 0.0
var attack_cooldown: float = 1.5
var attack_offset: float = 20.0
var can_attack: bool = true
var is_attacking: bool = false

var knockback_resistance: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
const KNOCKBACK_DECAY: float = 600.0
const SEPARATION_CELL_SIZE: float = 32.0
const NETWORK_SNAP_DISTANCE_SQUARED: float = 128.0 * 128.0

static var _separation_grids: Dictionary[int, Dictionary] = {}
static var _separation_frame: int = -1

var _separation_position: Vector2
var _interpolation_origin: Vector2
var _snapshot_position: Vector2
var _interpolation_progress: float = 1.0
var _snapshot_interval: float = 1.0 / 30.0

@onready var hurtbox : Hurtbox = $Hurtbox
@onready var hitbox : Hitbox = $Hitbox
@onready var animation_sprite : AnimatedSprite2D = $AnimatedSprite2D
@export var death_sound_stream: AudioStream = preload("res://assets/music/Enemies death sound.mp3")

var _active_slows: Dictionary = {}
var is_slowed: bool = false
var death_sound: AudioStreamPlayer2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	apply_difficulty()
	add_to_group("enemies")
	_interpolation_origin = position
	_snapshot_position = position
	set_process(false)
	if not multiplayer.is_server():
		set_physics_process(false)
		_disable_collisions()
		var synchronizer := get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
		if synchronizer != null:
			if synchronizer.replication_interval > 0.0:
				_snapshot_interval = synchronizer.replication_interval
			synchronizer.synchronized.connect(_on_position_synchronized)
		_apply_walk_pose()
		return

	curr_health = max_health
	hurtbox.damage_received.connect(take_damage)
	if hitbox:
		hitbox.damage = damage

func apply_difficulty() -> void:
	max_health = maxi(1, roundi(max_health * GameNetwork.get_difficulty_multiplier()))

	if multiplayer.is_server():
		curr_health = max_health

func _process(delta: float) -> void:
	_interpolation_progress = minf(1.0, _interpolation_progress + delta / _snapshot_interval)
	position = _interpolation_origin.lerp(_snapshot_position, _interpolation_progress)
	if _interpolation_progress >= 1.0:
		set_process(false)


func _on_position_synchronized() -> void:
	var snapshot := position
	var render_position := _interpolation_origin.lerp(_snapshot_position, _interpolation_progress)
	if snapshot == _snapshot_position:
		if snapshot != render_position:
			position = render_position
		return

	_snapshot_position = snapshot
	if render_position.distance_squared_to(snapshot) > NETWORK_SNAP_DISTANCE_SQUARED:
		_interpolation_origin = snapshot
		_interpolation_progress = 1.0
		set_process(false)
		return

	_interpolation_origin = render_position
	_interpolation_progress = 0.0
	position = render_position
	set_process(true)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if paused:
		velocity = Vector2.ZERO
		return
		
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
	
	_advance_enemy(delta)


func _advance_enemy(_delta: float) -> void:
	chase_player()

@export var minimum_distance := 32
@export var separation_strength := 1.5

func get_separation_force() -> Vector2:
	if minimum_distance <= 0:
		return Vector2.ZERO

	var grid := _get_separation_grid()
	var center := global_position
	var radius := Vector2.ONE * minimum_distance
	var first_cell := _separation_cell(center - radius)
	var last_cell := _separation_cell(center + radius)
	var max_distance_squared := float(minimum_distance) * minimum_distance
	var separation := Vector2.ZERO
	for y in range(first_cell.y, last_cell.y + 1):
		for x in range(first_cell.x, last_cell.x + 1):
			var cell := Vector2i(x, y)
			if not grid.has(cell):
				continue
			for enemy: Enemy in grid[cell]:
				if not is_instance_valid(enemy) or enemy == self or enemy.is_dead:
					continue
				var offset := center - enemy._separation_position
				var distance_squared := offset.length_squared()
				if distance_squared > 0.0 and distance_squared < max_distance_squared:
					var distance := sqrt(distance_squared)
					var closeness := 1.0 - distance / minimum_distance
					separation += (offset / distance) * closeness

	return separation * separation_strength


func _get_separation_grid() -> Dictionary:
	var frame := Engine.get_physics_frames()
	if _separation_frame != frame:
		_separation_frame = frame
		_separation_grids.clear()

	var multiplayer_id := multiplayer.get_instance_id()
	if not _separation_grids.has(multiplayer_id):
		var grid: Dictionary[Vector2i, Array] = {}
		for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.is_dead or enemy.multiplayer != multiplayer or enemy.is_queued_for_deletion():
				continue
			enemy._separation_position = enemy.global_position
			var cell := _separation_cell(enemy._separation_position)
			if not grid.has(cell):
				grid[cell] = []
			grid[cell].append(enemy)
		_separation_grids[multiplayer_id] = grid

	return _separation_grids[multiplayer_id]


func _separation_cell(location: Vector2) -> Vector2i:
	return Vector2i((location / SEPARATION_CELL_SIZE).floor())


func chase_player() -> void:
	if paused:
		velocity = Vector2.ZERO
		return
		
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
		
		if can_attack and multiplayer.is_server():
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
		walk_pose = WalkPose.LEFT
	elif direction.x > 0:
		walk_pose = WalkPose.RIGHT
	elif direction.y < 0:
		walk_pose = WalkPose.UP
	elif direction.y > 0:
		walk_pose = WalkPose.DOWN
	else:
		walk_pose = WalkPose.IDLE


func _apply_walk_pose() -> void:
	var animation: StringName
	match walk_pose:
		WalkPose.IDLE:
			animation_sprite.pause()
			return
		WalkPose.LEFT, WalkPose.RIGHT:
			animation = &"side_walk"
		WalkPose.UP:
			animation = &"back_walk"
		WalkPose.DOWN:
			animation = &"front_walk"
	if animation_sprite.sprite_frames.has_animation(animation):
		animation_sprite.play(animation)
		if animation == &"side_walk":
			animation_sprite.flip_h = walk_pose == WalkPose.LEFT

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
	_disable_collisions()

	if animation_sprite.sprite_frames.has_animation("die"):
		animation_sprite.play("die")


func _disable_collisions() -> void:
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	hitbox.set_deferred("monitoring", false)
	hitbox.set_deferred("monitorable", false)

	var collision = get_node_or_null("CollisionShape2D")
	if collision:
		collision.set_deferred("disabled", true)
	
func play_death_sound() -> void:
	var player := AudioStreamPlayer2D.new()
	player.bus = "SFX"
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

class_name ColdSnapAbility
extends Hitbox

@export var cooldown: float = 1.2
@export var placement_distance: float = 0.0  # 0 = drop at the player's feet
@export var damage_per_tick: int = 3
@export var damage_interval: float = 0.5
@export_range(0.1, 1.0, 0.05) var slow_multiplier: float = 0.25
@export var ability_sound_stream: AudioStream = preload("res://assets/attacks/cold_snap.wav")

var can_use: bool = true
var ability_active: bool = false
var _home_position: Vector2 = Vector2.ZERO
var _cast_id: int = 0
var _tick_elapsed: float = 0.0
var _slowed_enemies: Dictionary = {} 

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var frost: AnimatedSprite2D = $cold_snap
@onready var ability_sound: AudioStreamPlayer2D = $AbilitySound


func _ready() -> void:
	damage = damage_per_tick
	crit_chance = 0.0
	knockback_distance = 0.0
	_home_position = position

	collision_layer = 0
	collision_mask = 1 
	monitoring = true
	monitorable = false

	frost.visible = false
	collision.disabled = true
	
	ability_sound.bus = "SFX"
	
	if ability_sound_stream != null:
		ability_sound.stream = ability_sound_stream

func get_lockout() -> float:
	var frames: SpriteFrames = frost.sprite_frames
	var animation_name: StringName = &"default"
	var frame_units: float = 0.0

	for frame_index in range(frames.get_frame_count(animation_name)):
		frame_units += frames.get_frame_duration(animation_name, frame_index)

	var fps: float = frames.get_animation_speed(animation_name) * frost.speed_scale
	return frame_units / maxf(fps, 0.001) + cooldown


func activate(direction: Vector2) -> void:
	if not can_use:
		return

	can_use = false
	_cast_id += 1
	var this_cast: int = _cast_id
	_tick_elapsed = 0.0

	var offset: Vector2 = direction.normalized() * placement_distance
	var cast_position: Vector2 = global_position + offset

	top_level = true
	global_position = cast_position
	global_rotation = 0.0

	frost.frame = 0
	frost.frame_progress = 0.0
	frost.visible = true
	frost.play(&"default")
	if ability_sound.stream != null:
		ability_sound.play()
	ability_active = true
	collision.set_deferred("disabled", false)

	await frost.animation_finished
	if not is_inside_tree() or this_cast != _cast_id:
		return

	_end_cast()

	if cooldown > 0.0:
		await get_tree().create_timer(cooldown).timeout
		if not is_inside_tree() or this_cast != _cast_id:
			return

	can_use = true


func _physics_process(delta: float) -> void:
	if not ability_active or not multiplayer.is_server():
		return

	var inside: Dictionary = {}
	for area in get_overlapping_areas():
		if not area is Hurtbox:
			continue

		var enemy := area.get_parent() as Enemy
		if enemy == null or enemy.is_dead:
			continue

		var enemy_id: int = enemy.get_instance_id()
		inside[enemy_id] = enemy
		if not _slowed_enemies.has(enemy_id):
			_slowed_enemies[enemy_id] = enemy
			enemy.add_slow(get_instance_id(), slow_multiplier)

	for enemy_id in _slowed_enemies.keys():
		if not inside.has(enemy_id):
			var enemy := _slowed_enemies[enemy_id] as Enemy
			if is_instance_valid(enemy):
				enemy.remove_slow(get_instance_id())
			_slowed_enemies.erase(enemy_id)

	_tick_elapsed += delta
	if _tick_elapsed >= maxf(damage_interval, 0.01):
		_tick_elapsed = 0.0
		for enemy in inside.values():
			if is_instance_valid(enemy) and not enemy.is_dead:
				enemy.take_damage(damage, self)


func cancel() -> void:
	_cast_id += 1
	_end_cast()
	can_use = true


func _end_cast() -> void:
	ability_active = false
	frost.stop()
	frost.visible = false
	ability_sound.stop()
	collision.set_deferred("disabled", true)

	if multiplayer.is_server():
		for enemy in _slowed_enemies.values():
			if is_instance_valid(enemy):
				enemy.remove_slow(get_instance_id())
	_slowed_enemies.clear()

	top_level = false
	position = _home_position
	rotation = 0.0

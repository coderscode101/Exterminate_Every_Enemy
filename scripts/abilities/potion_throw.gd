class_name PotionThrowAbility
extends Node2D

# Potion Healer special ability: a spinning potion thrown in the aim direction.
# It detaches from the player and flies on its own; where it lands it
# splashes and heals every player standing inside the splash radius.

@export var cooldown: float = 4.0
@export var throw_distance: float = 90.0  # how far from the player the potion lands
@export var flight_time: float = 0.5      # how long the potion is in the air
@export var arc_height: float = 28.0      # peak height of the throw
@export var spin_speed: float = 14.0      # potion rotation (radians/sec)
@export var radius: float = 36.0
@export var heal_amount: int = 20
@export var ability_sound_stream: AudioStream = preload("res://assets/attacks/healing_aura.wav")

var aim: Vector2
var can_use: bool = true
var ability_active: bool = false
var splash_active: bool = false
var _home_position: Vector2 = Vector2.ZERO
var _start_position: Vector2 = Vector2.ZERO
var _land_position: Vector2 = Vector2.ZERO
var _cast_id: int = 0
var _flight_elapsed: float = 0.0

@onready var potion: Sprite2D = $potion
@onready var splash: AnimatedSprite2D = $splash
@onready var ability_sound: AudioStreamPlayer2D = $AbilitySound


func _ready() -> void:
	_home_position = position
	potion.visible = false
	splash.visible = false

	if ability_sound_stream != null:
		ability_sound.stream = ability_sound_stream


# Total time before the potion can be thrown again (used by the cooldown bar)
func get_lockout() -> float:
	var frames: SpriteFrames = splash.sprite_frames
	var animation_name: StringName = &"default"
	var frame_units: float = 0.0

	for frame_index in range(frames.get_frame_count(animation_name)):
		frame_units += frames.get_frame_duration(animation_name, frame_index)

	var fps: float = frames.get_animation_speed(animation_name) * splash.speed_scale
	return flight_time + frame_units / maxf(fps, 0.001) + cooldown


func activate(direction: Vector2) -> void:
	if not can_use or direction == Vector2.ZERO:
		return

	can_use = false
	_cast_id += 1
	var this_cast: int = _cast_id
	_flight_elapsed = 0.0

	aim = direction.normalized()
	_start_position = get_parent().global_position
	_land_position = _start_position + aim * throw_distance

	# Stop following the player
	top_level = true
	global_position = _start_position
	global_rotation = 0.0

	potion.position = Vector2.ZERO
	potion.rotation = 0.0
	potion.visible = true
	ability_active = true

	await get_tree().create_timer(flight_time).timeout
	if not is_inside_tree() or this_cast != _cast_id:
		return

	_land()

	await splash.animation_finished
	if not is_inside_tree() or this_cast != _cast_id:
		return

	_end_cast()

	if cooldown > 0.0:
		await get_tree().create_timer(cooldown).timeout
		if not is_inside_tree() or this_cast != _cast_id:
			return

	can_use = true


func _physics_process(delta: float) -> void:
	if not ability_active:
		return

	_flight_elapsed += delta
	var progress: float = clampf(_flight_elapsed / maxf(flight_time, 0.01), 0.0, 1.0)

	global_position = _start_position.lerp(_land_position, progress)
	potion.position.y = -sin(progress * PI) * arc_height
	potion.rotation += spin_speed * delta


func _land() -> void:
	ability_active = false
	potion.visible = false
	global_position = _land_position

	splash.frame = 0
	splash.frame_progress = 0.0
	splash.visible = true
	splash.play(&"default")
	if ability_sound.stream != null:
		ability_sound.play()
	splash_active = true
	queue_redraw()

	if multiplayer.is_server():
		_heal_players_inside()


func _heal_players_inside() -> void:
	var caster = get_parent()
	for player in get_tree().get_nodes_in_group("players"):
		if not player.char_alive or player.is_spectating or player.is_queued_for_deletion():
			continue
		if global_position.distance_to(player.global_position) <= radius:
			caster.heals_given += player.restore_health(heal_amount)


# Called by the player on death / spectate
func cancel() -> void:
	_cast_id += 1
	_end_cast()
	can_use = true


func _end_cast() -> void:
	ability_active = false
	splash_active = false
	potion.visible = false
	splash.stop()
	splash.visible = false
	queue_redraw()

	# Reattach to the player
	top_level = false
	position = _home_position
	rotation = 0.0


func _draw() -> void:
	if not splash_active:
		return
	draw_circle(Vector2.ZERO, radius, Color(0.93, 0.1, 0.35, 0.18))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.93, 0.2, 0.45, 0.9), 1.5, true)

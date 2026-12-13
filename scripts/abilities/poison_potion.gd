class_name PoisonPotionAbility
extends Hitbox

# Poison Master special ability: a spinning potion thrown in the aim direction.
# It detaches from the player and flies on its own; where it lands it
# splashes, damaging and poisoning anything inside the splash radius.

@export var base_damage: int = 5
@export var cooldown: float = 3.0
@export var throw_distance: float = 90.0  # how far from the player the potion lands
@export var flight_time: float = 0.5      # how long the potion is in the air
@export var arc_height: float = 28.0      # peak height of the throw
@export var spin_speed: float = 14.0      # potion rotation (radians/sec)
@export var radius: float = 36.0
@export var poison_damage: int = 3
@export var poison_duration: float = 4.0
@export var ability_sound_stream: AudioStream = preload("res://assets/attacks/slash_swing.wav")

var aim: Vector2
var can_use: bool = true
var ability_active: bool = false
var splash_active: bool = false
var _home_position: Vector2 = Vector2.ZERO
var _start_position: Vector2 = Vector2.ZERO
var _land_position: Vector2 = Vector2.ZERO
var _cast_id: int = 0
var _flight_elapsed: float = 0.0

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var potion: Sprite2D = $potion
@onready var splash: AnimatedSprite2D = $splash
@onready var ability_sound: AudioStreamPlayer2D = $AbilitySound


func _ready() -> void:
	damage = base_damage
	crit_chance = 0.0
	knockback_distance = 0.0
	_home_position = position
	potion.visible = false
	splash.visible = false
	collision.disabled = true
	collision.shape.radius = radius
	area_entered.connect(_on_area_entered)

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

	if ability_sound.stream != null:
		ability_sound.play()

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
	splash_active = true
	queue_redraw()

	# Hitbox is live while the splash animation plays
	collision.set_deferred("disabled", false)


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
	collision.set_deferred("disabled", true)
	queue_redraw()

	# Reattach to the player
	top_level = false
	position = _home_position
	rotation = 0.0


func _on_area_entered(area: Area2D) -> void:
	if not multiplayer.is_server() or not splash_active:
		return

	if not area is Hurtbox or area.get_parent() == get_parent():
		return

	PoisonStatus.apply(get_parent(), area.get_parent(), poison_damage, poison_duration)


func _draw() -> void:
	if not splash_active:
		return
	draw_circle(Vector2.ZERO, radius, Color(0.64, 0.29, 0.64, 0.18))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.75, 0.4, 0.85, 0.9), 1.5, true)

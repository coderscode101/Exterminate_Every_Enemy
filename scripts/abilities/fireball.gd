class_name FireballAbility
extends Hitbox

@export var cooldown: float = 1.2
@export var reach: float = 25.0
@export var duration: float = 2.0
@export var speed: float = 200
@export var burn_damage: int = 4
@export var burn_duration: float = 3.0

@export var sound_max_distance: float = 900.0
@export var sound_volume_db: float = 3.0

var aim: Vector2
var can_use: bool = true
var ability_active: bool = false
var home_position: Vector2
var _cast_id: int = 0

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var fireball: AnimatedSprite2D = $fireball
@onready var ability_sound: AudioStreamPlayer2D = $AbilitySound

func _ready() -> void:
	damage = 40
	crit_chance = 0.0
	knockback_distance = 20
	home_position = position
	fireball.visible = false
	collision.disabled = true
	area_entered.connect(_on_area_entered)

	if ability_sound != null:
		ability_sound.bus = "SFX"
		ability_sound.max_distance = sound_max_distance
		ability_sound.volume_db = sound_volume_db


# Total time before the fireball can be cast again (used by the cooldown bar)
func get_lockout() -> float:
	return duration + cooldown


func activate(direction: Vector2) -> void:
	if not can_use or direction == Vector2.ZERO:
		return

	can_use = false
	_cast_id += 1
	var my_cast := _cast_id

	aim = direction.normalized()
	var spawn_pos: Vector2 = global_position + aim * reach

	# Stop following the player
	top_level = true
	global_position = spawn_pos
	global_rotation = aim.angle()

	collision.position = Vector2.ZERO
	fireball.position = Vector2.ZERO
	fireball.rotation = 0.0

	fireball.frame = 0
	fireball.visible = true
	fireball.play("default")
	ability_active = true

	if ability_sound != null:
		ability_sound.play()

	collision.set_deferred("disabled", false)

	await get_tree().create_timer(duration).timeout
	if my_cast != _cast_id:
		return # cancelled

	_end_cast()

	await get_tree().create_timer(cooldown).timeout
	if my_cast != _cast_id:
		return

	can_use = true


# Called by the player on death / spectate
func cancel() -> void:
	_cast_id += 1
	_end_cast()
	can_use = true


func _end_cast() -> void:
	ability_active = false
	fireball.stop()
	fireball.visible = false
	collision.set_deferred("disabled", true)

	# Reattach to the player
	top_level = false
	position = home_position
	rotation = 0.0


func _physics_process(delta: float) -> void:
	if ability_active:
		global_position += aim * speed * delta


func _on_area_entered(area: Area2D) -> void:
	if not multiplayer.is_server() or not ability_active:
		return

	if not area is Hurtbox or area.get_parent() == get_parent():
		return

	BurnStatus.ignite(get_parent(), area.get_parent(), burn_damage, burn_duration)

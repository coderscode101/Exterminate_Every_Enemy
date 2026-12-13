class_name SlashAttack
extends Hitbox

# Knight basic attack: a slash placed in the facing direction.
# It stays a child of the player, so it moves with the character.

@export var base_damage: int = 10
@export var base_crit_chance: float = 0.0
@export var base_knockback: int = 4

@export var cooldown: float = 1.0
@export var hitbox_reach: float = 15.0          # hitbox distance from the player
@export var sprite_reach: float = 15.0          # sprite distance (left/right)
@export var vertical_sprite_reach: float = 20.0 # sprite distance (up/down)
@export var attack_sound_stream: AudioStream = preload("res://assets/attacks/slash_swing.wav")

var aim: Vector2
var can_use: bool = true
var _cast_id: int = 0

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var sprite: AnimatedSprite2D = $Sprite
@onready var attack_sound: AudioStreamPlayer2D = get_node_or_null("AttackSound")

func _ready() -> void:
	damage = base_damage
	crit_chance = base_crit_chance
	knockback_distance = base_knockback
	sprite.visible = false
	collision.disabled = true
	sprite.animation_finished.connect(_end_slash)

	if attack_sound == null:
		attack_sound = AudioStreamPlayer2D.new()
		add_child(attack_sound)
		
		attack_sound.bus = "SFX"
		
	if attack_sound_stream != null:
		attack_sound.stream = attack_sound_stream

func get_lockout() -> float:
	return cooldown


func activate(direction: Vector2) -> void:
	if not can_use or direction == Vector2.ZERO:
		return

	can_use = false
	_cast_id += 1
	var my_cast := _cast_id

	aim = direction.normalized()

	var is_vertical := absf(aim.y) > absf(aim.x)
	var s_reach := vertical_sprite_reach if is_vertical else sprite_reach

	collision.position = aim * hitbox_reach
	sprite.position = aim * s_reach
	sprite.rotation = aim.angle()

	sprite.frame = 0
	sprite.visible = true
	sprite.play("default")

	if attack_sound != null:
		attack_sound.play()

	# Hitbox is live while the slash animation plays
	collision.set_deferred("disabled", false)

	await get_tree().create_timer(cooldown).timeout
	if my_cast != _cast_id:
		return # cancelled

	can_use = true


# Called by the player on death / spectate
func cancel() -> void:
	_cast_id += 1
	sprite.stop()
	_end_slash()
	can_use = true


func _end_slash() -> void:
	sprite.visible = false
	collision.set_deferred("disabled", true)
	collision.position = Vector2.ZERO
	sprite.position = Vector2.ZERO

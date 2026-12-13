class_name MagicBulletAttack
extends Hitbox

# Fire Mage basic attack: a short-range bolt fired in the facing direction.
# It detaches from the player and travels on its own; the next bolt
# can't be cast until this one has finished (plus an optional cooldown).

@export var base_damage: int = 10
@export var base_crit_chance: float = 0.0
@export var base_knockback: int = 4

@export var reach: float = 12.0      # spawn distance from the player
@export var speed: float = 160.0     # travel speed (px/sec)
@export var duration: float = 0.5    # how long the bolt flies
@export var cooldown: float = 0.15   # extra wait after the bolt ends
@export var attack_sound_stream: AudioStream = preload("res://assets/attacks/magic_bullet.wav")

var aim: Vector2
var can_use: bool = true
var ability_active: bool = false
var home_position: Vector2
var _cast_id: int = 0

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var sprite: AnimatedSprite2D = $Sprite
@onready var attack_sound: AudioStreamPlayer2D = get_node_or_null("AttackSound")

func _ready() -> void:
	damage = base_damage
	crit_chance = base_crit_chance
	knockback_distance = base_knockback
	home_position = position
	sprite.visible = false
	collision.disabled = true

	if attack_sound == null:
		attack_sound = get_node_or_null("SwingSound")
	if attack_sound == null:
		attack_sound = AudioStreamPlayer2D.new()
		add_child(attack_sound)
		
	attack_sound.bus = "SFX"
	
	if attack_sound_stream != null:
		attack_sound.stream = attack_sound_stream


# Total time before the bolt can be cast again (used by the cooldown bar)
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
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0

	sprite.frame = 0
	sprite.visible = true
	sprite.play("default")
	ability_active = true

	if attack_sound != null:
		attack_sound.play()

	collision.set_deferred("disabled", false)

	await get_tree().create_timer(duration).timeout
	if my_cast != _cast_id:
		return # cancelled

	_end_cast()

	if cooldown > 0.0:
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
	sprite.stop()
	sprite.visible = false
	collision.set_deferred("disabled", true)

	# Reattach to the player
	top_level = false
	position = home_position
	rotation = 0.0


func _physics_process(delta: float) -> void:
	if ability_active:
		global_position += aim * speed * delta

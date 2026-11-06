class_name FireballAbility
extends Hitbox

@export var cooldown: float = 1.2
@export var reach: float = 25.0
@export var duration: float = 4.0
@export var speed: float = 200.0

var aim : Vector2

var can_use: bool = true
var ability_active = false

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var fireball: AnimatedSprite2D = $fireball
@onready var ability_sound: AudioStreamPlayer2D = $SwingSound

func _ready() -> void:
	damage = 25
	crit_chance = 0.0
	knockback_distance = 8
	fireball.visible = false
	collision.disabled = true


func activate(direction: Vector2) -> void:
	if not can_use:
		return

	can_use = false
	aim = direction.normalized()

	collision.position = aim * reach
	fireball.position = aim * reach
	fireball.rotation = aim.angle()

	fireball.frame = 0
	fireball.visible = true
	fireball.play("default")
	ability_active = true

	if ability_sound.stream != null:
		ability_sound.play()

	collision.set_deferred("disabled", false)
	
	await get_tree().create_timer(duration).timeout
	
	ability_active = false
	fireball.visible = false
	collision.set_deferred("disabled", true)
	
	await get_tree().create_timer(cooldown).timeout
	can_use = true

func _physics_process(delta: float) -> void:
	if not aim == Vector2.ZERO and ability_active == true:
		fireball.position += aim * speed * delta
		fireball.position += aim * speed * delta

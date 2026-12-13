class_name CleaveAbility
extends Hitbox

@export var cooldown: float = 1.2
@export var reach: float = 25.0

var can_use: bool = true

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var slash: AnimatedSprite2D = $Slash
@onready var swing_sound: AudioStreamPlayer2D = $SwingSound

func _ready() -> void:
	damage = 25
	crit_chance = 0.0
	knockback_distance = 40.0
	slash.visible = false
	collision.disabled = true
	slash.animation_finished.connect(_on_slash_animation_finished)
	swing_sound.bus = "SFX"
func activate(direction: Vector2) -> void:
	if not can_use:
		return
	can_use = false

	var aim := direction.normalized()
	collision.position = aim * reach
	slash.position = aim * reach
	slash.rotation = aim.angle()

	slash.visible = true
	slash.play("default")
	
	if swing_sound.stream != null:
		swing_sound.play()
	
	# turn ON the hitbox together with the visual swing
	collision.set_deferred("disabled", false)

	await get_tree().create_timer(cooldown).timeout
	can_use = true


# Swing finished: the attack disappears and stops dealing damage
func _on_slash_animation_finished() -> void:
	slash.visible = false
	collision.set_deferred("disabled", true)

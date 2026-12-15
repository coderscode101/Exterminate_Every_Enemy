class_name PotionPoisonSlashAttack
extends SlashAttack

# Poison Master basic attack: the knight slash tinted purple.
# Anything it hits is also poisoned, taking damage over time.

@export var poison_damage: int = 2
@export var poison_duration: float = 3.0


func _ready() -> void:
	super()
	area_entered.connect(_on_area_entered)


func _on_area_entered(area: Area2D) -> void:
	if not multiplayer.is_server():
		return

	if not area is Hurtbox or area.get_parent() == get_parent():
		return

	PoisonStatus.apply(get_parent(), area.get_parent(), poison_damage, poison_duration)

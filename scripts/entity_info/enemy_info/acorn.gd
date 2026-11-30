class_name Acorn
extends Hitbox
# An acorn thrown by a Squirrel. It flies in a straight line, hurts players only,
# and disappears when it reaches a player or runs out of time.
# Damage is decided on the server (the player's hurtbox only reacts there);
# on the other screens the acorn is just the visual.

@export var speed: float = 140.0
@export var lifetime: float = 2.0

var direction: Vector2 = Vector2.RIGHT


func _ready() -> void:
	crit_chance = 0.0

	# Enemies check this group so acorns never damage other enemies
	add_to_group("enemy_attacks")

	area_entered.connect(_on_area_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


# Called by the squirrel before the acorn is added to the scene
func launch(aim: Vector2, acorn_damage: int) -> void:
	direction = aim.normalized()
	damage = acorn_damage
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta


# It flies over other enemies and only stops when it reaches a player
func _on_area_entered(area: Area2D) -> void:
	if area is Hurtbox and area.get_parent().is_in_group("players"):
		queue_free()

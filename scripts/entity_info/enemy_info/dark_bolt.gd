class_name DarkBolt
extends Hitbox

@export var speed: float = 120.0
@export var big_speed: float = 90.0
@export var big_scale: float = 2.5
@export var lifetime: float = 2.5

var direction: Vector2 = Vector2.RIGHT
var is_big: bool = false

@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	crit_chance = 0.0
	knockback_distance = 0.0

	add_to_group("enemy_attacks")

	area_entered.connect(_on_area_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)
	sprite.play("default")


func launch(aim: Vector2, bolt_damage: int, big: bool) -> void:
	direction = aim.normalized()
	damage = bolt_damage
	is_big = big
	rotation = direction.angle()

	if big:
		scale = Vector2(big_scale, big_scale)


func _physics_process(delta: float) -> void:
	var current_speed: float = big_speed if is_big else speed
	global_position += direction * current_speed * delta


func _on_area_entered(area: Area2D) -> void:
	if area is Hurtbox and area.get_parent().is_in_group("players"):
		queue_free()

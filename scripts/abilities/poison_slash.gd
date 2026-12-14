class_name PoisonSlashAbility
extends DashSlashAbility

@export var trail_duration: float = 4.0
@export var poison_damage: int = 3
@export var damage_interval: float = 0.5
@export var trail_width: float = 24.0


func _ready() -> void:
	slash = $poison_slash
	super()
	damage = 0
	
	
func _perform_dash(direction: Vector2) -> void:
	var body := get_parent() as CharacterBody2D
	if body == null:
		return
	var start := body.global_position
	await super._perform_dash(direction)
	if not is_inside_tree():
		return
	var finish := body.global_position
	if multiplayer.is_server() and finish.distance_to(start) > 4.0:
		body.spawn_poison_trail.rpc(start, finish, trail_duration, poison_damage, damage_interval, trail_width)

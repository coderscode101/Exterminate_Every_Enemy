class_name EvilWizard
extends Enemy

const DARK_BOLT_SCENE : PackedScene = preload("res://scenes/dark_bolt.tscn")

@export var cast_range : float = 150.0
@export var cast_cooldown : float = 1.5
@export var bolt_damage : int = 8
@export var big_bolt_damage : int = 25
@export var big_bolt_every : int = 5

var cast_timer : float = 1.0
var casts_done : int = 0


func _ready() -> void:
	max_health = 45
	speed = 25
	damage = 8
	stop_distance = 90

	super._ready()


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		return

	if update_knockback(delta):
		return

	target = find_nearest_player()

	if target == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if multiplayer.is_server():
		attempt_cast(delta)

	run_from_player()


func attempt_cast(delta: float) -> void:
	cast_timer -= delta
	if cast_timer > 0.0:
		return

	if global_position.distance_to(target.global_position) > cast_range:
		return

	cast_timer = cast_cooldown
	casts_done += 1
	var big : bool = casts_done % big_bolt_every == 0
	cast_bolt.rpc(global_position.direction_to(target.global_position), big)


@rpc("authority", "call_local", "reliable")
func cast_bolt(direction: Vector2, big: bool) -> void:
	var bolt : DarkBolt = DARK_BOLT_SCENE.instantiate()
	bolt.launch(direction, big_bolt_damage if big else bolt_damage, big)
	get_tree().current_scene.add_child(bolt)
	bolt.global_position = global_position + direction.normalized() * 10.0


func run_from_player() -> void:
	if is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var distance = global_position.distance_to(target.global_position)
	var direction = global_position.direction_to(target.global_position)

	if distance < stop_distance:
		velocity = direction * speed * get_slow_multiplier() * -1
		update_anims(direction)
		move_and_slide()
	else:
		chase_player()

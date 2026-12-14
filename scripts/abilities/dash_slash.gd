
class_name DashSlashAbility
extends Hitbox

@export var cooldown: float = 5.0
@export var dash_speed: float = 900.0
@export var max_dash_distance: float = 700.0
@export var hit_radius: float = 19.0
@export var base_damage: int = 20

@onready var slash: AnimatedSprite2D = $shadow_slash

var can_use: bool = true
var _casting := false
var _hit_targets: Dictionary = {}

func _ready() -> void:
	damage = base_damage
	crit_chance = 0.0
	knockback_distance = 12.0
	monitoring = false
	monitorable = false
	slash.visible = false
	slash.animation_finished.connect(_on_slash_animation_finished)

func get_lockout() -> float:
	return cooldown

func activate(direction: Vector2) -> void:
	if not can_use or direction.is_zero_approx():
		return

	can_use = false
	_casting = true

	var body := get_parent() as CharacterBody2D

	if multiplayer.is_server():
		if body != null:
			body.is_dashing = true
			body.velocity = Vector2.ZERO


		await _perform_dash(direction.normalized())

		if body != null and is_instance_valid(body):
			body.is_dashing = false
	_play_slash(direction.normalized())
	
	_casting = false

	await get_tree().create_timer(cooldown).timeout

	if is_inside_tree():
		can_use = true

func _perform_dash(direction: Vector2) -> void:
	var body := get_parent() as CharacterBody2D
	if body == null:
		return

	var space := body.get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = hit_radius

	_hit_targets.clear()

	var ignored_enemies: Array[Enemy] = []

	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Enemy and is_instance_valid(node):
			var enemy := node as Enemy
			body.add_collision_exception_with(enemy)
			ignored_enemies.append(enemy)

	var travelled := 0.0
	var step := 8.0

	while travelled < max_dash_distance:
		var distance := minf(step, max_dash_distance - travelled)

		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = shape
		query.transform = Transform2D(
			0.0,
			body.global_position + direction * distance
		)
		query.collision_mask = 1
		query.collide_with_areas = true
		query.collide_with_bodies = false
		query.exclude = [body.get_rid()]

		for result in space.intersect_shape(query, 32):
			var area := result.get("collider") as Area2D

			if area is Hurtbox:
				var enemy := area.get_parent()

				if enemy is Enemy and not enemy.is_dead:
					if not _hit_targets.has(enemy.get_instance_id()):
						_hit_targets[enemy.get_instance_id()] = true
						enemy.take_damage(damage, self)

		var collision := body.move_and_collide(direction * distance)
		travelled += distance

		if collision != null:
			break

		await get_tree().physics_frame

	if is_instance_valid(body):
		for enemy in ignored_enemies:
			if is_instance_valid(enemy):
				body.remove_collision_exception_with(enemy)

func cancel() -> void:
	_casting = false
	can_use = true
	
func _play_slash(direction: Vector2) -> void:
	slash.visible = true
	slash.rotation = direction.angle()
	slash.play("default")
	slash.position = Vector2(10, 0).rotated(direction.angle())

func _on_slash_animation_finished() -> void:
	slash.visible = false
	slash.stop()

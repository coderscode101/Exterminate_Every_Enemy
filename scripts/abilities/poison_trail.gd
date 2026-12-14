
class_name PoisonTrail
extends Area2D

var duration := 4.0
var tick_damage := 3
var tick_interval := 0.5
var elapsed := 0.0
var tick_elapsed := 0.0
var trail_start := Vector2.ZERO
var trail_end := Vector2.ZERO
var trail_width := 24.0
var damage_source: Hitbox

func setup(
	from: Vector2,
	to: Vector2,
	seconds: float,
	damage_per_tick: int,
	interval: float,
	width: float
) -> void:
	trail_start = from
	trail_end = to
	duration = seconds
	tick_damage = damage_per_tick
	tick_interval = interval
	trail_width = width

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false

	# Draw the trail above the ground.
	z_index = 2

	# Position the trail at its starting point.
	global_position = trail_start

	var delta := trail_end - trail_start
	var length := maxf(delta.length(), 1.0)

	# Collision area covering the entire dash path.
	var shape := RectangleShape2D.new()
	shape.size = Vector2(length, trail_width)

	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = delta * 0.5
	collision.rotation = delta.angle()
	add_child(collision)

	damage_source = Hitbox.new()
	damage_source.damage = tick_damage
	damage_source.crit_chance = 0.0
	add_child(damage_source)

	queue_redraw()

func _physics_process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		queue_free()
		return

	if not multiplayer.is_server():
		return

	tick_elapsed += delta

	if tick_elapsed >= maxf(tick_interval, 0.05):
		tick_elapsed = 0.0

		for area in get_overlapping_areas():
			if area is Hurtbox:
				var enemy := area.get_parent()

				if enemy is Enemy and not enemy.is_dead:
					enemy.take_damage(tick_damage, damage_source)

func _draw() -> void:
	var delta := trail_end - trail_start
	var length := delta.length()

	if length <= 0.0:
		return

	draw_set_transform(Vector2.ZERO, delta.angle())

	draw_rect(
		Rect2(
			Vector2(0, -trail_width * 0.5),
			Vector2(length, trail_width)
		),
		Color(0.35, 0.9, 0.12, 0.45)
	)

	draw_set_transform(Vector2.ZERO, 0.0)

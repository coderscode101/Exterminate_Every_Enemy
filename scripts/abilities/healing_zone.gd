class_name HealingZoneAbility
extends Node2D

@export var cooldown: float = 8.0
@export var duration: float = 5.0
@export var radius: float = 48.0
@export var heal_amount: int = 4
@export var heal_interval: float = 0.5
@export var ability_sound_stream: AudioStream = preload("res://assets/attacks/healing_aura.wav")

var can_use: bool = true
var ability_active: bool = false
var _home_position: Vector2 = Vector2.ZERO
var _cast_id: int = 0
var _tick_elapsed: float = 0.0

@onready var zone: AnimatedSprite2D = $heal_zone
@onready var ability_sound: AudioStreamPlayer2D = $AbilitySound


func _ready() -> void:
	_home_position = position
	zone.visible = false

	ability_sound.bus = "SFX"

	if ability_sound_stream != null:
		ability_sound.stream = ability_sound_stream


func get_lockout() -> float:
	return duration + cooldown


func activate(_direction: Vector2) -> void:
	if not can_use:
		return

	can_use = false
	_cast_id += 1
	var this_cast: int = _cast_id
	_tick_elapsed = 0.0

	top_level = true
	global_position = get_parent().global_position
	global_rotation = 0.0

	zone.frame = 0
	zone.visible = true
	zone.play(&"default")
	if ability_sound.stream != null:
		ability_sound.play()
	ability_active = true
	queue_redraw()

	await get_tree().create_timer(duration).timeout
	if not is_inside_tree() or this_cast != _cast_id:
		return

	_end_cast()

	if cooldown > 0.0:
		await get_tree().create_timer(cooldown).timeout
		if not is_inside_tree() or this_cast != _cast_id:
			return

	can_use = true


func _physics_process(delta: float) -> void:
	if not ability_active or not multiplayer.is_server():
		return

	_tick_elapsed += delta
	if _tick_elapsed >= maxf(heal_interval, 0.01):
		_tick_elapsed = 0.0
		_heal_players_inside()


func _heal_players_inside() -> void:
	var caster = get_parent()
	for player in get_tree().get_nodes_in_group("players"):
		if not player.char_alive or player.is_spectating or player.is_queued_for_deletion():
			continue
		if global_position.distance_to(player.global_position) <= radius:
			caster.heals_given += player.restore_health(heal_amount)


func cancel() -> void:
	_cast_id += 1
	_end_cast()
	can_use = true


func _end_cast() -> void:
	ability_active = false
	zone.stop()
	zone.visible = false
	ability_sound.stop()
	queue_redraw()

	top_level = false
	position = _home_position
	rotation = 0.0


func _draw() -> void:
	if not ability_active:
		return
	draw_circle(Vector2.ZERO, radius, Color(1.0, 0.95, 0.45, 0.18))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 0.95, 0.55, 0.9), 1.5, true)

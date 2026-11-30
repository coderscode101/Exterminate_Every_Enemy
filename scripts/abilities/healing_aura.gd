class_name HealingAuraAbility
extends Node2D

@export var radius: float = 60.0
@export var heal_amount: int = 5
@export_range(0.1, 6.0, 0.1) var heal_interval: float = 1.0
@export_range(0.1, 30.0, 0.1) var duration: float = 6.0
@export_range(0.1, 30.0, 0.1) var recharge_time: float = 6.0
@export var activate_sound_stream: AudioStream = preload("res://assets/attacks/healing_aura.wav")

var charge_left: float = 0.0
var heal_elapsed: float = 0.0
var activate_sound: AudioStreamPlayer2D

var can_use: bool:
	get:
		return visible or charge_left >= duration


func _ready() -> void:
	charge_left = duration

	if activate_sound_stream != null:
		activate_sound = AudioStreamPlayer2D.new()
		activate_sound.stream = activate_sound_stream
		add_child(activate_sound)

func activate(_direction: Vector2) -> void:
	if not multiplayer.is_server() or not can_use:
		return

	_set_aura.rpc(not visible, charge_left)


@rpc("authority", "call_local", "reliable")
func _set_aura(active: bool, seconds_left: float) -> void:
	var bard = get_parent()
	if active and (not bard.char_alive or bard.is_spectating):
		return

	visible = active
	charge_left = seconds_left
	heal_elapsed = 0.0

	if active and activate_sound != null:
		activate_sound.play()

func _physics_process(delta: float) -> void:
	if not visible:
		charge_left = minf(duration, charge_left + delta * duration / recharge_time)
		return

	if not get_parent().char_alive:
		cancel()
		return

	var active_delta = minf(delta, charge_left)
	charge_left -= active_delta

	if multiplayer.is_server():
		heal_elapsed += active_delta
		if heal_elapsed >= heal_interval or is_equal_approx(heal_elapsed, heal_interval):
			heal_elapsed = maxf(0.0, heal_elapsed - heal_interval)
			_heal_allies()

	if charge_left <= 0.0:
		if multiplayer.is_server():
			_set_aura.rpc(false, 0.0)
		else:
			hide()


func _heal_allies() -> void:
	var bard = get_parent()
	for player in get_tree().get_nodes_in_group("players"):
		if not player.char_alive or player.is_spectating or player.is_queued_for_deletion():
			continue
		if bard.global_position.distance_to(player.global_position) <= radius:
			player.curr_health = mini(player.curr_health + heal_amount, player.max_health)


func cancel() -> void:
	if visible and multiplayer.is_server():
		_set_aura.rpc(false, duration)
	else:
		_set_aura(false, duration)


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(0.37, 0.92, 0.67, 0.18))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.55, 1.0, 0.77, 0.9), 1.5, true)

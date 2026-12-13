class_name AuraAbility
extends Node2D

@export var radius: float = 60.0
@export var heal_amount: int = 2
@export_range(0.1, 6.0, 0.1) var heal_interval: float = 1.0
@export_range(1.0, 2.0, 0.05) var speed_multiplier: float = 1.15
@export_range(0.1, 30.0, 0.1) var switch_cooldown: float = 6.0
@export var activate_sound_stream: AudioStream = preload("res://assets/attacks/healing_aura.wav")

@onready var bard: CharacterBody2D = get_parent()

var speed_active: bool = false
var heal_elapsed: float = 0.0
var activate_sound: AudioStreamPlayer2D

var can_use: bool:
	get:
		return _is_active() and bard.ability_cooldown_left <= 0.0


func _ready() -> void:
	visible = _is_active()

	if activate_sound_stream != null:
		activate_sound = AudioStreamPlayer2D.new()
		activate_sound.bus = "SFX" 
		activate_sound.stream = activate_sound_stream
		add_child(activate_sound)


func get_lockout() -> float:
	return switch_cooldown


func activate(_direction: Vector2) -> void:
	if multiplayer.is_server() and can_use:
		bard.sync_aura_state.rpc(not speed_active, switch_cooldown, true)


func apply_mode_change(value: bool, play_sound: bool) -> void:
	if speed_active == value:
		return
	speed_active = value
	if multiplayer.is_server():
		if speed_active:
			add_to_group("speed_auras")
		else:
			remove_from_group("speed_auras")
	heal_elapsed = 0.0
	queue_redraw()
	if play_sound and _is_active() and activate_sound != null:
		activate_sound.play()


func _physics_process(delta: float) -> void:
	visible = _is_active()
	if not visible:
		heal_elapsed = 0.0
		return

	if not multiplayer.is_server() or speed_active:
		return

	heal_elapsed += delta
	if heal_elapsed >= heal_interval or is_equal_approx(heal_elapsed, heal_interval):
		heal_elapsed = maxf(0.0, heal_elapsed - heal_interval)
		for player in get_tree().get_nodes_in_group("players"):
			if _affects_player(player) and player.curr_health < player.max_health:
				player.curr_health = mini(player.curr_health + heal_amount, player.max_health)


func speed_multiplier_for(player: CharacterBody2D) -> float:
	if _is_active() and speed_active and _affects_player(player):
		return speed_multiplier
	return 1.0


func _is_active() -> bool:
	return (
		bard.char_alive and not bard.is_spectating
		and not bard.is_queued_for_deletion() and not is_queued_for_deletion()
	)


func _affects_player(player: CharacterBody2D) -> bool:
	return (
		player.char_alive and not player.is_spectating and not player.is_queued_for_deletion()
		and global_position.distance_squared_to(player.global_position) <= radius * radius
	)


func _draw() -> void:
	var fill := Color(0.37, 0.92, 0.67, 0.18)
	var outline := Color(0.55, 1.0, 0.77, 0.9)
	if speed_active:
		fill = Color(0.3, 0.62, 1.0, 0.18)
		outline = Color(0.55, 0.8, 1.0, 0.9)

	draw_circle(Vector2.ZERO, radius, fill)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, outline, 1.5, true)

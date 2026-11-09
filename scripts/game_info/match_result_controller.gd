
extends Node

@onready var players = $"../Players"
@onready var round_manager = $"../RoundManager"
@onready var result_panel = $"../CanvasLayer/GameResultPanel"
@onready var result_label = $"../CanvasLayer/GameResultPanel/VBoxContainer/ResultLabel"
@onready var play_again_button: Button = $"../CanvasLayer/GameResultPanel/VBoxContainer/PlayAgainButton"

var match_finished: bool = false
var had_alive_player: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	result_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	result_panel.hide()
	play_again_button.hide()
	play_again_button.process_mode = Node.PROCESS_MODE_ALWAYS
	play_again_button.visible = (
	multiplayer.get_unique_id() == GameNetwork.lobby_host_id
)
	play_again_button.pressed.connect(_on_play_again_button_pressed)
	
func _on_play_again_button_pressed() -> void:
	if multiplayer.get_unique_id() != GameNetwork.lobby_host_id:
		return

	play_again_button.disabled = true

	GameNetwork.request_play_again.rpc_id(1)
	
	
func _process(_delta: float) -> void:
	if not multiplayer.is_server() or match_finished:
		return

	# Victory
	if round_manager.game_won:
		show_victory.rpc()
		return

	# Check if any player is alive
	var anyone_alive: bool = false

	for player in players.get_children():
		if not player is CharacterBody2D:
			continue

		var health = player.get("curr_health")

		if health != null and health > 0:
			anyone_alive = true
			break

	if anyone_alive:
		had_alive_player = true

	# Game Lost
	if had_alive_player and not anyone_alive:
		show_loss.rpc()


@rpc("authority", "call_local", "reliable")
func show_victory() -> void:
	if match_finished:
		return

	match_finished = true
	result_label.text = "YOU DID IT!"
	play_again_button.visible = (
	GameNetwork.lobby_host_id > 1
	and multiplayer.get_unique_id() == GameNetwork.lobby_host_id
)
	result_panel.show()
	get_tree().paused = true


@rpc("authority", "call_local", "reliable")
func show_loss() -> void:
	if match_finished:
		return

	match_finished = true
	result_label.text = "GAME OVER!"
	play_again_button.visible = (
	GameNetwork.lobby_host_id > 1
	and multiplayer.get_unique_id() == GameNetwork.lobby_host_id
)
	result_panel.show()
	get_tree().paused = true

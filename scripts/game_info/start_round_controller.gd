extends Node

const GAMEPLAY_SCENE := "res://scenes/round_game.tscn"

var round_started := false
var transitioning := false


func request_start_round() -> void:
	if round_started or transitioning:
		return

	if not multiplayer.has_multiplayer_peer():
		return

	print("Requesting Start Round from AWS server")

	request_start_round_server.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func request_start_round_server() -> void:
	if not multiplayer.is_server():
		return

	if transitioning or round_started:
		return

	var sender_id := multiplayer.get_remote_sender_id()

	if not multiplayer.get_peers().has(sender_id):
		return

	print("AWS server received Start Round from: ", sender_id)

	transitioning = true

	# Change the server scene first.
	var error := get_tree().change_scene_to_file(GAMEPLAY_SCENE)

	if error != OK:
		transitioning = false
		push_error("Server failed to load gameplay scene")
		return

	await get_tree().scene_changed

	round_started = true
	transitioning = false

	print("AWS server loaded gameplay scene")

	# Tell every connected client to change scenes.
	load_gameplay_scene.rpc()


@rpc("authority", "call_remote", "reliable")
func load_gameplay_scene() -> void:
	if multiplayer.is_server():
		return

	if round_started:
		return

	round_started = true

	print("Loading gameplay scene on client")

	var error := get_tree().change_scene_to_file(GAMEPLAY_SCENE)

	if error != OK:
		round_started = false
		push_error("Client failed to load gameplay scene")
		return

	await get_tree().scene_changed

	print("Client gameplay scene loaded!")

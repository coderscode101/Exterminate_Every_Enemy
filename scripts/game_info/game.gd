extends Node2D

const PLAYER_SCENE : Resource = preload("res://scenes/player.tscn")
const MAX_SPAWN_ATTEMPTS := 10
const CLASS_CHANGE_RANGE := 38.0

@onready var players = $Players
@onready var class_change_box = $ClassChangeBox
@onready var class_change_prompt = $ClassChangeBox/Prompt
@onready var class_selection_screen = get_node_or_null("ClassSelectionScreen")
@onready var class_selection = get_node_or_null("ClassSelectionScreen/ClassSelection")

@onready var difficulty_option: OptionButton = $CanvasLayer/DifficultyOption
@onready var difficulty_label: Label = $CanvasLayer/DifficultyLabel

@onready var button_sound: AudioStreamPlayer = $ButtonSound

var spawn_request_running := false
var selected_class_id: String = ""
var connected_to_lobby: bool = false
@onready var start_round_button: Button = get_node_or_null("CanvasLayer/StartRoundButton") as Button

var start_round_requested := false


func _ready() -> void:
	print("CURRENT SCENE: ", scene_file_path)
	print("SCENE NODE: ", name)
	
	setup_difficulty_options()
	difficulty_option.hide()
	difficulty_label.hide()
	
	if start_round_button != null:
		start_round_button.hide()
		start_round_button.disabled = true

	multiplayer.connected_to_server.connect(_on_connected_to_server)
	$MultiplayerSpawner.spawned.connect(_on_replication_spawned)

	if GameNetwork.running_dedicated_server:
		if class_selection_screen != null:
			class_selection_screen.hide()
		return

	if class_selection_screen == null:
		if scene_file_path == GameNetwork.ROUND_GAME_SCENE:
			call_deferred("request_spawn_until_present", true)
		return

	class_selection.class_selected.connect(_on_class_selected)
	if multiplayer.get_peers().has(1):
		connected_to_lobby = true
		selected_class_id = GameNetwork.selected_class_id
		if not selected_class_id.is_empty():
			class_selection_screen.hide()
			call_deferred("request_spawn_until_present", true)
			return

	class_selection_screen.show()


func _on_class_selected(class_id: String) -> void:
	var local_player = players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local_player != null and not is_near_class_change_box(local_player):
		local_player.is_selecting_class = false
		GameNetwork.set_class_selecting.rpc_id(1, false)
		class_selection_screen.hide()
		return

	selected_class_id = class_id
	GameNetwork.selected_class_id = class_id

	print("Class selected: ", selected_class_id)

	if not connected_to_lobby:
		return

	if local_player != null:
		GameNetwork.submit_class.rpc_id(1, class_id)
		local_player.is_selecting_class = false
		GameNetwork.set_class_selecting.rpc_id(1, false)
		class_selection_screen.hide()
	else:
		request_spawn_until_present()


func is_near_class_change_box(player: Node2D) -> bool:
	return player != null and player.global_position.distance_to(class_change_box.global_position) <= CLASS_CHANGE_RANGE


func _unhandled_key_input(event: InputEvent) -> void:
	if not connected_to_lobby or GameNetwork.round_started or start_round_requested:
		return

	var local_player = players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local_player == null or local_player.chat_input.has_focus():
		return

	if class_selection_screen.visible:
		if event.is_action_pressed("ui_cancel"):
			local_player.is_selecting_class = false
			GameNetwork.set_class_selecting.rpc_id(1, false)
			class_selection_screen.hide()
			get_viewport().set_input_as_handled()
		return

	if event.pressed and not event.echo and event.physical_keycode == KEY_E and is_near_class_change_box(local_player):
		local_player.is_selecting_class = true
		GameNetwork.set_class_selecting.rpc_id(1, true)
		class_selection.select_class_button.disabled = false
		class_selection_screen.show()
		get_viewport().set_input_as_handled()


func _on_replication_spawned(player: Node) -> void:
	print("MultiplayerSpawner created player ", player.name)

	if GameNetwork.running_dedicated_server:
		return

	if player.name == str(multiplayer.get_unique_id()):
		print("Player spawned!")
		selected_class_id = player.class_id
		GameNetwork.selected_class_id = selected_class_id

		if class_selection_screen != null:
			class_selection_screen.hide()


func _on_connected_to_server() -> void:
	connected_to_lobby = true

	print("Successfully connected to lobby! Local peer: ", multiplayer.get_unique_id())

	if scene_file_path == GameNetwork.ROUND_GAME_SCENE:
		request_spawn_until_present(true)
	elif not selected_class_id.is_empty():
		request_spawn_until_present()
	

func request_spawn_until_present(skip_selection: bool = false) -> void:
	if not skip_selection:
		if selected_class_id.is_empty() or not connected_to_lobby:
			return

	if spawn_request_running:
		return

	spawn_request_running = true

	for attempt in range(MAX_SPAWN_ATTEMPTS):
		if not is_inside_tree() or not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
			spawn_request_running = false
			return

		var local_id = multiplayer.get_unique_id()

		if local_id > 1 and players.has_node(str(local_id)):
			print("Local player successfully spawned: ", local_id)
			GameNetwork.submit_username.rpc_id(1, GameNetwork.username)
			spawn_request_running = false
			return

		print("Requesting player spawn for peer ", local_id, " (attempt ", attempt + 1, ")")

		# Send the chosen class first so the server has it before spawning
		if not skip_selection and not selected_class_id.is_empty():
			GameNetwork.submit_class.rpc_id(1, selected_class_id)

		GameNetwork.player_game_ready.rpc_id(1)
		await get_tree().create_timer(1.0).timeout

	spawn_request_running = false
	push_error("Player did not replicate after %d requests. Inspect server logs and client MultiplayerSpawner errors." % MAX_SPAWN_ATTEMPTS)


func spawn_player(peer_id: int) -> bool:
	if not multiplayer.is_server():
		return false

	var player_name = str(peer_id)

	if players.has_node(player_name):
		return true

	var player = PLAYER_SCENE.instantiate()
	player.name = player_name

	player.position = Vector2(
		-12 + players.get_child_count() * 24,
		-48
	)

	# Use the class this peer picked (falls back to the default)
	player.class_id = GameNetwork.player_classes.get(peer_id, PlayerCharacter.DEFAULT_CLASS)
	players.add_child(player)

	print("Spawned player: ", peer_id)
	return true


func _process(_delta: float) -> void:
	if multiplayer.is_server():
		return
	if start_round_button == null:
		return

	var local_player = players.get_node_or_null(str(multiplayer.get_unique_id()))
	var selecting_class = class_selection_screen != null and class_selection_screen.visible
	class_change_prompt.visible = (
		is_near_class_change_box(local_player)
		and not selecting_class
		and not GameNetwork.round_started
		and not start_round_requested
	)

	var is_host: bool = (
		multiplayer.has_multiplayer_peer()
		and GameNetwork.lobby_host_id > 1
		and multiplayer.get_unique_id() == GameNetwork.lobby_host_id
	)
	
	var can_show_difficulty: bool = (
	local_player != null
	and not selecting_class
	and not GameNetwork.round_started
	and not start_round_requested
)

	difficulty_option.visible = can_show_difficulty
	difficulty_label.visible = can_show_difficulty

	difficulty_option.disabled = not is_host

	if difficulty_option.selected != GameNetwork.selected_difficulty:
		difficulty_option.select(GameNetwork.selected_difficulty)
	var can_show: bool = (
		is_host
		and local_player != null
		and not selecting_class
		and not GameNetwork.round_started
		and not start_round_requested
	)

	var can_start: bool = (
		can_show
		and GameNetwork.all_players_in_lobby
	)

	start_round_button.visible = can_start
	start_round_button.disabled = not can_start

	if Input.is_action_just_pressed("ui_accept"):
		print("MY PEER ID: ", multiplayer.get_unique_id())

		for player in $Players.get_children():
			print(
				"PLAYER NODE: ", player.name,
				" MATCHES ME: ",
				player.name == str(multiplayer.get_unique_id())
			)


func remove_player(peer_id: int) -> void:
	if not multiplayer.is_server():
		return

	var player = players.get_node_or_null(str(peer_id))

	if player:
		player.queue_free()


func _on_start_round_button_pressed() -> void:
	if start_round_requested:
		return

	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		return

	if multiplayer.get_unique_id() != GameNetwork.lobby_host_id:
		return

	if not GameNetwork.all_players_in_lobby:
		return
		
	play_button_sound()
	
	start_round_requested = true

	start_round_button.disabled = true
	start_round_button.hide()

	GameNetwork.request_start_round.rpc_id(1)

func setup_difficulty_options() -> void:
	difficulty_option.clear()
	difficulty_option.add_item("Easy", 0)
	difficulty_option.add_item("Normal", 1)
	difficulty_option.add_item("Hard", 2)

	difficulty_option.select(GameNetwork.selected_difficulty)

	difficulty_option.item_selected.connect(
		_on_difficulty_selected
	)
	
func _on_difficulty_selected(index: int) -> void:
	play_button_sound()
	GameNetwork.submit_difficulty.rpc_id(1, index)


func play_button_sound() -> void:
	button_sound.play()

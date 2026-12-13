extends Node

signal win_save_finished

const BOARDS = {
	"damage": "Damage",
	"kills": "Kills",
	"wins": "Wins",
	"fastest_clear": "Clear time"
}

const YOUR_ROW_COLOR = Color(1.0, 0.86, 0.57)

@onready var players = $"../Players"
@onready var round_manager = $"../RoundManager"
@onready var http_request = HTTPRequest.new()

@onready var result_panel = $"../CanvasLayer/GameResultPanel"
@onready var result_label = result_panel.get_node("%ResultLabel")
@onready var result_actions = result_panel.get_node("%ResultActions")
@onready var play_again_button = result_panel.get_node("%PlayAgainButton")
@onready var back_to_lobby_button = result_panel.get_node("%BackToLobbyButton")

@onready var match_summary = result_panel.get_node("%MatchSummary")
@onready var match_table = result_panel.get_node("%MatchTable")

@onready var board_selector = result_panel.get_node("%BoardSelector")
@onready var board_status = result_panel.get_node("%BoardStatus")
@onready var rank_label = result_panel.get_node_or_null("%RankLabel")
@onready var board_table = result_panel.get_node("%BoardTable")

@onready var panel_size = Vector2(
	result_panel.offset_right - result_panel.offset_left,
	result_panel.offset_bottom - result_panel.offset_top
)

@onready var title_size = result_label.get_theme_font_size("font_size")

var match_finished = false
var had_alive_player = false
var saving_win = false
var match_won = false
var match_rows = []
var match_time_ms = 0
var leaderboard = {}
var local_username = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	http_request.timeout = 5.0
	http_request.max_redirects = 0
	add_child(http_request)

	http_request.request_completed.connect(on_request_completed)

	if GameNetwork.running_dedicated_server:
		return

	play_again_button.pressed.connect(_on_result_action_pressed.bind(false))
	back_to_lobby_button.pressed.connect(_on_result_action_pressed.bind(true))

	_configure_table(match_table, ["Player", "Damage", "Kills"], 0, [160, 80, 64])
	_configure_table(board_table, ["Rank", "Player", "Damage"], 1, [55, 160, 96])

	board_selector.item_selected.connect(_refresh_board)
	get_viewport().size_changed.connect(_resize_result_panel)

	_resize_result_panel()


#Allows the host to restart the game or return to the lobby
func _on_result_action_pressed(back_to_lobby: bool) -> void:

	if multiplayer.get_unique_id() != GameNetwork.lobby_host_id:
		return

	play_again_button.disabled = true
	back_to_lobby_button.disabled = true

	GameNetwork.request_play_again.rpc_id(1, back_to_lobby)


#Checks if the players won or lost the match
func _process(_delta: float) -> void:

	if not multiplayer.is_server() or match_finished:
		return

	if round_manager.game_won:
		_finish_match(true)
		return

	for player in players.get_children():
		if player is CharacterBody2D and player.curr_health > 0:
			had_alive_player = true
			return

	if had_alive_player:
		_finish_match(false)


#Collects player statistics when the match ends
func _finish_match(won: bool) -> void:

	match_finished = true
	match_won = won

	get_tree().paused = true

	if won:
		match_time_ms = round_manager.match_time_ms

	var player_stats = {}
	var peers = multiplayer.get_peers()

	for player in players.get_children():

		if not player.is_in_group("players") or player.is_queued_for_deletion():
			continue

		var peer_id = int(player.name)
		var username = player.username.strip_edges().left(32)
		var damage = player.damage_dealt
		var kills = player.kills

		match_rows.append({
			"peer_id": peer_id,
			"username": username,
			"damage": damage,
			"kills": kills
		})

		if username.is_empty() or not peers.has(peer_id):
			continue

		#Combines stats if the same username appears more than once
		if not player_stats.has(username):
			player_stats[username] = {
				"username": username,
				"damage": 0,
				"kills": 0
			}

		player_stats[username]["damage"] += damage
		player_stats[username]["kills"] += kills

	#Match information sent to PHP
	var data = {
		"won": won,
		"match_time": match_time_ms,
		"players": player_stats.values()
	}

	var error = http_request.request(
		"http://127.0.0.1/php_files/leaderboard.php",
		["Content-Type: application/json"],
		HTTPClient.METHOD_POST,
		JSON.stringify(data)
	)

	if error == OK:
		saving_win = won
	else:
		print("Leaderboard request failed: ", error)

		if not GameNetwork.shutting_down:
			show_result.rpc(won, match_rows, match_time_ms, {})


#Receives the leaderboard information from PHP
func on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:

	var response = {}

	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:

		var data = JSON.parse_string(body.get_string_from_utf8())

		if data is Dictionary and data.get("success") == true:
			response = data

	if response.is_empty():
		print("Leaderboard request failed. HTTP: ", response_code)

	if saving_win:
		saving_win = false
		win_save_finished.emit()

	if not GameNetwork.shutting_down and not result_panel.visible:
		show_result.rpc(match_won, match_rows, match_time_ms, response)


#Displays the match results to all players
@rpc("authority", "call_local", "reliable")
func show_result(won: bool, rows: Array, time_ms: int, response: Dictionary) -> void:

	match_finished = true
	get_tree().paused = true

	if not GameNetwork.running_dedicated_server:

		if won:
			result_label.text = "VICTORY!"
		else:
			result_label.text = "GAME OVER!"

		result_actions.visible = multiplayer.get_unique_id() == GameNetwork.lobby_host_id and GameNetwork.lobby_host_id > 1

		leaderboard = response

		_show_match_stats(rows, time_ms)
		_refresh_board(board_selector.selected)

	result_panel.show()


#Resizes the result panel based on the window size
func _resize_result_panel() -> void:

	var viewport_size = result_panel.get_viewport_rect().size
	var half_size = panel_size.min(viewport_size - Vector2(32, 32)) / 2.0

	result_panel.offset_left = -half_size.x
	result_panel.offset_right = half_size.x
	result_panel.offset_top = -half_size.y
	result_panel.offset_bottom = half_size.y

	var font_size = title_size

	if half_size.x < 180.0:
		font_size = mini(title_size, 36)

	result_label.add_theme_font_size_override("font_size", font_size)


#Sets up the columns for a table
func _configure_table(table, titles, flexible_column, widths) -> void:

	for column in range(titles.size()):

		table.set_column_title(column, titles[column])
		table.set_column_expand(column, column == flexible_column)
		table.set_column_custom_minimum_width(column, widths[column])


#Adds a row to a table
func _add_table_row(table, root, cells, is_local_player) -> void:

	var item = table.create_item(root)

	for column in range(cells.size()):

		item.set_text(column, str(cells[column]))
		item.set_selectable(column, false)

		if is_local_player:
			item.set_custom_color(column, YOUR_ROW_COLOR)


#Displays the statistics from the current match
func _show_match_stats(rows: Array, time_ms: int) -> void:

	match_table.clear()

	var root = match_table.create_item()

	for row in rows:

		var username = row["username"]
		var is_local_player = row["peer_id"] == multiplayer.get_unique_id()

		if is_local_player:
			local_username = username

		if username.is_empty():
			username = "Player %d" % row["peer_id"]

		if is_local_player:
			username += " (you)"

		_add_table_row(
			match_table,
			root,
			[username, row["damage"], row["kills"]],
			is_local_player
		)

	match_summary.visible = time_ms > 0 or rows.is_empty()

	if time_ms > 0:
		match_summary.text = "Clear time  " + _format_time(time_ms)


#Displays the selected global leaderboard
func _refresh_board(board_index: int) -> void:

	if board_index < 0 or board_index >= BOARDS.size():
		return

	var query = BOARDS.keys()[board_index]

	var boards = leaderboard.get("leaderboards", {})
	var rows = []

	if boards is Dictionary:
		rows = boards.get(query, [])
		board_table.set_column_title(2, BOARDS[query])
		board_table.clear()

	var root = board_table.create_item()

	for row in rows:

		var username = row["username"]
		var rank = int(row["rank"])
		var value = row["value"]

		var is_local_player = username == local_username

		if is_local_player:
			username += " (you)"

		_add_table_row(
			board_table,
			root,
			["#%d" % rank, username, _format_value(query, value)],
			is_local_player
		)

	#Displays the leaderboard status
	board_status.text = ""

	if leaderboard.is_empty():
		board_status.text = "Global rankings are unavailable."
	elif rows.is_empty():
		board_status.text = "No scores yet."

	board_status.visible = not board_status.text.is_empty()

	#Displays the player's global rank

	var player_ranks = leaderboard.get("player_ranks", {})
	var ranks = {}
	var rank = null

	if player_ranks is Dictionary:
		ranks = player_ranks.get(local_username, {})

	if ranks is Dictionary:
		rank = ranks.get(query)
		rank_label.visible = not leaderboard.is_empty()
		rank_label.text = "Your rank  —"

		if rank is Dictionary:
			rank_label.text = "Your rank  #%d  |  %s" % [
				int(rank["rank"]),
				_format_value(query, rank["value"])
			]


#Formats the leaderboard value
func _format_value(query, value) -> String:

	if query == "fastest_clear":
		return _format_time(int(value))

	return str(int(value))


#Converts milliseconds into minutes, seconds, and milliseconds
func _format_time(milliseconds: int) -> String:

	var minutes = int(milliseconds / 60000.0)
	var seconds = int(milliseconds / 1000.0) % 60
	var remaining = milliseconds % 1000

	return "%d:%02d.%03d" % [minutes, seconds, remaining]

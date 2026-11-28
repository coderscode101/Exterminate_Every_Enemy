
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
@onready var result_panel = $"../CanvasLayer/GameResultPanel"
@onready var result_label = result_panel.get_node("%ResultLabel")
@onready var play_again_button = result_panel.get_node("%PlayAgainButton")
@onready var match_summary = result_panel.get_node("%MatchSummary")
@onready var match_table = result_panel.get_node("%MatchTable")
@onready var board_selector = result_panel.get_node("%BoardSelector")
@onready var board_status = result_panel.get_node("%BoardStatus")
@onready var rank_label = result_panel.get_node("%RankLabel")
@onready var board_table = result_panel.get_node("%BoardTable")
@onready var panel_size = Vector2(
	result_panel.offset_right - result_panel.offset_left,
	result_panel.offset_bottom - result_panel.offset_top
)
@onready var title_size = result_label.get_theme_font_size("font_size")
@onready var http_request = HTTPRequest.new()

var match_finished = false
var had_alive_player = false
var saving_win = false
var leaderboard_url = ""
var leaderboard = {}
var leaderboard_status = ""
var local_username = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	result_panel.hide()
	play_again_button.pressed.connect(_on_play_again_button_pressed)

	http_request.timeout = 5.0
	http_request.body_size_limit = 512 * 1024
	http_request.max_redirects = 0
	add_child(http_request)

	leaderboard_url = OS.get_environment("LEADERBOARD_URL")
	if leaderboard_url.is_empty():
		leaderboard_url = "https://" + GameNetwork.server_ip + "/php_files/leaderboard.php"

	if GameNetwork.running_dedicated_server:
		return

	_configure_table(match_table, ["Player", "Damage", "Kills"], 0, [160, 80, 64])
	_configure_table(board_table, ["Rank", "Player", "Damage"], 1, [55, 160, 96])
	board_selector.item_selected.connect(_refresh_board)
	get_viewport().size_changed.connect(_resize_result_panel)
	_resize_result_panel()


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
		_finish_match(true)
		return

	# Check if any player is alive
	for player in players.get_children():
		if not player is CharacterBody2D:
			continue

		var health = player.get("curr_health")
		if health != null and health > 0:
			had_alive_player = true
			return

	# Game Lost
	if had_alive_player:
		_finish_match(false)


func _finish_match(won: bool) -> void:
	match_finished = true
	get_tree().paused = true

	var match_rows = []
	var winners = {}
	var peers = multiplayer.get_peers()
	for player in players.get_children():
		if not player.is_in_group("players") or player.is_queued_for_deletion():
			continue

		var peer_id = int(player.name)
		var player_name = player.username.strip_edges().left(32)
		match_rows.append({
			"peer_id": peer_id,
			"username": player_name,
			"damage": player.damage_dealt,
			"kills": player.kills
		})

		if not won or player_name.is_empty() or not peers.has(peer_id):
			continue

		if not winners.has(player_name):
			winners[player_name] = {"username": player_name, "damage": 0, "kills": 0}
		winners[player_name]["damage"] += player.damage_dealt
		winners[player_name]["kills"] += player.kills

	var match_time_ms = 0
	var save_status = ""
	if won:
		match_time_ms = round_manager.match_time_ms
		save_status = await _save_win(match_time_ms, winners.values())

	if not GameNetwork.shutting_down:
		show_result.rpc(won, match_rows, match_time_ms, save_status)


func _save_win(match_time_ms: int, winners: Array) -> String:
	var key = OS.get_environment("LEADERBOARD_WRITE_KEY")
	if key.length() < 32 or match_time_ms <= 0 or winners.is_empty():
		return "This win could not be saved."

	var headers = ["Content-Type: application/json", "X-Leaderboard-Key: " + key]
	var body = JSON.stringify({"match_time": match_time_ms, "players": winners})
	saving_win = true
	var response = await _request_leaderboard(leaderboard_url, HTTPClient.METHOD_POST, headers, body)
	saving_win = false
	win_save_finished.emit()

	if not response.get("success", false):
		return "Could not confirm whether this win was saved."
	return ""


@rpc("authority", "call_local", "reliable")
func show_result(won: bool, match_rows: Array, match_time_ms: int, save_status: String) -> void:
	match_finished = true
	result_label.text = "GAME OVER!"
	if won:
		result_label.text = "YOU DID IT!"
	play_again_button.visible = multiplayer.get_unique_id() == GameNetwork.lobby_host_id and GameNetwork.lobby_host_id > 1
	result_panel.show()
	get_tree().paused = true

	if GameNetwork.running_dedicated_server:
		return

	_show_match_stats(match_rows, match_time_ms)
	leaderboard_status = "Loading global rankings…"
	_refresh_board(board_selector.selected)

	var url = leaderboard_url
	if not local_username.is_empty():
		var separator = "?"
		if url.contains("?"):
			separator = "&"
		url += separator + "players=" + JSON.stringify([local_username]).uri_encode()

	leaderboard = await _request_leaderboard(url, HTTPClient.METHOD_GET)
	leaderboard_status = save_status
	if not leaderboard.get("success", false):
		leaderboard_status = (save_status + " Global rankings are unavailable.").strip_edges()
	_refresh_board(board_selector.selected)


func _request_leaderboard(url: String, method: int, headers = [], body = "") -> Dictionary:
	if http_request.request(url, headers, method, body) != OK:
		return {}

	var result = await http_request.request_completed
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return {}

	var response = JSON.parse_string(result[3].get_string_from_utf8())
	if response is Dictionary:
		return response
	return {}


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


func _configure_table(table, titles, flexible_column, widths) -> void:
	for column in range(titles.size()):
		table.set_column_title(column, titles[column])
		table.set_column_expand(column, column == flexible_column)
		table.set_column_custom_minimum_width(column, widths[column])


func _add_table_row(table, root, cells, is_local_player) -> void:
	var item = table.create_item(root)
	for column in range(cells.size()):
		item.set_text(column, str(cells[column]))
		item.set_selectable(column, false)
		if is_local_player:
			item.set_custom_color(column, YOUR_ROW_COLOR)


func _show_match_stats(match_rows: Array, match_time_ms: int) -> void:
	var root = match_table.create_item()
	for row in match_rows:
		var is_local_player = row["peer_id"] == multiplayer.get_unique_id()
		var player_name = row["username"]
		if is_local_player:
			local_username = player_name
		if player_name.is_empty():
			player_name = "Player %d" % row["peer_id"]
		if is_local_player:
			player_name += " (you)"
		_add_table_row(match_table, root, [player_name, row["damage"], row["kills"]], is_local_player)

	match_summary.visible = match_time_ms > 0 or match_rows.is_empty()
	if match_time_ms > 0:
		match_summary.text = "Clear time  " + _format_time(match_time_ms)


func _refresh_board(board_index: int) -> void:
	var metric = BOARDS.keys()[board_index]
	var rows = leaderboard.get("leaderboards", {}).get(metric, [])
	board_table.set_column_title(2, BOARDS[metric])
	board_table.clear()
	var root = board_table.create_item()

	for i in range(mini(3, rows.size())):
		var row = rows[i]
		var player_name = row["username"]
		var is_local_player = player_name == local_username
		if is_local_player:
			player_name += " (you)"
		_add_table_row(board_table, root, [
			"#%d" % int(row["rank"]), player_name, _format_value(metric, row["value"])
		], is_local_player)

	board_status.text = leaderboard_status
	if board_status.text.is_empty() and rows.is_empty():
		board_status.text = "No scores yet."
	board_status.visible = not board_status.text.is_empty()

	var ranks = leaderboard.get("player_ranks", {}).get(local_username, {})
	var rank = ranks.get(metric)
	rank_label.visible = rank is Dictionary or leaderboard_status.is_empty()
	rank_label.text = "Your rank  —"
	if rank is Dictionary:
		rank_label.text = "Your rank  #%d  |  %s" % [int(rank["rank"]), _format_value(metric, rank["value"])]


func _format_value(metric, value) -> String:
	if metric == "fastest_clear":
		return _format_time(int(value))
	return str(int(value))


func _format_time(milliseconds: int) -> String:
	var minutes = int(milliseconds / 60000.0)
	var seconds = int(milliseconds / 1000.0) % 60
	return "%d:%02d.%03d" % [minutes, seconds, milliseconds % 1000]


class_name RoundManager
extends Node

signal boss_round_changed

const ROUNDS : Array[Dictionary] = [
	{"zombie": 5, "evil_wizard": 1},
	{"zombie": 5, "big_slime": 1, "squirrel": 3},
	{"zombie": 7, "big_slime": 1, "necromancer": 1, "squirrel": 4, "evil_wizard": 2, "bear": 1},
	{"Necromancer" : 1, "zombie" : 5, "big_slime" : 2, "necromancer" : 1},
	{"zombie": 8, "big_slime": 3, "squirrel": 5, "evil_wizard": 2, "bear": 2},
	{"zombie": 10, "big_slime": 3, "necromancer" : 3, "bear": 2},
	{"SUPER BIG SLIME" : 1, "zombie" : 10, "big_slime" : 3, "necromancer" : 3},
	{"zombie": 12, "big_slime": 5, "evil_wizard": 2, "bear": 3},
	{"zombie": 14, "big_slime": 3, "necromancer" : 3, "bear": 3},
	{"SUPER BIG SLIME": 1, "Necromancer": 1, "zombie" : 5, "big_slime" : 2, "necromancer" : 1, "evil_wizard": 3}
]

const ENEMY_SCENES : Dictionary = {
	"zombie" : preload("res://scenes/zombie.tscn"),
	"big_slime" : preload("res://scenes/big_slime.tscn"),
	"skeleton" : preload("res://scenes/skeleton.tscn"),
	"squirrel" : preload("res://scenes/squirrel.tscn"),
	"bear" : preload("res://scenes/bear.tscn"),
	"evil_wizard" : preload("res://scenes/evil_wizard.tscn"),
	"necromancer" : preload("res://scenes/necromancer.tscn"),
	"Necromancer" : preload("res://scenes/necromancer_boss.tscn"),
	"SUPER BIG SLIME" : preload("res://scenes/big_slime_boss.tscn")
}

const BOSSES : Dictionary = {
	"Necromancer" : preload("res://scenes/necromancer_boss.tscn"),
	"SUPER BIG SLIME" : preload("res://scenes/big_slime_boss.tscn")
}

var spawn_delay : float = 0.5
var time_between_rounds : float = 10.0
var current_round : int = 0
var last_round_started : int = 0
var boss_round_active := false
var game_won : bool = false
var match_started_msec : int = 0
var match_time_ms : int = 0

const ROUND_COMPLETE_MESSAGE_TIME : float = 3.0
const ROUND_END_HEAL_PERCENT : float = 0.5
 
# ids of the players who died during the current round
var died_this_round : Array[int] = []

@onready var enemy_spawner : MultiplayerSpawner = $"../EnemySpawner"
@onready var enemies : Node2D = $"../Enemies"
@onready var players : Node2D = $"../Players"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	enemy_spawner.spawn_function = create_enemy
	
	if not multiplayer.is_server():
		return
	
	players.child_entered_tree.connect(_track_player)
	for player in players.get_children():
		_track_player(player)
	
	await get_tree().create_timer(time_between_rounds,false).timeout
	
	if not is_inside_tree():
		return
		
	print("Start Round")
	start_round()
	
func start_round() -> void:
	if not multiplayer.is_server() or game_won or get_tree().paused:
		return
		
	if current_round >= ROUNDS.size():
		update_game_won.rpc()
		return
		
	if enemy_spawner.get_child_count() < 1:
		print("No spawn points, cant spawn enemies")
		return
		
	if announce_boss(ROUNDS[current_round]):
		await get_tree().create_timer(3,false).timeout
		if not is_inside_tree() or get_tree().paused:
			return
	
	if current_round == 0:
		match_started_msec = Time.get_ticks_msec()
	died_this_round.clear()
	last_round_started = current_round + 1
	GameNetwork.announce("Round %d begins!" % last_round_started, false)
	
	update_round.rpc(current_round)
	
	await spawn_round(ROUNDS[current_round])
	
	if not is_inside_tree():
		return
		
	enemies.child_exiting_tree.connect(on_enemy_removed)
	
	check_if_all_enemies_are_dead()

#Takes in all the enmemies for a round and spwans them
func spawn_round(enemy_counts : Dictionary) -> void:
	if not multiplayer.is_server():
		return
		
	if enemy_spawner.get_child_count() < 1:
		print("No spawn points, cant spawn enemies")
		return
		
	var spawn_queue : Array[String] = []
	
	#Gets the amount of enemys for each type and puts their names
	#in a list
	for enemy_type in enemy_counts:
		var enemy_name : String = enemy_type
		var amount : int = enemy_counts[enemy_type]
		
		if not ENEMY_SCENES.has(enemy_name):
			print("Unknown enemy type " + enemy_name)
			continue
			
		for i in range(amount):
			spawn_queue.append(enemy_name)
			
	spawn_queue.shuffle()
	
	for enemy in spawn_queue:
		var marker : Marker2D = enemy_spawner.get_children().pick_random()
		
		enemy_spawner.spawn({
			"type": enemy,
			"position": enemies.to_local(marker.global_position)
		})
		
		if spawn_delay > 0:
			await get_tree().create_timer(spawn_delay,false).timeout

#function used to create a enemy at a specific location
func create_enemy(data: Dictionary) -> Enemy:
	var enemy : Enemy = ENEMY_SCENES[data["type"]].instantiate()
	
	if enemy is BigSlime and data.has("size"):
		enemy.slime_size = data["size"]
		
	enemy.position = data["position"]
	return enemy

func get_match_time_ms() -> int:
	if game_won and match_time_ms > 0:
		return match_time_ms
	if last_round_started == 0:
		return 0
	return maxi(1, Time.get_ticks_msec() - match_started_msec)


#checks if all enemies are dead to start new round
func check_if_all_enemies_are_dead() -> void:
	if not is_inside_tree() or not multiplayer.is_server() or get_tree().paused:
		return
		
	if enemies.get_child_count() > 0:
		return
	
	if not enemies.child_exiting_tree.is_connected(on_enemy_removed):
		return
		
	# Stop tracking deaths until the next round
	enemies.child_exiting_tree.disconnect(on_enemy_removed)
	end_boss_round()
	
	current_round += 1
	if current_round == ROUNDS.size():
		match_time_ms = get_match_time_ms()
	print("Round ", current_round, " completed!")
	
	var boss_death_banner_time := GameNetwork.get_boss_death_banner_time_left()
	var next_round_countdown := maxf(ROUND_COMPLETE_MESSAGE_TIME, time_between_rounds - boss_death_banner_time)
	await end_round(boss_death_banner_time, next_round_countdown)
	
	if not is_inside_tree():
		return
	
	await get_tree().create_timer(next_round_countdown - ROUND_COMPLETE_MESSAGE_TIME,false).timeout
	
	if not is_inside_tree():
		return
		
	start_round()


func end_round(boss_death_banner_time: float, next_round_countdown: float) -> void:
	if not multiplayer.is_server():
		return
	
	# Heal everyone who is alive by 50%
	for player in players.get_children():
		player.heal_percent(ROUND_END_HEAL_PERCENT)

	if boss_death_banner_time > 0.0:
		await get_tree().create_timer(boss_death_banner_time,false).timeout
		if not is_inside_tree():
			return

	GameNetwork.announce(
		"Round %d complete! Next round in %d seconds." % [current_round, ceili(next_round_countdown)]
	)
	
	# Give players time to read the message, then bring back the fallen
	await get_tree().create_timer(ROUND_COMPLETE_MESSAGE_TIME,false).timeout
	
	if not is_inside_tree():
		return
	
	respawn_dead_players()
 
# Revives every player that died this round (with 50% health) and announces it
func respawn_dead_players() -> void:
	# If everybody is dead nobody is left to bring the others back
	var anyone_alive : bool = false
	for player in players.get_children():
		if player.char_alive:
			anyone_alive = true
	
	if not anyone_alive:
		return
	
	var revived_names : Array[String] = []
	
	for peer_id in died_this_round:
		var player = players.get_node_or_null(str(peer_id))
		
		# the player left the game or is somehow already alive
		if player == null or player.char_alive:
			continue
		
		player.respawn()
		
		var display_name : String = player.username.strip_edges()
		if display_name.is_empty():
			display_name = "A player"
		revived_names.append(display_name)
	
	died_this_round.clear()
	
	if revived_names.is_empty():
		return
	
	# Sent in the same frame as the revive so everyone is told right away
	GameNetwork.announce("All fallen players have been revived: " + ", ".join(revived_names))
 
# Remembers every player that dies during the round
func _track_player(player: Node) -> void:
	if player.has_signal("character_died"):
		player.character_died.connect(_on_player_died.bind(player))
 
func _on_player_died(player: Node) -> void:
	var peer_id : int = int(player.name)
	
	if not died_this_round.has(peer_id):
		died_this_round.append(peer_id)

func on_enemy_removed(enemy: Node) -> void:
	if not is_inside_tree() or not multiplayer.is_server():
		return
		
	if not enemy is Enemy:
		return
		
	call_deferred("check_if_all_enemies_are_dead")
	
@rpc("authority", "call_local", "reliable")
func update_round(round_number: int) -> void:
	current_round = round_number
	print("Starting Round ", current_round + 1)
	
@rpc("authority", "call_local", "reliable")
func update_game_won() -> void:
	game_won = true
	print("Game Won!")


@rpc("authority", "call_local", "reliable")
func sync_boss_round(active: bool) -> void:
	if boss_round_active == active:
		return
	boss_round_active = active
	boss_round_changed.emit()


func end_boss_round() -> void:
	if multiplayer.is_server() and boss_round_active:
		sync_boss_round.rpc(false)


func announce_boss(enemy_count : Dictionary) -> bool:
	if not multiplayer.is_server():
		return false
	
	for enemy in enemy_count:
		if BOSSES.has(enemy):
			var boss = BOSSES[enemy].instantiate()
			var message: String = boss.announce_boss()
			boss.free()
			sync_boss_round.rpc(true)
			GameNetwork.announce(message, true, enemy)
			return true
			
	return false

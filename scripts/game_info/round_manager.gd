
class_name RoundManager
extends Node

const ROUNDS : Array[Dictionary] = [
	{"SUPER BIG SLIME" : 1},
	{"zombie": 5},
	{"zombie": 5, "big_slime": 1},
	{"zombie": 7, "big_slime": 1, "necromancer": 1},
	{"zombie": 8, "big_slime": 3},
	{"zombie": 10, "big_slime": 3, "necromancer" : 2},
	{"zombie": 12, "big_slime": 5},
	{"zombie": 14, "big_slime": 3, "necromancer" : 3},
	{"zombie": 16, "big_slime": 6},
	{"zombie": 20, "big_slime": 6, "necromancer" : 4}
]

const ENEMY_SCENES : Dictionary = {
	"zombie" : preload("res://scenes/zombie.tscn"),
	"big_slime" : preload("res://scenes/big_slime.tscn"),
	"skeleton" : preload("res://scenes/skeleton.tscn"),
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
var game_won : bool = false

@onready var enemy_spawner : MultiplayerSpawner = $"../EnemySpawner"
@onready var enemies : Node2D = $"../Enemies"


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	enemy_spawner.spawn_function = create_enemy
	
	if not multiplayer.is_server():
		return
		
	await get_tree().create_timer(time_between_rounds).timeout
	
	if not is_inside_tree():
		return
		
	print("Start Round")
	start_round()
	
func start_round() -> void:
	if not multiplayer.is_server() or game_won:
		return
		
	if current_round >= ROUNDS.size():
		update_game_won.rpc()
		return
		
	if enemy_spawner.get_child_count() < 1:
		print("No spawn points, cant spawn enemies")
		return
		
	if announce_boss(ROUNDS[current_round]):
		await get_tree().create_timer(3).timeout
	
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
		
		print("Spawning Enemy ", enemy)
		enemy_spawner.spawn({
			"type": enemy,
			"position": enemies.to_local(marker.global_position)
		})
		
		if spawn_delay > 0:
			await get_tree().create_timer(spawn_delay).timeout

#function used to create a enemy at a specific location
func create_enemy(data: Dictionary) -> Enemy:
	var enemy : Enemy = ENEMY_SCENES[data["type"]].instantiate()
	
	if enemy is BigSlime and data.has("size"):
		enemy.slime_size = data["size"]
		
	enemy.position = data["position"]
	print("Spawn ", enemy)
	return enemy

#checks if all enemies are dead to start new round
func check_if_all_enemies_are_dead() -> void:
	if not multiplayer.is_server():
		return
		
	print("Enemies remaining: ", enemies.get_child_count())
	
	if enemies.get_child_count() > 0:
		return
		
	# Stop tracking deaths until the next round
	enemies.child_exiting_tree.disconnect(on_enemy_removed)
	
	current_round += 1
	print("Round ", current_round, " completed!")
	
	await get_tree().create_timer(time_between_rounds).timeout
	
	if not is_inside_tree():
		return
		
	start_round()

func on_enemy_removed(enemy: Node) -> void:
	if not multiplayer.is_server():
		return
		
	if not enemy is Enemy:
		return
		
	print("Enemy removed: ", enemy.name)
	
	call_deferred("check_if_all_enemies_are_dead")
	
@rpc("authority", "call_local", "reliable")
func update_round(round_number: int) -> void:
	current_round = round_number
	print("Starting Round ", current_round + 1)
	
@rpc("authority", "call_local", "reliable")
func update_game_won() -> void:
	game_won = true
	print("Game Won!")

func announce_boss(enemy_count : Dictionary) -> bool:
	if not multiplayer.is_server():
		return false
	
	for enemy in enemy_count:
		if BOSSES.has(enemy):
			var enemy_scene = ENEMY_SCENES[enemy].instantiate()
			GameNetwork.announce(enemy_scene.announce_boss(),true, enemy)
			return true
			
	return false

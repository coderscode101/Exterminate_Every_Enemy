class_name RoundManager
extends Node

<<<<<<< HEAD
const ROUNDS : Array[Dictionary] = [
=======
const ROUNDS = [
>>>>>>> dc4c9bc (Temeplate to experiment for round spawning)
	{"zombie" : 3},
	{"zombie": 5},
	{"zombie": 5, "big_slime": 1},
	{"zombie": 7, "big_slime": 1},
	{"zombie": 8, "big_slime": 2},
	{"zombie": 10, "big_slime": 2},
	{"zombie": 12, "big_slime": 2},
	{"zombie": 14, "big_slime": 3},
	{"zombie": 16, "big_slime": 3},
	{"zombie": 20, "big_slime": 4}
]

<<<<<<< HEAD
const ENEMY_SCENES : Dictionary =  {
	"zombie" : preload("res://scenes/zombie.tscn"),
	"big_slime" : preload("res://scenes/big_slime.tscn")
}

var spawn_delay : float = 0.5
=======
>>>>>>> dc4c9bc (Temeplate to experiment for round spawning)
var time_between_rounds : float = 10.0
var current_round : int = 0
var game_won : bool = false

<<<<<<< HEAD
@onready var enemy_spawner : MultiplayerSpawner = $"../EnemySpawner"
@onready var enemies : Node2D = $"../Enemies"
=======
@onready var enemy_spawner : Spawner = $"../EnemySpawner"
>>>>>>> dc4c9bc (Temeplate to experiment for round spawning)


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
<<<<<<< HEAD
	enemy_spawner.spawn_function = create_enemy
=======
	pass # Replace with function body.
>>>>>>> dc4c9bc (Temeplate to experiment for round spawning)
	
	if not multiplayer.is_server():
		return
		
<<<<<<< HEAD
	await get_tree().create_timer(time_between_rounds).timeout
	print("Start Round")
	start_round()
	
func start_round() -> void:
=======
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func start_round() -> void:
	
>>>>>>> dc4c9bc (Temeplate to experiment for round spawning)
	if current_round > ROUNDS.size():
		game_won = true
		return
		
<<<<<<< HEAD
	spawn_round(ROUNDS[current_round])
		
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
			"position": marker.global_position
		})
		
		if spawn_delay > 0:
			await get_tree().create_timer(spawn_delay).timeout

#function used to create a enemy at a specific location
func create_enemy(data: Dictionary) -> Enemy:
	var enemy : Enemy = ENEMY_SCENES[data["type"]].instantiate()
	enemy.position = data["position"]
	enemy.died.connect(check_if_all_enemies_are_dead)

	return enemy
	
#checks if all enemies are dead to start new round
func check_if_all_enemies_are_dead() -> void:
	if enemies.get_child_count() == 1:
		print("Round done")
		current_round += 1
		await get_tree().create_timer(time_between_rounds).timeout
		print("Starting round again")
		start_round()
	else:
		print("Round not done")
		
	
=======
	enemy_spawner.spawn_round(ROUNDS[current_round])
	
	
func check_if_all_enemies_are_dead() -> bool:
	return true
		
	
	
	
>>>>>>> dc4c9bc (Temeplate to experiment for round spawning)

class_name RoundManager
extends Node

const ROUNDS = [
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

var time_between_rounds : float = 10.0
var current_round : int = 0
var game_won : bool = false

@onready var enemy_spawner : Spawner = $"../EnemySpawner"


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.
	
	if not multiplayer.is_server():
		return
		
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func start_round() -> void:
	
	if current_round > ROUNDS.size():
		game_won = true
		return
		
	enemy_spawner.spawn_round(ROUNDS[current_round])
	
	
func check_if_all_enemies_are_dead() -> bool:
	return true
		
	
	
	

class_name Spawner
extends MultiplayerSpawner

const ENEMY_SCENES : Dictionary =  {
	"zombie" : preload("res://scenes/zombie.tscn"),
	"big_slime" : preload("res://scenes/big_slime.tscn")
}

var spawn_point_node : Node2D
var spawn_delay : float = 0.5
var is_spawning : bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	spawn_function = create_enemy
	
	if not multiplayer.is_server():
		return

#spawns a round of enemys 
func spawn_round(enemy_counts : Dictionary) -> void:
	if not multiplayer.is_server() or is_spawning:
		return
		
	if spawn_point_node.get_child_count() < 1:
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
	is_spawning = true
	
	for enemy in spawn_queue:
		var marker : Marker2D = spawn_point_node.get_children().pick_random()
		
		spawn({
			"type": enemy,
			"position": marker.global_position
		})
		
		if spawn_delay > 0:
			await get_tree().create_timer(spawn_delay).timeout
		
	is_spawning = false
	#round_spawns_finished.emit()

#function used to create a enemy at a specific location
func create_enemy(data: Dictionary) -> Enemy:
	var enemy : Enemy = ENEMY_SCENES[data["type"]].instantiate()
	enemy.position = data["position"]
	enemy.died.connect(check_if_all_enemies_are_dead)

	return enemy

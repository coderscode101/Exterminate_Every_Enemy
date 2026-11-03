class_name Necromancer
extends Enemy

var summon_cooldown : int = 5
var can_summon = true


const ENEMY_SCENES : Dictionary = {
	"skeleton" : preload("res://scenes/skeleton.tscn"),
}

@onready var minion_spawner : MultiplayerSpawner = $MinionSpawner
@onready var minions : Node2D = $Minions
@onready var summon_effect : AnimatedSprite2D = $MinionSummon

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	summon_effect.top_level = true   
	summon_effect.visible = false
	minion_spawner.spawn_function = summon_undead
	
	max_health = 50
	speed = 20
	damage = 10
	stop_distance = 70
	
	super._ready()


var summon_timer : float = 4

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		return

	if update_knockback(delta):
		return

	target = find_nearest_player()

	if target == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if multiplayer.is_server():
		attempt_summon(delta)

	run_from_player()

func attempt_summon(delta : float) -> void:
	summon_timer -= delta
	if summon_timer <= 0.0:
		summon_timer = summon_cooldown
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(40, 50)
		minion_spawner.spawn(target.global_position + offset)
		
#function used to create a enemy at a specific location
func summon_undead(spawn_pos: Vector2) -> Enemy:
	var enemy : Enemy = ENEMY_SCENES["skeleton"].instantiate()
	
	summon_effect.position = spawn_pos
	enemy.position = minions.to_local(spawn_pos)
	summon_effect.visible = true
	summon_effect.stop()
	summon_effect.frame = 0
	summon_effect.play("minion_summon")
	
	
	print("Spawn ", enemy)
	return enemy

func run_from_player() -> void:
	if is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		return
		
	var distance = global_position.distance_to(target.global_position)
	var direction = global_position.direction_to(target.global_position)
	
	#checks when the enemy should stop chasing (this is mainly for ranged enemies)
	if distance < stop_distance:
		velocity = direction * speed * -1
		update_anims(direction)
		move_and_slide()
	else: 
		chase_player()


func _on_minion_summon_animation_finished() -> void:
	summon_effect.visible = false

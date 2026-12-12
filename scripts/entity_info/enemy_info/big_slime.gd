class_name BigSlime
extends Enemy

enum SlimeSize {
	SMALL,
	MEDIUM,
	BIG,
	NULL
}

class BossFamily:
	extends RefCounted

	var members_remaining: int = 1
	var death_message: String
	var boss_name: String

var slime_size = SlimeSize.BIG
var boss_family: BossFamily
const SLIME_SCENE : Resource = preload("res://scenes/big_slime.tscn")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	set_up_slime()	
	super._ready()

#sets the stats for different slime sizes
func set_up_slime() -> bool:
	match slime_size:
		
		SlimeSize.SMALL:
			max_health = 20
			speed = 120
			damage = 5
			scale = Vector2(0.5,0.5)
			
		SlimeSize.MEDIUM:
			max_health = 30
			speed = 100
			damage = 10
			scale = Vector2(0.75,0.75)
			
		SlimeSize.BIG:
			max_health = 50
			speed = 80
			damage = 20
			scale = Vector2(1.5,1.5)
			
		_:
			return false
			
	return true
	
func on_death_finished() -> void:
	if not multiplayer.is_server():
		return

	var new_slime_size = find_next_size(slime_size)
	if new_slime_size != SlimeSize.NULL:
		spawn_split_slimes(new_slime_size)

	if boss_family == null:
		return

	boss_family.members_remaining -= 1
	if boss_family.members_remaining == 0:
		GameNetwork.announce_boss_death(boss_family.death_message, boss_family.boss_name)

func spawn_split_slimes(new_slime_size: int) -> void:
	var spawner: MultiplayerSpawner = get_tree().current_scene.get_node("EnemySpawner")
	var slime_type = "big_slime"
	
	if new_slime_size == 4:
		slime_type = "SUPER BIG SLIME"
		
	#spawns to slimes slightly of the original to match slit animation
	for i in range(2):
		var offset = Vector2(-20, 0) if i == 0 else Vector2(20, 0)

		var child := spawner.spawn({
			"type" : slime_type,
			"size": new_slime_size,
			"position": position + offset
		}) as BigSlime
		if child != null and boss_family != null:
			child.boss_family = boss_family
			boss_family.members_remaining += 1

func find_next_size(slime_size) -> Variant:
	match slime_size:
		SlimeSize.BIG:
			return SlimeSize.MEDIUM

		SlimeSize.MEDIUM:
			return SlimeSize.SMALL

		SlimeSize.SMALL:
			return SlimeSize.NULL
			
		_:
			return SlimeSize.NULL
	

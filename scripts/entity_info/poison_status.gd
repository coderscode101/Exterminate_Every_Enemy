class_name PoisonStatus
extends Hitbox

@export var damage_per_tick: int = 2
@export var damage_interval: float = 0.5
@export var duration: float = 3.0

var target: Node2D = null
var _time_left: float = 0.0
var _tick_elapsed: float = 0.0


func _ready() -> void:
	add_to_group("poisons")
	damage = damage_per_tick
	crit_chance = 0.0
	knockback_distance = 0.0
	monitoring = false
	monitorable = false


static func apply(caster: Node, new_target: Node2D, tick_damage: int, poison_duration: float) -> void:
	for poison in new_target.get_tree().get_nodes_in_group("poisons"):
		if poison.target == new_target:
			poison._time_left = maxf(poison._time_left, poison_duration)
			poison.damage = maxi(poison.damage, tick_damage)
			return

	var poison := PoisonStatus.new()
	poison.damage_per_tick = tick_damage
	poison.duration = poison_duration
	poison.target = new_target
	poison._time_left = poison_duration
	caster.add_child(poison)
	poison._set_icon(true)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return

	if not is_instance_valid(target) or not _target_alive():
		queue_free()
		return

	_time_left -= delta
	_tick_elapsed += delta

	if _tick_elapsed >= maxf(damage_interval, 0.01):
		_tick_elapsed -= damage_interval
		target.get_node("Hurtbox").damage_received.emit(damage, self)

	if _time_left <= 0.0:
		queue_free()


func _exit_tree() -> void:
	if is_instance_valid(target) and target.is_inside_tree():
		_set_icon(false)


func _target_alive() -> bool:
	if target is Enemy:
		return not target.is_dead
	return target.char_alive and not target.is_spectating


func _set_icon(active: bool) -> void:
	if target.has_method("set_status_visual"):
		target.set_status_visual("poison", active)

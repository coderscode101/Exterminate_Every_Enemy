extends ProgressBar

@onready var char = get_node("../../Player")

func _ready() -> void:
	max_value = char.max_health
	value = char.curr_health

	char.health_changed.connect(update_health)

func update_health() -> void:
	value = char.curr_health

extends ProgressBar

@onready var char = owner

var background_style : StyleBoxFlat
var fill_style : StyleBoxFlat

func _ready() -> void:
	background_style = get_theme_stylebox("background").duplicate() as StyleBoxFlat
	fill_style = get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	
	add_theme_stylebox_override("background", background_style)
	add_theme_stylebox_override("fill", fill_style)
	
	max_value = char.max_health
	value = char.curr_health

	char.health_changed.connect(update_health)
	update_health()

func update_health() -> void:
	value = char.curr_health
	if value < 40:
		background_style.bg_color = Color("721f13ff") 
		fill_style.bg_color = Color("d62b20ff")
	elif value < 60:
		background_style.bg_color = Color("7d5f11ff") 
		fill_style.bg_color = Color("a37f22ff")
	else:
		background_style.bg_color = Color("124d1c") 
		fill_style.bg_color = Color("127221")
		


extends ProgressBar

@onready var char = owner

const SLOW_ICON : Texture2D = preload("res://assets/status_icons/slow.png")
const BURN_ICON : Texture2D = preload("res://assets/status_icons/burn.png")

var status_row : HBoxContainer
var slow_icon : TextureRect
var burn_icon : TextureRect

var background_style : StyleBoxFlat
var fill_style : StyleBoxFlat

func _ready() -> void:
	background_style = get_theme_stylebox("background").duplicate() as StyleBoxFlat
	fill_style = get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	
	add_theme_stylebox_override("background", background_style)
	add_theme_stylebox_override("fill", fill_style)
	
	call_deferred("setup_health_bar")


func setup_health_bar() -> void:
	max_value = char.max_health
	value = char.curr_health
	
	char.health_changed.connect(update_health)
	update_health()
	_setup_status_icons()

func update_health() -> void:
	max_value = char.max_health
	value = char.curr_health
	
	var health_percent : float = float(char.curr_health) / maxf(char.max_health, 1.0)
	
	if health_percent < 0.4:
		background_style.bg_color = Color("721f13ff")
		fill_style.bg_color = Color("d62b20ff")
	elif health_percent < 0.6:
		background_style.bg_color = Color("7d5f11ff")
		fill_style.bg_color = Color("a37f22ff")
	else:
		background_style.bg_color = Color("124d1c")
		fill_style.bg_color = Color("127221")

# ---------- Status icons (enemies only) ----------

# Creates a small row of icons to the right of the bar. Players have no
# status_changed signal yet, so their bar skips this.
func _setup_status_icons() -> void:
	if not char.has_signal("status_changed"):
		return

	status_row = HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 1)
	status_row.position = Vector2(size.x + 2, (size.y - 8) / 2)
	add_child(status_row)

	slow_icon = _make_status_icon(SLOW_ICON)
	burn_icon = _make_status_icon(BURN_ICON)

	char.status_changed.connect(_on_status_changed)


func _make_status_icon(texture: Texture2D) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(8, 8)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.visible = false
	status_row.add_child(icon)
	return icon


func _on_status_changed(status_name: String, active: bool) -> void:
	if status_name == "slow":
		slow_icon.visible = active
	elif status_name == "burn":
		burn_icon.visible = active

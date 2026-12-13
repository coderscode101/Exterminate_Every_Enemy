
extends ProgressBar

@onready var char = owner

const SLOW_ICON : Texture2D = preload("res://assets/status_icons/slow.png")
const BURN_ICON : Texture2D = preload("res://assets/status_icons/burn.png")
const POISON_ICON : Texture2D = preload("res://assets/status_icons/poison.png")

var status_row : HBoxContainer
var slow_icon : TextureRect
var burn_icon : TextureRect
var poison_icon : TextureRect

var background_style : StyleBoxFlat
var fill_style : StyleBoxFlat
var health_source: Node

func _ready() -> void:
	background_style = get_theme_stylebox("background").duplicate() as StyleBoxFlat
	fill_style = get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	
	add_theme_stylebox_override("background", background_style)
	add_theme_stylebox_override("fill", fill_style)
	
	set_health_source(char)
	call_deferred("setup_health_bar")


func setup_health_bar() -> void:
	update_health()
	_setup_status_icons()


func set_health_source(source: Node) -> void:
	if health_source == source:
		return
	if is_instance_valid(health_source):
		health_source.health_changed.disconnect(update_health)

	health_source = source
	if health_source != null:
		health_source.health_changed.connect(update_health)
		update_health()


func update_health() -> void:
	if not is_instance_valid(health_source):
		return

	var max_health : float = health_source.max_health
	var curr_health : float = health_source.curr_health
	if max_value != max_health:
		max_value = max_health
	if value != curr_health:
		value = curr_health

	var health_percent : float = curr_health / maxf(max_health, 1.0)
	var background_color : Color = Color("124d1c")
	var fill_color : Color = Color("127221")
	if health_percent < 0.4:
		background_color = Color("721f13ff")
		fill_color = Color("d62b20ff")
	elif health_percent < 0.6:
		background_color = Color("7d5f11ff")
		fill_color = Color("a37f22ff")
	if background_style.bg_color != background_color:
		background_style.bg_color = background_color
	if fill_style.bg_color != fill_color:
		fill_style.bg_color = fill_color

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
	poison_icon = _make_status_icon(POISON_ICON)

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
	elif status_name == "poison":
		poison_icon.visible = active

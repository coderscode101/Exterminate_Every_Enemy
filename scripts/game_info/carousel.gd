
@tool
extends Node2D
class_name Carousel

@export var spacing: float = 20.0

@export var wraparound_enabled: bool = true
@export var wraparound_radius: float = 300.0
@export var wraparound_height: float = 50.0

@export_range(0.0, 1.0) var opacity_strength: float = 0.35
@export_range(0.0, 1.0) var scale_strength: float = 0.25
@export_range(0.01, 0.99, 0.01) var scale_min: float = 0.1

@export var smoothing_speed: float = 6.5
@export var selected_index: int = 0
@export var follow_button_focus: bool = false

@export var position_offset_node: Control = null

var target_index: float = 0.0
var visual_index: float = 0.0


func _ready() -> void:
	target_index = float(selected_index)
	visual_index = target_index


func move_selection(direction: int) -> int:
	if size() == 0:
		return 0

	target_index += direction
	selected_index = posmod(roundi(target_index), size())
	return selected_index


func _process(delta: float) -> void:
	if not position_offset_node or size() == 0:
		return

	var count = size()
	var weight = minf(smoothing_speed * delta, 1.0)

	visual_index = lerpf(visual_index, target_index, weight)

	for i in position_offset_node.get_children():
		if not i is Control:
			continue

		var index = i.get_index()
		var angle = TAU * (index - visual_index) / count

		var x = sin(angle) * wraparound_radius
		var y = 0.0

		if wraparound_enabled:
			y = (1.0 - cos(angle)) * wraparound_height

		var target_pos = Vector2(x, y) - i.size / 2.0

		i.position = lerp(i.position, target_pos, weight)
		i.pivot_offset = i.size / 2.0

		var depth = (cos(angle) + 1.0) / 2.0
		var target_scale = 1.0 - scale_strength * (1.0 - depth) * 2.0
		target_scale = clampf(target_scale, scale_min, 1.0)

		i.scale = lerp(i.scale,Vector2.ONE * target_scale,weight)

		var target_opacity = 1.0 - opacity_strength * (1.0 - depth) * 2.0
		target_opacity = clampf(target_opacity, 0.0, 1.0)

		i.modulate.a = lerpf(i.modulate.a,target_opacity,weight)

		i.z_index = roundi(depth * 100)

	# Keep the carousel centered
	position_offset_node.position.x = lerpf(position_offset_node.position.x, 0.0, weight)


func size() -> int:
	if not position_offset_node:
		return 0

	return position_offset_node.get_child_count()

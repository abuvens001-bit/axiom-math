extends RefCounted
# The interface is laid out for 1280x720. Phones are wider and have notches and
# rounded corners, so every control keeps its distance from the nearest side.

const DESIGN := Vector2(1280, 720)

# Blank space the phone needs on the left and on the right, in interface units.
static func insets(view_width: float) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var window := DisplayServer.window_get_size()
	if window.x <= 0 or safe.size.x <= 0:
		return Vector2.ZERO
	var scale := view_width / float(window.x)
	return Vector2(maxf(0.0, safe.position.x * scale), maxf(0.0, (window.x - safe.end.x) * scale))

# Call once, when the layer's controls have been placed for the design size.
static func fit(layer: CanvasLayer, edges: Vector2) -> void:
	for control in layer.get_children():
		if control is Control:
			pin(control, edges)

static func pin(control: Control, edges: Vector2) -> void:
	if control.anchor_right != 0.0 or control.anchor_bottom != 0.0:
		return # already follows the screen
	var at := control.position
	var extent := control.size.max(control.get_combined_minimum_size())
	var middle := at + extent / 2.0
	var side := 0.0 if middle.x < 440.0 else (1.0 if middle.x > 840.0 else 0.5)
	var low := 1.0 if middle.y > 480.0 else 0.0
	var shift := edges.x if side == 0.0 else (-edges.y if side == 1.0 else 0.0)
	control.anchor_left = side
	control.anchor_right = side
	control.anchor_top = low
	control.anchor_bottom = low
	control.offset_left = at.x - DESIGN.x * side + shift
	control.offset_right = control.offset_left + extent.x
	control.offset_top = at.y - DESIGN.y * low
	control.offset_bottom = control.offset_top + extent.y

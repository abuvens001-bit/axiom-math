extends RefCounted
# Small pieces of game feel: hit flashes, health bars, slash and shockwave
# meshes, and buttons that give way under the thumb.

static var _overlays := {}
static var _ring: TorusMesh
static var _slash: ArrayMesh

static func overlay(colour: Color) -> StandardMaterial3D:
	var key := colour.to_html()
	if not _overlays.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = colour
		_overlays[key] = material
	return _overlays[key]

# Washes a whole body in one colour; a colour without alpha takes it off.
static func tint(body: Node3D, colour: Color) -> void:
	var material: Material = overlay(colour) if colour.a > 0.0 else null
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		if not mesh.has_meta("bar"):
			(mesh as MeshInstance3D).material_overlay = material

static func _bar_quad(parent: Node3D, colour: Color, priority: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.3, 0.14)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.render_priority = priority
	material.albedo_color = colour
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("bar", true)
	parent.add_child(node)
	return node

static func health_bar(body: Node3D, height: float) -> MeshInstance3D:
	var back := _bar_quad(body, Color(0.05, 0.02, 0.02, 0.8), 1)
	back.position.y = height
	var fill := _bar_quad(back, Color(0.95, 0.25, 0.15), 2)
	fill.name = "Fill"
	return fill

# Shrinks towards the left, whatever way the camera looks.
static func set_bar(fill: MeshInstance3D, fraction: float) -> void:
	fraction = clampf(fraction, 0.0, 1.0)
	var quad := fill.mesh as QuadMesh
	quad.size.x = maxf(0.001, 1.3 * fraction)
	quad.center_offset.x = -0.65 * (1.0 - fraction)

static func ring_mesh() -> TorusMesh:
	if _ring == null:
		_ring = TorusMesh.new()
		_ring.inner_radius = 0.86
		_ring.outer_radius = 1.0
		_ring.rings = 32
		_ring.ring_segments = 4
	return _ring

# A flat crescent in front of the body (towards -Z).
static func slash_mesh() -> ArrayMesh:
	if _slash == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(12):
			var a := deg_to_rad(-75.0 + i * 12.5)
			var b := deg_to_rad(-75.0 + (i + 1) * 12.5)
			var wide_a := 1.2 * sin(PI * i / 12.0) + 0.05
			var wide_b := 1.2 * sin(PI * (i + 1) / 12.0) + 0.05
			var outer_a := Vector3(sin(a), 0, -cos(a)) * 2.5
			var outer_b := Vector3(sin(b), 0, -cos(b)) * 2.5
			var inner_a := Vector3(sin(a), 0, -cos(a)) * (2.5 - wide_a)
			var inner_b := Vector3(sin(b), 0, -cos(b)) * (2.5 - wide_b)
			for v in [outer_a, outer_b, inner_a, inner_a, outer_b, inner_b]:
				st.add_vertex(v)
		_slash = st.commit()
	return _slash

# A fresh material for an effect that fades away on its own.
static func glow(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = colour
	return material

static func bouncy(button: Button) -> void:
	var squeeze := func(size: float, seconds: float):
		if button.is_inside_tree():
			button.pivot_offset = button.size / 2.0
			button.create_tween().tween_property(button, "scale", Vector2.ONE * size, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	button.button_down.connect(squeeze.bind(0.9, 0.06))
	button.button_up.connect(squeeze.bind(1.0, 0.18))

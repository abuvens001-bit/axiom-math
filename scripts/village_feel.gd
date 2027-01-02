extends Node
# Feedback for what the ruler does in the village: sounds, ground markers, dust,
# floating numbers, a little camera shake and a map that glides after a swipe.

const JUICE = preload("res://scripts/expedition/juice.gd")
const SOUND = preload("res://scripts/expedition/ashen/sound.gd")
const NAMES := {"gold": "золото", "wood": "дерево", "food": "еда", "stone": "камень"}

var world
var sound
var glide := Vector3.ZERO # camera speed left over from a swipe
var swiping := Vector3.ZERO
var swiped_at := 0
var shake := 0.0
var clock := 0.0
var float_layer: CanvasLayer
var counts := {} # how often each kind of feedback was given

func setup(owner_world, layer: CanvasLayer) -> void:
	world = owner_world
	float_layer = layer
	sound = SOUND.new()
	add_child(sound)
	sound.wind.stop() # the village has no ash wind

func _count(what: String) -> void:
	counts[what] = int(counts.get(what, 0)) + 1

func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if world == null or world.camera == null:
		return
	clock += delta
	var camera: Camera3D = world.camera
	if glide.length() > 0.1:
		camera.position.x = clampf(camera.position.x + glide.x * delta, -105.0, 105.0)
		camera.position.z = clampf(camera.position.z + glide.z * delta, -95.0, 130.0)
		glide *= exp(-5.0 * delta)
	else:
		glide = Vector3.ZERO
	shake = maxf(0.0, shake - delta * 2.0)
	camera.h_offset = sin(clock * 47.0) * shake * shake * 0.5
	camera.v_offset = cos(clock * 53.0) * shake * shake * 0.5
	var unit = world.selected_unit
	if unit != null and is_instance_valid(unit):
		unit.selection_ring.scale = Vector3.ONE * (1.0 + 0.1 * sin(clock * 6.0))

# --- the map under the finger -----------------------------------------------------

func touched() -> void:
	glide = Vector3.ZERO
	swiping = Vector3.ZERO

func dragged(shift: Vector3) -> void:
	var now := Time.get_ticks_msec()
	var seconds := clampf((now - swiped_at) / 1000.0, 0.008, 0.1)
	swiped_at = now
	swiping = swiping.lerp(Vector3(shift.x, 0, shift.z) / seconds, 0.5)

# Only a finger that was still moving as it left sends the map on.
func released() -> void:
	if Time.get_ticks_msec() - swiped_at < 90:
		glide = swiping.limit_length(60.0)
	swiping = Vector3.ZERO

# --- orders and building ---------------------------------------------------------

func marker(point: Vector3, colour: Color = Color(1.0, 0.85, 0.25)) -> void:
	_count("marker")
	var ring := MeshInstance3D.new()
	ring.mesh = JUICE.ring_mesh()
	var material := JUICE.glow(colour)
	ring.material_override = material
	world.add_child(ring)
	ring.position = point + Vector3(0, 0.15, 0)
	ring.scale = Vector3.ONE * 1.8
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector3.ONE * 0.4, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	tween.tween_callback(ring.queue_free)
	sound.play("tap", -12.0)

func selected(unit: Node3D) -> void:
	_count("selected")
	marker(unit.global_position, Color(0.5, 0.9, 1.0))
	var body: Node3D = unit.character_body
	if body != null:
		var ground := body.position.y
		var tween := body.create_tween()
		tween.tween_property(body, "position:y", ground + 0.35, 0.1).set_ease(Tween.EASE_OUT)
		tween.tween_property(body, "position:y", ground, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _dust(at: Vector3, colour: Color, count: int, size: float) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 1.0
	puff.amount = count
	puff.lifetime = 0.8
	var box := BoxMesh.new()
	box.size = Vector3.ONE * size
	puff.mesh = box
	puff.material_override = JUICE.glow(colour)
	puff.direction = Vector3.UP
	puff.spread = 75.0
	puff.initial_velocity_min = 3.0
	puff.initial_velocity_max = 7.0
	puff.gravity = Vector3(0, -11, 0)
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = 2.2
	world.add_child(puff)
	puff.position = at
	puff.emitting = true
	var tween := puff.create_tween()
	tween.tween_interval(1.2)
	tween.tween_callback(puff.queue_free)

func built(building: Node3D) -> void:
	_count("built")
	building.scale = Vector3(1.0, 0.15, 1.0)
	building.create_tween().tween_property(building, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dust(building.position + Vector3(0, 0.4, 0), Color(0.72, 0.62, 0.45, 0.9), 40, 0.35)
	shake = 0.6
	sound.play("build", -6.0)

func upgraded(building: Node3D) -> void:
	_count("upgraded")
	var tween := building.create_tween()
	tween.tween_property(building, "scale", Vector3.ONE * 1.08, 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_property(building, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BOUNCE)
	_dust(building.position + Vector3(0, 2.5, 0), Color(1.0, 0.82, 0.2), 36, 0.18)
	shake = 0.35
	sound.play("chime", -8.0)

func denied(label: Label) -> void:
	_count("denied")
	sound.play("deny", -8.0)
	label.modulate = Color(1.0, 0.35, 0.3)
	label.create_tween().tween_property(label, "modulate", Color.WHITE, 0.5)

# Floating "+N" under the resource line whenever the stores change.
func income(before: Dictionary, after: Dictionary) -> void:
	var words: Array[String] = []
	for key in NAMES:
		var change := int(after.get(key, 0)) - int(before.get(key, 0))
		if change != 0:
			words.append("%s%d %s" % ["+" if change > 0 else "", change, NAMES[key]])
	if words.is_empty():
		return
	_count("income")
	var label := Label.new()
	label.text = "   ".join(words)
	label.position = Vector2(28, 196)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	float_layer.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", 160.0, 1.4).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.4).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)
	sound.play("coin", -16.0)

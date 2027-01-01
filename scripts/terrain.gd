extends RefCounted
# Chunked 256 m terrain. Each chunk has a full mesh near the camera and a light
# one far away; one height map gives physics for the whole world.

const LAYOUT = preload("res://scripts/world_layout.gd")
const SHADER = preload("res://shaders/terrain_triplanar.gdshader")
const CHUNK := 32
const CELLS := 256
const POINTS := CELLS + 1
const NEAR_DISTANCE := 85.0
const FAR_STEP := 4

var heights := PackedFloat32Array()
var _root: Node3D
var _material: ShaderMaterial
var _shape: HeightMapShape3D

func build(world: Node3D, height_at: Callable) -> ImageTexture:
    heights.resize(POINTS * POINTS)
    for z in range(POINTS):
        for x in range(POINTS):
            heights[z * POINTS + x] = height_at.call(x - LAYOUT.HALF_SIZE, z - LAYOUT.HALF_SIZE)
    var control := _control_map()
    var material := ShaderMaterial.new()
    material.shader = SHADER
    material.set_shader_parameter("terrain_control_map", control)
    material.set_shader_parameter("detail_noise", _noise_texture())
    material.set_shader_parameter("grass_colour", LAYOUT.BIOMES[LAYOUT.BIOME]["grass"])
    material.set_shader_parameter("meadow_colour", LAYOUT.BIOMES[LAYOUT.BIOME]["meadow"])

    var root := Node3D.new()
    root.name = "Terrain"
    world.add_child(root)
    _root = root
    _material = material
    for cz in range(CELLS / CHUNK):
        for cx in range(CELLS / CHUNK):
            var near := _chunk(cx * CHUNK, cz * CHUNK, 1, material)
            near.name = "Chunk_%d_%d" % [cx, cz]
            near.visibility_range_end = NEAR_DISTANCE
            root.add_child(near)
            var far := _chunk(cx * CHUNK, cz * CHUNK, FAR_STEP, material)
            far.name = "Far_%d_%d" % [cx, cz]
            far.visibility_range_begin = NEAR_DISTANCE
            root.add_child(far)

    var body := StaticBody3D.new()
    body.name = "TerrainBody"
    var collision := CollisionShape3D.new()
    var shape := HeightMapShape3D.new()
    shape.map_width = POINTS
    shape.map_depth = POINTS
    shape.map_data = heights
    collision.shape = shape
    _shape = shape
    body.add_child(collision)
    world.add_child(body)
    return control

# Re-reads the ground inside a circle and rebuilds only the chunks it touches.
func reshape(centre: Vector2, radius: float, height_at: Callable) -> void:
    var low := Vector2i(clampi(int(centre.x - radius + LAYOUT.HALF_SIZE) - 1, 0, CELLS), clampi(int(centre.y - radius + LAYOUT.HALF_SIZE) - 1, 0, CELLS))
    var high := Vector2i(clampi(int(centre.x + radius + LAYOUT.HALF_SIZE) + 2, 0, CELLS), clampi(int(centre.y + radius + LAYOUT.HALF_SIZE) + 2, 0, CELLS))
    for z in range(low.y, high.y + 1):
        for x in range(low.x, high.x + 1):
            heights[z * POINTS + x] = height_at.call(x - LAYOUT.HALF_SIZE, z - LAYOUT.HALF_SIZE)
    _shape.map_data = heights
    var last := CELLS / CHUNK - 1
    for cz in range(clampi((low.y - 1) / CHUNK, 0, last), clampi((high.y + 1) / CHUNK, 0, last) + 1):
        for cx in range(clampi((low.x - 1) / CHUNK, 0, last), clampi((high.x + 1) / CHUNK, 0, last) + 1):
            for entry in [["Chunk", 1], ["Far", FAR_STEP]]:
                var old := _root.get_node("%s_%d_%d" % [entry[0], cx, cz]) as MeshInstance3D
                var fresh := _chunk(cx * CHUNK, cz * CHUNK, entry[1], _material)
                old.mesh = fresh.mesh
                fresh.free()

# Height of the rendered surface, between grid points, for things lying on it.
func surface(x: float, z: float) -> float:
    var gx := clampf(x + LAYOUT.HALF_SIZE, 0.0, CELLS - 0.001)
    var gz := clampf(z + LAYOUT.HALF_SIZE, 0.0, CELLS - 0.001)
    var ix := int(gx)
    var iz := int(gz)
    var fx := gx - ix
    var fz := gz - iz
    var a := heights[iz * POINTS + ix]
    var b := heights[iz * POINTS + ix + 1]
    var c := heights[(iz + 1) * POINTS + ix + 1]
    var d := heights[(iz + 1) * POINTS + ix]
    if fx >= fz:
        return a + (b - a) * fx + (c - b) * fz
    return a + (c - d) * fx + (d - a) * fz

func slope(x: float, z: float) -> float:
    return Vector2(surface(x + 0.6, z) - surface(x - 0.6, z), surface(x, z + 0.6) - surface(x, z - 0.6)).length() / 1.2

func _height_index(ix: int, iz: int) -> float:
    return heights[clampi(iz, 0, CELLS) * POINTS + clampi(ix, 0, CELLS)]

func _chunk(x0: int, z0: int, step: int, material: Material) -> MeshInstance3D:
    var side := CHUNK / step + 1
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var uvs := PackedVector2Array()
    var indices := PackedInt32Array()
    var centre := Vector3(x0 + CHUNK / 2 - LAYOUT.HALF_SIZE, 0.0, z0 + CHUNK / 2 - LAYOUT.HALF_SIZE)
    for j in range(side):
        for i in range(side):
            var ix := x0 + i * step
            var iz := z0 + j * step
            var position := Vector3(ix - LAYOUT.HALF_SIZE, _height_index(ix, iz), iz - LAYOUT.HALF_SIZE)
            vertices.append(position - centre)
            normals.append(Vector3(_height_index(ix - 1, iz) - _height_index(ix + 1, iz), 2.0,
                _height_index(ix, iz - 1) - _height_index(ix, iz + 1)).normalized())
            uvs.append(Vector2(float(ix) / CELLS, float(iz) / CELLS))
    for j in range(side - 1):
        for i in range(side - 1):
            var a := j * side + i
            # Clockwise seen from above, which Godot treats as the front face.
            indices.append_array(PackedInt32Array([a, a + 1, a + side + 1, a, a + side + 1, a + side]))
    # A short skirt hides the seams between detail levels.
    var edges: Array = [[], [], [], []]
    for i in range(side):
        edges[0].append(i)
        edges[1].append(i * side + side - 1)
        edges[2].append(side * side - 1 - i)
        edges[3].append((side - 1 - i) * side)
    for edge in edges:
        var first := vertices.size()
        for index in edge:
            vertices.append(vertices[index] - Vector3(0, 1.6, 0))
            normals.append(normals[index])
            uvs.append(uvs[index])
        for i in range(side - 1):
            var a: int = edge[i]
            var b: int = edge[i + 1]
            indices.append_array(PackedInt32Array([a, first + i, b, b, first + i, first + i + 1]))
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_TEX_UV] = uvs
    arrays[Mesh.ARRAY_INDEX] = indices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var instance := MeshInstance3D.new()
    instance.mesh = mesh
    instance.material_override = material
    instance.position = centre
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return instance

func _noise_texture() -> ImageTexture:
    var noise := FastNoiseLite.new()
    noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    noise.seed = 77
    noise.frequency = 0.045
    noise.fractal_octaves = 4
    var fine := noise.get_seamless_image(256, 256)
    noise.seed = 1234
    noise.frequency = 0.09
    var other := noise.get_seamless_image(256, 256)
    var image := Image.create(256, 256, false, Image.FORMAT_RGB8)
    for y in range(256):
        for x in range(256):
            image.set_pixel(x, y, Color(fine.get_pixel(x, y).r, other.get_pixel(x, y).r, 0.0))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)

# R grass, G soil, B rock, A wet.
func _control_map() -> ImageTexture:
    const RES := 256
    var metres := LAYOUT.HALF_SIZE * 2.0 / RES
    var soil := PackedFloat32Array()
    soil.resize(RES * RES)
    var paint := func(area: Rect2, strength: Callable) -> void:
        for py in range(clampi(int((area.position.y + LAYOUT.HALF_SIZE) / metres), 0, RES), clampi(int((area.end.y + LAYOUT.HALF_SIZE) / metres) + 1, 0, RES)):
            for px in range(clampi(int((area.position.x + LAYOUT.HALF_SIZE) / metres), 0, RES), clampi(int((area.end.x + LAYOUT.HALF_SIZE) / metres) + 1, 0, RES)):
                var point := Vector2((px + 0.5) * metres, (py + 0.5) * metres) - Vector2.ONE * LAYOUT.HALF_SIZE
                soil[py * RES + px] = maxf(soil[py * RES + px], strength.call(point))
    for road in LAYOUT.ROADS:
        var points: Array = road[3]
        var half: float = float(road[1]) * 0.5
        for i in range(points.size() - 1):
            var a: Vector2 = points[i]
            var b: Vector2 = points[i + 1]
            paint.call(Rect2(a, Vector2.ZERO).expand(b).grow(half + 1.5),
                func(p): return 1.0 - smoothstep(half, half + 1.3, LAYOUT.segment_distance(p, a, b)))
    paint.call(LAYOUT.PLAZA.grow(1.0), func(_p): return 0.9)
    for field in LAYOUT.FIELDS:
        paint.call(field, func(_p): return 1.0)
    for i in range(LAYOUT.PLOTS.size()):
        var step: Vector2 = LAYOUT.front_of(i, 3.4)
        paint.call(Rect2(step, Vector2.ZERO).grow(2.0), func(p): return 0.8 * (1.0 - smoothstep(0.6, 1.9, p.distance_to(step))))

    var image := Image.create(RES, RES, false, Image.FORMAT_RGBA8)
    for py in range(RES):
        for px in range(RES):
            var x := (px + 0.5) * metres - LAYOUT.HALF_SIZE
            var z := (py + 0.5) * metres - LAYOUT.HALF_SIZE
            var steep := slope(x, z)
            var height := surface(x, z)
            var rock := clampf((steep - 0.55) * 1.4 + (height - 7.0) * 0.12, 0.0, 0.92)
            var wet := clampf((LAYOUT.WATER_LEVEL + 0.55 - height) * 1.2, 0.0, 0.9)
            wet *= 1.0 - rock
            var dirt := maxf(soil[py * RES + px], 0.0) * (1.0 - rock) * (1.0 - wet)
            var grass := maxf(1.0 - rock - wet - dirt, 0.0)
            image.set_pixel(px, py, Color(grass * 0.98, dirt * 0.98, rock, wet * 0.98))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)

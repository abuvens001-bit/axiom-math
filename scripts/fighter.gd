extends CharacterBody3D
# One soldier or raider: walks, fights what is in reach, loses heart and flees.

const VISUAL = preload("res://scripts/npc_visual.gd")
const TYPES := {
    "infantry": {"title": "Пехота", "hp": 100.0, "damage": 14.0, "reach": 1.7, "speed": 3.2, "cost": {"gold": 30, "food": 20}, "body": "common_knight"},
    "archer": {"title": "Лучники", "hp": 60.0, "damage": 9.0, "reach": 12.0, "speed": 3.3, "cost": {"gold": 35, "wood": 20}, "body": "village_family"},
    "cavalry": {"title": "Конница", "hp": 140.0, "damage": 20.0, "reach": 2.2, "speed": 6.0, "cost": {"gold": 70, "food": 40}, "body": "common_knight"},
}
const ENEMY_BLOCKER := 8 # gate doors stop raiders only
const FIGHTER_LAYER := 4
const SIGHT := 14.0
const ATTACK_SECONDS := 1.1

var army: Node
var stats := {} # the kind's numbers, unless something special sets its own
var kind := "infantry"
var team := 0 # 0 player, 1 raiders
var health := 100.0
var morale := 1.0
var order := "guard" # move, guard, patrol, raid, retreat
var post := Vector3.ZERO
var patrol_from := Vector3.ZERO
var cooldown := 0.0
var stuck := 0.0
var detour := 0.0
var charged := false
var body: Node3D
var animation: AnimationPlayer
var legs: Array[Node3D] = []
var stride := 0.0

func _ready() -> void:
    add_to_group("fighters")
    if stats.is_empty():
        stats = TYPES[kind]
    collision_layer = FIGHTER_LAYER
    collision_mask = 1 | (ENEMY_BLOCKER if team == 1 else 0)
    var shape := CapsuleShape3D.new()
    shape.radius = 0.35
    shape.height = 1.2
    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.position.y = 1.05
    add_child(collider)
    _make_body()
    # A coloured disc tells friend from foe.
    _make_mark()

func _make_body() -> void:
    body = VISUAL.create(str(stats["body"]), "soldier")
    if body != null:
        add_child(body)
        animation = VISUAL.animation_player(body)
    if kind == "cavalry":
        _add_horse()
    elif kind == "archer":
        _part(self, Vector3(0.05, 1.1, 0.07), Vector3(-0.34, 1.05, -0.15), Color(0.4, 0.25, 0.1))

func _make_mark() -> void:
    var disc := CylinderMesh.new()
    disc.top_radius = 0.48
    disc.bottom_radius = 0.48
    disc.height = 0.04
    var mark := MeshInstance3D.new()
    mark.name = "TeamMark"
    mark.mesh = disc
    mark.position.y = 0.06
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color(0.15, 0.45, 1.0) if team == 0 else Color(0.9, 0.12, 0.08)
    mark.material_override = material
    add_child(mark)

func _part(parent: Node3D, size: Vector3, at: Vector3, colour: Color) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.position = at
    var material := StandardMaterial3D.new()
    material.albedo_color = colour
    node.material_override = material
    parent.add_child(node)
    return node

func _add_horse() -> void:
    var coat := Color(0.35, 0.22, 0.12)
    _part(self, Vector3(0.55, 0.55, 1.35), Vector3(0, 0.95, 0), coat)
    _part(self, Vector3(0.28, 0.7, 0.3), Vector3(0, 1.4, -0.68), coat)
    _part(self, Vector3(0.26, 0.28, 0.6), Vector3(0, 1.72, -0.88), coat)
    _part(self, Vector3(0.12, 0.6, 0.14), Vector3(0, 0.95, 0.75), coat.darkened(0.4))
    for x in [-0.2, 0.2]:
        for z in [-0.5, 0.5]:
            var hip := Node3D.new()
            hip.position = Vector3(x, 0.75, z)
            add_child(hip)
            _part(hip, Vector3(0.14, 0.75, 0.16), Vector3(0, -0.37, 0), coat.darkened(0.2))
            legs.append(hip)
    if body != null:
        body.position.y = 0.72

func send(new_order: String, point: Vector3) -> void:
    order = new_order
    patrol_from = global_position
    post = point
    stuck = 0.0

func take_damage(amount: float) -> void:
    if health <= 0.0:
        return
    health -= amount
    morale = maxf(0.0, morale - amount / float(stats["hp"]) * 0.5)
    if health <= 0.0:
        army.fallen(self)
    elif morale < 0.25 and order != "retreat":
        order = "retreat"
        post = army.rally_point(team)

func _nearest_foe() -> Node3D:
    var best: Node3D = null
    var distance := maxf(SIGHT, float(stats["reach"]))
    for other in army.fighters:
        if is_instance_valid(other) and other.team != team and other.health > 0.0:
            var gap: float = global_position.distance_to(other.global_position)
            if gap < distance:
                distance = gap
                best = other
    return best

func _physics_process(delta: float) -> void:
    if army == null or health <= 0.0:
        return
    cooldown = maxf(0.0, cooldown - delta)
    var goal := post
    var foe: Node3D = null if order in ["retreat", "move"] else _nearest_foe()
    if foe != null:
        if global_position.distance_to(foe.global_position) <= float(stats["reach"]):
            _attack(foe)
            _settle(Vector3.ZERO, delta)
            return
        goal = foe.global_position
    var offset := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
    if offset.length() <= 0.6:
        if order == "patrol":
            var back := patrol_from
            patrol_from = post
            post = back
        elif order == "move":
            order = "guard"
        elif order == "raid":
            army.plunder(self)
        elif order == "retreat":
            if team == 1:
                army.leave(self)
            else:
                morale = minf(1.0, morale + delta * 0.2)
                if morale >= 0.6:
                    order = "guard"
        _settle(Vector3.ZERO, delta)
        return
    var direction := offset.normalized()
    if detour > 0.0:
        detour -= delta
        direction = direction.rotated(Vector3.UP, PI * 0.5)
    _settle(direction * float(stats["speed"]), delta)

# Moves over the ground; raiders break walls that bar the way, others go round.
func _settle(motion: Vector3, delta: float) -> void:
    velocity = motion
    var before := global_position
    if motion != Vector3.ZERO:
        rotation.y = atan2(-motion.x, -motion.z)
        move_and_slide()
        var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
        stuck = stuck + delta if moved < motion.length() * delta * 0.3 else 0.0
        if team == 1:
            for i in range(get_slide_collision_count()):
                var wall: Node = get_slide_collision(i).get_collider() as Node
                if wall != null and str(wall.get_meta("kind", "")) in ["wall", "gate"]:
                    _attack(wall)
        if stuck > 0.8:
            detour = 0.9
            stuck = 0.0
    global_position.y = army.world._height_at(global_position.x, global_position.z)
    if kind == "cavalry":
        stride += delta * (9.0 if motion != Vector3.ZERO else 0.0)
        for i in range(legs.size()):
            legs[i].rotation.x = sin(stride + (PI if i in [1, 2] else 0.0)) * (0.55 if motion != Vector3.ZERO else 0.0)
    var clip := "Idle"
    if motion != Vector3.ZERO and kind != "cavalry":
        clip = "Walk"
    elif cooldown > ATTACK_SECONDS * 0.4:
        clip = "Work"
    VISUAL.play(animation, clip, motion.length())

func _attack(target: Node) -> void:
    if cooldown > 0.0:
        return
    cooldown = ATTACK_SECONDS
    var damage: float = float(stats["damage"]) * army.strength_of(self)
    if kind == "cavalry" and not charged:
        damage *= 2.0 # the first blow of a charge
        charged = true
    if target.is_in_group("fighters"):
        if kind == "archer":
            army.arrow(global_position + Vector3(0, 1.4, 0), target.global_position + Vector3(0, 1.0, 0))
        if target.has_method("strike"):
            target.strike(damage, kind) # a boss may be weak to this kind
        else:
            target.take_damage(damage)
    else:
        army.damage_wall(target, damage)

extends Node3D
# Recruitment, squads and orders, watchtowers, raids and everything saved about them.

const FIGHTER = preload("res://scripts/fighter.gd")
const ECONOMY = preload("res://scripts/economy.gd")
const MAX_SOLDIERS := 24
const MAX_RAIDERS := 10
const TRAIN_SECONDS := 5.0
const RAID_SECONDS := 240.0
const TOWER_REACH := 18.0
const FORMATIONS := ["line", "wedge", "square"]
const FORMATION_NAMES := {"line": "шеренга", "wedge": "клин", "square": "каре"}

var world: Node3D
var fighters: Array = []
var queue: Array = [] # kinds waiting to be trained
var train_clock := 0.0
var raid_clock := 0.0
var tower_clock := 0.0
var raids := 0
var raid_active := false
var formation := "line"
var squad := "all"
var pending_order := "" # waiting for the player to tap the ground

func soldiers(of_team: int = 0) -> Array:
    return fighters.filter(func(f): return is_instance_valid(f) and f.team == of_team and f.health > 0.0)

# Raiders on the move; guards sitting in a far camp are not an attack.
func attackers() -> Array:
    return soldiers(1).filter(func(f): return f.order != "guard")

func has_building(kind: String) -> bool:
    return world.buildings.any(func(b): return is_instance_valid(b) and ECONOMY.kind_of(b) == kind)

func rally_point(team: int) -> Vector3:
    if team == 1:
        return _road_entry(raids)
    for building in world.buildings:
        if is_instance_valid(building) and ECONOMY.kind_of(building) == "barracks":
            return world._doorstep_of(building)
    return world.get_village_poi_position("village_square")

func recruit(kind: String) -> String:
    if not has_building("barracks"):
        return "Сначала постройте казармы"
    if soldiers().size() + queue.size() >= MAX_SOLDIERS:
        return "Армия уже полная"
    var cost: Dictionary = FIGHTER.TYPES[kind]["cost"]
    var short: String = ECONOMY.shortfall(world._stock(), cost)
    if not short.is_empty():
        return "Не хватает: " + short
    world._pay(cost)
    world._update_hud()
    queue.append(kind)
    return "%s: обучение началось" % FIGHTER.TYPES[kind]["title"]

func add_fighter(kind: String, team: int, at: Vector3) -> Node3D:
    var fighter = FIGHTER.new()
    fighter.army = self
    fighter.kind = kind
    fighter.team = team
    fighter.health = float(FIGHTER.TYPES[kind]["hp"])
    fighter.position = Vector3(at.x, world._height_at(at.x, at.z), at.z)
    fighter.post = fighter.position
    add_child(fighter)
    fighters.append(fighter)
    return fighter

# Places for a squad around a point, facing away from the village.
func formation_points(centre: Vector3, count: int) -> Array:
    var forward := Vector2(centre.x, centre.z).normalized()
    if forward == Vector2.ZERO:
        forward = Vector2(0, 1)
    var side := forward.orthogonal()
    var points: Array = []
    for i in range(count):
        var column := 0.0
        var row := 0.0
        if formation == "line":
            column = float(i % 8) - (mini(count, 8) - 1) * 0.5
            row = float(i / 8)
        elif formation == "square":
            var width := int(ceil(sqrt(count)))
            column = float(i % width) - (width - 1) * 0.5
            row = float(i / width)
        else:
            row = float((i + 1) / 2)
            column = row * (1.0 if i % 2 == 1 else -1.0)
        var spot := Vector2(centre.x, centre.z) + side * column * 1.4 - forward * row * 1.4
        points.append(Vector3(spot.x, world._height_at(spot.x, spot.y), spot.y))
    return points

func order_squad(order: String, point: Vector3) -> int:
    var members := soldiers().filter(func(f): return squad == "all" or f.kind == squad)
    var points := formation_points(point, members.size())
    for i in range(members.size()):
        members[i].send(order, points[i])
    return members.size()

# The commander inspires nearby soldiers; research, morale and churches count too.
func strength_of(fighter: Node3D) -> float:
    var strength: float = 0.7 + 0.3 * fighter.morale
    if fighter.team == 0:
        for unit in world.units:
            if is_instance_valid(unit) and unit.npc_role == "elite_commander" and unit.global_position.distance_to(fighter.global_position) < 12.0:
                strength *= 1.15
        if world.research.done.has("drill"):
            strength *= 1.25
        strength *= world.expedition_progress.damage_scale()
    return strength

func arrow(from: Vector3, to: Vector3) -> void:
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.05, 0.05, 0.6)
    var node := MeshInstance3D.new()
    node.mesh = mesh
    add_child(node)
    node.look_at_from_position(from, to)
    var tween := node.create_tween()
    tween.tween_property(node, "global_position", to, 0.25)
    tween.tween_callback(node.queue_free)

func damage_wall(wall: Node, amount: float) -> void:
    var full := 900.0 if world.research.done.has("masonry") else 600.0
    var left := float(wall.get_meta("hp", full)) - amount
    wall.set_meta("hp", left)
    if left <= 0.0:
        world.buildings.erase(wall)
        wall.queue_free()
        world.hint_label.text = "Враги проломили стену!"
        world._update_hud()

func fallen(fighter: Node3D) -> void:
    fighters.erase(fighter)
    for other in soldiers(fighter.team):
        if other.global_position.distance_to(fighter.global_position) < 8.0:
            other.morale = maxf(0.0, other.morale - 0.08)
    fighter.queue_free()
    _check_raid_over()

func leave(fighter: Node3D) -> void:
    fighters.erase(fighter)
    fighter.queue_free()
    _check_raid_over()

func plunder(raider: Node3D) -> void:
    world.gold = maxi(0, world.gold - 20)
    world.food = maxi(0, world.food - 20)
    world._update_hud()
    world.hint_label.text = "Разбойники унесли часть припасов"
    raider.order = "retreat"
    raider.post = rally_point(1)

func _check_raid_over() -> void:
    if raid_active and attackers().is_empty():
        raid_active = false
        world.hint_label.text = "Налёт отбит"

# Where a road comes in from far away.
func _road_entry(index: int) -> Vector3:
    var wanted := Vector2.from_angle(index * 2.4 + 0.6) * 75.0
    var spot: Vector2 = world.LAYOUT.nearest_road_point(wanted)
    return Vector3(spot.x, world._height_at(spot.x, spot.y), spot.y)

func start_raid(count: int) -> void:
    raids += 1
    raid_active = true
    var entry := _road_entry(raids)
    for i in range(clampi(count, 1, MAX_RAIDERS)):
        var raider = add_fighter("archer" if i % 4 == 3 else "infantry", 1, entry + Vector3((i % 3) * 1.2, 0, (i / 3) * 1.2))
        raider.order = "raid"
        raider.post = world.get_village_poi_position("village_square")
    world.hint_label.text = "Налёт! Враг идёт по дороге к деревне"

func _process(delta: float) -> void:
    if not queue.is_empty():
        train_clock += delta
        if train_clock >= TRAIN_SECONDS:
            train_clock = 0.0
            var kind: String = queue.pop_front()
            var recruit_unit = add_fighter(kind, 0, rally_point(0) + Vector3(randf_range(-1.5, 1.5), 0, randf_range(0.0, 1.5)))
            recruit_unit.morale = 1.0
            world.hint_label.text = "%s: боец готов" % FIGHTER.TYPES[kind]["title"]
    # Bandits only come once there is something to defend with.
    if not raid_active and (has_building("barracks") or has_building("watchtower")):
        raid_clock += delta
        if raid_clock >= RAID_SECONDS:
            raid_clock = 0.0
            start_raid(3 + raids)
    tower_clock += delta
    if tower_clock >= 1.5:
        tower_clock = 0.0
        _towers_shoot()

func _towers_shoot() -> void:
    var enemies := soldiers(1)
    if enemies.is_empty():
        return
    var reach := TOWER_REACH + (4.0 if world.research.done.has("bows") else 0.0)
    for building in world.buildings:
        if not is_instance_valid(building) or ECONOMY.kind_of(building) != "watchtower":
            continue
        for enemy in enemies:
            if is_instance_valid(enemy) and enemy.health > 0.0 and enemy.global_position.distance_to(building.global_position) < reach:
                arrow(building.global_position + Vector3(0, 5.5, 0), enemy.global_position + Vector3(0, 1.0, 0))
                enemy.take_damage(10.0 * ECONOMY.level_of(building))
                break

# Soldiers eat; a hungry army loses heart, a fed one recovers.
func economy_tick() -> void:
    var army := soldiers()
    var ration := int(ceil(army.size() / 2.0))
    var fed: bool = world.food >= ration
    world.food = maxi(0, world.food - ration)
    var comfort := 0.1 if has_building("church") else 0.05
    for soldier in army:
        soldier.morale = clampf(soldier.morale + (comfort if fed else -0.2), 0.0, 1.0)
        soldier.health = minf(float(FIGHTER.TYPES[soldier.kind]["hp"]), soldier.health + (8.0 if fed else 0.0))

func export_state() -> Dictionary:
    var saved: Array = []
    for f in fighters:
        if is_instance_valid(f) and f.health > 0.0 and not f.has_meta("cardinal_boss"):
            saved.append({"kind": f.kind, "team": f.team, "hp": f.health, "morale": f.morale, "order": f.order,
                "at": [f.position.x, f.position.z], "post": [f.post.x, f.post.z], "from": [f.patrol_from.x, f.patrol_from.z]})
    return {"fighters": saved, "queue": queue.duplicate(), "raids": raids, "raid_clock": raid_clock, "formation": formation}

func _point(value: Variant) -> Vector3:
    if not value is Array or value.size() < 2:
        return Vector3.ZERO
    return Vector3(float(value[0]), world._height_at(float(value[0]), float(value[1])), float(value[1]))

func import_state(state: Dictionary) -> void:
    raids = maxi(0, int(state.get("raids", 0)))
    raid_clock = clampf(float(state.get("raid_clock", 0.0)), 0.0, RAID_SECONDS)
    if FORMATIONS.has(str(state.get("formation", ""))):
        formation = str(state["formation"])
    for kind in state.get("queue", []):
        if FIGHTER.TYPES.has(str(kind)):
            queue.append(str(kind))
    for entry in state.get("fighters", []):
        if not entry is Dictionary or not FIGHTER.TYPES.has(str(entry.get("kind", ""))):
            continue
        var fighter = add_fighter(str(entry["kind"]), clampi(int(entry.get("team", 0)), 0, 1), _point(entry.get("at")))
        fighter.health = float(entry.get("hp", fighter.health))
        fighter.morale = clampf(float(entry.get("morale", 1.0)), 0.0, 1.0)
        fighter.order = str(entry.get("order", "guard"))
        fighter.post = _point(entry.get("post"))
        fighter.patrol_from = _point(entry.get("from"))
    raid_active = not attackers().is_empty()

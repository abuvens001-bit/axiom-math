extends RefCounted
class_name NavigationService

static func find_path(start: Vector3, target: Vector3, buildings: Array, cell_size: float = 2.0, world_limit: int = 36) -> Array[Vector3]:
    var start_cell := Vector2i(roundi(start.x / cell_size), roundi(start.z / cell_size))
    var goal_cell := Vector2i(roundi(target.x / cell_size), roundi(target.z / cell_size))
    if abs(start_cell.x) > world_limit or abs(start_cell.y) > world_limit or abs(goal_cell.x) > world_limit or abs(goal_cell.y) > world_limit:
        return []
    if start_cell == goal_cell:
        return [Vector3(target.x, target.y, target.z)]
    var blocked: Array[Vector2i] = []
    for building in buildings:
        if not is_instance_valid(building):
            continue
        var center := Vector2i(roundi(building.position.x / cell_size), roundi(building.position.z / cell_size))
        for x in range(-2, 3):
            for z in range(-2, 3):
                if Vector2(float(x), float(z)).length() <= 2.2:
                    blocked.append(center + Vector2i(x, z))
    if blocked.has(goal_cell):
        return []
    var open: Array[Vector2i] = [start_cell]
    var came_from: Dictionary = {}
    var cost: Dictionary = {start_cell: 0.0}
    var found := false
    var directions := [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1), Vector2i(1,1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(-1,-1)]
    var iterations := 0
    while not open.is_empty() and iterations < 5000:
        iterations += 1
        var best_index := 0
        var best_score := 1.0e20
        for i in range(open.size()):
            var cell: Vector2i = open[i]
            var score: float = float(cost[cell]) + Vector2(cell - goal_cell).length() * 1.4
            if score < best_score:
                best_score = score
                best_index = i
        var current: Vector2i = open.pop_at(best_index)
        if current == goal_cell:
            found = true
            break
        for direction in directions:
            var next: Vector2i = current + direction
            if abs(next.x) > world_limit or abs(next.y) > world_limit or blocked.has(next):
                continue
            # Prevent diagonal corner-cutting through the corner of blocked cells.
            if direction.x != 0 and direction.y != 0:
                var horizontal_side := current + Vector2i(direction.x, 0)
                var vertical_side := current + Vector2i(0, direction.y)
                if blocked.has(horizontal_side) or blocked.has(vertical_side):
                    continue
            var step_cost := 1.0 if direction.x == 0 or direction.y == 0 else 1.414
            var new_cost: float = float(cost[current]) + step_cost
            if not cost.has(next) or new_cost < float(cost[next]):
                cost[next] = new_cost
                came_from[next] = current
                if not open.has(next):
                    open.append(next)
    if not found:
        return []
    var cells: Array[Vector2i] = [goal_cell]
    var cursor := goal_cell
    while cursor != start_cell and came_from.has(cursor):
        cursor = came_from[cursor]
        cells.push_front(cursor)
    var path: Array[Vector3] = []
    for cell in cells:
        path.append(Vector3(float(cell.x) * cell_size, target.y, float(cell.y) * cell_size))
    if path.is_empty() or Vector2(path[-1].x, path[-1].z).distance_to(Vector2(target.x, target.z)) > 0.5:
        path.append(Vector3(target.x, target.y, target.z))
    return path

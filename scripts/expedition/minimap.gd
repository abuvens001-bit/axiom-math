extends Control
# A round map of the surroundings; the next goal is shown on its rim.

const RANGE := 320.0
var run

func _draw() -> void:
	if run == null or run.hero.is_empty():
		return
	var middle := size / 2.0
	var radius := size.x / 2.0
	draw_circle(middle, radius, Color(0.05, 0.03, 0.03, 0.72))
	draw_arc(middle, radius, 0, TAU, 48, Color(0.75, 0.45, 0.2), 2.0)
	var here: Vector2 = run.global_of(run.hero)
	var to_map := func(global: Vector2) -> Vector2: return (global - here).rotated(run.camera_yaw) / RANGE * radius
	for entry in run.sites.list:
		var at: Vector2 = to_map.call(entry["global"])
		if at.length() > radius - 5.0 or not run.sites.open(entry, run.progress):
			continue
		var colour: Color = {"altar": Color(1.0, 0.45, 0.1), "lore": Color(0.3, 0.8, 1.0), "chest": Color(1.0, 0.85, 0.2), "ore": Color(0.7, 0.4, 1.0)}[entry["kind"]]
		draw_circle(middle + at, 5.0 if entry["kind"] == "altar" else 3.5, colour)
	var arena: Vector2 = to_map.call(run.gen.arena_centre(run.arena_index()))
	draw_arc(middle + arena.limit_length(radius - 8.0), 7.0, 0, TAU, 16, Color(1.0, 0.2, 0.1), 2.5)
	var camp: Vector2 = to_map.call(run.gen.camp_centre())
	draw_rect(Rect2(middle + camp.limit_length(radius - 8.0) - Vector2(4, 4), Vector2(8, 8)), Color(0.3, 0.6, 1.0))
	for foe in run.creatures:
		var at: Vector2 = to_map.call(run.global_of(foe))
		if at.length() < radius:
			draw_circle(middle + at, 2.5, Color(1.0, 0.15, 0.15))
	var goal: Vector2 = to_map.call(run.quest_now()["target"])
	var mark := middle + goal.limit_length(radius - 4.0)
	draw_colored_polygon(PackedVector2Array([mark + Vector2(0, -8), mark + Vector2(6, 0), mark + Vector2(0, 8), mark + Vector2(-6, 0)]), Color(1.0, 0.95, 0.5))
	draw_circle(middle, 4.0, Color.WHITE)

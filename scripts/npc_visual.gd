extends RefCounted
# Which body belongs to which brain, and which clip fits what the NPC is doing.

const MODELS := {
    "village_family": "res://assets/3d/characters/peasant.glb",
    "common_knight": "res://assets/3d/characters/knight.glb",
    "elite_commander": "res://assets/3d/characters/captain.glb",
}
const CHILD_SCALE := 0.68
const WORK_ACTIONS := ["work", "practice", "gather", "help_garden"]

static func create(role: String, family_role: String) -> Node3D:
    var path := str(MODELS.get(role, ""))
    if path.is_empty() or not ResourceLoader.exists(path):
        push_warning("No character model for NPC role '%s'." % role)
        return null
    var body := (load(path) as PackedScene).instantiate() as Node3D
    body.name = "HumanoidVisual"
    body.set_meta("model_path", path)
    body.rotation.y = PI # the models face +Z, a walking unit faces -Z
    if family_role == "child":
        body.scale = Vector3.ONE * CHILD_SCALE
    for mesh in body.find_children("*", "MeshInstance3D", true, false):
        (mesh as MeshInstance3D).visibility_range_end = 110.0
    var player := animation_player(body)
    if player != null:
        for clip in player.get_animation_list():
            player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
    return body

static func animation_player(body: Node3D) -> AnimationPlayer:
    var players := body.find_children("*", "AnimationPlayer", true, false)
    return players[0] as AnimationPlayer if not players.is_empty() else null

static func clip_for(moving: bool, talking: bool, activity_action: String) -> String:
    if moving:
        return "Walk"
    if talking:
        return "Talk"
    for word in WORK_ACTIONS:
        if activity_action.contains(word):
            return "Work"
    return "Idle"

static func play(player: AnimationPlayer, clip: String, ground_speed: float) -> void:
    if player == null or not player.has_animation(clip):
        return
    if player.current_animation != clip:
        player.play(clip, 0.25)
    # One walk cycle covers about 1.5 m, so the feet keep pace with the ground.
    player.speed_scale = clampf(ground_speed / 1.6, 0.6, 2.2) if clip == "Walk" else 1.0

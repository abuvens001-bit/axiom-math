extends SceneTree
# Every brain must wear its own body and animate it while living in the village.

const EXPECTED := {
    "elite_commander": "res://assets/3d/characters/captain.glb",
    "common_knight": "res://assets/3d/characters/knight.glb",
    "village_family": "res://assets/3d/characters/peasant.glb",
}

var failures := 0

func _check(ok: bool, what: String) -> void:
    print(("PASS: " if ok else "FAIL: ") + what)
    if not ok:
        failures += 1
        push_error(what)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var world = load("res://main.tscn").instantiate()
    root.add_child(world)
    for i in range(10):
        await process_frame
    var npcs: Array = get_nodes_in_group("units")
    _check(npcs.size() >= 5, "the village has its five residents")
    var seen := {}
    for npc in npcs:
        var body: Node3D = npc.character_body
        var id := str(npc.npc_id)
        _check(body != null and body.get_meta("model_path", "") == EXPECTED[npc.npc_role], "%s (%s) wears the right model" % [id, npc.npc_role])
        if body == null:
            continue
        seen[npc.npc_role] = npc
        _check(npc.get_children().filter(func(c): return c.name.begins_with("HumanoidVisual")).size() == 1, id + " has exactly one body")
        var player: AnimationPlayer = npc.character_animation_player
        _check(player != null and ["Idle", "Walk", "Work", "Talk"].all(func(c): return player.has_animation(c)), id + " can stand, walk, work and talk")
        if npc.family_role == "child":
            _check(body.scale.x < 0.8, id + " is child sized")
    _check(seen.size() == 3, "all three brains are present")

    # The pose really changes: a walking leg swings.
    for role in seen:
        var npc = seen[role]
        npc.set_physics_process(false)
        var skeleton: Skeleton3D = npc.character_body.find_children("*", "Skeleton3D", true, false)[0]
        var thigh := skeleton.find_bone("thigh_L")
        _check(thigh >= 0, role + " has leg bones")
        npc.velocity = Vector3(0, 0, -2)
        npc._update_body_animation(true)
        _check(npc.character_animation_player.current_animation == "Walk", role + " walks when moving")
        # Paused, so that slow software frames cannot move the clock between samples.
        # Restart without the cross-fade, which would mix the standing pose in.
        npc.character_animation_player.stop()
        npc.character_animation_player.play("Walk", 0.0)
        npc.character_animation_player.pause()
        npc.character_animation_player.seek(0.25, true)
        var first := skeleton.get_bone_pose_rotation(thigh)
        npc.character_animation_player.seek(0.75, true)
        var swing := first.angle_to(skeleton.get_bone_pose_rotation(thigh))
        print("%s thigh swing: %.2f rad" % [role, swing])
        _check(swing > 0.3, role + " swings its legs")
        npc.velocity = Vector3.ZERO
        npc.show_dialogue_line("Здравствуйте, сосед!")
        npc._update_body_animation(false)
        _check(npc.character_animation_player.current_animation == "Talk", role + " gestures while talking")
        npc.dialogue_remaining = 0.0
        npc.dialogue_label.visible = false
        npc._update_body_animation(false)

    # A group picture in the square: captain, knight, mother, father, child.
    var lineup := npcs.duplicate()
    for i in range(lineup.size()):
        var npc = lineup[i]
        npc.set_physics_process(false)
        var x := -3.2 + i * 1.6
        npc.global_position = Vector3(x, world._height_at(x, 8.0) + 0.05, 8.0)
        npc.rotation = Vector3(0, PI, 0)
        npc.velocity = Vector3.ZERO
        npc._update_body_animation(i % 2 == 1)
        npc.character_animation_player.seek(0.25, true)
        npc.character_animation_player.pause()
    for layer in world.find_children("*", "CanvasLayer", true, false):
        layer.visible = false
    world.quality.mode = "high"
    world.quality.level = "high"
    world.quality.apply()
    for layer in world.find_children("*", "CanvasLayer", true, false):
        layer.visible = false
    world.camera.look_at_from_position(Vector3(0, 3.6, 15.0), Vector3(0, 1.0, 8.0))
    world._update_house_detail()
    for i in range(6):
        await RenderingServer.frame_post_draw
    var image: Image = root.get_texture().get_image()
    image.convert(Image.FORMAT_RGB8)
    image.resize(960, 540)
    print("CHARACTERS_BASE64:", Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.8)))
    print("NPC CHARACTER TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)

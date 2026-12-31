extends SceneTree
# Renders the gameplay view at every graphics preset and reports what it costs.
# Software rendering in CI cannot measure phone FPS, so only the load is counted.

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    DirAccess.remove_absolute(ProjectSettings.globalize_path("user://graphics.cfg"))
    var started := Time.get_ticks_msec()
    var world = load("res://main.tscn").instantiate()
    root.add_child(world)
    print("PERF load_ms=%d" % (Time.get_ticks_msec() - started))
    for i in range(5):
        await process_frame
    var failures := 0
    var overlays: Array = world.find_children("*", "CanvasLayer", true, false)
    var draws := {}
    for level in ["low", "medium", "high"]:
        world.quality.mode = level
        world.quality.level = level
        world.quality.apply()
        for i in range(4):
            await RenderingServer.frame_post_draw
        draws[level] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
        print("PERF %s: draw_calls=%d primitives=%d texture_mem_mb=%.1f" % [level, draws[level],
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
    if draws["low"] > 220 or draws["medium"] > 300:
        push_error("FAIL: draw call budget exceeded")
        failures += 1

    # Pictures of the gameplay view, a street level view and the wider country.
    for overlay in overlays:
        overlay.visible = false
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
    var views := [[Vector3(0, 29, 34), Vector3(0, -3, 5.2)], [Vector3(-9, 9, 27), Vector3(1, 0, 8)],
        [Vector3(22, 20, 18), Vector3(-6, 0, -12)], [Vector3(20, 75, 105), Vector3(-5, 0, -5)]]
    var sheet := Image.create(1280, 720, false, Image.FORMAT_RGB8)
    for i in range(views.size()):
        # The first picture is what a phone shows by default, the rest use High.
        world.quality.level = "medium" if i == 0 else "high"
        world.quality.apply()
        for overlay in overlays:
            overlay.visible = false
        world.camera.look_at_from_position(views[i][0], views[i][1])
        world._update_house_detail()
        for k in range(4):
            await RenderingServer.frame_post_draw
        if i == 0:
            # Presets must look alike: print the average brightness of both.
            var medium: Image = root.get_texture().get_image()
            world.quality.level = "high"
            world.quality.apply()
            for overlay in overlays:
                overlay.visible = false
            world._update_house_detail()
            for k in range(4):
                await RenderingServer.frame_post_draw
            print("PERF brightness medium=%.3f high=%.3f" % [_brightness(medium), _brightness(root.get_texture().get_image())])
            world.quality.level = "medium"
            world.quality.apply()
            for overlay in overlays:
                overlay.visible = false
            for k in range(4):
                await RenderingServer.frame_post_draw
        var image: Image = root.get_texture().get_image()
        image.convert(Image.FORMAT_RGB8)
        image.save_png("res://build/world-%d.png" % i)
        image.resize(640, 360)
        sheet.blit_rect(image, Rect2i(0, 0, 640, 360), Vector2i((i % 2) * 640, (i / 2) * 360))
    print("WORLD_BASE64:", Marshalls.raw_to_base64(sheet.save_jpg_to_buffer(0.72)))
    print("PERFORMANCE TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)

func _brightness(image: Image) -> float:
    var total := 0.0
    var count := 0
    for y in range(0, image.get_height(), 8):
        for x in range(0, image.get_width(), 8):
            total += image.get_pixel(x, y).get_luminance()
            count += 1
    return total / count

extends Node

const TARGET_FPS := 12.0
const FRAME_INTERVAL := 1.0 / TARGET_FPS
const STREAM_SIZE := Vector2i(640, 360)
const JPEG_QUALITY := 0.68
const MAX_CLIENTS := 3

var source_camera: Camera3D
var spectator_viewport: SubViewport
var spectator_camera: Camera3D
var server := TCPServer.new()
var clients: Array[Dictionary] = []
var access_token := ""
var page_html := ""
var latest_jpeg := PackedByteArray()
var capture_clock := 0.0
var last_frame_ticks := 0
var measured_fps := 0.0
var fps_window_seconds := 0.0
var fps_window_frames := 0
var total_frames := 0
var listening_port := 8765

func start(camera_to_follow: Camera3D) -> Error:
    if camera_to_follow == null:
        push_error("Spectator stream requires the active gameplay camera.")
        return ERR_INVALID_PARAMETER
    if DisplayServer.get_name() == "headless":
        push_warning("Spectator stream is disabled in headless mode because no rendered frames are available.")
        return ERR_UNAVAILABLE

    source_camera = camera_to_follow
    page_html = FileAccess.get_file_as_string("res://spectator/index.html")
    if page_html.is_empty():
        push_error("Could not read res://spectator/index.html")
        return ERR_FILE_NOT_FOUND

    access_token = OS.get_environment("NEXORA_SPECTATOR_TOKEN").strip_edges()
    if access_token.is_empty():
        access_token = Crypto.new().generate_random_bytes(24).hex_encode()
        print("SPECTATOR_ACCESS_TOKEN=", access_token)

    var port_setting := OS.get_environment("NEXORA_SPECTATOR_PORT").strip_edges()
    if not port_setting.is_empty():
        listening_port = clampi(port_setting.to_int(), 1024, 65535)

    spectator_viewport = SubViewport.new()
    spectator_viewport.name = "SpectatorSubViewport"
    spectator_viewport.size = STREAM_SIZE
    spectator_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    spectator_viewport.own_world_3d = false
    add_child(spectator_viewport)

    spectator_camera = Camera3D.new()
    spectator_camera.name = "SpectatorCamera"
    spectator_viewport.add_child(spectator_camera)
    spectator_camera.current = true
    _sync_camera()

    var listen_error := server.listen(listening_port, "0.0.0.0")
    if listen_error != OK:
        push_error("Spectator HTTP server could not listen on port %d (error %d)." % [listening_port, listen_error])
        spectator_viewport.queue_free()
        return listen_error

    print("SPECTATOR_SERVER_READY: http://0.0.0.0:%d/ (MJPEG %d FPS target)" % [listening_port, int(TARGET_FPS)])
    return OK

func _process(delta: float) -> void:
    if not server.is_listening():
        return
    _sync_camera()
    _accept_clients()
    _poll_clients()

    capture_clock += delta
    fps_window_seconds += delta
    if capture_clock >= FRAME_INTERVAL:
        capture_clock = fmod(capture_clock, FRAME_INTERVAL)
        _capture_frame()
    if fps_window_seconds >= 1.0:
        measured_fps = float(fps_window_frames) / fps_window_seconds
        fps_window_frames = 0
        fps_window_seconds = 0.0

func _sync_camera() -> void:
    if not is_instance_valid(source_camera) or not is_instance_valid(spectator_camera):
        return
    spectator_camera.global_transform = source_camera.global_transform
    spectator_camera.projection = source_camera.projection
    spectator_camera.fov = source_camera.fov
    spectator_camera.size = source_camera.size
    spectator_camera.near = source_camera.near
    spectator_camera.far = source_camera.far
    spectator_camera.cull_mask = source_camera.cull_mask
    spectator_camera.h_offset = source_camera.h_offset
    spectator_camera.v_offset = source_camera.v_offset

func _capture_frame() -> void:
    if not is_instance_valid(spectator_viewport):
        return
    var image := spectator_viewport.get_texture().get_image()
    if image == null or image.is_empty():
        return
    latest_jpeg = image.save_jpg_to_buffer(JPEG_QUALITY)
    if latest_jpeg.is_empty():
        return
    last_frame_ticks = Time.get_ticks_msec()
    total_frames += 1
    fps_window_frames += 1
    _broadcast_frame()

func _accept_clients() -> void:
    while server.is_connection_available():
        var peer := server.take_connection()
        if peer == null:
            return
        if clients.size() >= MAX_CLIENTS:
            _reply(peer, 503, "text/plain; charset=utf-8", "Spectator stream is full.".to_utf8_buffer())
            continue
        clients.append({
            "peer": peer,
            "request_buffer": "",
            "streaming": false
        })

func _poll_clients() -> void:
    for index in range(clients.size() - 1, -1, -1):
        var peer: StreamPeerTCP = clients[index]["peer"]
        peer.poll()
        if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
            clients.remove_at(index)
            continue
        if bool(clients[index]["streaming"]):
            continue
        var available := peer.get_available_bytes()
        if available <= 0:
            continue
        var received: Array = peer.get_data(available)
        if received[0] != OK:
            clients.remove_at(index)
            continue
        var request_buffer: String = str(clients[index]["request_buffer"])
        request_buffer += (received[1] as PackedByteArray).get_string_from_utf8()
        clients[index]["request_buffer"] = request_buffer
        if request_buffer.contains("\r\n\r\n"):
            _handle_request(index)

func _handle_request(index: int) -> void:
    var peer: StreamPeerTCP = clients[index]["peer"]
    var request_text: String = clients[index]["request_buffer"]
    var request_line := request_text.get_slice("\r\n", 0)
    var request_parts := request_line.split(" ", false)
    if request_parts.size() < 2:
        _reply(peer, 400, "text/plain; charset=utf-8", "Bad request.".to_utf8_buffer())
        clients.remove_at(index)
        return

    var route: String = request_parts[1]
    var path := route.get_slice("?", 0)
    if path == "/":
        _reply(peer, 200, "text/html; charset=utf-8", page_html.to_utf8_buffer())
        clients.remove_at(index)
        return

    var supplied_token := _query_parameter(route, "token")
    if supplied_token != access_token:
        _reply(peer, 401, "text/plain; charset=utf-8", "Invalid spectator token.".to_utf8_buffer())
        clients.remove_at(index)
        return

    if path == "/health":
        var age_ms := -1
        if last_frame_ticks > 0:
            age_ms = Time.get_ticks_msec() - last_frame_ticks
        var body := JSON.stringify({
            "ok": true,
            "fps": snappedf(measured_fps, 0.1),
            "frames": total_frames,
            "frame_age_ms": age_ms,
            "stream_size": "%dx%d" % [STREAM_SIZE.x, STREAM_SIZE.y]
        }).to_utf8_buffer()
        _reply(peer, 200, "application/json; charset=utf-8", body)
        clients.remove_at(index)
        return

    if path == "/stream.mjpg":
        var response := "HTTP/1.1 200 OK\r\n"
        response += "Content-Type: multipart/x-mixed-replace; boundary=frame\r\n"
        response += "Cache-Control: no-store, no-cache, must-revalidate\r\n"
        response += "Pragma: no-cache\r\n"
        response += "Connection: keep-alive\r\n\r\n"
        if peer.put_data(response.to_utf8_buffer()) != OK:
            clients.remove_at(index)
            return
        clients[index]["streaming"] = true
        return

    _reply(peer, 404, "text/plain; charset=utf-8", "Not found.".to_utf8_buffer())
    clients.remove_at(index)

func _query_parameter(route: String, key: String) -> String:
    if not route.contains("?"):
        return ""
    var query := route.get_slice("?", 1)
    for item in query.split("&", false):
        var pair := item.split("=", false, 1)
        if pair.size() == 2 and pair[0] == key:
            return pair[1]
    return ""

func _reply(peer: StreamPeerTCP, status_code: int, content_type: String, body: PackedByteArray) -> void:
    var status_text := "OK"
    if status_code == 400:
        status_text = "Bad Request"
    elif status_code == 401:
        status_text = "Unauthorized"
    elif status_code == 404:
        status_text = "Not Found"
    elif status_code == 503:
        status_text = "Service Unavailable"
    var header := "HTTP/1.1 %d %s\r\n" % [status_code, status_text]
    header += "Content-Type: %s\r\n" % content_type
    header += "Content-Length: %d\r\n" % body.size()
    header += "Cache-Control: no-store\r\nConnection: close\r\n\r\n"
    var packet := header.to_utf8_buffer()
    packet.append_array(body)
    peer.put_data(packet)
    peer.disconnect_from_host()

func _broadcast_frame() -> void:
    if latest_jpeg.is_empty():
        return
    var part_header := "--frame\r\nContent-Type: image/jpeg\r\nContent-Length: %d\r\n\r\n" % latest_jpeg.size()
    var packet := part_header.to_utf8_buffer()
    packet.append_array(latest_jpeg)
    packet.append_array("\r\n".to_utf8_buffer())
    for index in range(clients.size() - 1, -1, -1):
        if not bool(clients[index]["streaming"]):
            continue
        var peer: StreamPeerTCP = clients[index]["peer"]
        peer.poll()
        if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or peer.put_data(packet) != OK:
            clients.remove_at(index)

func _exit_tree() -> void:
    server.stop()
    for client in clients:
        var peer: StreamPeerTCP = client["peer"]
        if peer != null:
            peer.disconnect_from_host()
    clients.clear()

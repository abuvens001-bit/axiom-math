extends Node
## Authenticated LAN spectator stream for the live 3D game world.
## Enable with SPECTATOR=1; set SPECTATOR_BIND=0.0.0.0 and a long token for LAN access.

const HTTP_PORT := 8080
const WS_PORT := 8081
const SIZE := Vector2i(960, 540)
const FPS := 12.0
const QUALITY := 0.72
const MAX_CLIENTS := 2
const MAX_IN_FLIGHT := 1
const DEFAULT_FOCUS := Vector3(0.0, 0.0, 8.0)

var _vp: SubViewport
var _cam3d: Camera3D
var _http := TCPServer.new()
var _ws := TCPServer.new()
var _clients: Array[Dictionary] = []
var _pages: Array[Dictionary] = []
var _token := ""
var _timer := 0.0
var _seq := 0
var _busy := false
var _mode := "overview"
var _yaw := 0.0
var _pitch := 0.62
var _distance := 34.0
var _focus := DEFAULT_FOCUS
var _target_id := ""
var _targets_clock := 0.0

func _ready() -> void:
    if OS.get_environment("SPECTATOR") != "1":
        set_process(false)
        return
    process_mode = Node.PROCESS_MODE_ALWAYS
    _token = OS.get_environment("SPECTATOR_TOKEN")
    var bind := OS.get_environment("SPECTATOR_BIND")
    if bind.is_empty():
        bind = "127.0.0.1"
    if bind != "127.0.0.1" and _token.length() < 16:
        push_error("Spectator: для доступа по LAN задайте SPECTATOR_TOKEN длиной не менее 16 символов")
        set_process(false)
        return
    if DisplayServer.get_name() == "headless":
        push_error("Spectator: headless display cannot capture frames; run with a graphical display/Xvfb")
        set_process(false)
        return
    var e1 := _http.listen(HTTP_PORT, bind)
    var e2 := _ws.listen(WS_PORT, bind)
    if e1 != OK or e2 != OK:
        push_error("Spectator: ports unavailable (%d, %d)" % [e1, e2])
        set_process(false)
        return
    _vp = SubViewport.new()
    _vp.name = "SpectatorViewport"
    _vp.size = SIZE
    _vp.disable_3d = false
    _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(_vp)
    _cam3d = Camera3D.new()
    _cam3d.name = "SpectatorCamera"
    _cam3d.current = true
    _vp.add_child(_cam3d)
    print("Spectator: http://%s:%d (WebSocket %d)" % [bind, HTTP_PORT, WS_PORT])

func _process(delta: float) -> void:
    _poll_http()
    _poll_ws()
    _targets_clock += delta
    if _targets_clock >= 3.0:
        _targets_clock = 0.0
        for client in _clients:
            if bool(client.get("auth", false)) and client.peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
                _send_targets(client.peer)
    _timer += delta
    if _timer >= 1.0 / FPS and not _busy and _clients.any(_can_send):
        _timer = 0.0
        _capture_and_send()

func _can_send(c: Dictionary) -> bool:
    return bool(c.get("auth", false)) and c.sent.size() < MAX_IN_FLIGHT \
        and c.peer.get_ready_state() == WebSocketPeer.STATE_OPEN

func _find_target() -> Node3D:
    if _target_id.is_empty():
        return null
    for node in get_tree().get_nodes_in_group("units"):
        if node is Node3D and str(node.get("npc_id")) == _target_id:
            return node
    return null

func _update_camera() -> void:
    var root_viewport := get_tree().root
    _vp.world_3d = root_viewport.find_world_3d()
    var target := _find_target()
    if _mode == "follow" and target != null:
        _focus = target.global_position
    elif _mode == "overview":
        _focus = DEFAULT_FOCUS
    var horizontal := cos(_pitch) * _distance
    var offset := Vector3(sin(_yaw) * horizontal, sin(_pitch) * _distance, cos(_yaw) * horizontal)
    _cam3d.look_at_from_position(_focus + offset, _focus, Vector3.UP)
    _cam3d.make_current()

func _capture_and_send() -> void:
    _busy = true
    _update_camera()
    _vp.render_target_update_mode = SubViewport.UPDATE_ONCE
    await RenderingServer.frame_post_draw
    var img := _vp.get_texture().get_image()
    _busy = false
    if img == null or img.is_empty():
        push_warning("Spectator: viewport capture returned an empty image")
        return
    img.convert(Image.FORMAT_RGB8)
    var jpg := img.save_jpg_to_buffer(QUALITY)
    _seq += 1
    for c in _clients:
        if not _can_send(c):
            continue
        var packet := PackedByteArray()
        packet.resize(8)
        packet.encode_u32(0, _seq)
        packet.encode_u32(4, int(c.latency))
        packet.append_array(jpg)
        if c.peer.send(packet, WebSocketPeer.WRITE_MODE_BINARY) == OK:
            c.sent[_seq] = Time.get_ticks_msec()

func _send_targets(peer: WebSocketPeer) -> void:
    var targets: Array[Dictionary] = []
    for node in get_tree().get_nodes_in_group("units"):
        if node is Node3D:
            var id := str(node.get("npc_id"))
            if not id.is_empty():
                targets.append({"id": id, "label": id})
    peer.send_text(JSON.stringify({"type": "targets", "items": targets}))

func _handle_control(c: Dictionary, msg: String) -> void:
    var data: Variant = JSON.parse_string(msg)
    if not data is Dictionary or str(data.get("type", "")) != "camera":
        return
    var mode := str(data.get("mode", _mode))
    if mode in ["overview", "free", "follow"]:
        _mode = mode
    if data.has("yaw"):
        _yaw = wrapf(float(data.yaw), -PI, PI)
    if data.has("pitch"):
        _pitch = clampf(float(data.pitch), 0.18, 1.35)
    if data.has("distance"):
        _distance = clampf(float(data.distance), 12.0, 75.0)
    if data.has("target_id"):
        var requested := str(data.target_id)
        _target_id = requested if requested.is_empty() else ""
        for node in get_tree().get_nodes_in_group("units"):
            if node is Node3D and str(node.get("npc_id")) == requested:
                _target_id = requested
                _mode = "follow"
                break
    if data.has("focus") and data.focus is Array and data.focus.size() == 3:
        _focus = Vector3(float(data.focus[0]), float(data.focus[1]), float(data.focus[2]))
        _mode = "free"

func _poll_ws() -> void:
    while _ws.is_connection_available():
        var stream := _ws.take_connection()
        if _clients.size() >= MAX_CLIENTS:
            stream.disconnect_from_host()
            continue
        var peer := WebSocketPeer.new()
        peer.outbound_buffer_size = 2 * 1024 * 1024
        if peer.accept_stream(stream) == OK:
            _clients.append({"peer": peer, "auth": false, "sent": {},
                "latency": 0, "since": Time.get_ticks_msec()})
    for c in _clients.duplicate():
        var peer: WebSocketPeer = c.peer
        peer.poll()
        var state := peer.get_ready_state()
        var expired: bool = not c.auth and Time.get_ticks_msec() - c.since > 5000
        if state == WebSocketPeer.STATE_CLOSED or expired:
            peer.close()
            _clients.erase(c)
            continue
        while peer.get_available_packet_count() > 0:
            var packet := peer.get_packet()
            var msg := packet.get_string_from_utf8()
            if msg.begins_with("auth:"):
                if _token.is_empty() or msg.substr(5) == _token:
                    c.auth = true
                    _send_targets(peer)
                else:
                    peer.close(4001, "bad token")
            elif c.auth and msg.begins_with("ack:"):
                var id := msg.substr(4).to_int()
                if c.sent.has(id):
                    c.latency = Time.get_ticks_msec() - int(c.sent[id])
                    c.sent.erase(id)
            elif c.auth:
                _handle_control(c, msg)

func _poll_http() -> void:
    while _http.is_connection_available() and _pages.size() < 8:
        _pages.append({"s": _http.take_connection(), "req": "", "since": Time.get_ticks_msec()})
    for p in _pages.duplicate():
        var stream: StreamPeerTCP = p.s
        stream.poll()
        var available := stream.get_available_bytes()
        if available > 0:
            p.req += stream.get_utf8_string(mini(available, 4096))
        if p.req.contains("\r\n\r\n"):
            var path: String = get_script().resource_path.get_base_dir() + "/spectator.html"
            var body := FileAccess.get_file_as_bytes(path)
            var status := "200 OK" if not body.is_empty() else "500 Internal Server Error"
            var head := "HTTP/1.1 %s\r\nContent-Type: text/html; charset=utf-8\r\n" % status
            head += "Cache-Control: no-store\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.size()
            stream.put_data(head.to_utf8_buffer())
            if not body.is_empty():
                stream.put_data(body)
            stream.disconnect_from_host()
            _pages.erase(p)
        elif Time.get_ticks_msec() - p.since > 3000 or p.req.length() >= 8192:
            stream.disconnect_from_host()
            _pages.erase(p)

extends Node
## Spectator Live View, Godot 4.3. Autoload; включается только при SPECTATOR=1.
## Переменные окружения: SPECTATOR_TOKEN, SPECTATOR_BIND (по умолчанию 127.0.0.1).

const HTTP_PORT := 8080
const WS_PORT := 8081
const SIZE := Vector2i(960, 540)
const FPS := 12.0
const QUALITY := 0.7
const MAX_CLIENTS := 4
const MAX_IN_FLIGHT := 2
const OFFSET_3D := Vector3(0, 18, 20)
const ZOOM_2D := Vector2(0.6, 0.6)

var _vp: SubViewport
var _cam2d: Camera2D
var _cam3d: Camera3D
var _http := TCPServer.new()
var _ws := TCPServer.new()
var _clients: Array[Dictionary] = []
var _pages: Array[Dictionary] = []
var _token := ""
var _timer := 0.0
var _seq := 0
var _busy := false

func _ready() -> void:
	if OS.get_environment("SPECTATOR") != "1":
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_token = OS.get_environment("SPECTATOR_TOKEN")
	var bind := OS.get_environment("SPECTATOR_BIND")
	if bind.is_empty():
		bind = "127.0.0.1"
	if bind != "127.0.0.1" and _token.is_empty():
		push_error("Spectator: для внешнего доступа задайте SPECTATOR_TOKEN")
		set_process(false)
		return
	if DisplayServer.get_name() == "headless":
		push_error("Spectator: в --headless нет изображения, нужен Xvfb")
		set_process(false)
		return
	var e1 := _http.listen(HTTP_PORT, bind)
	var e2 := _ws.listen(WS_PORT, bind)
	if e1 != OK or e2 != OK:
		push_error("Spectator: порты заняты (%d, %d)" % [e1, e2])
		set_process(false)
		return

	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_cam2d = Camera2D.new()
	_cam2d.zoom = ZOOM_2D
	_vp.add_child(_cam2d)
	_cam3d = Camera3D.new()
	_vp.add_child(_cam3d)
	print("Spectator: http://%s:%d" % [bind, HTTP_PORT])

func _process(delta: float) -> void:
	_poll_http()
	_poll_ws()
	_timer += delta
	if _timer >= 1.0 / FPS and not _busy and _clients.any(_can_send):
		_timer = 0.0
		_capture_and_send()

func _can_send(c: Dictionary) -> bool:
	return c.auth and c.sent.size() < MAX_IN_FLIGHT \
		and c.peer.get_ready_state() == WebSocketPeer.STATE_OPEN

## Тот же мир, что у игры, но своя камера: камера игрока не меняется.
func _follow() -> void:
	var main := get_tree().root
	var target := get_tree().get_first_node_in_group("spectator_target")
	var game3d := main.get_camera_3d()
	if game3d != null or target is Node3D:
		_vp.world_3d = main.find_world_3d()
		var focus: Vector3
		if target is Node3D:
			focus = target.global_position
		else:
			focus = _ground_point(game3d)
		_cam3d.look_at_from_position(focus + OFFSET_3D, focus)
		_cam3d.make_current()
	else:
		_vp.world_2d = main.world_2d
		var game2d := main.get_camera_2d()
		if target is Node2D:
			_cam2d.global_position = target.global_position
		elif game2d != null:
			_cam2d.global_position = game2d.get_screen_center_position()
		else:
			_cam2d.global_position = main.get_visible_rect().size / 2.0
		_cam2d.make_current()

## Точка на земле (y = 0), куда смотрит камера игрока.
func _ground_point(cam: Camera3D) -> Vector3:
	var forward := -cam.global_basis.z
	var dist := 20.0
	if forward.y < -0.05:
		dist = clampf(-cam.global_position.y / forward.y, 1.0, 100.0)
	return cam.global_position + forward * dist

func _capture_and_send() -> void:
	_busy = true
	_follow()
	var started := Time.get_ticks_msec()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	_busy = false
	if img == null or img.is_empty():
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
		packet.encode_u32(4, c.latency)
		packet.append_array(jpg)
		if c.peer.send(packet, WebSocketPeer.WRITE_MODE_BINARY) == OK:
			c.sent[_seq] = started

func _poll_ws() -> void:
	while _ws.is_connection_available():
		var stream := _ws.take_connection()
		if _clients.size() >= MAX_CLIENTS:
			stream.disconnect_from_host()
			continue
		var peer := WebSocketPeer.new()
		peer.outbound_buffer_size = 4 * 1024 * 1024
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
			var msg := peer.get_packet().get_string_from_utf8()
			if msg.begins_with("auth:"):
				if _token.is_empty() or msg.substr(5) == _token:
					c.auth = true
				else:
					peer.close(4001, "bad token")
			elif c.auth and msg.begins_with("ack:"):
				var id := msg.substr(4).to_int()
				if c.sent.has(id):
					c.latency = Time.get_ticks_msec() - c.sent[id]
					c.sent.erase(id)

func _poll_http() -> void:
	while _http.is_connection_available() and _pages.size() < 8:
		_pages.append({"s": _http.take_connection(), "req": "",
			"since": Time.get_ticks_msec()})
	for p in _pages.duplicate():
		var s: StreamPeerTCP = p.s
		s.poll()
		var n := s.get_available_bytes()
		if n > 0:
			p.req += s.get_utf8_string(mini(n, 4096))
		if p.req.contains("\r\n\r\n"):
			var path: String = get_script().resource_path.get_base_dir() + "/spectator.html"
			var body := FileAccess.get_file_as_bytes(path)
			var head := "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\n" \
				+ "Content-Length: %d\r\nConnection: close\r\n\r\n" % body.size()
			s.put_data(head.to_utf8_buffer())
			s.put_data(body)
		elif Time.get_ticks_msec() - p.since < 3000 and p.req.length() < 8192:
			continue
		s.disconnect_from_host()
		_pages.erase(p)

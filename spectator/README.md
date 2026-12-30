# NEXORA Live Observer (Godot 4.3)

Live spectator stream for the currently running 3D game. The viewer is a separate mobile-friendly web page; its camera does not move the player's camera or issue gameplay commands.

## Enable

The autoload is already registered in `project.godot`. Start the game process with the observer enabled:

```bash
SPECTATOR=1 SPECTATOR_BIND=0.0.0.0 SPECTATOR_TOKEN='replace-with-a-random-token-at-least-16-chars' godot --path .
```

Keep the game process running. Find the host computer's LAN IP address, then open this on a phone connected to the same Wi-Fi:

```
http://HOST_LAN_IP:8080/#YOUR_TOKEN
```

Ports TCP 8080 and 8081 must be reachable on the local network. The token is checked by the WebSocket endpoint. Use a long random token; do not share the URL publicly.

## Viewer controls

- **Общий вид** returns to the village overview.
- **Свободная камера** unlocks manual camera movement.
- Drag on the image to orbit; mouse wheel or +/- changes distance.
- Choose an NPC in the list to follow it.
- **Сброс камеры** returns to the default overview.
- The page displays live FPS and frame acknowledgement latency.

The stream is limited to two authenticated viewers and 12 captured frames per second. It uses a separate SubViewport camera and does not change the in-game camera.

## Automated checks

```bash
bash tools/smoke.sh
```

The smoke test checks the HTTP page, token rejection, target discovery, camera-control messages, JPEG frames, changing frames, and acknowledgement latency. Software-rendered CI FPS is not representative of a real GPU.

## Important limits

- This is a LAN observer, not a hosted public service. A computer (or other device) must be running the game and this observer continuously; the GitHub Actions runner is temporary and cannot serve as a permanent host. If the game is running in Kaggle or another cloud notebook, the LAN address instructions above do not apply: the notebook needs a supported secure public tunnel or a separately hosted HTTPS/WSS gateway. Do not expose the raw HTTP/WebSocket ports to the public internet.
- HTTP and WebSocket traffic are unencrypted. Keep it on a trusted local network; do not expose ports 8080/8081 directly to the public internet. Remote access needs a properly configured HTTPS/WSS reverse proxy.
- The Godot script still needs a successful runtime smoke test and visual inspection of the captured frame before this feature can be called verified.
- The spectator SubViewport captures the 3D world, not CanvasLayer HUD elements.
- Exported builds must include `spectator/spectator.html`.

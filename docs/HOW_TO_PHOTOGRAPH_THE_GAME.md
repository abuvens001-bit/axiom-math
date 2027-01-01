# How to take a photo of NEXORA

You do not need Godot on your side: GitHub Actions runs the game and takes the photo.

1. Make a branch named `photo/<anything>` from `main`
   (until this tool is merged, from `feature/photo-tool`).
2. Edit `tests/photo_shots.json`, commit and push. The push starts the **Game photo** workflow.
3. Wait for it to turn green, open the run and download the `nexora-photos` artifact
   (ZIP with one PNG per shot, 1280x720).
4. Open the PNGs and look at them before saying anything about them.

## A shot

```json
{ "name": "gate", "from": [10, 8, 25], "look_at": [0, 2, 10], "fov": 65, "panel": "army" }
```

- `name`: file name of the PNG.
- `from`: camera position `[x, y, z]`. `y` is height. The map spans -128..128 in x and z.
- `look_at`: the point the camera faces.
- `fov`: optional, default 65.
- `panel`: optional: `army`, `science`, `world` or `cardinal`.

The world is the hand-drawn village. For a generated one, set `NEXORA_SEED` in the
workflow step's `env`.

## Rules

- `--headless` renders nothing; the workflow uses a virtual display (`xvfb-run`).
- CI renders in software: photos show layout and looks, not phone FPS or phone graphics.
- If you cannot push or cannot download artifacts, say so and ask the user to download
  the ZIP and attach the photos to your chat. Never invent or redraw a screenshot.

# 3D assets

The original user GLBs are preserved in `models/`. Rust generates separate animated copies in `animated/` during the build; originals are never overwritten.

- `models/armor_silver.glb` — silver plate armor asset.
- `models/model_img.glb` — original IMG model; visual identity still needs confirmation.
- `models/sample.glb` — sample GLB.
- `animated/*.glb` — Rust-generated GLB variants with `Idle` and `ShowcaseTurn` root-pivot clips.
- `base/man_base_character_rigged.glb` — CC0 clothed human base character, downloaded during CI from Grab3D. It includes a humanoid skeleton and Walk/Run clips.

## Rust motion pipeline

Run from the repository root:

```sh
cargo test --manifest-path tools/glb_motion/Cargo.toml
cargo run --release --manifest-path tools/glb_motion/Cargo.toml -- assets/3d/models assets/3d/animated
```

The Rust tool inserts a centered pivot and standard glTF animation tracks. These are rigid-object motions, not skeletal character animation. The rigged human base is a separate reference asset with its own skeleton and locomotion clips.

## Base character source and license

The rigged base character is sourced from [Grab3D — Man Base Mesh](https://grab3d.com/models/characters/man-base-character/). The source page identifies the model as CC0 1.0 and offers a separate rigged GLB with Walk and Run animations. The workflow downloads that rigged variant into `assets/3d/base/` for Godot import and verification. The model is a clothed neutral base mesh (T-shirt and shorts), not a finished NEXORA hero.

## Current limitations

The silver armor upload is one mesh primitive, not separate helmet/chest/arm/leg pieces. It cannot be safely attached to individual bones as independent armor plates without first segmenting it and checking fit against the base character. The current preview shows the armor turn and the base character walking separately; it does not yet claim the armor is fitted to the human.

Open `res://asset_preview.tscn` in Godot 4.3 after the workflow downloads the base model. See the repository-root `ASSET_AUDIT.md` for measured geometry and remaining limitations.


## Gameplay integration

The main gameplay scene now loads all three original GLBs as visible world display objects from `scripts/world_asset_display.gd`. Each is scaled from its measured mesh bounds and placed on a ground-aligned stone plinth. They are static display assets; the Rust-generated turn clips remain available in the asset preview and are not presented as character skeletal animations.

NPCs load the separate rigged humanoid base from `assets/3d/base/man_base_character_rigged.glb`. A normal Git checkout does not contain that downloaded base model or the generated animated copies. The Godot validation workflow therefore publishes a `nexora-project-with-assets` artifact containing the project plus all generated/downloaded runtime GLBs. Download and extract that artifact to run the complete asset-enabled project locally; the plain source checkout keeps a capsule fallback until the base GLB is supplied.

# 3D assets

The original GLB files are preserved in `models/`. Rust generates separate animated copies in `animated/` during the build; originals are never overwritten.

- `models/armor_silver.glb` — silver plate armor asset.
- `models/model_img.glb` — original IMG model; visual identity still needs confirmation.
- `models/sample.glb` — sample GLB.
- `animated/*.glb` — Rust-generated GLB variants with `Idle` and `ShowcaseTurn` root-pivot clips.

## Rust motion pipeline

Run from the repository root:

```sh
cargo test --manifest-path tools/glb_motion/Cargo.toml
cargo run --release --manifest-path tools/glb_motion/Cargo.toml -- assets/3d/models assets/3d/animated
```

The Rust tool inserts a centered pivot and standard glTF animation tracks. These are rigid-object motions (idle bob/turn and full showcase turn), not skeletal character animation. The preview scene plays `ShowcaseTurn` on all three assets. It is a technical motion preview, not final NPC locomotion.

Open `res://asset_preview.tscn` in Godot 4.3. See the repository-root `ASSET_AUDIT.md` for measured geometry and remaining limitations.

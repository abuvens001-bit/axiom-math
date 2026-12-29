use serde_json::{json, Value};
use std::{env, error::Error, fs, path::{Path, PathBuf}};

const MODELS: [&str; 3] = ["armor_silver.glb", "model_img.glb", "sample.glb"];
const JSON_CHUNK: u32 = 0x4E4F534A;
const BIN_CHUNK: u32 = 0x004E4942;

fn read_u32(bytes: &[u8], at: usize) -> Result<u32, Box<dyn Error>> {
    let part = bytes.get(at..at + 4).ok_or("truncated GLB header/chunk")?;
    Ok(u32::from_le_bytes(part.try_into()?))
}

fn align4(value: usize) -> usize { (value + 3) & !3 }

fn append_accessor(
    root: &mut Value,
    bin: &mut Vec<u8>,
    values: &[f32],
    accessor_type: &str,
    count: usize,
    min: Option<Vec<f32>>,
    max: Option<Vec<f32>>,
) -> Result<usize, Box<dyn Error>> {
    let offset = align4(bin.len());
    bin.resize(offset, 0);
    for value in values { bin.extend_from_slice(&value.to_le_bytes()); }
    let byte_length = bin.len() - offset;

    let buffer_views = root["bufferViews"].as_array_mut().ok_or("GLB has no bufferViews array")?;
    let view_index = buffer_views.len();
    buffer_views.push(json!({
        "buffer": 0,
        "byteOffset": offset,
        "byteLength": byte_length
    }));

    let accessors = root["accessors"].as_array_mut().ok_or("GLB has no accessors array")?;
    let accessor_index = accessors.len();
    let mut accessor = json!({
        "bufferView": view_index,
        "byteOffset": 0,
        "componentType": 5126,
        "count": count,
        "type": accessor_type
    });
    if let Some(v) = min { accessor["min"] = json!(v); }
    if let Some(v) = max { accessor["max"] = json!(v); }
    accessors.push(accessor);
    Ok(accessor_index)
}

fn add_animation(
    root: &mut Value,
    name: &str,
    node_index: usize,
    input: usize,
    rotation_output: usize,
    translation_output: Option<usize>,
) -> Result<(), Box<dyn Error>> {
    let mut samplers = vec![json!({
        "input": input, "output": rotation_output, "interpolation": "LINEAR"
    })];
    let mut channels = vec![json!({
        "sampler": 0, "target": {"node": node_index, "path": "rotation"}
    })];
    if let Some(output) = translation_output {
        samplers.push(json!({
            "input": input, "output": output, "interpolation": "LINEAR"
        }));
        channels.push(json!({
            "sampler": 1, "target": {"node": node_index, "path": "translation"}
        }));
    }
    root["animations"].as_array_mut().ok_or("GLB has no animations array")?
        .push(json!({"name": name, "samplers": samplers, "channels": channels}));
    Ok(())
}

fn animate_glb(input_path: &Path, output_path: &Path) -> Result<(), Box<dyn Error>> {
    let source = fs::read(input_path)?;
    if source.len() < 20 || &source[0..4] != b"glTF" || read_u32(&source, 4)? != 2 {
        return Err(format!("{} is not a GLB 2.0 file", input_path.display()).into());
    }
    let declared_length = read_u32(&source, 8)? as usize;
    if declared_length != source.len() { return Err("GLB total length mismatch".into()); }

    let mut cursor = 12usize;
    let mut json_bytes = None;
    let mut bin_bytes = None;
    while cursor + 8 <= source.len() {
        let length = read_u32(&source, cursor)? as usize;
        let kind = read_u32(&source, cursor + 4)?;
        cursor += 8;
        let end = cursor.checked_add(length).ok_or("chunk length overflow")?;
        let chunk = source.get(cursor..end).ok_or("truncated GLB chunk")?.to_vec();
        match kind {
            JSON_CHUNK => json_bytes = Some(chunk),
            BIN_CHUNK => bin_bytes = Some(chunk),
            _ => {}
        }
        cursor = end;
    }
    let mut root: Value = serde_json::from_slice(&json_bytes.ok_or("missing JSON chunk")?)?;
    let mut bin = bin_bytes.ok_or("missing BIN chunk")?;
    if root["skins"].as_array().map_or(false, |v| !v.is_empty()) {
        return Err("refusing to overwrite an already skinned asset".into());
    }
    if root["animations"].as_array().map_or(false, |v| !v.is_empty()) {
        return Err("refusing to overwrite existing animation clips".into());
    }
    let nodes = root["nodes"].as_array().ok_or("GLB has no nodes")?;
    let scene_index = root["scene"].as_u64().unwrap_or(0) as usize;
    let scene_roots = root["scenes"][scene_index]["nodes"].as_array().ok_or("scene has no root nodes")?;
    if scene_roots.len() != 1 { return Err("expected exactly one scene root for safe pivot insertion".into()); }
    let original_root = scene_roots[0].as_u64().ok_or("invalid scene root node index")? as usize;
    if original_root >= nodes.len() { return Err("scene root node index is invalid".into()); }
    if nodes.iter().any(|n| n.get("matrix").is_some() || n.get("translation").is_some() || n.get("rotation").is_some() || n.get("scale").is_some()) {
        return Err("model has authored node transforms; refusing to alter its hierarchy".into());
    }

    let mut bounds_min = [f32::INFINITY; 3];
    let mut bounds_max = [f32::NEG_INFINITY; 3];
    let mut found_positions = false;
    for node in nodes {
        if let Some(mesh_index) = node.get("mesh").and_then(Value::as_u64) {
            if let Some(primitives) = root["meshes"][mesh_index as usize]["primitives"].as_array() {
                for primitive in primitives {
                    if let Some(position_index) = primitive["attributes"]["POSITION"].as_u64() {
                        let accessor = &root["accessors"][position_index as usize];
                        let min = accessor["min"].as_array().ok_or("POSITION accessor has no min bounds")?;
                        let max = accessor["max"].as_array().ok_or("POSITION accessor has no max bounds")?;
                        if min.len() < 3 || max.len() < 3 { return Err("POSITION accessor bounds are not VEC3".into()); }
                        for axis in 0..3 {
                            bounds_min[axis] = bounds_min[axis].min(min[axis].as_f64().ok_or("invalid position min")? as f32);
                            bounds_max[axis] = bounds_max[axis].max(max[axis].as_f64().ok_or("invalid position max")? as f32);
                        }
                        found_positions = true;
                    }
                }
            }
        }
    }
    if !found_positions { return Err("no POSITION accessor bounds found".into()); }
    let center = [
        (bounds_min[0] + bounds_max[0]) * 0.5,
        (bounds_min[1] + bounds_max[1]) * 0.5,
        (bounds_min[2] + bounds_max[2]) * 0.5,
    ];

    let wrapper_node = nodes.len();
    root["nodes"][original_root]["translation"] = json!([-center[0], -center[1], -center[2]]);
    root["nodes"].as_array_mut().ok_or("GLB has no nodes array")?.push(json!({
        "name": "NEXORA_MotionPivot",
        "translation": center,
        "children": [original_root]
    }));
    root["scenes"][scene_index]["nodes"] = json!([wrapper_node]);

    root["animations"] = json!([]);
    let idle_times = append_accessor(&mut root, &mut bin, &[0.0, 1.0, 2.0], "SCALAR", 3, Some(vec![0.0]), Some(vec![2.0]))?;
    let idle_rotation = append_accessor(&mut root, &mut bin,
        &[0.0,0.0,0.0,1.0, 0.0,0.0348995,0.0,0.9993908, 0.0,0.0,0.0,1.0],
        "VEC4", 3, None, None)?;
    let idle_translation = append_accessor(&mut root, &mut bin,
        &[
            center[0], center[1], center[2],
            center[0], center[1] + 0.035, center[2],
            center[0], center[1], center[2]
        ],
        "VEC3", 3, None, None)?;
    add_animation(&mut root, "Idle", wrapper_node, idle_times, idle_rotation, Some(idle_translation))?;

    let turn_times = append_accessor(&mut root, &mut bin, &[0.0, 2.0, 4.0], "SCALAR", 3, Some(vec![0.0]), Some(vec![4.0]))?;
    let turn_rotation = append_accessor(&mut root, &mut bin,
        &[0.0,0.0,0.0,1.0, 0.0,1.0,0.0,0.0, 0.0,0.0,0.0,-1.0],
        "VEC4", 3, None, None)?;
    add_animation(&mut root, "ShowcaseTurn", wrapper_node, turn_times, turn_rotation, None)?;

    root["asset"]["generator"] = json!("NEXORA Rust GLB Motion Tool");
    root["buffers"][0]["byteLength"] = json!(bin.len());

    let mut json_out = serde_json::to_vec(&root)?;
    json_out.resize(align4(json_out.len()), b' ');
    bin.resize(align4(bin.len()), 0);

    let total = 12 + 8 + json_out.len() + 8 + bin.len();
    let mut output = Vec::with_capacity(total);
    output.extend_from_slice(b"glTF");
    output.extend_from_slice(&2u32.to_le_bytes());
    output.extend_from_slice(&(total as u32).to_le_bytes());
    output.extend_from_slice(&(json_out.len() as u32).to_le_bytes());
    output.extend_from_slice(&JSON_CHUNK.to_le_bytes());
    output.extend_from_slice(&json_out);
    output.extend_from_slice(&(bin.len() as u32).to_le_bytes());
    output.extend_from_slice(&BIN_CHUNK.to_le_bytes());
    output.extend_from_slice(&bin);
    fs::write(output_path, output)?;
    println!("GLB_MOTION_OK: {} -> {}", input_path.display(), output_path.display());
    Ok(())
}

fn main() -> Result<(), Box<dyn Error>> {
    let args: Vec<String> = env::args().collect();
    if args.len() != 3 {
        return Err("usage: nexora-glb-motion <input-model-dir> <output-dir>".into());
    }
    let input_dir = PathBuf::from(&args[1]);
    let output_dir = PathBuf::from(&args[2]);
    fs::create_dir_all(&output_dir)?;
    for name in MODELS {
        animate_glb(&input_dir.join(name), &output_dir.join(name))?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::align4;
    #[test]
    fn aligns_glb_chunk_offsets_to_four_bytes() {
        assert_eq!(align4(0), 0);
        assert_eq!(align4(1), 4);
        assert_eq!(align4(4), 4);
        assert_eq!(align4(5), 8);
    }
}

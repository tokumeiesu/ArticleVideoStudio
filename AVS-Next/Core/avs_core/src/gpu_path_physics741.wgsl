struct PathDriver {
    data: array<vec4<f32>, 32>,
    result: array<vec4<f32>, 16>,
};
struct Params { count: u32, pad0: u32, pad1: u32, pad2: u32 };
@group(0) @binding(0) var<storage, read_write> drivers: array<PathDriver>;
@group(0) @binding(1) var<uniform> params: Params;
@group(0) @binding(2) var<storage, read> active_slots: array<u32>;
@group(0) @binding(3) var<storage, read_write> compact_offsets: array<vec4<f32>>;

fn state_value(driver_index: u32, index: u32) -> f32 {
    return drivers[driver_index].result[index / 4u][index % 4u];
}

fn spring_force(delta: vec2<f32>, rest_length: f32, stiffness: f32) -> vec2<f32> {
    let distance = length(delta);
    if distance <= 1.0e-6 { return vec2<f32>(1.0e30, 1.0e30); }
    return delta * (-stiffness * (distance - rest_length) / distance);
}

@compute @workgroup_size(32)
fn step(@builtin(global_invocation_id) gid: vec3<u32>) {
    let dispatch_index = gid.x;
    if dispatch_index >= params.count { return; }
    let driver_index = active_slots[dispatch_index];
    var packed_values: array<f32, 128>;
    for (var j = 0u; j < 128u; j = j + 1u) {
        packed_values[j] = drivers[driver_index].data[j / 4u][j % 4u];
    }
    let mode = u32(packed_values[0]);
    let point_count = u32(packed_values[1]);
    let dt = min(packed_values[2], 0.05);
    let physics_only = packed_values[3] >= 0.5;
    let damping = packed_values[4];
    let restore = packed_values[5];
    let gravity = packed_values[6];
    let input_scale = packed_values[7];
    let propagate = packed_values[8];
    let spring = packed_values[9];
    let restoration = packed_values[10];
    let gravity_vec = vec2<f32>(packed_values[11], packed_values[12]);
    let matrix = vec4<f32>(packed_values[13], packed_values[14], packed_values[15], packed_values[16]);
    let matrix_translation = vec2<f32>(packed_values[17], packed_values[18]);
    var previous_root = vec2<f32>(packed_values[19], packed_values[20]);
    var previous_valid = packed_values[21] >= 0.5;
    let use_persistent_state = packed_values[120] >= 0.5;
    if use_persistent_state {
        previous_root = vec2<f32>(state_value(driver_index, 62u), state_value(driver_index, 63u));
        previous_valid = true;
    }
    let rotation = atan2(matrix.y, matrix.x);

    var rest: array<vec2<f32>, 8>;
    var positions: array<vec2<f32>, 8>;
    var velocities: array<vec2<f32>, 8>;
    var lengths: array<f32, 7>;
    var initial: array<f32, 7>;
    var angles: array<f32, 7>;
    var angular: array<f32, 7>;
    for (var i = 0u; i < 8u; i = i + 1u) {
        rest[i] = vec2<f32>(packed_values[24u + i * 2u], packed_values[25u + i * 2u]);
        positions[i] = vec2<f32>(packed_values[72u + i * 2u], packed_values[73u + i * 2u]);
        velocities[i] = vec2<f32>(packed_values[88u + i * 2u], packed_values[89u + i * 2u]);
        if i < 7u {
            lengths[i] = packed_values[40u + i];
            initial[i] = packed_values[48u + i];
            angles[i] = packed_values[56u + i];
            angular[i] = packed_values[64u + i];
        }
    }
    if use_persistent_state {
        for (var i = 0u; i < 8u; i = i + 1u) {
            positions[i] = vec2<f32>(state_value(driver_index, 30u + i * 2u), state_value(driver_index, 31u + i * 2u));
            velocities[i] = vec2<f32>(state_value(driver_index, 46u + i * 2u), state_value(driver_index, 47u + i * 2u));
            if i < 7u {
                angles[i] = state_value(driver_index, 16u + i);
                angular[i] = state_value(driver_index, 23u + i);
            }
        }
    }
    var delta: array<f32, 16>;
    for (var i = 0u; i < 16u; i = i + 1u) { delta[i] = packed_values[104u + i]; }

    let root_local = vec2<f32>(rest[0].x + delta[0], -rest[0].y + delta[1]);
    let root = vec2<f32>(matrix.x * root_local.x + matrix.z * root_local.y + matrix_translation.x,
                         matrix.y * root_local.x + matrix.w * root_local.y + matrix_translation.y);
    var force = vec2<f32>(0.0, 0.0);
    if previous_valid { force = root - previous_root; }
    // The CPU solver intentionally performs no integration on the first root sample.
    var left = select(0.0, dt, previous_valid);
    var invalid = false;
    loop {
        if left <= 1.0e-12 { break; }
        let h = min(left, 0.01);
        left = max(0.0, left - h);
        if mode == 0u {
            var torque = force.x * input_scale * h * lengths[0];
            for (var i = 0u; i < point_count - 1u; i = i + 1u) {
                let acceleration = -min(1.0 / h, restore) * (angles[i] - initial[i])
                    - damping * angular[i] - gravity * sin(angles[i] - rotation) + torque;
                if !(abs(acceleration) <= 1.0e9) { invalid = true; break; }
                angular[i] = angular[i] + acceleration * h;
                angles[i] = angles[i] + angular[i] * h;
                torque = torque - acceleration * sin(angles[i]) * h * lengths[i] * propagate;
                if !(abs(angular[i]) <= 1.0e9) || !(abs(angles[i]) <= 1.0e9) || !(abs(torque) <= 1.0e9) { invalid = true; break; }
            }
        } else {
            for (var i = 1u; i < point_count; i = i + 1u) {
                var previous = positions[i - 1u];
                if i == 1u { previous = previous + force * h; }
                let first_force = spring_force(positions[i] - previous, lengths[i - 1u], spring);
                if any(abs(first_force) > vec2<f32>(1.0e9)) { invalid = true; break; }
                var acceleration = first_force;
                if i + 1u < point_count {
                    let second_force = spring_force(positions[i] - positions[i + 1u], lengths[i], spring);
                    if any(abs(second_force) > vec2<f32>(1.0e9)) { invalid = true; break; }
                    acceleration = acceleration + second_force;
                }
                acceleration = acceleration - velocities[i] * damping + (rest[i] - positions[i]) * restoration + gravity_vec;
                velocities[i] = velocities[i] + acceleration * h;
                positions[i] = positions[i] + velocities[i] * h;
                if any(abs(acceleration) > vec2<f32>(1.0e9)) || any(abs(velocities[i]) > vec2<f32>(1.0e9)) || any(abs(positions[i]) > vec2<f32>(1.0e9)) { invalid = true; break; }
            }
        }
        if invalid { break; }
    }
    if mode == 0u {
        positions[0] = rest[0];
        for (var i = 0u; i < point_count - 1u; i = i + 1u) {
            positions[i + 1u] = positions[i] + vec2<f32>(sin(angles[i]), -cos(angles[i])) * lengths[i];
        }
    }

    var out_values: array<f32, 64>;
    if invalid {
        out_values[0] = 1.0e30;
    } else {
        for (var i = 0u; i < point_count; i = i + 1u) {
            let displacement = positions[i] - rest[i];
            out_values[i * 2u] = select(delta[i * 2u], 0.0, physics_only) + displacement.x;
            out_values[i * 2u + 1u] = select(delta[i * 2u + 1u], 0.0, physics_only) - displacement.y;
        }
        for (var i = 0u; i < 7u; i = i + 1u) {
            out_values[16u + i] = angles[i];
            out_values[23u + i] = angular[i];
        }
        for (var i = 0u; i < 8u; i = i + 1u) {
            out_values[30u + i * 2u] = positions[i].x;
            out_values[31u + i * 2u] = positions[i].y;
            out_values[46u + i * 2u] = velocities[i].x;
            out_values[47u + i * 2u] = velocities[i].y;
        }
        out_values[62] = root.x;
        out_values[63] = root.y;
    }
    for (var j = 0u; j < 64u; j = j + 1u) {
        drivers[driver_index].result[j / 4u][j % 4u] = out_values[j];
    }
    for (var j = 0u; j < 16u; j = j + 1u) {
        compact_offsets[dispatch_index * 4u + j / 4u][j % 4u] = out_values[j];
    }
}

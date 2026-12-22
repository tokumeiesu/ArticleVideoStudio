//! Persistent GPU-resident state for Connected SimplePhysics drivers.
//! The CPU pose graph remains canonical for checkpoints and parity checks;
//! the GPU keeps integrator state between frames and returns only the 4-float
//! deformation result needed by the next pose layer.
use std::collections::HashSet;

const MAX_DRIVERS: usize = crate::gpu_physics_state743::MAX_PHYSICS_SLOTS743;
const INPUT_FLOATS: usize = 16;
const FLAG_WORDS: usize = 4;
const OUTPUT_FLOATS: usize = 4;
const DRIVER_BYTES: u64 = 96;
const STATE_BYTES: u64 = 32;
const PARAM_BYTES: u64 = 32;
const FLAGS_OFFSET: u64 = 64;
const OUTPUT_BYTES: u64 = OUTPUT_FLOATS as u64 * 4;

fn state_token(flags: &[u32]) -> Result<u32, String> {
    if flags.len() != FLAG_WORDS || flags[2] > 65535 || flags[3] > 65535 {
        return Err("Connected Physics GPU state token words".into());
    }
    let value = flags[2] | (flags[3] << 16);
    if value == 0 {
        return Err("Connected Physics GPU zero state token".into());
    }
    Ok(value)
}

pub(crate) fn validate(inputs: &[f32], flags: &[u32]) -> Result<usize, String> {
    if inputs.is_empty() || inputs.len() % INPUT_FLOATS != 0 {
        return Err("Connected Physics GPU input layout".into());
    }
    let count = inputs.len() / INPUT_FLOATS;
    if count == 0 || count > MAX_DRIVERS || flags.len() != count * FLAG_WORDS {
        return Err("Connected Physics GPU driver count".into());
    }
    let mut tokens = HashSet::with_capacity(count);
    for i in 0..count {
        let state = &inputs[i * INPUT_FLOATS..(i + 1) * INPUT_FLOATS];
        let f = &flags[i * FLAG_WORDS..(i + 1) * FLAG_WORDS];
        if state.iter().any(|v| !v.is_finite() || v.abs() > 1.0e9)
            || f[0] > 1
            || f[1] > 1
        {
            return Err("Connected Physics GPU non-finite state or flags".into());
        }
        if state[0].abs() > 1.0e6
            || state[1].abs() > 1.0e6
            || state[2].abs() > 1.0e6
            || state[3].abs() > 1.0e6
            || state[4].abs() > 1.0e6
            || state[5].abs() > 1.0e6
            || state[6].abs() > 1.0e6
            || state[8].abs() > 1.0e6
            || state[9].abs() > 1.0e6
            || !(0.0..=0.05).contains(&state[10])
            || !(0.0..=1.0e6).contains(&state[11])
            || !(1.0..=100000.0).contains(&state[12])
            || !(0.01..=30.0).contains(&state[13])
            || !(0.0..=5.0).contains(&state[14])
            || !(0.0..=5.0).contains(&state[15])
        {
            return Err("Connected Physics GPU parameter bounds".into());
        }
        let token = state_token(f)?;
        if !tokens.insert(token) {
            return Err("Connected Physics GPU duplicate state token".into());
        }
    }
    Ok(count)
}

pub(crate) struct PhysicsSolver742 {
    pipeline: wgpu::ComputePipeline,
    drivers: wgpu::Buffer,
    active_slots: wgpu::Buffer,
    compact: wgpu::Buffer,
    readback: wgpu::Buffer,
    params: wgpu::Buffer,
}

impl PhysicsSolver742 {
    pub(crate) fn new(device: &wgpu::Device) -> Self {
        let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("AVS Connected Physics persistent state 742"),
            source: wgpu::ShaderSource::Wgsl(include_str!("gpu_physics742.wgsl").into()),
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("AVS Connected Physics persistent RK4"),
            layout: None,
            module: &shader,
            entry_point: "step",
        });
        let drivers = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Connected Physics persistent driver states"),
            size: DRIVER_BYTES * MAX_DRIVERS as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let active_slots = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Connected Physics active slot indices"),
            size: (MAX_DRIVERS * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let compact = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Connected Physics compact deformation output"),
            size: OUTPUT_BYTES * MAX_DRIVERS as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC,
            mapped_at_creation: false,
        });
        let readback = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Connected Physics compact readback"),
            size: OUTPUT_BYTES * MAX_DRIVERS as u64,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let params = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Connected Physics batch parameters"),
            size: 16,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        Self { pipeline, drivers, active_slots, compact, readback, params }
    }

    pub(crate) fn dispatch(
        &mut self,
        device: &wgpu::Device,
        queue: &wgpu::Queue,
        inputs: &[f32],
        flags: &[u32],
        state_slots: &mut crate::gpu_physics_state743::PersistentPhysicsState743,
    ) -> Result<Vec<f32>, String> {
        let count = validate(inputs, flags)?;
        let rows: Vec<&[f32]> = inputs.chunks_exact(INPUT_FLOATS).collect();
        let flag_rows: Vec<&[u32]> = flags.chunks_exact(FLAG_WORDS).collect();
        let tokens: Vec<u32> = flag_rows.iter().map(|f| state_token(f)).collect::<Result<_, _>>()?;
        let assignments = state_slots.assign(crate::gpu_physics_state743::PhysicsStateDomain743::Connected, &tokens)?;
        let result = self.dispatch_assigned(device, queue, count, &rows, &flag_rows, &assignments);
        if result.is_err() {
            state_slots.invalidate_many(crate::gpu_physics_state743::PhysicsStateDomain743::Connected, &tokens);
        }
        result
    }

    fn dispatch_assigned(
        &mut self,
        device: &wgpu::Device,
        queue: &wgpu::Queue,
        count: usize,
        rows: &[&[f32]],
        flag_rows: &[&[u32]],
        assignments: &[crate::gpu_physics_state743::PhysicsSlot743],
    ) -> Result<Vec<f32>, String> {
        let mut active = vec![0u32; MAX_DRIVERS];
        for (index, ((row, flags), assignment)) in rows.iter().zip(flag_rows.iter()).zip(assignments.iter()).enumerate() {
            active[index] = assignment.slot as u32;
            let base = assignment.slot as u64 * DRIVER_BYTES;
            if assignment.fresh {
                let mut state = Vec::with_capacity(STATE_BYTES as usize);
                for value in &row[..8] { state.extend_from_slice(&value.to_le_bytes()); }
                queue.write_buffer(&self.drivers, base, &state);
            }
            let mut params = Vec::with_capacity(PARAM_BYTES as usize);
            for value in &row[8..16] { params.extend_from_slice(&value.to_le_bytes()); }
            queue.write_buffer(&self.drivers, base + STATE_BYTES, &params);
            let mut packed_flags = Vec::with_capacity(FLAG_WORDS * 4);
            for value in *flags { packed_flags.extend_from_slice(&value.to_le_bytes()); }
            queue.write_buffer(&self.drivers, base + FLAGS_OFFSET, &packed_flags);
        }
        let mut active_bytes = Vec::with_capacity(MAX_DRIVERS * 4);
        for slot in active { active_bytes.extend_from_slice(&slot.to_le_bytes()); }
        queue.write_buffer(&self.active_slots, 0, &active_bytes);
        let mut p = Vec::with_capacity(16);
        p.extend_from_slice(&(count as u32).to_le_bytes());
        for _ in 0..3 { p.extend_from_slice(&0u32.to_le_bytes()); }
        queue.write_buffer(&self.params, 0, &p);

        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("AVS Connected Physics persistent bindings"),
            layout: &self.pipeline.get_bind_group_layout(0),
            entries: &[
                wgpu::BindGroupEntry { binding: 0, resource: self.drivers.as_entire_binding() },
                wgpu::BindGroupEntry { binding: 1, resource: self.params.as_entire_binding() },
                wgpu::BindGroupEntry { binding: 2, resource: self.active_slots.as_entire_binding() },
                wgpu::BindGroupEntry { binding: 3, resource: self.compact.as_entire_binding() },
            ],
        });
        let bytes = count as u64 * OUTPUT_BYTES;
        let mut encoder = device.create_command_encoder(&wgpu::CommandEncoderDescriptor {
            label: Some("AVS Connected Physics persistent dispatch"),
        });
        {
            let mut pass = encoder.begin_compute_pass(&wgpu::ComputePassDescriptor {
                label: Some("AVS Connected Physics persistent RK4"),
                timestamp_writes: None,
            });
            pass.set_pipeline(&self.pipeline);
            pass.set_bind_group(0, &bind, &[]);
            pass.dispatch_workgroups((count as u32 + 31) / 32, 1, 1);
        }
        encoder.copy_buffer_to_buffer(&self.compact, 0, &self.readback, 0, bytes);
        queue.submit(Some(encoder.finish()));
        let slice = self.readback.slice(0..bytes);
        let (tx, rx) = std::sync::mpsc::channel();
        slice.map_async(wgpu::MapMode::Read, move |result| { let _ = tx.send(result); });
        device.poll(wgpu::Maintain::Wait);
        rx.recv().map_err(|e| e.to_string())?.map_err(|e| e.to_string())?;
        let result = {
            let view = slice.get_mapped_range();
            let mut out = Vec::with_capacity(count * OUTPUT_FLOATS);
            for i in 0..count {
                for j in 0..OUTPUT_FLOATS {
                    let offset = i * OUTPUT_BYTES as usize + j * 4;
                    out.push(f32::from_le_bytes(view[offset..offset + 4].try_into().unwrap()));
                }
            }
            out
        };
        self.readback.unmap();
        if result.len() != count * OUTPUT_FLOATS || result.iter().any(|v| !v.is_finite() || v.abs() > 1.0e9) {
            return Err("Connected Physics GPU compact output invalid".into());
        }
        Ok(result)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::gpu_physics_state743::{PersistentPhysicsState743, PhysicsStateDomain743};

    fn row() -> (Vec<f32>, Vec<u32>) {
        (vec![0.0, 0.0, 0.0, 100.0, 0.0, 0.0, 0.0, 0.0, 10.0, 20.0, 1.0/60.0, 9.8, 100.0, 1.0, 0.5, 0.5], vec![0, 0, 0x5678, 0x1234])
    }

    #[test]
    fn accepts_unique_persistent_connected_tokens() {
        let (i, f) = row();
        assert_eq!(validate(&i, &f).unwrap(), 1);
    }

    #[test]
    fn rejects_zero_duplicate_and_invalid_token_words() {
        let (i, mut f) = row(); f[2] = 0; f[3] = 0; assert!(validate(&i, &f).is_err());
        let (i, f) = row(); assert!(validate(&[i.clone(), i].concat(), &[f.clone(), f].concat()).is_err());
        let (i, mut f) = row(); f[2] = 65536; assert!(validate(&i, &f).is_err());
    }

    #[test]
    fn rejects_invalid_parameters_and_non_finite_state() {
        let (mut i, f) = row(); i[10] = 0.1; assert!(validate(&i, &f).is_err());
        let (mut i, f) = row(); i[4] = f32::NAN; assert!(validate(&i, &f).is_err());
    }

    #[test]
    fn connected_domain_uses_shared_slot_contract() {
        let mut slots = PersistentPhysicsState743::default();
        let first = slots.assign(PhysicsStateDomain743::Connected, &[10, 20]).unwrap();
        assert!(first.iter().all(|slot| slot.fresh));
        let second = slots.assign(PhysicsStateDomain743::Connected, &[20, 10]).unwrap();
        assert_eq!(second[0].slot, first[1].slot);
        assert_eq!(second[1].slot, first[0].slot);
        assert!(second.iter().all(|slot| !slot.fresh));
        slots.invalidate(PhysicsStateDomain743::Connected, 10);
        let third = slots.assign(PhysicsStateDomain743::Connected, &[10]).unwrap();
        assert!(third[0].fresh);
    }

    #[test]
    fn readback_is_one_third_of_legacy_state_and_result_packet() {
        assert_eq!(OUTPUT_BYTES, 16);
        assert_eq!(DRIVER_BYTES, 96);
        assert_eq!(OUTPUT_BYTES * 3, 48);
    }
}

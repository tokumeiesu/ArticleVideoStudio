//! Persistent GPU-resident PathDeformer physics state.
//! Dynamic integrator state stays in the same-device storage buffer between
//! frames. Only the 2..8 point deformation offsets are read back; the CPU
//! shadow remains canonical for checkpoints and deterministic fallback.
use std::collections::HashSet;

const MAX_DRIVERS: usize = crate::gpu_physics_state743::MAX_PHYSICS_SLOTS743;
const INPUT_FLOATS: usize = 128;
const STATE_FLOATS: usize = 64;
const OFFSET_FLOATS: usize = 16;
const INPUT_BYTES: u64 = INPUT_FLOATS as u64 * 4;
const DRIVER_BYTES: u64 = (INPUT_FLOATS + STATE_FLOATS) as u64 * 4;
const READBACK_BYTES: u64 = OFFSET_FLOATS as u64 * 4;

fn token(row: &[f32]) -> Result<u32, String> {
    let lo = row[22];
    let hi = row[23];
    if !lo.is_finite() || !hi.is_finite() || lo < 0.0 || lo > 65535.0 || hi < 0.0 || hi > 65535.0 || lo.fract() != 0.0 || hi.fract() != 0.0 {
        return Err("Path physics GPU state token".into());
    }
    let value = lo as u32 | ((hi as u32) << 16);
    if value == 0 { return Err("Path physics GPU zero state token".into()); }
    Ok(value)
}

pub(crate) fn validate(inputs: &[f32]) -> Result<usize, String> {
    if inputs.is_empty() || inputs.len() % INPUT_FLOATS != 0 { return Err("Path physics GPU input layout".into()); }
    let count = inputs.len() / INPUT_FLOATS;
    if count == 0 || count > MAX_DRIVERS { return Err("Path physics GPU driver count".into()); }
    let mut tokens = HashSet::with_capacity(count);
    for row in inputs.chunks_exact(INPUT_FLOATS) {
        if row.iter().any(|v| !v.is_finite() || v.abs() > 1.0e9) { return Err("Path physics GPU non-finite input".into()); }
        if !(row[0] == 0.0 || row[0] == 1.0)
            || row[1] < 2.0 || row[1] > 8.0 || row[1].fract() != 0.0
            || !(0.0..=0.05).contains(&row[2])
            || !(row[3] == 0.0 || row[3] == 1.0)
            || !(0.0..=5.0).contains(&row[4])
            || !(0.01..=10000.0).contains(&row[5])
            || row[6].abs() > 10000.0
            || !(0.0..=100.0).contains(&row[7])
            || !(0.0..=100.0).contains(&row[8])
            || !(0.0..=10000.0).contains(&row[9])
            || !(0.0..=10000.0).contains(&row[10])
            || row[11].abs() > 10000.0 || row[12].abs() > 10000.0
            || !(row[21] == 0.0 || row[21] == 1.0)
            || row[120..128].iter().any(|v| *v != 0.0)
        { return Err("Path physics GPU parameter bounds".into()); }
        if !tokens.insert(token(row)?) { return Err("Path physics GPU duplicate state token".into()); }
        let points = row[1] as usize;
        for i in 0..points - 1 {
            let length = row[40 + i];
            if !length.is_finite() || length <= 1.0e-6 || length > 1.0e6 { return Err("Path physics GPU degenerate segment".into()); }
        }
        for i in 0..points {
            let x = row[24 + i * 2]; let y = row[25 + i * 2];
            let px = row[72 + i * 2]; let py = row[73 + i * 2];
            let vx = row[88 + i * 2]; let vy = row[89 + i * 2];
            let dx = row[104 + i * 2]; let dy = row[105 + i * 2];
            if [x,y,px,py,vx,vy,dx,dy].iter().any(|v| !v.is_finite() || v.abs() > 1.0e9) { return Err("Path physics GPU point bounds".into()); }
        }
    }
    Ok(count)
}

pub(crate) struct PathPhysicsSolver741 {
    pipeline: wgpu::ComputePipeline,
    drivers: wgpu::Buffer,
    active_slots: wgpu::Buffer,
    offsets: wgpu::Buffer,
    readback: wgpu::Buffer,
    params: wgpu::Buffer,
}

impl PathPhysicsSolver741 {
    pub(crate) fn new(device: &wgpu::Device) -> Self {
        let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("AVS persistent Path Physics 741"),
            source: wgpu::ShaderSource::Wgsl(include_str!("gpu_path_physics741.wgsl").into()),
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("AVS persistent Path Physics"), layout: None, module: &shader, entry_point: "step",
        });
        let drivers = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS persistent Path Physics state"), size: DRIVER_BYTES * MAX_DRIVERS as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let active_slots = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Path Physics active slots"), size: (MAX_DRIVERS * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST, mapped_at_creation: false,
        });
        let offsets = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Path Physics compact offsets"), size: READBACK_BYTES * MAX_DRIVERS as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC, mapped_at_creation: false,
        });
        let readback = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Path Physics compact readback"), size: READBACK_BYTES * MAX_DRIVERS as u64,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST, mapped_at_creation: false,
        });
        let params = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Path Physics active count"), size: 16,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST, mapped_at_creation: false,
        });
        Self { pipeline, drivers, active_slots, offsets, readback, params }
    }

    pub(crate) fn dispatch(
        &mut self,
        device: &wgpu::Device,
        queue: &wgpu::Queue,
        inputs: &[f32],
        state_slots: &mut crate::gpu_physics_state743::PersistentPhysicsState743,
    ) -> Result<Vec<f32>, String> {
        let count = validate(inputs)?;
        let rows: Vec<&[f32]> = inputs.chunks_exact(INPUT_FLOATS).collect();
        let tokens: Vec<u32> = rows.iter().map(|row| token(row)).collect::<Result<_,_>>()?;
        let assignments = state_slots.assign(crate::gpu_physics_state743::PhysicsStateDomain743::Path, &tokens)?;
        let result = self.dispatch_assigned(device, queue, count, &rows, &assignments);
        if result.is_err() {
            state_slots.invalidate_many(crate::gpu_physics_state743::PhysicsStateDomain743::Path, &tokens);
        }
        result
    }

    fn dispatch_assigned(
        &mut self,
        device: &wgpu::Device,
        queue: &wgpu::Queue,
        count: usize,
        rows: &[&[f32]],
        assignments: &[crate::gpu_physics_state743::PhysicsSlot743],
    ) -> Result<Vec<f32>, String> {
        let mut active = vec![0u32; MAX_DRIVERS];
        for (index, (row, assignment)) in rows.iter().zip(assignments.iter()).enumerate() {
            active[index] = assignment.slot as u32;
            let mut packed = Vec::with_capacity(INPUT_BYTES as usize);
            for (i, value) in row.iter().enumerate() {
                let v = if i == 120 { if assignment.fresh { 0.0f32 } else { 1.0f32 } } else { *value };
                packed.extend_from_slice(&v.to_le_bytes());
            }
            queue.write_buffer(&self.drivers, assignment.slot as u64 * DRIVER_BYTES, &packed);
            if assignment.fresh {
                let zero = [0u8; (STATE_FLOATS * 4)];
                queue.write_buffer(&self.drivers, assignment.slot as u64 * DRIVER_BYTES + INPUT_BYTES, &zero);
            }
        }
        let mut active_bytes = Vec::with_capacity(MAX_DRIVERS * 4);
        for slot in active { active_bytes.extend_from_slice(&slot.to_le_bytes()); }
        queue.write_buffer(&self.active_slots, 0, &active_bytes);
        let mut p = Vec::with_capacity(16);
        p.extend_from_slice(&(count as u32).to_le_bytes());
        for _ in 0..3 { p.extend_from_slice(&0u32.to_le_bytes()); }
        queue.write_buffer(&self.params, 0, &p);
        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("AVS persistent Path Physics bindings"),
            layout: &self.pipeline.get_bind_group_layout(0),
            entries: &[
                wgpu::BindGroupEntry { binding: 0, resource: self.drivers.as_entire_binding() },
                wgpu::BindGroupEntry { binding: 1, resource: self.params.as_entire_binding() },
                wgpu::BindGroupEntry { binding: 2, resource: self.active_slots.as_entire_binding() },
                wgpu::BindGroupEntry { binding: 3, resource: self.offsets.as_entire_binding() },
            ],
        });
        let bytes = count as u64 * READBACK_BYTES;
        let mut encoder = device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("AVS persistent Path Physics dispatch") });
        {
            let mut pass = encoder.begin_compute_pass(&wgpu::ComputePassDescriptor { label: Some("AVS persistent Path Physics"), timestamp_writes: None });
            pass.set_pipeline(&self.pipeline); pass.set_bind_group(0, &bind, &[]); pass.dispatch_workgroups((count as u32 + 31) / 32, 1, 1);
        }
        encoder.copy_buffer_to_buffer(&self.offsets, 0, &self.readback, 0, bytes);
        queue.submit(Some(encoder.finish()));
        let slice = self.readback.slice(0..bytes);
        let (tx, rx) = std::sync::mpsc::channel();
        slice.map_async(wgpu::MapMode::Read, move |result| { let _ = tx.send(result); });
        device.poll(wgpu::Maintain::Wait);
        rx.recv().map_err(|e| e.to_string())?.map_err(|e| e.to_string())?;
        let result = {
            let view = slice.get_mapped_range();
            let mut out = Vec::with_capacity(count * OFFSET_FLOATS);
            for i in 0..count { for j in 0..OFFSET_FLOATS {
                let offset = i * READBACK_BYTES as usize + j * 4;
                out.push(f32::from_le_bytes(view[offset..offset + 4].try_into().unwrap()));
            }}
            out
        };
        self.readback.unmap();
        if result.len() != count * OFFSET_FLOATS || result.iter().any(|v| !v.is_finite() || v.abs() > 1.0e9) {
            return Err("Path Physics GPU compact output invalid".into());
        }
        Ok(result)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn row(token: u32) -> Vec<f32> {
        let mut v = vec![0.0; INPUT_FLOATS];
        v[0]=0.0;v[1]=3.0;v[2]=1.0/60.0;v[4]=1.0;v[5]=300.0;v[6]=9.8;v[7]=0.01;v[8]=0.2;v[9]=10.0;v[13]=1.0;v[16]=1.0;
        v[21]=0.0;v[22]=(token & 0xffff) as f32;v[23]=(token >> 16) as f32;
        v[24]=0.0;v[25]=0.0;v[26]=0.0;v[27]=-10.0;v[28]=0.0;v[29]=-20.0;
        v[40]=10.0;v[41]=10.0;v[72]=0.0;v[73]=0.0;v[74]=0.0;v[75]=-10.0;v[76]=0.0;v[77]=-20.0;v
    }
    #[test] fn accepts_unique_persistent_state_tokens(){assert_eq!(validate(&row(0x12345678)).unwrap(),1);}
    #[test] fn rejects_zero_or_duplicate_state_tokens(){assert!(validate(&row(0)).is_err());assert!(validate(&[row(9),row(9)].concat()).is_err());}
    #[test] fn rejects_token_fraction_and_reserved_state(){let mut r=row(1);r[22]=1.5;assert!(validate(&r).is_err());let mut r=row(1);r[120]=1.0;assert!(validate(&r).is_err());}
    #[test] fn compact_readback_is_one_quarter_of_full_state(){assert_eq!(READBACK_BYTES,64);assert_eq!(STATE_FLOATS*4,256);}
}

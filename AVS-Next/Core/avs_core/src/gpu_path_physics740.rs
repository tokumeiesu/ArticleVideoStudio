//! Batched GPU solver for independent PathDeformer physics drivers.
//! One invocation owns one path and preserves the upstream sequential point
//! update order. State is read back once per batch for checkpoint/pose parity.
const MAX_DRIVERS: usize = 32;
const INPUT_FLOATS: usize = 128;
const OUTPUT_FLOATS: usize = 64;
const INPUT_BYTES: u64 = INPUT_FLOATS as u64 * 4;
const DRIVER_BYTES: u64 = (INPUT_FLOATS + OUTPUT_FLOATS) as u64 * 4;

pub(crate) fn validate(inputs: &[f32]) -> Result<usize, String> {
    if inputs.is_empty() || inputs.len() % INPUT_FLOATS != 0 {
        return Err("Path physics GPU input layout".into());
    }
    let count = inputs.len() / INPUT_FLOATS;
    if count == 0 || count > MAX_DRIVERS {
        return Err("Path physics GPU driver count".into());
    }
    for row in inputs.chunks_exact(INPUT_FLOATS) {
        if row.iter().any(|v| !v.is_finite() || v.abs() > 1.0e9) {
            return Err("Path physics GPU non-finite input".into());
        }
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
            || row[22] != 0.0 || row[23] != 0.0
            || row[120..128].iter().any(|v| *v != 0.0)
        {
            return Err("Path physics GPU parameter bounds".into());
        }
        let points = row[1] as usize;
        for i in 0..points - 1 {
            let length = row[40 + i];
            if !length.is_finite() || length <= 1.0e-6 || length > 1.0e6 {
                return Err("Path physics GPU degenerate segment".into());
            }
        }
        for i in 0..points {
            let x = row[24 + i * 2];
            let y = row[25 + i * 2];
            let px = row[72 + i * 2];
            let py = row[73 + i * 2];
            let vx = row[88 + i * 2];
            let vy = row[89 + i * 2];
            let dx = row[104 + i * 2];
            let dy = row[105 + i * 2];
            if [x, y, px, py, vx, vy, dx, dy].iter().any(|v| !v.is_finite() || v.abs() > 1.0e9) {
                return Err("Path physics GPU point bounds".into());
            }
        }
    }
    Ok(count)
}

pub(crate) struct PathPhysicsSolver740 {
    pipeline: wgpu::ComputePipeline,
    drivers: wgpu::Buffer,
    readback: wgpu::Buffer,
    params: wgpu::Buffer,
}

impl PathPhysicsSolver740 {
    pub(crate) fn new(device: &wgpu::Device) -> Self {
        let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("AVS Path Physics 740"),
            source: wgpu::ShaderSource::Wgsl(include_str!("gpu_path_physics740.wgsl").into()),
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("AVS batched Path Physics"),
            layout: None,
            module: &shader,
            entry_point: "step",
        });
        let size = DRIVER_BYTES * MAX_DRIVERS as u64;
        let drivers = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Path Physics batch"), size,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::COPY_SRC,
            mapped_at_creation: false,
        });
        let readback = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Path Physics readback"), size,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let params = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("AVS Path Physics count"), size: 16,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        Self { pipeline, drivers, readback, params }
    }

    pub(crate) fn dispatch(&mut self, device: &wgpu::Device, queue: &wgpu::Queue, inputs: &[f32]) -> Result<Vec<f32>, String> {
        let count = validate(inputs)?;
        let mut packed = Vec::with_capacity(count * DRIVER_BYTES as usize);
        for row in inputs.chunks_exact(INPUT_FLOATS) {
            for value in row { packed.extend_from_slice(&value.to_le_bytes()); }
            for _ in 0..OUTPUT_FLOATS { packed.extend_from_slice(&0.0f32.to_le_bytes()); }
        }
        queue.write_buffer(&self.drivers, 0, &packed);
        let mut p = Vec::with_capacity(16);
        p.extend_from_slice(&(count as u32).to_le_bytes());
        for _ in 0..3 { p.extend_from_slice(&0u32.to_le_bytes()); }
        queue.write_buffer(&self.params, 0, &p);
        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("AVS Path Physics bindings"),
            layout: &self.pipeline.get_bind_group_layout(0),
            entries: &[
                wgpu::BindGroupEntry { binding: 0, resource: self.drivers.as_entire_binding() },
                wgpu::BindGroupEntry { binding: 1, resource: self.params.as_entire_binding() },
            ],
        });
        let mut encoder = device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("AVS Path Physics dispatch") });
        {
            let mut pass = encoder.begin_compute_pass(&wgpu::ComputePassDescriptor { label: Some("AVS parallel Path drivers"), timestamp_writes: None });
            pass.set_pipeline(&self.pipeline);
            pass.set_bind_group(0, &bind, &[]);
            pass.dispatch_workgroups((count as u32 + 31) / 32, 1, 1);
        }
        let bytes = count as u64 * DRIVER_BYTES;
        encoder.copy_buffer_to_buffer(&self.drivers, 0, &self.readback, 0, bytes);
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
                let base = i * DRIVER_BYTES as usize + INPUT_BYTES as usize;
                for j in 0..OUTPUT_FLOATS {
                    let offset = base + j * 4;
                    out.push(f32::from_le_bytes(view[offset..offset + 4].try_into().unwrap()));
                }
            }
            out
        };
        self.readback.unmap();
        if result.len() != count * OUTPUT_FLOATS || result.iter().any(|v| !v.is_finite() || v.abs() > 1.0e9) {
            return Err("Path Physics GPU output invalid".into());
        }
        for row in result.chunks_exact(OUTPUT_FLOATS) {
            for i in 0..8 {
                let px = row[30 + i * 2] as f64; let py = row[31 + i * 2] as f64;
                let vx = row[46 + i * 2] as f64; let vy = row[47 + i * 2] as f64;
                if px.hypot(py) > 1.0e9 || vx.hypot(vy) > 1.0e9 { return Err("Path Physics GPU vector diverged".into()); }
            }
            if (row[62] as f64).hypot(row[63] as f64) > 1.0e9 { return Err("Path Physics GPU root diverged".into()); }
        }
        Ok(result)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn row() -> Vec<f32> {
        let mut v = vec![0.0; INPUT_FLOATS];
        v[0] = 0.0; v[1] = 3.0; v[2] = 1.0 / 60.0; v[3] = 0.0;
        v[4] = 1.0; v[5] = 300.0; v[6] = 9.8; v[7] = 0.01; v[8] = 0.2;
        v[9] = 10.0; v[10] = 0.0; v[11] = 0.0; v[12] = 9.8;
        v[13] = 1.0; v[16] = 1.0; v[21] = 0.0;
        v[24] = 0.0; v[25] = 0.0; v[26] = 0.0; v[27] = -10.0; v[28] = 0.0; v[29] = -20.0;
        v[40] = 10.0; v[41] = 10.0;
        v[48] = 0.0; v[49] = 0.0; v[56] = 0.0; v[57] = 0.0;
        v[72] = 0.0; v[73] = 0.0; v[74] = 0.0; v[75] = -10.0; v[76] = 0.0; v[77] = -20.0;
        v
    }
    #[test] fn accepts_bounded_path_driver() { assert_eq!(validate(&row()).unwrap(), 1); }
    #[test] fn rejects_bad_count_and_layout() { let mut v = row(); v[1] = 9.0; assert!(validate(&v).is_err()); assert!(validate(&vec![0.0; 127]).is_err()); }
    #[test] fn rejects_bad_dt_and_degenerate_segments() { let mut v = row(); v[2] = 0.2; assert!(validate(&v).is_err()); let mut v = row(); v[40] = 0.0; assert!(validate(&v).is_err()); }
    #[test] fn rejects_reserved_fields_and_gravity_overflow() { let mut v = row(); v[22] = 1.0; assert!(validate(&v).is_err()); let mut v = row(); v[12] = 10001.0; assert!(validate(&v).is_err()); }
    #[test] fn caps_batch_at_32() { assert!(validate(&row().repeat(33)).is_err()); }
}

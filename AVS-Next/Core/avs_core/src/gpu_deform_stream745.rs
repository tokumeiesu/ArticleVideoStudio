//! Shared same-device deformation output stream for DepthBone-driven Grid and
//! Path geometry. Each geometry receives a non-overlapping vec2<f32> range;
//! the vertex shader selects its range through the existing affine packet.

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) struct DeformRange745 {
    pub(crate) base: u32,
    pub(crate) count: u32,
}

pub(crate) struct GpuDeformStream745 {
    buffer: Option<wgpu::Buffer>,
    capacity: u64,
    cursor: u32,
}

impl GpuDeformStream745 {
    pub(crate) fn new() -> Self {
        Self { buffer: None, capacity: 0, cursor: 0 }
    }

    /// Start a new serialized raster frame. Queue ordering guarantees earlier
    /// draws consume the old ranges before later compute dispatches overwrite them.
    pub(crate) fn begin_frame(&mut self) {
        self.cursor = 0;
    }

    pub(crate) fn reserve(&mut self, count: usize) -> Result<DeformRange745, String> {
        if count == 0 || count > u32::MAX as usize {
            return Err("GPU deformation range count".into());
        }
        let count = count as u32;
        let base = self.cursor;
        self.cursor = self.cursor.checked_add(count)
            .ok_or("GPU deformation stream index overflow")?;
        Ok(DeformRange745 { base, count })
    }

    pub(crate) fn point_count(&self) -> u32 { self.cursor }

    pub(crate) fn ensure(&mut self, device: &wgpu::Device) -> Result<(), String> {
        if self.cursor == 0 { return Ok(()); }
        let required = u64::from(self.cursor).checked_mul(8)
            .ok_or("GPU deformation stream byte size overflow")?;
        let limit = u64::from(device.limits().max_storage_buffer_binding_size)
            .min(device.limits().max_buffer_size);
        let needed = required.max(8).checked_next_power_of_two()
            .ok_or("GPU deformation stream capacity overflow")?;
        let next = self.capacity.max(if needed > limit { required } else { needed });
        if next > limit { return Err("GPU deformation stream exceeds device limits".into()); }
        if self.buffer.is_none() || next > self.capacity {
            self.buffer = Some(device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("AVS shared GPU deformation stream 745"),
                size: next,
                usage: wgpu::BufferUsages::STORAGE,
                mapped_at_creation: false,
            }));
            self.capacity = next;
        }
        Ok(())
    }

    pub(crate) fn get(&self) -> &wgpu::Buffer {
        self.buffer.as_ref().expect("GPU deformation stream ensured")
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ranges_are_contiguous_and_non_overlapping() {
        let mut stream = GpuDeformStream745::new();
        stream.begin_frame();
        let a = stream.reserve(4).unwrap();
        let b = stream.reserve(7).unwrap();
        let c = stream.reserve(1).unwrap();
        assert_eq!(a, DeformRange745 { base: 0, count: 4 });
        assert_eq!(b, DeformRange745 { base: 4, count: 7 });
        assert_eq!(c, DeformRange745 { base: 11, count: 1 });
        assert_eq!(stream.point_count(), 12);
    }

    #[test]
    fn begin_frame_reuses_offsets_without_shrinking_capacity() {
        let mut stream = GpuDeformStream745::new();
        stream.begin_frame();
        assert_eq!(stream.reserve(9).unwrap().base, 0);
        assert_eq!(stream.point_count(), 9);
        stream.begin_frame();
        assert_eq!(stream.point_count(), 0);
        assert_eq!(stream.reserve(3).unwrap().base, 0);
    }

    #[test]
    fn rejects_empty_and_overflowing_ranges() {
        let mut stream = GpuDeformStream745::new();
        assert!(stream.reserve(0).is_err());
        stream.cursor = u32::MAX - 1;
        assert!(stream.reserve(2).is_err());
    }
}

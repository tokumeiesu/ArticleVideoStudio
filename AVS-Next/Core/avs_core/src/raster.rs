//! Bounded PNG validation for editable raster layers.
use std::path::Path;

pub const MAX_PNG_BYTES: u64 = 64 * 1024 * 1024;
pub const MAX_DIMENSION: u32 = 8192;
pub const MAX_PIXELS: u64 = 32 * 1024 * 1024;

pub fn validate_png(path: &str) -> Result<[u32; 2], String> {
    let file = Path::new(path);
    if !file.extension().and_then(|v| v.to_str()).is_some_and(|v| v.eq_ignore_ascii_case("png")) {
        return Err("editable image layers require PNG".into());
    }
    let meta = std::fs::metadata(file).map_err(|e| format!("PNG metadata: {e}"))?;
    if !meta.is_file() || meta.len() == 0 || meta.len() > MAX_PNG_BYTES {
        return Err("PNG must be a regular file no larger than 64 MiB".into());
    }
    let reader = image::ImageReader::open(file)
        .map_err(|e| format!("PNG open: {e}"))?
        .with_guessed_format()
        .map_err(|e| format!("PNG format: {e}"))?;
    if reader.format() != Some(image::ImageFormat::Png) {
        return Err("image layer file is not PNG".into());
    }
    let (width, height) = reader.into_dimensions().map_err(|e| format!("PNG dimensions: {e}"))?;
    if width == 0 || height == 0 || width > MAX_DIMENSION || height > MAX_DIMENSION
        || (width as u64).checked_mul(height as u64).map_or(true, |n| n > MAX_PIXELS)
    {
        return Err("PNG dimensions exceed 8192px / 32 megapixels".into());
    }
    // Decode once after dimension checks to reject truncated or corrupt PNG payloads.
    let decoded = image::ImageReader::open(file)
        .map_err(|e| format!("PNG reopen: {e}"))?
        .with_guessed_format()
        .map_err(|e| format!("PNG format: {e}"))?
        .decode()
        .map_err(|e| format!("PNG decode: {e}"))?;
    if decoded.width() != width || decoded.height() != height {
        return Err("PNG dimensions changed during validation".into());
    }
    Ok([width, height])
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU64, Ordering};
    static NEXT: AtomicU64 = AtomicU64::new(1);

    fn temp_png() -> std::path::PathBuf {
        let path = std::env::temp_dir().join(format!("avs-next-raster-{}-{}.png", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
        image::RgbaImage::from_pixel(4, 3, image::Rgba([20, 40, 60, 128])).save(&path).unwrap();
        path
    }

    #[test]
    fn validates_png_and_rejects_wrong_format_or_corruption() {
        let png = temp_png();
        assert_eq!(validate_png(png.to_str().unwrap()).unwrap(), [4, 3]);
        let bad = png.with_extension("jpg");
        std::fs::copy(&png, &bad).unwrap();
        assert!(validate_png(bad.to_str().unwrap()).is_err());
        let broken = png.with_file_name(format!("broken-{}.png", NEXT.fetch_add(1, Ordering::Relaxed)));
        std::fs::write(&broken, b"not a png").unwrap();
        assert!(validate_png(broken.to_str().unwrap()).is_err());
        let _ = std::fs::remove_file(png);
        let _ = std::fs::remove_file(bad);
        let _ = std::fs::remove_file(broken);
    }
}

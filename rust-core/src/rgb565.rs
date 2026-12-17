use image::{imageops::FilterType, DynamicImage, GenericImageView, Rgba, RgbaImage};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FitMode {
    Cover = 0,
    Contain = 1,
    Stretch = 2,
}

impl From<u8> for FitMode {
    fn from(v: u8) -> Self {
        match v {
            1 => FitMode::Contain,
            2 => FitMode::Stretch,
            _ => FitMode::Cover,
        }
    }
}

#[inline]
pub fn adjust_channel(v: u8, gamma: f32, contrast: f32) -> u8 {
    let mut n = (v as f32) / 255.0;
    n = ((n - 0.5) * contrast) + 0.5;
    n = n.clamp(0.0, 1.0);
    n = n.powf(gamma.clamp(0.2, 4.0));
    (n * 255.0).round().clamp(0.0, 255.0) as u8
}

#[inline]
pub fn pack_rgb565_le(r: u8, g: u8, b: u8) -> [u8; 2] {
    let rgb565: u16 = (((r as u16) & 0xF8) << 8)
        | (((g as u16) & 0xFC) << 3)
        | ((b as u16) >> 3);
    [(rgb565 & 0xFF) as u8, ((rgb565 >> 8) & 0xFF) as u8]
}

pub struct ConvertedImage {
    pub width: u16,
    pub height: u16,
    pub rgb565_le: Vec<u8>,
    pub preview_rgba: Vec<u8>,
}

pub fn convert_bytes_to_rgb565(
    input: &[u8],
    target_w: u16,
    target_h: u16,
    fit: FitMode,
    gamma: f32,
    contrast: f32,
) -> Result<ConvertedImage, String> {
    if target_w == 0 || target_h == 0 {
        return Err("Invalid target dimensions".to_string());
    }
    let img = image::load_from_memory(input).map_err(|e| format!("Decode error: {e}"))?;
    let fitted = fit_image(&img, target_w as u32, target_h as u32, fit);

    let pixel_count = (target_w as usize) * (target_h as usize);
    let mut rgb565_le = Vec::with_capacity(pixel_count * 2);
    let mut preview_rgba = Vec::with_capacity(pixel_count * 4);

    for p in fitted.pixels() {
        let alpha = p[3] as f32 / 255.0;
        let r = adjust_channel(((p[0] as f32) * alpha) as u8, gamma, contrast);
        let g = adjust_channel(((p[1] as f32) * alpha) as u8, gamma, contrast);
        let b = adjust_channel(((p[2] as f32) * alpha) as u8, gamma, contrast);

        let le = pack_rgb565_le(r, g, b);
        rgb565_le.push(le[0]);
        rgb565_le.push(le[1]);

        preview_rgba.extend_from_slice(&[r, g, b, 255]);
    }

    Ok(ConvertedImage {
        width: target_w,
        height: target_h,
        rgb565_le,
        preview_rgba,
    })
}

fn fit_image(img: &DynamicImage, tw: u32, th: u32, fit: FitMode) -> RgbaImage {
    let (sw, sh) = img.dimensions();
    if sw == 0 || sh == 0 {
        return RgbaImage::from_pixel(tw, th, Rgba([0, 0, 0, 255]));
    }

    match fit {
        FitMode::Stretch => img.resize_exact(tw, th, FilterType::Lanczos3).to_rgba8(),
        FitMode::Cover => {
            let scale = (tw as f32 / sw as f32).max(th as f32 / sh as f32);
            let rw = ((sw as f32) * scale).round().max(tw as f32) as u32;
            let rh = ((sh as f32) * scale).round().max(th as f32) as u32;
            let resized = img.resize_exact(rw, rh, FilterType::Lanczos3).to_rgba8();
            let ox = (rw.saturating_sub(tw)) / 2;
            let oy = (rh.saturating_sub(th)) / 2;
            image::imageops::crop_imm(&resized, ox, oy, tw, th).to_image()
        }
        FitMode::Contain => {
            let scale = (tw as f32 / sw as f32).min(th as f32 / sh as f32);
            let rw = ((sw as f32) * scale).round().max(1.0) as u32;
            let rh = ((sh as f32) * scale).round().max(1.0) as u32;
            let resized = img.resize_exact(rw, rh, FilterType::Lanczos3).to_rgba8();
            let mut canvas = RgbaImage::from_pixel(tw, th, Rgba([0, 0, 0, 255]));
            let ox = ((tw.saturating_sub(rw)) / 2) as i64;
            let oy = ((th.saturating_sub(rh)) / 2) as i64;
            image::imageops::overlay(&mut canvas, &resized, ox, oy);
            canvas
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pack_pure_colors_matches_web_ui() {
        // Pure red: 0xF800 -> LE [0x00, 0xF8]
        assert_eq!(pack_rgb565_le(255, 0, 0), [0x00, 0xF8]);
        // Pure green: 0x07E0 -> LE [0xE0, 0x07]
        assert_eq!(pack_rgb565_le(0, 255, 0), [0xE0, 0x07]);
        // Pure blue: 0x001F -> LE [0x1F, 0x00]
        assert_eq!(pack_rgb565_le(0, 0, 255), [0x1F, 0x00]);
        // White: 0xFFFF -> LE [0xFF, 0xFF]
        assert_eq!(pack_rgb565_le(255, 255, 255), [0xFF, 0xFF]);
    }

    #[test]
    fn convert_png_produces_exact_128x32_size() {
        let img = DynamicImage::ImageRgba8(RgbaImage::from_pixel(10, 10, Rgba([255, 0, 0, 255])));
        let mut png_bytes = Vec::new();
        img.write_to(&mut std::io::Cursor::new(&mut png_bytes), image::ImageFormat::Png)
            .unwrap();

        let res = convert_bytes_to_rgb565(&png_bytes, 128, 32, FitMode::Cover, 1.0, 1.0).unwrap();
        assert_eq!(res.rgb565_le.len(), 128 * 32 * 2);
        assert_eq!(res.preview_rgba.len(), 128 * 32 * 4);
        assert_eq!(&res.rgb565_le[0..2], &[0x00, 0xF8]);
    }
}

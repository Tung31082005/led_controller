use crate::rgb565::pack_rgb565_le;

pub struct PixelCanvas {
    pub width: u16,
    pub height: u16,
    /// RGBA pixels (width * height * 4)
    pixels: Vec<u8>,
    undo_stack: Vec<Vec<u8>>,
}

impl PixelCanvas {
    pub fn new(width: u16, height: u16) -> Self {
        let w = width.max(1);
        let h = height.max(1);
        let mut pixels = vec![0u8; (w as usize) * (h as usize) * 4];
        for px in pixels.chunks_exact_mut(4) {
            px[3] = 255;
        }
        Self {
            width: w,
            height: h,
            pixels,
            undo_stack: Vec::new(),
        }
    }

    pub fn snapshot(&mut self) {
        if self.undo_stack.len() >= 25 {
            self.undo_stack.remove(0);
        }
        self.undo_stack.push(self.pixels.clone());
    }

    pub fn undo(&mut self) -> bool {
        if let Some(prev) = self.undo_stack.pop() {
            self.pixels = prev;
            true
        } else {
            false
        }
    }

    pub fn set_pixel(&mut self, x: u16, y: u16, r: u8, g: u8, b: u8) {
        if x >= self.width || y >= self.height {
            return;
        }
        let idx = ((y as usize) * (self.width as usize) + (x as usize)) * 4;
        self.pixels[idx] = r;
        self.pixels[idx + 1] = g;
        self.pixels[idx + 2] = b;
        self.pixels[idx + 3] = 255;
    }

    pub fn clear(&mut self, r: u8, g: u8, b: u8) {
        self.snapshot();
        for px in self.pixels.chunks_exact_mut(4) {
            px[0] = r;
            px[1] = g;
            px[2] = b;
            px[3] = 255;
        }
    }

    pub fn export_rgb565_le(&self) -> Vec<u8> {
        let mut out = Vec::with_capacity((self.width as usize) * (self.height as usize) * 2);
        for px in self.pixels.chunks_exact(4) {
            let le = pack_rgb565_le(px[0], px[1], px[2]);
            out.extend_from_slice(&le);
        }
        out
    }

    pub fn export_rgba(&self) -> Vec<u8> {
        self.pixels.clone()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn canvas_draw_undo_and_export() {
        let mut c = PixelCanvas::new(128, 32);
        c.snapshot();
        c.set_pixel(0, 0, 255, 0, 0);
        let raw = c.export_rgb565_le();
        assert_eq!(raw.len(), 8192);
        assert_eq!(&raw[0..2], &[0x00, 0xF8]);

        assert!(c.undo());
        let raw_after = c.export_rgb565_le();
        assert_eq!(&raw_after[0..2], &[0x00, 0x00]);
    }
}

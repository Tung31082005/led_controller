pub mod pixel_canvas;
pub mod protocol;
pub mod rgb565;

use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use std::ptr;
use std::slice;

use pixel_canvas::PixelCanvas;
use rgb565::FitMode;

#[repr(C)]
pub struct LmByteBuffer {
    pub ptr: *mut u8,
    pub len: usize,
}

#[repr(C)]
pub struct LmImageResult {
    pub width: u16,
    pub height: u16,
    pub rgb565_le: LmByteBuffer,
    pub preview_rgba: LmByteBuffer,
    pub error_msg: *mut c_char,
}

fn vec_into_buffer(v: Vec<u8>) -> LmByteBuffer {
    let mut boxed = v.into_boxed_slice();
    let len = boxed.len();
    let ptr = boxed.as_mut_ptr();
    std::mem::forget(boxed);
    LmByteBuffer { ptr, len }
}

fn empty_buffer() -> LmByteBuffer {
    LmByteBuffer {
        ptr: ptr::null_mut(),
        len: 0,
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_free_buffer(buf: LmByteBuffer) {
    if !buf.ptr.is_null() && buf.len > 0 {
        drop(Box::from_raw(slice::from_raw_parts_mut(buf.ptr, buf.len)));
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_free_string(s: *mut c_char) {
    if !s.is_null() {
        drop(CString::from_raw(s));
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_free_image_result(res: LmImageResult) {
    lm_free_buffer(res.rgb565_le);
    lm_free_buffer(res.preview_rgba);
    lm_free_string(res.error_msg);
}

#[no_mangle]
pub unsafe extern "C" fn lm_convert_image_to_rgb565(
    input_ptr: *const u8,
    input_len: usize,
    target_w: u16,
    target_h: u16,
    fit_mode: u8,
    gamma: f32,
    contrast: f32,
) -> LmImageResult {
    if input_ptr.is_null() || input_len == 0 {
        return LmImageResult {
            width: 0,
            height: 0,
            rgb565_le: empty_buffer(),
            preview_rgba: empty_buffer(),
            error_msg: CString::new("Empty input image").unwrap().into_raw(),
        };
    }
    let bytes = slice::from_raw_parts(input_ptr, input_len);
    match rgb565::convert_bytes_to_rgb565(
        bytes,
        target_w,
        target_h,
        FitMode::from(fit_mode),
        gamma,
        contrast,
    ) {
        Ok(res) => LmImageResult {
            width: res.width,
            height: res.height,
            rgb565_le: vec_into_buffer(res.rgb565_le),
            preview_rgba: vec_into_buffer(res.preview_rgba),
            error_msg: ptr::null_mut(),
        },
        Err(err) => LmImageResult {
            width: 0,
            height: 0,
            rgb565_le: empty_buffer(),
            preview_rgba: empty_buffer(),
            error_msg: CString::new(err).unwrap_or_default().into_raw(),
        },
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_build_multipart_upload(
    file_ptr: *const u8,
    file_len: usize,
    filename: *const c_char,
    boundary: *const c_char,
) -> LmByteBuffer {
    if file_ptr.is_null() || filename.is_null() || boundary.is_null() {
        return empty_buffer();
    }
    let bytes = slice::from_raw_parts(file_ptr, file_len);
    let fname = CStr::from_ptr(filename).to_string_lossy();
    let bnd = CStr::from_ptr(boundary).to_string_lossy();
    vec_into_buffer(protocol::build_multipart_upload(bytes, &fname, &bnd))
}

#[no_mangle]
pub extern "C" fn lm_canvas_new(width: u16, height: u16) -> *mut PixelCanvas {
    Box::into_raw(Box::new(PixelCanvas::new(width, height)))
}

#[no_mangle]
pub unsafe extern "C" fn lm_canvas_free(canvas: *mut PixelCanvas) {
    if !canvas.is_null() {
        drop(Box::from_raw(canvas));
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_canvas_width(canvas: *const PixelCanvas) -> u16 {
    if canvas.is_null() { 0 } else { (*canvas).width }
}

#[no_mangle]
pub unsafe extern "C" fn lm_canvas_height(canvas: *const PixelCanvas) -> u16 {
    if canvas.is_null() { 0 } else { (*canvas).height }
}

#[no_mangle]
pub unsafe extern "C" fn lm_canvas_set_pixel(
    canvas: *mut PixelCanvas,
    x: u16,
    y: u16,
    r: u8,
    g: u8,
    b: u8,
) {
    if let Some(c) = canvas.as_mut() {
        c.set_pixel(x, y, r, g, b);
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_canvas_clear(canvas: *mut PixelCanvas, r: u8, g: u8, b: u8) {
    if let Some(c) = canvas.as_mut() {
        c.clear(r, g, b);
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_canvas_snapshot(canvas: *mut PixelCanvas) {
    if let Some(c) = canvas.as_mut() {
        c.snapshot();
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_canvas_undo(canvas: *mut PixelCanvas) -> u8 {
    if let Some(c) = canvas.as_mut() {
        if c.undo() { 1 } else { 0 }
    } else {
        0
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_canvas_export_rgb565_le(canvas: *const PixelCanvas) -> LmByteBuffer {
    if let Some(c) = canvas.as_ref() {
        vec_into_buffer(c.export_rgb565_le())
    } else {
        empty_buffer()
    }
}

#[no_mangle]
pub unsafe extern "C" fn lm_canvas_export_rgba(canvas: *const PixelCanvas) -> LmByteBuffer {
    if let Some(c) = canvas.as_ref() {
        vec_into_buffer(c.export_rgba())
    } else {
        empty_buffer()
    }
}

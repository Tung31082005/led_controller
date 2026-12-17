#ifndef LEDMATRIX_CORE_H
#define LEDMATRIX_CORE_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    uint8_t* ptr;
    size_t   len;
} LmByteBuffer;

typedef struct {
    uint16_t width;
    uint16_t height;
    LmByteBuffer rgb565_le;
    LmByteBuffer preview_rgba;
    char* error_msg;
} LmImageResult;

typedef struct LmPixelCanvas LmPixelCanvas;

// Memory management
void lm_free_buffer(LmByteBuffer buf);
void lm_free_string(char* s);
void lm_free_image_result(LmImageResult res);

// Image conversion matching LED_MATRIX_V2 (fit: 0=cover, 1=contain, 2=stretch)
LmImageResult lm_convert_image_to_rgb565(
    const uint8_t* input_ptr,
    size_t input_len,
    uint16_t target_w,
    uint16_t target_h,
    uint8_t fit_mode,
    float gamma,
    float contrast
);

// Build multipart/form-data body for POST /api/upload?type=...
// Caller passes boundary out or uses fixed boundary returned in header string.
LmByteBuffer lm_build_multipart_upload(
    const uint8_t* file_ptr,
    size_t file_len,
    const char* filename,
    const char* boundary
);

// Pixel Art Canvas (128x32 or 32x32)
LmPixelCanvas* lm_canvas_new(uint16_t width, uint16_t height);
void lm_canvas_free(LmPixelCanvas* canvas);
uint16_t lm_canvas_width(const LmPixelCanvas* canvas);
uint16_t lm_canvas_height(const LmPixelCanvas* canvas);
void lm_canvas_set_pixel(LmPixelCanvas* canvas, uint16_t x, uint16_t y, uint8_t r, uint8_t g, uint8_t b);
void lm_canvas_clear(LmPixelCanvas* canvas, uint8_t r, uint8_t g, uint8_t b);
void lm_canvas_snapshot(LmPixelCanvas* canvas);
uint8_t lm_canvas_undo(LmPixelCanvas* canvas);
LmByteBuffer lm_canvas_export_rgb565_le(const LmPixelCanvas* canvas);
LmByteBuffer lm_canvas_export_rgba(const LmPixelCanvas* canvas);

#ifdef __cplusplus
}
#endif

#endif

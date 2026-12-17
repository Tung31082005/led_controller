import Foundation
import UIKit
import LedMatrixCore

struct ConvertedLedImage {
    let width: Int
    let height: Int
    let rgb565Data: Data
    let previewImage: UIImage?
}

enum RustBridge {
    static func convertImage(
        data: Data,
        targetW: UInt16,
        targetH: UInt16,
        fitMode: UInt8,
        gamma: Float,
        contrast: Float
    ) -> Result<ConvertedLedImage, Error> {
        return data.withUnsafeBytes { rawBuf -> Result<ConvertedLedImage, Error> in
            guard let basePtr = rawBuf.bindMemory(to: UInt8.self).baseAddress else {
                return .failure(NSError(domain: "RustBridge", code: -1, userInfo: [NSLocalizedDescriptionKey: "Dữ liệu ảnh trống"]))
            }
            let res = lm_convert_image_to_rgb565(
                basePtr,
                data.count,
                targetW,
                targetH,
                fitMode,
                gamma,
                contrast
            )
            defer { lm_free_image_result(res) }

            if let errPtr = res.error_msg {
                let msg = String(cString: errPtr)
                return .failure(NSError(domain: "RustBridge", code: -2, userInfo: [NSLocalizedDescriptionKey: msg]))
            }

            let rgbData: Data
            if let p = res.rgb565_le.ptr, res.rgb565_le.len > 0 {
                rgbData = Data(bytes: p, count: res.rgb565_le.len)
            } else {
                rgbData = Data()
            }

            let rgbaData: Data
            if let p = res.preview_rgba.ptr, res.preview_rgba.len > 0 {
                rgbaData = Data(bytes: p, count: res.preview_rgba.len)
            } else {
                rgbaData = Data()
            }

            let img = makeUIImage(rgba: rgbaData, width: Int(res.width), height: Int(res.height))
            return .success(ConvertedLedImage(width: Int(res.width), height: Int(res.height), rgb565Data: rgbData, previewImage: img))
        }
    }

    static func buildMultipartBody(fileData: Data, filename: String, boundary: String) -> Data {
        fileData.withUnsafeBytes { rawBuf -> Data in
            guard let basePtr = rawBuf.bindMemory(to: UInt8.self).baseAddress else {
                return Data()
            }
            let buf = filename.withCString { fnamePtr in
                boundary.withCString { bndPtr in
                    lm_build_multipart_upload(basePtr, fileData.count, fnamePtr, bndPtr)
                }
            }
            defer { lm_free_buffer(buf) }
            guard let outPtr = buf.ptr, buf.len > 0 else { return Data() }
            return Data(bytes: outPtr, count: buf.len)
        }
    }

    static func makeUIImage(rgba: Data, width: Int, height: Int) -> UIImage? {
        guard width > 0, height > 0, rgba.count >= width * height * 4 else { return nil }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let provider = CGDataProvider(data: rgba as CFData),
              let cgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: bitmapInfo,
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
              ) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}

final class RustPixelCanvasWrapper: ObservableObject {
    private var ptr: OpaquePointer?
    let width: Int
    let height: Int
    @Published var previewImage: UIImage?

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.ptr = lm_canvas_new(UInt16(width), UInt16(height))
        refreshPreview()
    }

    deinit {
        if let p = ptr {
            lm_canvas_free(p)
        }
    }

    func snapshot() {
        guard let p = ptr else { return }
        lm_canvas_snapshot(p)
    }

    func undo() {
        guard let p = ptr else { return }
        if lm_canvas_undo(p) == 1 {
            refreshPreview()
        }
    }

    func setPixel(x: Int, y: Int, r: UInt8, g: UInt8, b: UInt8) {
        guard let p = ptr, x >= 0, y >= 0, x < width, y < height else { return }
        lm_canvas_set_pixel(p, UInt16(x), UInt16(y), r, g, b)
        refreshPreview()
    }

    func clear(r: UInt8 = 0, g: UInt8 = 0, b: UInt8 = 0) {
        guard let p = ptr else { return }
        lm_canvas_clear(p, r, g, b)
        refreshPreview()
    }

    func exportRgb565() -> Data {
        guard let p = ptr else { return Data() }
        let buf = lm_canvas_export_rgb565_le(p)
        defer { lm_free_buffer(buf) }
        guard let out = buf.ptr, buf.len > 0 else { return Data() }
        return Data(bytes: out, count: buf.len)
    }

    func refreshPreview() {
        guard let p = ptr else { return }
        let buf = lm_canvas_export_rgba(p)
        defer { lm_free_buffer(buf) }
        guard let out = buf.ptr, buf.len > 0 else { return }
        let rgba = Data(bytes: out, count: buf.len)
        previewImage = RustBridge.makeUIImage(rgba: rgba, width: width, height: height)
    }
}

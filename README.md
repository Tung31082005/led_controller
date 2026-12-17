# LedMatrixApp (Rust Core + SwiftUI for iPadOS 15+)

Ứng dụng iPad điều khiển bảng LED HUB75 `128x32` chạy firmware `LED_MATRIX_V2.ino` (ESP32), viết theo kiến trúc **Rust Core (`ledmatrix_core`) + SwiftUI**.

## Cấu trúc dự án
- `rust-core/` — Thư viện Rust thuần (`image` + C ABI `include/ledmatrix_core.h`):
  - Chuyển đổi ảnh PNG/JPG/BMP/WebP từ iPad sang định dạng nhị phân `RGB565` Little-Endian (`8,192 bytes` cho `128x32` hoặc `2,048 bytes` cho `32x32`), đúng hàm Gamma/Contrast của `web_ui.h`.
  - Bộ đệm vẽ Pixel Art `PixelCanvas` hỗ trợ Undo/Redo và xuất trực tiếp `RGB565`.
  - Đóng gói `multipart/form-data` để upload lên `POST /api/upload`.
- `ios-app/` — Giao diện SwiftUI (target **iOS/iPadOS 15.0**, hỗ trợ iPad mini 4 `arm64`), tự dò `ledmatrix.local` qua Bonjour/mDNS (`NWBrowser`).
- `.github/workflows/build-ipa.yml` — Workflow GitHub Actions tự build `.ipa` unsigned trên macOS runner miễn phí để cài qua TrollStore.

## 1. Test Rust Core ngay trên Windows
```powershell
cd C:\Users\TungNguyen\.gemini\antigravity\scratch\LedMatrixApp\rust-core
cargo test
```

## 2. Build file `.ipa` không cần Mac
1. Tạo repo trên GitHub và push thư mục `LedMatrixApp` lên nhánh `main`.
2. Vào tab **Actions** trên GitHub → workflow **Build Unsigned iOS IPA (Rust + SwiftUI)** sẽ chạy và xuất artifact **`LedMatrixApp-ipa`** (`LedMatrixApp.ipa`).

## 3. Đẩy file `.ipa` thẳng vào iPad mini 4 qua SSH (TrollStore)
```powershell
scp -i "C:\Users\TungNguyen\.gemini\antigravity\brain\4e6e4b23-edad-4af1-8f4f-a121c0ec7ac5\scratch\ipad_ed25519" LedMatrixApp.ipa root@10.11.162.193:/var/tmp/LedMatrixApp.ipa
ssh -i "C:\Users\TungNguyen\.gemini\antigravity\brain\4e6e4b23-edad-4af1-8f4f-a121c0ec7ac5\scratch\ipad_ed25519" root@10.11.162.193 "/var/containers/Bundle/Application/4BFF4E07-4126-4948-B818-7476D02728AA/TrollStore.app/trollstorehelper install /var/tmp/LedMatrixApp.ipa && rm -f /var/tmp/LedMatrixApp.ipa"
```

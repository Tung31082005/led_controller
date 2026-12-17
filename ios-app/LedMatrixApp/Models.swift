import Foundation

struct LedStatus: Codable {
    var powerOn: Bool = true
    var brightness: Int = 80
    var mode: Int = 0
    var topText: String = "VNU-IS"
    var topTreeIcon: Bool = false
    var mainText: String = "WELCOME TO ISILAB"
    var twoLineMode: Bool = false
    var textSize: Int = 2
    var textSpeed: Int = 35
    var textMotion: Int = 0
    var colorPalette: Int = 0
    var customColor: String = "#ff2040"
    var bgEffect: Int = 7
    var pileType: Int = 0
    var snowSpeed: Int = 5
    var builtinIcon: Int = 0
    var customIconPath: String = ""
    var activeGifPath: String = ""
    var activeImgPath: String = ""
    var playlistSec: Int = 12
    var isAP: Bool = false
    var ssid: String = ""
    var savedSsid: String = ""
    var ip: String = ""
    var rssi: Int = 0
    var freeHeap: Int = 0
    var fsTotal: Int = 0
    var fsUsed: Int = 0
}

struct LedMediaFile: Codable, Identifiable {
    var id: String { path }
    let path: String
    let size: Int
}

struct WifiNetwork: Codable, Identifiable {
    var id: String { "\(ssid)-\(rssi)" }
    let ssid: String
    let rssi: Int
}

enum LedConstants {
    static let modeNames = [
        (0, "Icon + Chữ", "Chia khung 32+94"),
        (1, "Chữ Toàn Màn", "128x32 + Hiệu ứng"),
        (2, "Ảnh Động GIF", "Phát từ LittleFS"),
        (3, "Ảnh Tĩnh", "RGB565 sắc nét"),
        (4, "Đồng Hồ NTP", "Giờ + Ngày VN"),
        (5, "Playlist", "Tự chuyển cảnh"),
    ]

    static let palettes = [
        (0, "Cầu vồng 7 màu"),
        (1, "Lửa / Lava"),
        (2, "Đại dương Cyan"),
        (3, "Cyberpunk Neon"),
        (4, "Matrix Green"),
        (5, "Hoàng hôn"),
        (6, "Màu tùy chọn riêng"),
    ]

    static let bgEffects = [
        (0, "Không có nền"),
        (1, "Tuyết rơi đa tầng"),
        (2, "Pháo hoa bung tia"),
        (3, "Trái tim bay"),
        (4, "Mưa số Matrix"),
        (5, "Sóng Aurora"),
        (6, "Sóng nhạc Equalizer"),
        (7, "Bầu trời sao lấp lánh"),
        (8, "Hạt rơi tích tụ"),
    ]

    static let pileTypes = [
        (0, "Tuyết trắng ❄️"),
        (1, "Trái tim ❤️"),
        (2, "Lá vàng 🍂"),
        (3, "Hoa đào 🌸"),
        (4, "Ngôi sao ⭐"),
    ]

    static let builtinIcons = [
        "Atom (ISILAB)",
        "Trái tim",
        "Tên lửa",
        "Cúp vàng",
        "Ngọn lửa",
        "Mặt cười",
        "Chuông thông báo",
        "Sóng WiFi",
        "Nốt nhạc",
        "Mặt trời",
        "Tia sét",
        "Vương miện",
        "Cây thông Noel",
    ]
}

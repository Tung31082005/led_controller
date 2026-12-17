import SwiftUI

struct ContentView: View {
    @EnvironmentObject var client: LedClient

    @State private var brightness: Double = 80
    @State private var topText = "VNU-IS"
    @State private var mainText = "WELCOME TO ISILAB"
    @State private var twoLineMode = false
    @State private var topTreeIcon = false
    @State private var textSize = 2
    @State private var textSpeed: Double = 35
    @State private var textMotion = 0
    @State private var colorPalette = 0
    @State private var customColor: Color = .red
    @State private var bgEffect = 7
    @State private var pileType = 0
    @State private var snowSpeed: Double = 5
    @State private var playlistSec = 12
    @State private var wifiSsid = ""
    @State private var wifiPass = ""

    private func syncFromStatus() {
        brightness = Double(client.status.brightness)
        topText = client.status.topText
        mainText = client.status.mainText
        twoLineMode = client.status.twoLineMode
        topTreeIcon = client.status.topTreeIcon
        textSize = client.status.textSize
        textSpeed = Double(client.status.textSpeed)
        textMotion = client.status.textMotion
        colorPalette = client.status.colorPalette
        bgEffect = client.status.bgEffect
        pileType = client.status.pileType
        snowSpeed = Double(client.status.snowSpeed)
        playlistSec = client.status.playlistSec
        if wifiSsid.isEmpty {
            wifiSsid = client.status.savedSsid
        }
    }

    private func hexFromColor(_ color: Color) -> String {
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(
            format: "#%02x%02x%02x",
            Int((r * 255).rounded()),
            Int((g * 255).rounded()),
            Int((b * 255).rounded())
        )
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView {
                NavigationView {
                    quickTab
                }
                .navigationViewStyle(.stack)
                .tabItem { Label("Nhanh", systemImage: "bolt.fill") }

                NavigationView {
                    textAndIconTab
                }
                .navigationViewStyle(.stack)
                .tabItem { Label("Chữ & Icon", systemImage: "textformat") }

                NavigationView {
                    PixelEditorView()
                }
                .navigationViewStyle(.stack)
                .tabItem { Label("Vẽ Pixel", systemImage: "square.grid.3x3.fill") }

                NavigationView {
                    MediaStudioView()
                }
                .navigationViewStyle(.stack)
                .tabItem { Label("Ảnh & Kho", systemImage: "photo.fill") }

                NavigationView {
                    systemTab
                }
                .navigationViewStyle(.stack)
                .tabItem { Label("Lịch & WiFi", systemImage: "wifi") }
            }

            if let toast = client.toastMessage {
                Text(toast)
                    .font(.subheadline.bold())
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.blue.opacity(0.92))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                    .padding(.bottom, 60)
                    .transition(.opacity)
            }
        }
        .task {
            client.startDiscovery()
            await client.fetchStatus()
            syncFromStatus()
        }
        .onChange(of: client.status.ip) { _ in
            syncFromStatus()
        }
    }

    private var quickTab: some View {
        Form {
            Section(header: Text("Kết nối ESP32")) {
                HStack {
                    Circle()
                        .fill(client.isConnected ? Color.green : Color.red)
                        .frame(width: 10, height: 10)
                    TextField("http://ledmatrix.local", text: $client.baseUrlString)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                    Button("Kết nối") {
                        Task {
                            await client.fetchStatus()
                            syncFromStatus()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }

                if !client.discoveredHosts.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(client.discoveredHosts, id: \.self) { host in
                                Button(host) {
                                    client.baseUrlString = host
                                    Task { await client.fetchStatus() }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }

            Section(header: Text("Nguồn & Độ sáng an toàn (\(Int(brightness)) / 150)")) {
                Toggle("Bật màn hình LED", isOn: Binding(
                    get: { client.status.powerOn },
                    set: { v in Task { await client.postSettings(["powerOn": v ? "1" : "0"]) } }
                ))

                Slider(value: $brightness, in: 5...150, step: 1) {
                    Text("Độ sáng")
                } onEditingChanged: { editing in
                    if !editing {
                        Task { await client.postSettings(["brightness": "\(Int(brightness))"]) }
                    }
                }
            }

            Section(header: Text("Chế độ hiển thị (128 × 32)")) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                    ForEach(LedConstants.modeNames, id: \.0) { item in
                        let id = item.0
                        let title = item.1
                        let sub = item.2
                        Button {
                            Task { await client.postSettings(["mode": "\(id)"]) }
                        } label: {
                            VStack(spacing: 4) {
                                Text(title).font(.subheadline.bold())
                                Text(sub).font(.caption2).foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(client.status.mode == id ? Color.blue.opacity(0.28) : Color(UIColor.tertiarySystemBackground))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(client.status.mode == id ? Color.blue : Color.gray.opacity(0.3), lineWidth: 1.5)
                            )
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }

            Section(header: Text("Trạng thái hệ thống")) {
                rowStat("Mạng Wi-Fi", client.status.ssid.isEmpty ? "-" : "\(client.status.ssid) (\(client.status.rssi) dBm)")
                rowStat("Địa chỉ IP", client.status.ip.isEmpty ? "-" : client.status.ip)
                rowStat("Heap trống", "\(client.status.freeHeap) bytes")
                rowStat("Flash LittleFS", "\(client.status.fsUsed / 1024) / \(client.status.fsTotal / 1024) KB")
            }
        }
        .navigationTitle("LED Matrix Studio v2")
    }

    private var textAndIconTab: some View {
        Form {
            Section(header: Text("Nội dung chữ")) {
                Toggle("Chế độ 2 dòng", isOn: $twoLineMode)
                if twoLineMode {
                    TextField("Tiêu đề trên (tĩnh)", text: $topText)
                    Toggle("Kèm icon cây thông Noel 🎄", isOn: $topTreeIcon)
                }
                TextField("Nội dung chữ chính", text: $mainText)

                Picker("Cỡ chữ", selection: $textSize) {
                    Text("Nhỏ (1)").tag(1)
                    Text("Vừa (2)").tag(2)
                    Text("To (3)").tag(3)
                }
                Picker("Chuyển động", selection: $textMotion) {
                    Text("Chạy ngang").tag(0)
                    Text("Ping-Pong").tag(1)
                    Text("Căn giữa tĩnh").tag(2)
                }

                VStack(alignment: .leading) {
                    Text("Tốc độ dịch: \(Int(textSpeed)) ms (nhỏ = nhanh)")
                        .font(.caption)
                    Slider(value: $textSpeed, in: 14...90, step: 1)
                }
            }

            Section(header: Text("Màu sắc & Hiệu ứng nền")) {
                Picker("Bảng màu", selection: $colorPalette) {
                    ForEach(LedConstants.palettes, id: \.0) { item in
                        Text(item.1).tag(item.0)
                    }
                }
                if colorPalette == 6 {
                    ColorPicker("Màu tùy chọn", selection: $customColor, supportsOpacity: false)
                }
                Picker("Hiệu ứng nền", selection: $bgEffect) {
                    ForEach(LedConstants.bgEffects, id: \.0) { item in
                        Text(item.1).tag(item.0)
                    }
                }
                if bgEffect == 8 {
                    Picker("Kiểu hạt tích tụ", selection: $pileType) {
                        ForEach(LedConstants.pileTypes, id: \.0) { item in
                            Text(item.1).tag(item.0)
                        }
                    }
                    VStack(alignment: .leading) {
                        Text("Tốc độ rơi: \(Int(snowSpeed)) / 10").font(.caption)
                        Slider(value: $snowSpeed, in: 1...10, step: 1)
                    }
                }

                Button("Lưu & Áp dụng ngay") {
                    Task {
                        await client.postSettings([
                            "twoLineMode": twoLineMode ? "1" : "0",
                            "topText": topText,
                            "topTreeIcon": topTreeIcon ? "1" : "0",
                            "mainText": mainText,
                            "textSize": "\(textSize)",
                            "textSpeed": "\(Int(textSpeed))",
                            "textMotion": "\(textMotion)",
                            "colorPalette": "\(colorPalette)",
                            "customColor": hexFromColor(customColor),
                            "bgEffect": "\(bgEffect)",
                            "pileType": "\(pileType)",
                            "snowSpeed": "\(Int(snowSpeed))",
                        ])
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            Section(header: Text("13 Icon tích hợp sẵn (Chế độ Chia khung)")) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                    ForEach(0..<LedConstants.builtinIcons.count, id: \.self) { idx in
                        Button(LedConstants.builtinIcons[idx]) {
                            Task {
                                await client.postSettings([
                                    "builtinIcon": "\(idx)",
                                    "customIconPath": "",
                                    "mode": "0"
                                ])
                            }
                        }
                        .buttonStyle(.bordered)
                        .tint(client.status.builtinIcon == idx && client.status.customIconPath.isEmpty ? .blue : .gray)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("Chữ, Màu & Icon")
    }

    private var systemTab: some View {
        Form {
            Section(header: Text("Playlist tự động")) {
                Stepper("Mỗi cảnh: \(playlistSec) giây", value: $playlistSec, in: 4...300, step: 2)
                Button("Lưu & Bật Playlist") {
                    Task {
                        await client.postSettings(["playlistSec": "\(playlistSec)", "mode": "5"])
                    }
                }
                .buttonStyle(.borderedProminent)
                Button("Chuyển sang Đồng hồ NTP") {
                    Task { await client.postSettings(["mode": "4"]) }
                }
            }

            Section(header: Text("Cấu hình Wi-Fi ESP32")) {
                Button("Quét Wi-Fi xung quanh") {
                    Task { await client.scanWifi() }
                }
                .disabled(client.isBusy)

                ForEach(client.wifiNetworks) { net in
                    Button {
                        wifiSsid = net.ssid
                    } label: {
                        HStack {
                            Text(net.ssid)
                            Spacer()
                            Text("\(net.rssi) dBm").foregroundColor(.secondary)
                        }
                    }
                }

                TextField("Tên mạng Wi-Fi (SSID)", text: $wifiSsid)
                SecureField("Mật khẩu Wi-Fi", text: $wifiPass)
                Button("Lưu Wi-Fi & Khởi động lại ESP32") {
                    Task {
                        await client.postSettings(["wifiSsid": wifiSsid, "wifiPass": wifiPass], quiet: true)
                        await client.rebootEsp()
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            Section {
                Button("Khởi động lại ESP32", role: .destructive) {
                    Task { await client.rebootEsp() }
                }
            }
        }
        .navigationTitle("Playlist & Wi-Fi")
    }

    private func rowStat(_ label: String, _ val: String) -> some View {
        HStack {
            Text(label).foregroundColor(.secondary)
            Spacer()
            Text(val).bold()
        }
    }
}

import Foundation
import Network

@MainActor
final class LedClient: ObservableObject {
    @Published var baseUrlString: String {
        didSet { UserDefaults.standard.set(baseUrlString, forKey: "ledmatrix_base_url") }
    }
    @Published var status = LedStatus()
    @Published var files: [LedMediaFile] = []
    @Published var wifiNetworks: [WifiNetwork] = []
    @Published var discoveredHosts: [String] = []
    @Published var isConnected = false
    @Published var isBusy = false
    @Published var toastMessage: String?

    private var browser: NWBrowser?

    init() {
        self.baseUrlString = UserDefaults.standard.string(forKey: "ledmatrix_base_url") ?? "http://ledmatrix.local"
    }

    private func normalizedBaseURL() -> URL? {
        var s = baseUrlString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.hasPrefix("http://") && !s.hasPrefix("https://") {
            s = "http://" + s
        }
        while s.hasSuffix("/") { s.removeLast() }
        return URL(string: s)
    }

    func showToast(_ msg: String) {
        toastMessage = msg
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if self.toastMessage == msg {
                self.toastMessage = nil
            }
        }
    }

    func startDiscovery() {
        browser?.cancel()
        discoveredHosts.removeAll()
        let params = NWParameters()
        let newBrowser = NWBrowser(for: .bonjour(type: "_http._tcp", domain: "local."), using: params)
        newBrowser.browseResultsChangedHandler = { [weak self] results, _ in
            Task { @MainActor in
                guard let self = self else { return }
                var hosts: [String] = []
                for r in results {
                    if case let .service(name, _, domain, _) = r.endpoint {
                        let lower = name.lowercased()
                        let host = "\(name).\(domain)".trimmingCharacters(in: CharacterSet(charactersIn: "."))
                        if lower.contains("led") || lower.contains("matrix") {
                            hosts.insert("http://\(host)", at: 0)
                        } else {
                            hosts.append("http://\(host)")
                        }
                    }
                }
                self.discoveredHosts = Array(Set(hosts)).sorted()
            }
        }
        newBrowser.start(queue: .global(qos: .utility))
        browser = newBrowser
    }

    func fetchStatus() async {
        guard let base = normalizedBaseURL() else { return }
        var req = URLRequest(url: base.appendingPathComponent("api/status"))
        req.timeoutInterval = 4
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
                isConnected = false
                return
            }
            status = try JSONDecoder().decode(LedStatus.self, from: data)
            isConnected = true
        } catch {
            isConnected = false
        }
    }

    func postSettings(_ params: [String: String], quiet: Bool = false) async {
        guard let base = normalizedBaseURL() else { return }
        var req = URLRequest(url: base.appendingPathComponent("api/settings"))
        req.httpMethod = "POST"
        req.timeoutInterval = 5
        req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")

        var comps = URLComponents()
        comps.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)

        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            if (resp as? HTTPURLResponse)?.statusCode == 200 {
                if !quiet { showToast("Đã áp dụng lên bảng LED!") }
                await fetchStatus()
            } else {
                showToast("ESP32 trả về lỗi khi lưu")
            }
        } catch {
            showToast("Không kết nối được ESP32")
        }
    }

    func fetchFiles() async {
        guard let base = normalizedBaseURL() else { return }
        var req = URLRequest(url: base.appendingPathComponent("api/files"))
        req.timeoutInterval = 5
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            if (resp as? HTTPURLResponse)?.statusCode == 200 {
                files = try JSONDecoder().decode([LedMediaFile].self, from: data)
            }
        } catch {}
    }

    func deleteFile(path: String) async {
        guard let base = normalizedBaseURL(),
              var comps = URLComponents(url: base.appendingPathComponent("api/files"), resolvingAgainstBaseURL: false) else { return }
        comps.queryItems = [URLQueryItem(name: "path", value: path)]
        guard let url = comps.url else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.timeoutInterval = 5
        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            if (resp as? HTTPURLResponse)?.statusCode == 200 {
                showToast("Đã xóa \(path)")
                await fetchFiles()
                await fetchStatus()
            }
        } catch {
            showToast("Lỗi khi xóa file")
        }
    }

    func uploadMedia(type: String, filename: String, fileData: Data) async {
        guard let base = normalizedBaseURL(),
              var comps = URLComponents(url: base.appendingPathComponent("api/upload"), resolvingAgainstBaseURL: false) else { return }
        comps.queryItems = [URLQueryItem(name: "type", value: type)]
        guard let url = comps.url else { return }

        let boundary = "LedMatrixBoundary\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"
        let body = RustBridge.buildMultipartBody(fileData: fileData, filename: filename, boundary: boundary)

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        isBusy = true
        defer { isBusy = false }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            if (resp as? HTTPURLResponse)?.statusCode == 200 {
                showToast("Đã tải lên & hiển thị ngay!")
                await fetchStatus()
                await fetchFiles()
            } else {
                let errTxt = String(data: data, encoding: .utf8) ?? "Lỗi upload"
                showToast(errTxt)
            }
        } catch {
            showToast("Mất kết nối khi upload")
        }
    }

    func scanWifi() async {
        guard let base = normalizedBaseURL() else { return }
        isBusy = true
        defer { isBusy = false }
        var req = URLRequest(url: base.appendingPathComponent("api/wifi/scan"))
        req.timeoutInterval = 15
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            if (resp as? HTTPURLResponse)?.statusCode == 200 {
                wifiNetworks = try JSONDecoder().decode([WifiNetwork].self, from: data)
                showToast("Tìm thấy \(wifiNetworks.count) mạng Wi-Fi")
            }
        } catch {
            showToast("Lỗi quét Wi-Fi")
        }
    }

    func rebootEsp() async {
        guard let base = normalizedBaseURL() else { return }
        var req = URLRequest(url: base.appendingPathComponent("api/reboot"))
        req.httpMethod = "POST"
        req.timeoutInterval = 5
        _ = try? await URLSession.shared.data(for: req)
        showToast("Đang khởi động lại ESP32...")
    }
}

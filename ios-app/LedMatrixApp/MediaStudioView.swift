import SwiftUI
import PhotosUI

struct MediaStudioView: View {
    @EnvironmentObject var client: LedClient
    @State private var showPhotoPicker = false
    @State private var rawImageData: Data?
    @State private var selectedFileName = "photo.rgb565"
    @State private var targetType = "img"
    @State private var fitMode: UInt8 = 0
    @State private var gamma: Double = 1.2
    @State private var contrast: Double = 1.1
    @State private var converted: ConvertedLedImage?
    @State private var errorText: String?

    private func reprocess() {
        guard let raw = rawImageData else { return }
        let w: UInt16 = targetType == "icon" ? 32 : 128
        let h: UInt16 = 32
        switch RustBridge.convertImage(
            data: raw,
            targetW: w,
            targetH: h,
            fitMode: fitMode,
            gamma: Float(gamma),
            contrast: Float(contrast)
        ) {
        case .success(let res):
            converted = res
            errorText = nil
        case .failure(let err):
            errorText = err.localizedDescription
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Chuyển ảnh iPad → RGB565 (Rust Image Engine)")
                        .font(.headline)

                    HStack {
                        Picker("Mục tiêu", selection: $targetType) {
                            Text("Toàn màn (128×32)").tag("img")
                            Text("Icon (32×32)").tag("icon")
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: targetType) { _ in reprocess() }

                        Picker("Căn khung", selection: $fitMode) {
                            Text("Cover").tag(UInt8(0))
                            Text("Contain").tag(UInt8(1))
                            Text("Stretch").tag(UInt8(2))
                        }
                        .pickerStyle(.menu)
                        .onChange(of: fitMode) { _ in reprocess() }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Gamma LED: \(String(format: "%.1f", gamma))")
                            .font(.caption)
                        Slider(value: $gamma, in: 0.6...2.2, step: 0.1)
                            .onChange(of: gamma) { _ in reprocess() }

                        Text("Tương phản: \(String(format: "%.1f", contrast))")
                            .font(.caption)
                        Slider(value: $contrast, in: 0.6...1.8, step: 0.1)
                            .onChange(of: contrast) { _ in reprocess() }
                    }

                    if let preview = converted?.previewImage {
                        Image(uiImage: preview)
                            .resizable()
                            .interpolation(.none)
                            .aspectRatio(CGFloat(converted?.width ?? 128) / CGFloat(converted?.height ?? 32), contentMode: .fit)
                            .frame(maxHeight: 140)
                            .frame(maxWidth: .infinity)
                            .padding(8)
                            .background(Color.black)
                            .cornerRadius(8)
                    } else {
                        Text("Chọn 1 ảnh từ Thư viện ảnh iPad để xem trước trên lưới LED")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 90)
                            .background(Color.black.opacity(0.4))
                            .cornerRadius(8)
                    }

                    if let err = errorText {
                        Text(err).foregroundColor(.red).font(.caption)
                    }

                    HStack {
                        Button {
                            showPhotoPicker = true
                        } label: {
                            Label("Chọn ảnh iPad", systemImage: "photo.on.rectangle")
                        }
                        .buttonStyle(.bordered)

                        Spacer()

                        Button {
                            guard let data = converted?.rgb565Data else { return }
                            Task {
                                await client.uploadMedia(type: targetType, filename: selectedFileName, fileData: data)
                            }
                        } label: {
                            Label("Tải lên LED", systemImage: "arrow.up.circle.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(converted == nil || client.isBusy)
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                // LittleFS file list
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Kho Media trong ESP32 Flash")
                            .font(.headline)
                        Spacer()
                        Button("Làm mới") {
                            Task { await client.fetchFiles() }
                        }
                        .buttonStyle(.bordered)
                    }

                    if client.files.isEmpty {
                        Text("Chưa có file hoặc chưa kết nối ESP32")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(client.files) { f in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(f.path).font(.subheadline).bold()
                                    Text("\(String(format: "%.1f", Double(f.size) / 1024.0)) KB")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Button("Phát") {
                                    Task {
                                        if f.path.hasPrefix("/gifs/") {
                                            await client.postSettings(["activeGifPath": f.path, "mode": "2"])
                                        } else if f.path.hasPrefix("/imgs/") {
                                            await client.postSettings(["activeImgPath": f.path, "mode": "3"])
                                        } else {
                                            await client.postSettings(["customIconPath": f.path, "mode": "0"])
                                        }
                                    }
                                }
                                .buttonStyle(.bordered)
                                Button("Xóa") {
                                    Task { await client.deleteFile(path: f.path) }
                                }
                                .buttonStyle(.bordered)
                                .tint(.red)
                            }
                            .padding(.vertical, 4)
                            Divider()
                        }
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)
            }
            .padding()
        }
        .navigationTitle("Studio Ảnh & Kho Media")
        .sheet(isPresented: $showPhotoPicker) {
            PhotoPicker { data, name in
                rawImageData = data
                selectedFileName = name
                reprocess()
            }
        }
        .task {
            await client.fetchFiles()
        }
    }
}

struct PhotoPicker: UIViewControllerRepresentable {
    var onPick: (Data, String) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onPick: (Data, String) -> Void
        init(onPick: @escaping (Data, String) -> Void) { self.onPick = onPick }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider,
                  provider.canLoadObject(ofClass: UIImage.self) else { return }
            provider.loadDataRepresentation(forTypeIdentifier: "public.image") { data, _ in
                guard let data = data else { return }
                let name = (provider.suggestedName ?? "ipad_img") + ".rgb565"
                DispatchQueue.main.async {
                    self.onPick(data, name)
                }
            }
        }
    }
}

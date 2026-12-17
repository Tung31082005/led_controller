import SwiftUI

struct PixelEditorView: View {
    @EnvironmentObject var client: LedClient
    @StateObject private var fullCanvas = RustPixelCanvasWrapper(width: 128, height: 32)
    @StateObject private var iconCanvas = RustPixelCanvasWrapper(width: 32, height: 32)

    @State private var targetType: String = "img" // "img" (128x32) or "icon" (32x32)
    @State private var brushColor: Color = .cyan
    @State private var isEraser = false
    @State private var fileName = "pixel_art.rgb565"
    @State private var didSnapshotDrag = false

    private let quickPalette: [Color] = [
        .red, .orange, .yellow, .green, .cyan, .blue, .purple, .pink, .white
    ]

    private var activeCanvas: RustPixelCanvasWrapper {
        targetType == "img" ? fullCanvas : iconCanvas
    }

    private func currentRgb() -> (UInt8, UInt8, UInt8) {
        if isEraser { return (0, 0, 0) }
        let uiColor = UIColor(brushColor)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (
            UInt8(max(0, min(255, Int((r * 255).rounded())))),
            UInt8(max(0, min(255, Int((g * 255).rounded())))),
            UInt8(max(0, min(255, Int((b * 255).rounded()))))
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Picker("Khung vẽ", selection: $targetType) {
                        Text("Toàn màn (128×32)").tag("img")
                        Text("Icon (32×32)").tag("icon")
                    }
                    .pickerStyle(.segmented)

                    Button("Hoàn tác") {
                        activeCanvas.undo()
                    }
                    .buttonStyle(.bordered)

                    Button("Xóa hết") {
                        activeCanvas.clear()
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }

                // Touch-friendly Pixel Art Canvas powered by Rust
                GeometryReader { geo in
                    let aspect = CGFloat(activeCanvas.width) / CGFloat(activeCanvas.height)
                    let drawW = geo.size.width
                    let drawH = min(drawW / aspect, 300)
                    let actualW = drawH * aspect

                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.black)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                            )

                        if let img = activeCanvas.previewImage {
                            Image(uiImage: img)
                                .resizable()
                                .interpolation(.none)
                                .frame(width: actualW, height: drawH)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    .frame(width: actualW, height: drawH)
                    .frame(maxWidth: .infinity)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                if !didSnapshotDrag {
                                    activeCanvas.snapshot()
                                    didSnapshotDrag = true
                                }
                                let startX = (geo.size.width - actualW) / 2
                                let localX = value.location.x - startX
                                let localY = value.location.y
                                let px = Int((localX / actualW) * CGFloat(activeCanvas.width))
                                let py = Int((localY / drawH) * CGFloat(activeCanvas.height))
                                let (r, g, b) = currentRgb()
                                activeCanvas.setPixel(x: px, y: py, r: r, g: g, b: b)
                            }
                            .onEnded { _ in
                                didSnapshotDrag = false
                            }
                    )
                }
                .frame(height: targetType == "img" ? 200 : 280)

                // Color bar
                HStack(spacing: 10) {
                    ForEach(0..<quickPalette.count, id: \.self) { idx in
                        let col = quickPalette[idx]
                        Circle()
                            .fill(col)
                            .frame(width: 28, height: 28)
                            .overlay(
                                Circle().stroke(Color.white, lineWidth: (!isEraser && brushColor == col) ? 2.5 : 0)
                            )
                            .onTapGesture {
                                isEraser = false
                                brushColor = col
                            }
                    }

                    ColorPicker("", selection: $brushColor, supportsOpacity: false)
                        .labelsHidden()
                        .onChange(of: brushColor) { _ in isEraser = false }

                    Spacer()

                    Toggle("Tẩy", isOn: $isEraser)
                        .toggleStyle(.button)
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                HStack {
                    TextField("Tên file .rgb565", text: $fileName)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        let data = activeCanvas.exportRgb565()
                        Task {
                            await client.uploadMedia(type: targetType, filename: fileName, fileData: data)
                        }
                    } label: {
                        Label("Gửi lên bảng LED", systemImage: "paperplane.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(client.isBusy)
                }
            }
            .padding()
        }
        .navigationTitle("Vẽ Pixel Art (Rust)")
    }
}

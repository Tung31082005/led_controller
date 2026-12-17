import SwiftUI

@main
struct LedMatrixApp: App {
    @StateObject private var client = LedClient()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(client)
                .preferredColorScheme(.dark)
        }
    }
}

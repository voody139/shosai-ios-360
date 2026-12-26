import SwiftUI

@main
struct ShosAIApp: App {
    @StateObject private var store = ShosStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}

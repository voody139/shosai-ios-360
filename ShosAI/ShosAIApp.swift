import SwiftUI

@main
struct ShosAIApp: App {
    @StateObject private var store = ShosStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(colorScheme)
        }
    }

    private var colorScheme: ColorScheme? {
        switch store.themeMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

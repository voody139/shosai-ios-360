import SwiftUI
import UIKit

struct RootView: View {
    @EnvironmentObject private var store: ShosStore
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            AgentView()
                .tabItem { Label("Чат", systemImage: "bubble.left.fill") }
                .tag(0)
            SandboxView()
                .tabItem { Label("Песочница", systemImage: "shippingbox.fill") }
                .tag(1)
            HistoryView()
                .tabItem { Label("История", systemImage: "clock.fill") }
                .tag(2)
            SettingsView()
                .tabItem { Label("Настройки", systemImage: "gearshape.fill") }
                .tag(3)
        }
        .tint(ShosPalette.text)
        .onAppear { configureAppearance() }
    }

    private func configureAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(red: 0.035, green: 0.035, blue: 0.04, alpha: 1)
        appearance.shadowColor = UIColor.white.withAlphaComponent(0.08)
        UITabBar.appearance().standardAppearance = appearance
        if #available(iOS 15.0, *) {
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }
}

import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: ShosStore
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            AgentView()
                .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(0)
            SessionsView()
                .tabItem { Label("Sessions", systemImage: "list.bullet.rectangle") }
                .tag(1)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(2)
        }
        .tint(store.accentColor)
    }
}

import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        TabView(selection: $appState.activeTab) {
            ConversationsView()
                .tabItem {
                    Label("Чаты", systemImage: "bubble.left.and.bubble.right.fill")
                }
                .tag(AppState.Tab.conversations)

            ContactsView()
                .tabItem {
                    Label("Контакты", systemImage: "person.2.fill")
                }
                .tag(AppState.Tab.contacts)

            SettingsView()
                .tabItem {
                    Label("Настройки", systemImage: "gearshape.fill")
                }
                .tag(AppState.Tab.settings)
        }
        .tint(Color.mtAccent)
        .background(Color.mtBackground)
    }
}

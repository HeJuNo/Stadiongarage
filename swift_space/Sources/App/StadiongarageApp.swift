import SwiftUI
import BackgroundTasks

@main
struct StadiongarageApp: App {
    @State private var app = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .task { await app.bootstrap() }
        }
        .backgroundTask(.appRefresh(ParkingSessionLogStore.backgroundTaskID)) {
            await app.handleBackgroundRefresh()
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = ProcessInfo.processInfo.arguments.contains("-tabDashboard") ? 1 : 0

    var body: some View {
        TabView(selection: $tab) {
            GaragesView()
                .tabItem { Label("Garagen", systemImage: "map") }
                .tag(0)
            AuthGate { DashboardView() }
                .tabItem { Label("Übersicht", systemImage: "house") }
                .tag(1)
            AuthGate { VehiclesView() }
                .tabItem { Label("Fahrzeuge", systemImage: "car") }
                .tag(2)
            AuthGate { BillingView() }
                .tabItem { Label("Rechnungen", systemImage: "doc.text") }
                .tag(3)
            AccountView()
                .tabItem { Label("Konto", systemImage: "person.crop.circle") }
                .tag(4)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await app.syncParkingSessions() }
            } else if phase == .background {
                app.scheduleParkingBackgroundRefresh()
            }
        }
    }
}

/// Zeigt den Inhalt nur angemeldet, sonst den Login.
struct AuthGate<Content: View>: View {
    @Environment(AppState.self) private var app
    @ViewBuilder var content: () -> Content

    var body: some View {
        if app.isCheckingSession {
            ProgressView()
        } else if app.isLoggedIn {
            content()
        } else {
            NavigationStack { LoginView() }
        }
    }
}

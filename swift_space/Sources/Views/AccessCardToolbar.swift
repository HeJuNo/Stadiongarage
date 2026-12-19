import SwiftUI

/// Dauerkarten-Zugang oben links in der Navigationsleiste als natives Toolbar-Symbol.
/// Tippen öffnet die Zutrittskarte im Vollbild. Erscheint nur, wenn ein Vertrag einen QR-Code hat.
struct AccessCardToolbar: ViewModifier {
    @Environment(AppState.self) private var app
    @State private var showCard = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if !app.accessContracts.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showCard = true } label: {
                            Image(systemName: "qrcode")
                        }
                        .accessibilityLabel("Dauerkarte")
                    }
                }
            }
            .sheet(isPresented: $showCard) { AccessCardView(contracts: app.accessContracts) }
    }
}

extension View {
    func accessCardToolbar() -> some View { modifier(AccessCardToolbar()) }
}

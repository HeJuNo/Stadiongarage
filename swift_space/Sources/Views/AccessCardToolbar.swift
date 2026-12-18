import SwiftUI

/// Kleines QR-Vorschaubild der Dauerkarte oben links in der Navigationsleiste.
/// Tippen öffnet die Zutrittskarte im Vollbild. Erscheint nur, wenn ein Vertrag einen QR-Code hat.
struct AccessCardToolbar: ViewModifier {
    @Environment(AppState.self) private var app
    @State private var showCard = false
    @State private var thumb: UIImage?

    func body(content: Content) -> some View {
        content
            .toolbar {
                if !app.accessContracts.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showCard = true } label: {
                            Group {
                                if let thumb {
                                    Image(uiImage: thumb).interpolation(.none).resizable().scaledToFit()
                                        .padding(3)
                                        .background(.white, in: RoundedRectangle(cornerRadius: 6))
                                } else {
                                    Image(systemName: "qrcode").font(.title3)
                                }
                            }
                            .frame(width: 34, height: 34)
                        }
                        .accessibilityLabel("Dauerkarte")
                    }
                }
            }
            .sheet(isPresented: $showCard) { AccessCardView(contracts: app.accessContracts) }
            .task(id: app.accessContracts.first?.qr_src) {
                thumb = Self.inlineImage(app.accessContracts.first?.qr_src)
            }
    }

    /// Dekodiert nur inline eingebettete PNG/Base64-QR-Codes; URL-/SVG-Quellen zeigen das Symbol,
    /// die große Karte in `AccessCardView` kann alle Formate.
    private static func inlineImage(_ raw: String?) -> UIImage? {
        guard let raw else { return nil }
        let src = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if src.hasPrefix("data:"), let comma = src.firstIndex(of: ",") {
            let head = String(src[..<comma])
            guard head.contains("base64") else { return nil }
            let body = String(src[src.index(after: comma)...])
            guard let data = Data(base64Encoded: body, options: .ignoreUnknownCharacters) else { return nil }
            return UIImage(data: data)
        }
        guard let data = Data(base64Encoded: src, options: .ignoreUnknownCharacters) else { return nil }
        return UIImage(data: data)
    }
}

extension View {
    func accessCardToolbar() -> some View { modifier(AccessCardToolbar()) }
}

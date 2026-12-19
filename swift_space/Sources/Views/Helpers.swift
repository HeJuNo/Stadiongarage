import SwiftUI
import SafariServices
import CoreImage.CIFilterBuiltins

// MARK: - Safari

struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}

struct IdentifiableURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

// MARK: - QR-Code (nur für Demo-Modus; live liefert der Server ein PNG)

enum QRCode {
    static func png(for text: String) -> Data? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        f.correctionLevel = "M"
        guard let img = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)) else { return nil }
        let ctx = CIContext()
        guard let cg = ctx.createCGImage(img, from: img.extent) else { return nil }
        return UIImage(cgImage: cg).pngData()
    }
}

// MARK: - Laden mit Fehleranzeige

enum Loadable<T> {
    case loading, loaded(T), failed(String)
}

struct LoadableView<T, Content: View>: View {
    let state: Loadable<T>
    let retry: () async -> Void
    @ViewBuilder let content: (T) -> Content

    var body: some View {
        switch state {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let msg):
            ContentUnavailableView {
                Label("Fehler", systemImage: "exclamationmark.triangle")
            } description: {
                Text(msg)
            } actions: {
                Button("Erneut versuchen") { Task { await retry() } }
                    .buttonStyle(.borderedProminent)
            }
        case .loaded(let v):
            content(v)
        }
    }
}

// MARK: - Formatierung

extension Date {
    var dateDE: String { formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().locale(Locale(identifier: "de_AT"))) }
    var dateTimeDE: String {
        formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().hour().minute().locale(Locale(identifier: "de_AT")))
    }
}

func durationText(_ seconds: Int) -> String {
    let h = seconds / 3600, m = (seconds % 3600) / 60
    return h > 0 ? "\(h) h \(m) min" : "\(m) min"
}

func parkingTypeText(_ type: String?) -> String? {
    switch type {
    case "contract": "Parken mit Dauerparkvertrag"
    case "ppu", "pay_per_use": "Parken nach Zeit"
    case "reservation": "Reservierung"
    default: type
    }
}

func parkingTypeColor(_ type: String?) -> Color { type == "contract" ? .green : .accentColor }

/// Kennzeichen-Optik
struct PlateBadge: View {
    let plate: LicensePlate
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 26
    @ScaledMetric(relativeTo: .caption2) private var flagWidth: CGFloat = 20
    var body: some View {
        HStack(spacing: 0) {
            Text(plate.license_plate_country)
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .frame(width: flagWidth)
                .frame(maxHeight: .infinity)
                .background(Color.blue)
            Text(plate.display)
                .font(.system(.subheadline, design: .monospaced).bold())
                .padding(.horizontal, 8)
        }
        .fixedSize()
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kennzeichen \(plate.display), Land \(plate.license_plate_country)")
        .background(Color.white)
        .foregroundStyle(.black)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(.black.opacity(0.7), lineWidth: 1))
    }
}

struct ProviderLogo: View {
    @Environment(AppState.self) private var app
    var height: CGFloat = 44
    var body: some View {
        AsyncImage(url: app.provider?.logoURL) { img in
            img.resizable().scaledToFit()
        } placeholder: {
            Image(systemName: "parkingsign.circle.fill").resizable().scaledToFit().foregroundStyle(.tint)
        }
        .frame(height: height)
    }
}

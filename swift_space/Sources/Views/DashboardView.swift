import SwiftUI
import WebKit

struct CardRequest: Identifiable { let id = UUID(); let contracts: [GarageContract] }

struct DashboardView: View {
    @Environment(AppState.self) private var app
    @State private var state: Loadable<DashboardData> = .loading
    @State private var terminate: GarageContract?
    @State private var editPlates: GarageContract?
    @State private var card: CardRequest?
    @State private var webURL: IdentifiableURL?

    var body: some View {
        NavigationStack {
            LoadableView(state: state, retry: load) { d in
                List {
                    // Sammel-Button nur sinnvoll, wenn mehrere Verträge einen Code haben
                    if (d.garage_contracts ?? []).filter({ $0.qr_src != nil }).count > 1 {
                        Section {
                            Button { card = CardRequest(contracts: d.garage_contracts ?? []) } label: {
                                Label("Alle Zugangscodes", systemImage: "qrcode")
                                    .font(.headline)
                            }
                        }
                    }

                    let costs = d.open_costs ?? []
                    Section("Offene Kosten") {
                        if costs.isEmpty || costs.allSatisfy({ $0.amount == 0 }) {
                            Text("Keine offenen Kosten").foregroundStyle(.secondary)
                        } else {
                            ForEach(costs, id: \.self) { c in
                                Text(c.formatted).font(.title2.bold())
                            }
                        }
                        if let pm = d.payment_method {
                            LabeledContent("Zahlungsmittel", value: paymentText(pm))
                        } else {
                            Button("Zahlungsmittel hinterlegen") { openPortal("billing") }
                        }
                    }

                    if let sessions = d.open_parking_sessions, !sessions.isEmpty {
                        Section("Aktuell geparkt") {
                            ForEach(sessions) { s in SessionRow(session: s) }
                        }
                    }

                    Section("Meine Verträge") {
                        let contracts = d.garage_contracts ?? []
                        if contracts.isEmpty { Text("Keine aktiven Verträge").foregroundStyle(.secondary) }
                        ForEach(contracts) { c in
                            ContractRow(contract: c, onEditPlates: { editPlates = c },
                                        onShowCode: { card = CardRequest(contracts: [c]) })
                                .swipeActions {
                                    if c.end == nil {
                                        Button("Kündigen", role: .destructive) { terminate = c }
                                    }
                                }
                        }
                        Button { openPortal("contract/create") } label: {
                            Label("Neuen Vertrag buchen", systemImage: "plus.circle")
                        }
                    }

                    if let reqs = d.contract_requests, !reqs.isEmpty {
                        Section("Vertragsanfragen") {
                            ForEach(reqs) { r in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(r.name ?? "Anfrage").font(.headline)
                                        Spacer()
                                        Text(r.statusText).font(.caption.bold())
                                            .padding(.horizontal, 8).padding(.vertical, 3)
                                            .background(statusColor(r.status).opacity(0.15), in: Capsule())
                                            .foregroundStyle(statusColor(r.status))
                                    }
                                    if let g = r.garage?.name { Text(g).font(.subheadline).foregroundStyle(.secondary) }
                                    if let s = r.start { Text("Ab \(s.dateDE)").font(.caption).foregroundStyle(.secondary) }
                                }
                            }
                        }
                    }

                    Section {
                        LabeledContent("Pay-per-Use Kennzeichen", value: "\((d.pay_per_use_license_plates ?? []).filter { $0.pay_per_use_enabled != false }.count)")
                    } footer: {
                        Text("Mit Pay-per-Use öffnet sich die Schranke automatisch über Ihr Kennzeichen. Abgerechnet wird nach Parkdauer.")
                    }
                }
                .refreshable { await load() }
            }
            .navigationTitle("Übersicht")
            .accessCardToolbar()
            .sheet(item: $card) { AccessCardView(contracts: $0.contracts) }
            .sheet(item: $editPlates) { c in ContractPlatesSheet(contract: c) { await load() } }
            .sheet(item: $terminate) { c in TerminateSheet(contract: c) { await load() } }
            .sheet(item: $webURL) { SafariView(url: $0.url).ignoresSafeArea() }
        }
        .task { await load() }
    }

    private func load() async {
        do {
            let d = try await app.service.dashboard()
            state = .loaded(d)
            app.accessContracts = (d.garage_contracts ?? []).filter { !($0.qr_src ?? "").isEmpty }
            // Test-Hooks für Simulator-Screenshots
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-showPlates"), editPlates == nil { editPlates = d.garage_contracts?.first }
            if args.contains("-showCard"), card == nil { card = CardRequest(contracts: d.garage_contracts ?? []) }
        } catch { state = .failed(error.localizedDescription) }
    }

    private func openPortal(_ path: String) { webURL = .init(url: AppState.portalURL.appending(path: path)) }

    private func statusColor(_ s: String?) -> Color {
        switch s { case "declined": .red; case "waiting_list": .orange; default: .blue }
    }
}

func paymentText(_ pm: PaymentMethod) -> String {
    if let c = pm.card_summary { return "\(pm.brand?.capitalized ?? "Karte") •••• \(c)" }
    return pm.method_type == "sepa" ? "SEPA-Lastschrift" : (pm.method_type ?? "Hinterlegt")
}

struct SessionRow: View {
    let session: ParkingSession
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                if let p = session.license_plate { PlateBadge(plate: p) }
                Text(session.garage_name ?? "").font(.subheadline)
                if let s = session.start_time {
                    Text("Seit \(s.dateTimeDE)").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                if let p = session.price { Text(p.formatted).font(.headline) }
                if let start = session.start_time {
                    // Live mitlaufende Dauer
                    TimelineView(.periodic(from: .now, by: 30)) { ctx in
                        Text(durationText(Int(ctx.date.timeIntervalSince(start))))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Text(session.type == "contract" ? "Vertrag" : "Pay-per-Use")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

struct ContractRow: View {
    let contract: GarageContract
    var onEditPlates: (() -> Void)?
    var onShowCode: (() -> Void)?

    @ViewBuilder private var actions: some View {
        if let onShowCode, contract.qr_src != nil {
            Button(action: onShowCode) {
                Label("Zugangscode", systemImage: "qrcode").font(.subheadline).lineLimit(1).frame(maxWidth: .infinity)
            }
        }
        if let onEditPlates {
            Button(action: onEditPlates) {
                Label("Kennzeichen", systemImage: "car.2").font(.subheadline).lineLimit(1).frame(maxWidth: .infinity)
            }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(contract.name ?? "Vertrag").font(.headline)
                Spacer()
                if let p = contract.price { Text(p.formatted).font(.headline) }
            }
            if let g = contract.garage {
                Text([g.name, g.addressLine].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            HStack {
                if let s = contract.start { Text("Seit \(s.dateDE)") }
                if let e = contract.end { Text("· endet \(e.dateDE)").foregroundStyle(.orange) }
                if let n = contract.group_limit { Text("· \(n) \(n == 1 ? "Stellplatz" : "Stellplätze")") }
            }
            .font(.caption).foregroundStyle(.secondary)
            if let plates = contract.license_plates, !plates.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack { ForEach(plates) { PlateBadge(plate: $0) } }
                }
            }
            if onShowCode != nil || onEditPlates != nil {
                // Zwei gleich breite Aktionen; bei sehr großer Schrift untereinander
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions }
                    VStack(spacing: 8) { actions }
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
                .padding(.top, 4)
            }
            if let ref = contract.reference {
                Text("Referenz: \(ref)").font(.caption2.monospaced()).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct TerminateSheet: View {
    let contract: GarageContract
    let done: () async -> Void
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var end: Date = Calendar.current.date(byAdding: DateComponents(month: 1, day: -1),
                                                         to: Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: .now))!)!
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(contract.name ?? "Vertrag").font(.headline)
                    DatePicker("Vertragsende", selection: $end, in: Date.now..., displayedComponents: .date)
                } footer: {
                    Text("Kündigungsfrist: \(contract.notice_period_months ?? 0) Monat(e). Der Betreiber prüft das gewünschte Datum.")
                }
                if let error { Text(error).foregroundStyle(.red) }
                Button(role: .destructive) {
                    Task {
                        busy = true; defer { busy = false }
                        do {
                            try await app.service.terminateContract(id: contract.id, end: end)
                            await done(); dismiss()
                        } catch { self.error = error.localizedDescription }
                    }
                } label: { HStack { Spacer(); Text("Verbindlich kündigen").bold(); Spacer() } }
                .disabled(busy)
            }
            .navigationTitle("Vertrag kündigen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }
}

/// Zeigt den Zugangscode. Primär die QR-Codes der Verträge (`qr_src` im Dashboard);
/// nur wenn keiner vorhanden ist, wird die Tür-Öffner-Karte des Kontos geladen.
struct AccessCardView: View {
    enum Code { case image(UIImage), svg(String) }
    struct Card: Identifiable { let id = UUID(); let title: String; let code: Code }

    let contracts: [GarageContract]
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var state: Loadable<[Card]> = .loading
    @State private var oldBrightness: CGFloat = UIScreen.main.brightness

    var body: some View {
        NavigationStack {
            LoadableView(state: state, retry: load) { cards in
                ScrollView {
                    VStack(spacing: 28) {
                        ForEach(cards) { card in
                            VStack(spacing: 10) {
                                if cards.count > 1 || !card.title.isEmpty { Text(card.title).font(.headline) }
                                Group {
                                    switch card.code {
                                    case .image(let img):
                                        Image(uiImage: img).interpolation(.none).resizable().scaledToFit()
                                    case .svg(let html):
                                        SVGWebView(html: html)
                                    }
                                }
                                .aspectRatio(1, contentMode: .fit)
                                .padding()
                                .background(.white, in: RoundedRectangle(cornerRadius: 16))
                                .padding(.horizontal, 32)
                            }
                        }
                        Text("Halten Sie den Code an den Scanner bei Ein- oder Ausfahrt bzw. an der Fußgängertür.")
                            .multilineTextAlignment(.center)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal)
                    }
                    .padding(.vertical)
                }
            }
            .navigationTitle("Zutrittskarte")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fertig") { dismiss() } }
        }
        .task { await load() }
        .onAppear { oldBrightness = UIScreen.main.brightness; UIScreen.main.brightness = 1 }
        .onDisappear { UIScreen.main.brightness = oldBrightness }
    }

    private func load() async {
        var cards: [Card] = []
        var problems: [String] = []
        for c in contracts {
            guard let src = c.qr_src, !src.isEmpty else { continue }
            let title = [c.name, c.garage?.name].compactMap { $0 }.joined(separator: " · ")
            if let code = await decode(src) { cards.append(Card(title: title, code: code)) }
            else { problems.append("Format nicht lesbar: \(src.prefix(48))…") }
        }
        if !cards.isEmpty { state = .loaded(cards); return }
        if !problems.isEmpty { state = .failed(problems.joined(separator: "\n")); return }

        do {
            let data = try await app.service.accessCardPNG()
            if let img = UIImage(data: data) { state = .loaded([Card(title: "", code: .image(img))]) }
            else { state = .failed("Kein QR-Code verfügbar.") }
        } catch let e as APIError where e.statusCode == 403 || e.statusCode == 404 {
            let n = contracts.count
            state = .failed(n == 0 ? "Keine Verträge vorhanden."
                                   : "Der Server liefert für \(n == 1 ? "den Vertrag" : "die \(n) Verträge") keinen Zugangscode (Feld qr_src fehlt).")
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    /// `data:image/…;base64,…`, `data:image/svg+xml,…`, reines Base64 oder (ggf. relative) URL – URLs mit Token geladen.
    private func decode(_ raw: String) async -> Code? {
        let src = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var data: Data?
        var mime = "image/png"
        if src.hasPrefix("data:"), let comma = src.firstIndex(of: ",") {
            let head = String(src[src.startIndex..<comma])
            let body = String(src[src.index(after: comma)...])
            mime = head.dropFirst(5).split(separator: ";").first.map(String.init) ?? "image/png"
            data = head.contains("base64")
                ? Data(base64Encoded: body, options: .ignoreUnknownCharacters)
                : body.removingPercentEncoding.map { Data($0.utf8) }
        } else if src.hasPrefix("<svg") {
            data = Data(src.utf8); mime = "image/svg+xml"
        } else if src.hasPrefix("/") || src.hasPrefix("http") {
            data = try? await app.service.fetchData(path: src)
        } else {
            data = Data(base64Encoded: src, options: .ignoreUnknownCharacters)
        }
        guard let data else { return nil }
        if mime.contains("svg") || String(data: data.prefix(200), encoding: .utf8)?.contains("<svg") == true,
           let text = String(data: data, encoding: .utf8) { return .svg(text) }
        return UIImage(data: data).map { .image($0) }
    }
}

struct SVGWebView: UIViewRepresentable {
    let html: String
    func makeUIView(context: Context) -> WKWebView {
        let v = WKWebView()
        v.isOpaque = false; v.backgroundColor = .clear; v.scrollView.isScrollEnabled = false
        return v
    }
    func updateUIView(_ v: WKWebView, context: Context) {
        let page = "<html><head><meta name=viewport content='width=device-width,initial-scale=1'></head>"
            + "<body style='margin:0;display:flex;align-items:center;justify-content:center'>"
            + "<div style='width:100%'>\(html)</div><style>svg{width:100%;height:auto}</style></body></html>"
        v.loadHTMLString(page, baseURL: nil)
    }
}

import SwiftUI

struct DashboardView: View {
    @Environment(AppState.self) private var app
    @State private var state: Loadable<DashboardData> = .loading
    @State private var showCard = false
    @State private var terminate: GarageContract?
    @State private var webURL: IdentifiableURL?

    var body: some View {
        NavigationStack {
            LoadableView(state: state, retry: load) { d in
                List {
                    Section {
                        Button { showCard = true } label: {
                            Label("Zutrittskarte (QR-Code)", systemImage: "qrcode")
                                .font(.headline)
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
                            ContractRow(contract: c)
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
            .sheet(isPresented: $showCard) { AccessCardView() }
            .sheet(item: $terminate) { c in TerminateSheet(contract: c) { await load() } }
            .sheet(item: $webURL) { SafariView(url: $0.url).ignoresSafeArea() }
        }
        .task { await load() }
    }

    private func load() async {
        do { state = .loaded(try await app.service.dashboard()) }
        catch { state = .failed(error.localizedDescription) }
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

struct AccessCardView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var state: Loadable<UIImage> = .loading

    var body: some View {
        NavigationStack {
            LoadableView(state: state, retry: load) { img in
                VStack(spacing: 20) {
                    Image(uiImage: img)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .padding()
                        .background(.white, in: RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, 32)
                    Text("Halten Sie den Code an den Scanner bei Ein- oder Ausfahrt bzw. an der Fußgängertür.")
                        .multilineTextAlignment(.center)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)
                }
            }
            .navigationTitle("Zutrittskarte")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fertig") { dismiss() } }
        }
        .task { await load() }
        .onAppear { UIScreen.main.brightness = 1 }
    }

    private func load() async {
        do {
            let data = try await app.service.accessCardPNG()
            if let img = UIImage(data: data) { state = .loaded(img) }
            else { state = .failed("Kein QR-Code verfügbar.") }
        } catch let e as APIError where e.statusCode == 403 || e.statusCode == 404 {
            state = .failed("Für Ihr Konto ist keine Zutrittskarte freigeschaltet.")
        } catch {
            state = .failed(error.localizedDescription)
        }
    }
}

import SwiftUI

struct BillingView: View {
    @Environment(AppState.self) private var app
    @State private var state: Loadable<BillingData> = .loading
    @State private var webURL: IdentifiableURL?

    var body: some View {
        NavigationStack {
            LoadableView(state: state, retry: load) { b in
                List {
                    Section("Zahlung") {
                        ForEach(b.open_costs ?? [], id: \.self) { c in
                            LabeledContent("Offene Kosten", value: c.formatted)
                        }
                        if let pm = b.payment_method {
                            LabeledContent("Zahlungsmittel", value: paymentText(pm))
                        }
                        Button("Zahlungsmittel ändern") { webURL = .init(url: AppState.portalURL.appending(path: "billing")) }
                    }

                    if let unpaid = b.unpaid_parking_sessions, !unpaid.isEmpty {
                        Section("Noch nicht abgerechnete Parkvorgänge") {
                            ForEach(unpaid) { s in
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        if let p = s.license_plate { PlateBadge(plate: p) }
                                        if let e = s.entry_date_time, let x = s.exit_date_time {
                                            Text("\(e.dateTimeDE) – \(x.formatted(date: .omitted, time: .shortened))")
                                                .font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    if let p = s.price { Text(p.formatted) }
                                }
                            }
                        }
                    }

                    let invoices = (b.invoices ?? []) + (b.archived_invoices ?? [])
                    Section("Rechnungen") {
                        if invoices.isEmpty { Text("Noch keine Rechnungen").foregroundStyle(.secondary) }
                        ForEach(invoices) { inv in
                            Button { open(inv) } label: { InvoiceRow(invoice: inv) }
                                .tint(.primary)
                        }
                    }
                }
                .refreshable { await load() }
            }
            .navigationTitle("Rechnungen")
            .accessCardToolbar()
            .sheet(item: $webURL) { SafariView(url: $0.url).ignoresSafeArea() }
        }
        .task { await load() }
    }

    private func load() async {
        do {
            let b = try await app.service.billing()
            state = .loaded(b)
            await app.syncParkingSessions(billing: b)
        } catch { state = .failed(error.localizedDescription) }
    }

    private func open(_ inv: Invoice) {
        guard let s = inv.pdf_url, let url = URL(string: s, relativeTo: AppState.portalURL) else { return }
        webURL = .init(url: url.absoluteURL)
    }
}

struct InvoiceRow: View {
    let invoice: Invoice
    var body: some View {
        HStack {
            Image(systemName: invoice.invoice_type == "reversal" ? "arrow.uturn.backward.circle" : "doc.text")
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(invoice.invoice_number ?? "Rechnung").font(.subheadline.weight(.semibold))
                HStack(spacing: 4) {
                    if let d = invoice.invoice_date { Text(d.dateDE) }
                    Text("·")
                    Text(category)
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let c = invoice.costs { Text(c.formatted).font(.subheadline) }
                Text(invoice.statusText).font(.caption2.bold())
                    .foregroundStyle(statusColor)
            }
            if invoice.pdf_url != nil {
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
        }
    }

    private var statusColor: Color {
        switch invoice.status {
        case "cleared": .green
        case "open": .orange
        case "uncollectible": .red
        default: .secondary
        }
    }

    private var category: String {
        switch invoice.product_category {
        case "contract": "Vertrag"
        case "pay_per_use": "Pay-per-Use"
        case "reservation": "Reservierung"
        default: invoice.invoice_type == "reversal" ? "Storno" : "Rechnung"
        }
    }
}

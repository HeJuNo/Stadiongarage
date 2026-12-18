import SwiftUI

struct AccountView: View {
    @Environment(AppState.self) private var app
    @State private var customer: Customer?
    @State private var editing = false
    @State private var webURL: IdentifiableURL?

    var body: some View {
        NavigationStack {
            List {
                if app.isLoggedIn {
                    Section("Persönliche Daten") {
                        if let c = customer {
                            LabeledContent("Name", value: c.fullName.isEmpty ? "–" : c.fullName)
                            LabeledContent("E-Mail", value: c.email ?? "–")
                            if c.business == true, let firm = c.company_name { LabeledContent("Firma", value: firm) }
                            LabeledContent("Adresse", value: [c.address, [c.zip_code, c.city].compactMap { $0 }.joined(separator: " ")]
                                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
                            if let p = c.phonenumber { LabeledContent("Telefon", value: p) }
                            Button("Daten bearbeiten") { editing = true }
                        } else {
                            ProgressView()
                        }
                    }
                    Section {
                        Button("Abmelden", role: .destructive) { Task { await app.logout() } }
                    }
                }

                if let g = app.provider?.general_data {
                    Section("Kontakt Betreiber") {
                        if let n = g.primary_address?.name { Text(n).font(.headline) }
                        if let a = g.primary_address {
                            Text([a.address1, [a.zip_code, a.city].compactMap { $0 }.joined(separator: " ")]
                                .compactMap { $0 }.joined(separator: ", "))
                        }
                        if let p = g.contact_phone_number, let url = URL(string: "tel:" + p.filter { !$0.isWhitespace }) {
                            Link(destination: url) { Label(p, systemImage: "phone") }
                        }
                        if let e = g.contact_email, let url = URL(string: "mailto:\(e)") {
                            Link(destination: url) { Label(e, systemImage: "envelope") }
                        }
                        if let w = g.contact_website, let url = URL(string: w) {
                            Button { webURL = .init(url: url) } label: { Label("Website", systemImage: "globe") }
                        }
                    }
                }

                Section("Rechtliches") {
                    if let l = app.provider?.links?.terms_and_conditions, let u = l.url.flatMap(URL.init(string:)) {
                        Button(l.title ?? "Nutzungsbedingungen") { webURL = .init(url: u) }
                    }
                    if let l = app.provider?.links?.privacy_policy, let u = l.url.flatMap(URL.init(string:)) {
                        Button(l.title ?? "Datenschutz") { webURL = .init(url: u) }
                    }
                    Button("Impressum") { webURL = .init(url: AppState.portalURL.appending(path: "imprint")) }
                    Button("Web-Portal öffnen") { webURL = .init(url: AppState.portalURL) }
                }

                Section {
                    Toggle("Demo-Modus", isOn: Binding(get: { app.isDemo },
                                                       set: { on in Task { await app.setDemoMode(on) } }))
                } footer: {
                    Text("Im Demo-Modus werden Beispieldaten statt Ihres echten Kontos angezeigt.")
                }
            }
            .navigationTitle("Konto")
            .accessCardToolbar()
            .sheet(isPresented: $editing) {
                if let c = customer { EditCustomerSheet(customer: c) { customer = $0 } }
            }
            .sheet(item: $webURL) { SafariView(url: $0.url).ignoresSafeArea() }
            .task(id: app.isLoggedIn) {
                customer = app.isLoggedIn ? try? await app.service.customer() : nil
            }
        }
    }
}

struct EditCustomerSheet: View {
    @State var customer: Customer
    let saved: (Customer) -> Void
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Vorname", text: bind(\.first_name))
                    TextField("Nachname", text: bind(\.last_name))
                }
                Section {
                    Toggle("Geschäftskunde", isOn: Binding(get: { customer.business ?? false }, set: { customer.business = $0 }))
                    if customer.business == true {
                        TextField("Firma", text: bind(\.company_name))
                        TextField("UID-Nummer", text: bind(\.uid))
                    }
                }
                Section("Adresse") {
                    TextField("Straße und Hausnummer", text: bind(\.address))
                    TextField("PLZ", text: bind(\.zip_code)).keyboardType(.numberPad)
                    TextField("Ort", text: bind(\.city))
                }
                Section("Kontakt") {
                    TextField("Telefon", text: bind(\.phonenumber)).keyboardType(.phonePad)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Daten bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        Task {
                            do { try await app.service.updateCustomer(customer); saved(customer); dismiss() }
                            catch { self.error = error.localizedDescription }
                        }
                    }
                }
            }
        }
    }

    private func bind(_ kp: WritableKeyPath<Customer, String?>) -> Binding<String> {
        Binding(get: { customer[keyPath: kp] ?? "" }, set: { customer[keyPath: kp] = $0.isEmpty ? nil : $0 })
    }
}

import SwiftUI

struct LoginView: View {
    @Environment(AppState.self) private var app
    @State private var email = ""
    @State private var code = ""
    @State private var codeSent = false
    @State private var busy = false
    @State private var error: String?
    @State private var webURL: IdentifiableURL?
    @FocusState private var focus: Bool

    var body: some View {
        Form {
            Section {
                VStack(spacing: 12) {
                    ProviderLogo(height: 70)
                    Text("Serviceportal Stadiongarage")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            if !codeSent {
                Section {
                    TextField("E-Mail-Adresse", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus)
                } footer: {
                    Text("Wir senden Ihnen einen Anmeldecode per E-Mail.")
                }
                Section {
                    Button { Task { await sendCode() } } label: {
                        HStack { Spacer(); if busy { ProgressView() } else { Text("Code anfordern").bold() }; Spacer() }
                    }
                    .disabled(busy || !email.contains("@"))
                }
            } else {
                Section {
                    TextField("Code", text: $code)
                        .keyboardType(.asciiCapable)
                        .textContentType(.oneTimeCode)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.title2.monospaced())
                        .focused($focus)
                } header: {
                    Text("Code eingeben")
                } footer: {
                    Text(app.isDemo ? "Demo-Modus: beliebigen Code eingeben."
                                    : "Der Code wurde an \(email) gesendet.")
                }
                Section {
                    Button { Task { await confirm() } } label: {
                        HStack { Spacer(); if busy { ProgressView() } else { Text("Anmelden").bold() }; Spacer() }
                    }
                    .disabled(busy || code.count < 4)
                    Button("Andere E-Mail-Adresse") { codeSent = false; code = ""; error = nil }
                }
            }

            if let error {
                Section { Label(error, systemImage: "exclamationmark.circle").foregroundStyle(.red) }
            }

            Section {
                Button("Neu registrieren") { webURL = .init(url: AppState.portalURL.appending(path: "signup")) }
            } footer: {
                if app.isDemo { Text("Demo-Modus aktiv (unter „Konto“ umschaltbar).") }
            }
        }
        .navigationTitle("Anmelden")
        .sheet(item: $webURL) { SafariView(url: $0.url).ignoresSafeArea() }
        .onAppear { focus = true }
    }

    private func sendCode() async {
        busy = true; error = nil
        defer { busy = false }
        do {
            try await app.service.requestLoginCode(email: email.trimmingCharacters(in: .whitespaces))
            codeSent = true
            focus = true
        } catch { self.error = error.localizedDescription }
    }

    private func confirm() async {
        busy = true; error = nil
        defer { busy = false }
        do {
            try await app.service.confirmLoginCode(code.trimmingCharacters(in: .whitespaces))
            app.didLogin()
        } catch { self.error = error.localizedDescription }
    }
}

import SwiftUI

struct VehiclesView: View {
    @Environment(AppState.self) private var app
    @State private var state: Loadable<[Vehicle]> = .loading
    @State private var editing: Vehicle?
    @State private var adding = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            LoadableView(state: state, retry: load) { vehicles in
                List {
                    if vehicles.isEmpty {
                        ContentUnavailableView("Keine Fahrzeuge", systemImage: "car",
                                               description: Text("Fügen Sie ein Kennzeichen hinzu."))
                    }
                    ForEach(vehicles) { v in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                PlateBadge(plate: v.plate)
                                Spacer()
                                Toggle("Pay-per-Use", isOn: Binding(
                                    get: { v.pay_per_use_enabled ?? false },
                                    set: { on in Task { await toggle(v, on) } }))
                                .labelsHidden()
                            }
                            if let d = v.description, !d.isEmpty { Text(d).font(.subheadline) }
                            Text((v.pay_per_use_enabled ?? false) ? "Pay-per-Use aktiv" : "Pay-per-Use inaktiv")
                                .font(.caption).foregroundStyle(.secondary)
                            ForEach(v.garage_contracts ?? [], id: \.self) { c in
                                Label("\(c.name ?? "Vertrag") – \(c.garage?.name ?? "")", systemImage: "doc.plaintext")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                        .swipeActions {
                            Button("Löschen", role: .destructive) { Task { await delete(v) } }
                            Button("Bearbeiten") { editing = v }.tint(.blue)
                        }
                    }
                    if let error { Text(error).foregroundStyle(.red) }
                }
                .refreshable { await load() }
            }
            .navigationTitle("Fahrzeuge")
            .toolbar { Button { adding = true } label: { Image(systemName: "plus") } }
            .sheet(item: $editing) { v in EditVehicleSheet(vehicle: v) { await load() } }
            .sheet(isPresented: $adding) { AddVehicleSheet { await load() } }
        }
        .task { await load() }
    }

    private func load() async {
        do { state = .loaded(try await app.service.vehicles()) }
        catch { state = .failed(error.localizedDescription) }
    }

    private func toggle(_ v: Vehicle, _ on: Bool) async {
        do { try await app.service.setPayPerUse(plate: v.plate, enabled: on); error = nil }
        catch { self.error = error.localizedDescription }
        await load()
    }

    private func delete(_ v: Vehicle) async {
        do { try await app.service.deleteVehicle(id: v.id); error = nil }
        catch { self.error = error.localizedDescription }
        await load()
    }
}

struct EditVehicleSheet: View {
    let vehicle: Vehicle
    let done: () async -> Void
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                Section { PlateBadge(plate: vehicle.plate) }
                Section("Beschreibung") { TextField("z. B. Firmenwagen", text: $text) }
            }
            .navigationTitle("Fahrzeug")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        Task {
                            try? await app.service.updateVehicleDescription(id: vehicle.id, description: text)
                            await done(); dismiss()
                        }
                    }
                }
            }
        }
        .onAppear { text = vehicle.description ?? "" }
        .presentationDetents([.medium])
    }
}

struct AddVehicleSheet: View {
    let done: () async -> Void
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var country = "A"
    @State private var district = ""
    @State private var number = ""
    @State private var error: String?

    private let countries = [("A", "Österreich"), ("D", "Deutschland"), ("SLO", "Slowenien"), ("H", "Ungarn"),
                             ("I", "Italien"), ("CZ", "Tschechien"), ("SK", "Slowakei"), ("HR", "Kroatien"), ("CH", "Schweiz")]

    var body: some View {
        NavigationStack {
            Form {
                Picker("Land", selection: $country) {
                    ForEach(countries, id: \.0) { Text("\($0.1) (\($0.0))").tag($0.0) }
                }
                Section {
                    TextField("Bezirk (z. B. G)", text: $district)
                    TextField("Nummer (z. B. 123AB)", text: $number)
                } footer: {
                    Text("Das Kennzeichen wird für Pay-per-Use freigeschaltet – die Schranke öffnet automatisch.")
                }
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Kennzeichen hinzufügen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hinzufügen") { Task { await add() } }.disabled(number.isEmpty)
                }
            }
        }
    }

    private var plateString: String {
        let d = district.uppercased().filter { $0.isLetter || $0.isNumber }
        let n = number.uppercased().filter { $0.isLetter || $0.isNumber }
        return d.isEmpty ? n : "\(d):\(n)"
    }

    private func add() async {
        do {
            try await app.service.addPayPerUsePlate(LicensePlate(license_plate: plateString, license_plate_country: country))
            await done(); dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

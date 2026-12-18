import SwiftUI

struct VehiclesView: View {
    @Environment(AppState.self) private var app
    @State private var state: Loadable<[Vehicle]> = .loading
    @State private var editing: Vehicle?
    @State private var adding = false
    @State private var error: String?
    @State private var toDelete: Vehicle?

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
                            Button(role: .destructive) { toDelete = v } label: { Label("Löschen", systemImage: "trash") }
                            Button { editing = v } label: { Label("Bearbeiten", systemImage: "pencil") }.tint(.blue)
                        }
                        .contextMenu {
                            Button { editing = v } label: { Label("Beschreibung bearbeiten", systemImage: "pencil") }
                            Button(role: .destructive) { toDelete = v } label: { Label("Löschen", systemImage: "trash") }
                        }
                    }
                    if let error { Text(error).foregroundStyle(.red) }
                }
                .refreshable { await load() }
            }
            .navigationTitle("Fahrzeuge")
            .accessCardToolbar()
            .toolbar {
                Button { adding = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Kennzeichen hinzufügen")
            }
            .confirmationDialog("Kennzeichen löschen?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
                                titleVisibility: .visible, presenting: toDelete) { v in
                Button("\(v.plate.display) löschen", role: .destructive) { Task { await delete(v) } }
            } message: { _ in
                Text("Das Kennzeichen wird aus Ihrem Konto sowie allen Verträgen und Pay-per-Use entfernt.")
            }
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


    var body: some View {
        NavigationStack {
            Form {
                Picker("Land", selection: $country) {
                    ForEach(PlateEntry.countries, id: \.0) { Text("\($0.1) (\($0.0))").tag($0.0) }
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

    private var plateString: String { PlateEntry.plateString(district: district, number: number) }

    private func add() async {
        do {
            try await app.service.addPayPerUsePlate(LicensePlate(license_plate: plateString, license_plate_country: country))
            await done(); dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

import SwiftUI

/// Länder und Kennzeichen-Format, gemeinsam genutzt von „Fahrzeug hinzufügen“ und der Vertrags-Verwaltung.
enum PlateEntry {
    static let countries = [("A", "Österreich"), ("D", "Deutschland"), ("SLO", "Slowenien"), ("H", "Ungarn"),
                            ("I", "Italien"), ("CZ", "Tschechien"), ("SK", "Slowakei"), ("HR", "Kroatien"), ("CH", "Schweiz")]

    /// Portal-Format: „Bezirk:Nummer“, z. B. „G:121YK“.
    static func plateString(district: String, number: String) -> String {
        let d = district.uppercased().filter { $0.isLetter || $0.isNumber }
        let n = number.uppercased().filter { $0.isLetter || $0.isNumber }
        return d.isEmpty ? n : "\(d):\(n)"
    }
}

/// Kennzeichen eines Vertrags aktivieren/deaktivieren, neue hinzufügen und Kennzeichen löschen.
struct ContractPlatesSheet: View {
    let contract: GarageContract
    let done: () async -> Void
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    @State private var loading = true
    @State private var allPlates: [LicensePlate] = []
    @State private var active: Set<String> = []
    @State private var vehicleIDs: [String: String] = [:]   // plate.id -> Vehicle.id (für Löschen)
    @State private var adding = false
    @State private var country = "A"
    @State private var district = ""
    @State private var number = ""
    @State private var toDelete: LicensePlate?
    @State private var busy = false
    @State private var error: String?
    @State private var savedTick = 0

    private var limit: Int? { contract.group_limit }
    private var limitReached: Bool { limit.map { active.count >= $0 } ?? false }

    var body: some View {
        NavigationStack {
            Group {
                if loading { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
                else { form }
            }
            .navigationTitle(contract.name ?? "Vertrag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { Task { await save() } }.disabled(loading || busy)
                }
            }
            .confirmationDialog("Kennzeichen löschen?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
                                titleVisibility: .visible, presenting: toDelete) { p in
                Button("\(p.display) löschen", role: .destructive) { Task { await delete(p) } }
            } message: { _ in
                Text("Das Kennzeichen wird aus Ihrem Konto entfernt – auch aus anderen Verträgen und Pay-per-Use.")
            }
        }
        .task { await load() }
        .sensoryFeedback(.success, trigger: savedTick)
        .sensoryFeedback(.warning, trigger: error)
    }

    private var form: some View {
        Form {
            Section {
                ForEach(allPlates) { p in
                    let on = active.contains(p.id)
                    HStack {
                        PlateBadge(plate: p)
                        Spacer()
                        Toggle("Berechtigt: \(p.display)", isOn: Binding(
                            get: { on },
                            set: { v in if v { active.insert(p.id) } else { active.remove(p.id) } }))
                        .labelsHidden()
                        .disabled(!on && limitReached)
                    }
                    .swipeActions {
                        if vehicleIDs[p.id] != nil {
                            Button(role: .destructive) { toDelete = p } label: { Label("Löschen", systemImage: "trash") }
                        }
                    }
                }
                if allPlates.isEmpty { Text("Noch keine Kennzeichen").foregroundStyle(.secondary) }
            } header: {
                Text("Berechtigte Fahrzeuge")
            } footer: {
                if let limit {
                    Text("\(active.count) von \(limit) Stellplätzen belegt. Nach links wischen zum Löschen eines Kennzeichens.")
                }
            }

            Section("Neues Kennzeichen") {
                if adding {
                    Picker("Land", selection: $country) {
                        ForEach(PlateEntry.countries, id: \.0) { Text("\($0.1) (\($0.0))").tag($0.0) }
                    }
                    Group {
                        TextField("Bezirk (z. B. G)", text: $district)
                        TextField("Nummer (z. B. 121YK)", text: $number)
                    }
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    HStack {
                        Button("Abbrechen") { adding = false; district = ""; number = "" }
                        Spacer()
                        Button("Hinzufügen") { addPlate() }
                            .buttonStyle(.borderedProminent)
                            .disabled(number.filter { $0.isLetter || $0.isNumber }.isEmpty)
                    }
                    .buttonStyle(.borderless)
                } else {
                    Button { adding = true } label: { Label("Kennzeichen hinzufügen", systemImage: "plus.circle") }
                }
            }

            if let error { Section { Label(error, systemImage: "exclamationmark.circle").foregroundStyle(.red) } }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func load() async {
        do {
            let data = try await app.service.contractEditData(id: contract.id)
            let current = data.garage_contract.license_plates ?? contract.license_plates ?? []
            var all = data.license_plates ?? []
            for p in current where !all.contains(where: { $0.id == p.id }) { all.append(p) }
            allPlates = all
            active = Set(current.map(\.id))
            let vehicles = (try? await app.service.vehicles()) ?? []
            vehicleIDs = Dictionary(vehicles.map { ($0.plate.id, $0.id) }, uniquingKeysWith: { a, _ in a })
            loading = false
        } catch {
            self.error = error.localizedDescription
            loading = false
        }
    }

    private func addPlate() {
        let p = LicensePlate(license_plate: PlateEntry.plateString(district: district, number: number),
                             license_plate_country: country)
        if allPlates.contains(where: { $0.id == p.id }) {
            error = "Dieses Kennzeichen ist bereits vorhanden."; return
        }
        allPlates.append(p)
        if !limitReached { active.insert(p.id) }
        error = nil; adding = false; district = ""; number = ""
    }

    private func save() async {
        busy = true; defer { busy = false }
        do {
            try await app.service.updateContractPlates(id: contract.id, plates: allPlates.filter { active.contains($0.id) })
            savedTick += 1
            await done(); dismiss()
        } catch { self.error = error.localizedDescription }
    }

    private func delete(_ p: LicensePlate) async {
        guard let vid = vehicleIDs[p.id] else { return }
        do {
            try await app.service.deleteVehicle(id: vid)
            allPlates.removeAll { $0.id == p.id }
            active.remove(p.id)
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}

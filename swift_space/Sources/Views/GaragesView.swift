import SwiftUI
import MapKit

struct GaragesView: View {
    @Environment(AppState.self) private var app
    @State private var state: Loadable<[Garage]> = .loading
    @State private var camera: MapCameraPosition = .automatic
    @State private var selected: Garage?
    @State private var webURL: IdentifiableURL?

    var body: some View {
        NavigationStack {
            LoadableView(state: state, retry: load) { garages in
                VStack(spacing: 0) {
                    Map(position: $camera) {
                        ForEach(garages) { g in
                            if let loc = g.location {
                                Annotation(g.name, coordinate: .init(latitude: loc.latitude, longitude: loc.longitude)) {
                                    Button { selected = g } label: {
                                        Image(systemName: "parkingsign.circle.fill")
                                            .font(.title)
                                            .foregroundStyle(.white, Color.accentColor)
                                            .frame(minWidth: 44, minHeight: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .accessibilityLabel("\(g.name), Details anzeigen")
                                }
                            }
                        }
                    }
                    .frame(height: 260)

                    List {
                        ForEach(garages) { g in
                            Section {
                                ForEach(g.contract_templates ?? []) { t in
                                    ProductRow(template: t) { webURL = .init(url: AppState.portalURL.appending(path: "public/products")) }
                                }
                            } header: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(g.name).font(.headline).foregroundStyle(.primary)
                                    Text(g.addressLine).font(.subheadline)
                                }
                                .textCase(nil)
                                .padding(.vertical, 4)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Parkprodukte")
            .navigationBarTitleDisplayMode(.inline)
            .accessCardToolbar()
            .sheet(item: $selected) { g in GarageDetailSheet(garage: g) }
            .sheet(item: $webURL) { SafariView(url: $0.url).ignoresSafeArea() }
        }
        .task { await load() }
    }

    func load() async {
        do {
            let garages = try await app.service.products()
            if let loc = garages.compactMap(\.location).first {
                camera = .region(MKCoordinateRegion(center: .init(latitude: loc.latitude, longitude: loc.longitude),
                                                    latitudinalMeters: 1500, longitudinalMeters: 1500))
            }
            state = .loaded(garages)
        }
        catch { state = .failed(error.localizedDescription) }
    }
}

struct ProductRow: View {
    let template: ContractTemplate
    let book: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(template.name).font(.body.weight(.semibold))
                Spacer()
                Text(template.price.formatted).font(.body.weight(.semibold))
                Text("/ Monat").font(.caption).foregroundStyle(.secondary)
            }
            if let d = template.description, !d.isEmpty {
                Text(d).font(.subheadline).foregroundStyle(.secondary)
            }
            // Bricht bei großer Schrift auf mehrere Zeilen um statt abgeschnitten zu werden
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { facts }
                VStack(alignment: .leading, spacing: 4) { facts }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if template.bookable == "public" {
                Button(template.approval_required == true ? "Anfragen" : "Buchen", action: book)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }
}

extension ProductRow {
    @ViewBuilder var facts: some View {
        if let m = template.min_contract_period, m > 0 {
            Label("Mindestlaufzeit \(m) Mon.", systemImage: "calendar")
        }
        Label((template.termination_period ?? 0) == 0 ? "Monatlich kündbar"
              : "Kündigungsfrist \(template.termination_period!) Mon.", systemImage: "arrow.uturn.left")
        if template.approval_required == true {
            Label("Mit Freigabe", systemImage: "checkmark.seal")
        }
    }
}

struct GarageDetailSheet: View {
    let garage: Garage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(garage.addressLine)
                    if let loc = garage.location {
                        Button {
                            let item = MKMapItem(placemark: MKPlacemark(coordinate: .init(latitude: loc.latitude, longitude: loc.longitude)))
                            item.name = garage.name
                            item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
                        } label: {
                            Label("Route planen", systemImage: "arrow.triangle.turn.up.right.diamond")
                        }
                    }
                }
                Section("Produkte") {
                    ForEach(garage.contract_templates ?? []) { t in
                        LabeledContent(t.name, value: t.price.formatted)
                    }
                }
            }
            .navigationTitle(garage.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fertig") { dismiss() } }
        }
        .presentationDetents([.medium])
    }
}

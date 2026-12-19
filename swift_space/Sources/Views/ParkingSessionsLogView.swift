import SwiftUI

/// Liste des lokalen Parkvorgangs-Logs: laufende und beendete Vorgänge.
struct ParkingSessionsLogView: View {
    @Environment(AppState.self) private var app

    private var open: [LoggedParkingSession] {
        app.parkingLog.filter { !$0.ended }
            .sorted { ($0.startTime ?? .distantPast) > ($1.startTime ?? .distantPast) }
    }

    private var ended: [LoggedParkingSession] {
        app.parkingLog.filter { $0.ended }
            .sorted { ($0.endDate ?? .distantPast) > ($1.endDate ?? .distantPast) }
    }

    var body: some View {
        List {
            if app.parkingLog.isEmpty {
                ContentUnavailableView("Noch keine Parkvorgänge", systemImage: "parkingsign",
                                       description: Text("Laufende Parkvorgänge werden automatisch aufgezeichnet und nach der Ausfahrt hier abgelegt."))
            }
            if !open.isEmpty {
                Section("Laufend") {
                    ForEach(open) { LoggedSessionRow(session: $0) }
                }
            }
            if !ended.isEmpty {
                Section("Beendet") {
                    ForEach(ended) { LoggedSessionRow(session: $0) }
                }
            }
        }
        .navigationTitle("Parkvorgänge")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await app.syncParkingSessions() }
        .task { await app.syncParkingSessions() }
    }
}

struct LoggedSessionRow: View {
    let session: LoggedParkingSession

    private var typeText: String? { parkingTypeText(session.type) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "parkingsign.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.white, parkingTypeColor(session.type))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.garageName ?? "Parkvorgang").font(.headline)
                    if let typeText { Text(typeText).font(.subheadline).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    if let price = session.price { Text(price.formatted).font(.headline) }
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                        if session.ended {
                            if let d = session.elapsedSeconds { Text(durationText(d)) }
                        } else if let start = session.startTime {
                            TimelineView(.periodic(from: .now, by: 30)) { ctx in
                                Text(durationText(max(0, Int(ctx.date.timeIntervalSince(start)))))
                            }
                        } else if let d = session.elapsedSeconds {
                            Text(durationText(d))
                        }
                    }
                    .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if let plate = session.licensePlate { PlateBadge(plate: plate) }
            VStack(alignment: .leading, spacing: 2) {
                if let start = session.startTime { Text("Einfahrt: \(start.dateTimeDE)") }
                if session.ended {
                    if let exit = session.exitTime {
                        Text("Ausfahrt: \(exit.dateTimeDE)")
                    } else {
                        Text("Zuletzt gesehen: \(session.lastSeen.dateTimeDE)")
                    }
                }
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

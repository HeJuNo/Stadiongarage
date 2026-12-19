import Foundation

/// Lokal mitgeloggter Parkvorgang. Überlebt das Ende (und die Rechnungsstellung) des Vorgangs.
struct LoggedParkingSession: Codable, Hashable, Identifiable {
    var id: String
    var garageName: String?
    var licensePlate: LicensePlate?
    var type: String?
    var startTime: Date?
    /// Letzter Zeitpunkt, an dem der Vorgang als laufend gesehen wurde.
    var lastSeen: Date
    var durationSeconds: Int?
    var price: Money?
    /// Exakte Ausfahrt aus `unpaid_parking_sessions`, falls vorhanden.
    var exitTime: Date?
    var ended: Bool

    var endDate: Date? { exitTime ?? (ended ? lastSeen : nil) }

    var elapsedSeconds: Int? {
        if let startTime {
            if let exitTime { return max(0, Int(exitTime.timeIntervalSince(startTime))) }
            if let durationSeconds { return durationSeconds }
            return max(0, Int(lastSeen.timeIntervalSince(startTime)))
        }
        return durationSeconds
    }
}

enum ParkingSessionLogStore {
    /// Muss mit `BGTaskSchedulerPermittedIdentifiers` in der Info.plist übereinstimmen.
    static let backgroundTaskID = "at.stadiongarage.portal.refresh"

    private static var fileURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appending(path: "parking_sessions.json")
    }

    static func load() -> [LoggedParkingSession] {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([LoggedParkingSession].self, from: data)) ?? []
    }

    static func save(_ entries: [LoggedParkingSession]) {
        guard let fileURL, let data = try? JSONEncoder().encode(entries) else { return }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }

    static func clear() {
        guard let fileURL else { return }
        try? FileManager.default.removeItem(at: fileURL)
    }

    /// Führt das lokale Log mit den aktuellen API-Daten zusammen.
    /// `open == nil` bzw. `unpaid == nil` heißt: Quelle konnte nicht geladen werden, bisherigen Stand behalten.
    static func reconcile(existing: [LoggedParkingSession], open: [ParkingSession]?, unpaid: [UnpaidSession]?, now: Date) -> [LoggedParkingSession] {
        var byID = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

        if let open {
            let openIDs = Set(open.map(\.id))
            for s in open {
                var e = byID[s.id] ?? LoggedParkingSession(id: s.id, lastSeen: now, ended: false)
                if let v = s.garage_name { e.garageName = v }
                if let v = s.license_plate { e.licensePlate = v }
                if let v = s.type { e.type = v }
                if let v = s.start_time { e.startTime = v }
                if let v = s.duration_in_seconds { e.durationSeconds = v }
                if let v = s.price { e.price = v }
                e.lastSeen = now
                e.ended = false
                e.exitTime = nil
                byID[s.id] = e
            }
            for (id, var e) in byID where !e.ended && !openIDs.contains(id) {
                e.ended = true
                byID[id] = e
            }
        }

        if let unpaid {
            for u in unpaid {
                if var e = byID[u.id] {
                    apply(u, to: &e)
                    byID[u.id] = e
                    continue
                }
                // Fallback: gleiches Kennzeichen, gleiche Garage, ähnliche Einfahrtszeit.
                if let match = byID.values.first(where: { e in
                    e.ended && e.exitTime == nil &&
                    u.license_plate != nil && e.licensePlate?.id == u.license_plate?.id &&
                    (u.garage_name == nil || e.garageName == u.garage_name) &&
                    (u.entry_date_time == nil || e.startTime == nil ||
                     abs(e.startTime!.timeIntervalSince(u.entry_date_time!)) < 300)
                }) {
                    var e = match
                    byID.removeValue(forKey: match.id)
                    e.id = u.id
                    apply(u, to: &e)
                    byID[u.id] = e
                    continue
                }
                var e = LoggedParkingSession(id: u.id, lastSeen: u.exit_date_time ?? now, ended: true)
                apply(u, to: &e)
                byID[u.id] = e
            }
        }

        return byID.values.sorted { ($0.startTime ?? $0.lastSeen) > ($1.startTime ?? $1.lastSeen) }
    }

    private static func apply(_ u: UnpaidSession, to e: inout LoggedParkingSession) {
        if let v = u.garage_name { e.garageName = v }
        if let v = u.license_plate { e.licensePlate = v }
        if let v = u.entry_date_time, e.startTime == nil { e.startTime = v }
        if let v = u.exit_date_time {
            e.exitTime = v
            e.lastSeen = max(e.lastSeen, v)
        }
        if let v = u.price { e.price = v }
        e.ended = true
        if let start = e.startTime, let exit = e.exitTime {
            e.durationSeconds = max(0, Int(exit.timeIntervalSince(start)))
        }
    }
}

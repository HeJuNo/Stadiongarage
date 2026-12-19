import SwiftUI
import Observation
import BackgroundTasks

@MainActor
@Observable
final class AppState {
    static let portalURL = URL(string: "https://stadiongarage.arivo.app")!

    private let api = APIClient()
    private(set) var service: PortalService
    private(set) var isDemo: Bool
    var isLoggedIn = false
    var isCheckingSession = true
    var provider: ProviderData?
    /// Verträge mit QR-Zugangscode („Dauerkarte“) für den Zugriff oben links in den Tabs.
    var accessContracts: [GarageContract] = []
    /// Lokales Log laufender und beendeter Parkvorgänge.
    var parkingLog: [LoggedParkingSession] = []

    init() {
        let live = LivePortalService(api: api)
        let args = ProcessInfo.processInfo.arguments
        let demo = args.contains("-demo") || UserDefaults.standard.bool(forKey: "demoMode")
        isDemo = demo
        service = demo ? DemoPortalService(live: live) : live
        if !demo { parkingLog = ParkingSessionLogStore.load() }
    }

    func bootstrap() async {
        provider = try? await service.providerData()
        if ProcessInfo.processInfo.arguments.contains("-demoLoggedIn"), isDemo {
            try? await service.confirmLoginCode("000000")
        }
        isLoggedIn = await service.hasSession()
        isCheckingSession = false
        if isLoggedIn {
            await syncParkingSessions()
            scheduleParkingBackgroundRefresh()
        }
    }

    /// Lädt Dashboard + Rechnungen und gleicht das lokale Parkvorgangs-Log ab.
    /// Bereits geladene Antworten können übergeben werden, um doppelte Requests zu vermeiden.
    func syncParkingSessions(dashboard: DashboardData? = nil, billing: BillingData? = nil) async {
        guard isLoggedIn else { return }
        let d: DashboardData? = if let dashboard { dashboard } else { try? await service.dashboard() }
        if let d { accessContracts = (d.garage_contracts ?? []).filter { !($0.qr_src ?? "").isEmpty } }
        let b: BillingData? = if let billing { billing } else { try? await service.billing() }
        guard d != nil || b != nil else { return }
        parkingLog = ParkingSessionLogStore.reconcile(
            existing: parkingLog,
            open: d.map { $0.open_parking_sessions ?? [] },
            unpaid: b?.unpaid_parking_sessions,
            now: .now)
        if !isDemo { ParkingSessionLogStore.save(parkingLog) }
    }

    /// Eintrag für den iOS-Background-Fetch (BGAppRefreshTask).
    func handleBackgroundRefresh() async {
        if !isLoggedIn { isLoggedIn = await service.hasSession() }
        guard isLoggedIn else { return }
        await syncParkingSessions()
        scheduleParkingBackgroundRefresh()
    }

    /// Fordert den nächsten Background-Fetch so früh wie möglich an; die Frequenz bestimmt das System.
    func scheduleParkingBackgroundRefresh() {
        guard !isDemo, isLoggedIn else { return }
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: ParkingSessionLogStore.backgroundTaskID)
        let request = BGAppRefreshTaskRequest(identifier: ParkingSessionLogStore.backgroundTaskID)
        request.earliestBeginDate = .now
        do { try BGTaskScheduler.shared.submit(request) } catch { NSLog("BG submit failed: %@", "\(error)") }
    }

    func setDemoMode(_ on: Bool) async {
        await service.logout()
        UserDefaults.standard.set(on, forKey: "demoMode")
        let live = LivePortalService(api: api)
        isDemo = on
        service = on ? DemoPortalService(live: live) : live
        isLoggedIn = false
        accessContracts = []
        parkingLog = on ? [] : ParkingSessionLogStore.load()
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: ParkingSessionLogStore.backgroundTaskID)
    }

    func didLogin() {
        isLoggedIn = true
        Task {
            await syncParkingSessions()
            scheduleParkingBackgroundRefresh()
        }
    }

    func logout() async {
        await service.logout()
        isLoggedIn = false
        accessContracts = []
        parkingLog = []
        if !isDemo {
            ParkingSessionLogStore.clear()
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: ParkingSessionLogStore.backgroundTaskID)
        }
    }
}

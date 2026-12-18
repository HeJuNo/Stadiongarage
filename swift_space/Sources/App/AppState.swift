import SwiftUI
import Observation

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

    init() {
        let live = LivePortalService(api: api)
        let args = ProcessInfo.processInfo.arguments
        let demo = args.contains("-demo") || UserDefaults.standard.bool(forKey: "demoMode")
        isDemo = demo
        service = demo ? DemoPortalService(live: live) : live
    }

    func bootstrap() async {
        provider = try? await service.providerData()
        if ProcessInfo.processInfo.arguments.contains("-demoLoggedIn"), isDemo {
            try? await service.confirmLoginCode("000000")
        }
        isLoggedIn = await service.hasSession()
        isCheckingSession = false
        if isLoggedIn { await refreshAccessContracts() }
    }

    func refreshAccessContracts() async {
        guard isLoggedIn else { accessContracts = []; return }
        guard let d = try? await service.dashboard() else { return }
        accessContracts = (d.garage_contracts ?? []).filter { !($0.qr_src ?? "").isEmpty }
    }

    func setDemoMode(_ on: Bool) async {
        await service.logout()
        UserDefaults.standard.set(on, forKey: "demoMode")
        let live = LivePortalService(api: api)
        isDemo = on
        service = on ? DemoPortalService(live: live) : live
        isLoggedIn = false
        accessContracts = []
    }

    func didLogin() {
        isLoggedIn = true
        Task { await refreshAccessContracts() }
    }

    func logout() async {
        await service.logout()
        isLoggedIn = false
        accessContracts = []
    }
}

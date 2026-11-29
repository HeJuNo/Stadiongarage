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
    }

    func setDemoMode(_ on: Bool) async {
        await service.logout()
        UserDefaults.standard.set(on, forKey: "demoMode")
        let live = LivePortalService(api: api)
        isDemo = on
        service = on ? DemoPortalService(live: live) : live
        isLoggedIn = false
    }

    func didLogin() { isLoggedIn = true }

    func logout() async {
        await service.logout()
        isLoggedIn = false
    }
}

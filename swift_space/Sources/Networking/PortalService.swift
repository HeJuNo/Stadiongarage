import Foundation

/// Alle Funktionen des Kundenportals. Es gibt eine Live-Implementierung (echte Arivo-API)
/// und eine Demo-Implementierung mit Beispieldaten.
protocol PortalService: Sendable {
    // Öffentlich
    func providerData() async throws -> ProviderData
    func products() async throws -> [Garage]

    // Login per E-Mail-Code
    func requestLoginCode(email: String) async throws
    func confirmLoginCode(_ code: String) async throws
    func logout() async
    func hasSession() async -> Bool

    // Kundenbereich
    func dashboard() async throws -> DashboardData
    func vehicles() async throws -> [Vehicle]
    func deleteVehicle(id: String) async throws
    func updateVehicleDescription(id: String, description: String) async throws
    func setPayPerUse(plate: LicensePlate, enabled: Bool) async throws
    func addPayPerUsePlate(_ plate: LicensePlate) async throws
    func billing() async throws -> BillingData
    func customer() async throws -> Customer
    func updateCustomer(_ c: Customer) async throws
    func accessCardPNG() async throws -> Data
    /// Lädt eine (relative oder absolute) URL des Portals mit Session-Token.
    func fetchData(path: String) async throws -> Data
    func terminateContract(id: String, end: Date) async throws
    func contractEditData(id: String) async throws -> ContractEditData
    func updateContractPlates(id: String, plates: [LicensePlate]) async throws
}

// MARK: - Live

struct LivePortalService: PortalService {
    let api: APIClient

    func providerData() async throws -> ProviderData {
        try await api.get("/api/backoffice/v2/customer_portal/provider_data/")
    }

    func products() async throws -> [Garage] {
        try await api.get("/api/backoffice/v2/customer_portal/products/", as: ProductsResponse.self).garages
    }

    func requestLoginCode(email: String) async throws {
        do {
            try await api.send("POST", "/api/user/auth/app/v1/auth/code/request/", body: ["email": email])
        } catch let e as APIError where e.statusCode == 401 {
            // allauth antwortet mit 401 + offenem "login_by_code"-Flow. Das ist der Erfolgsfall;
            // der Session-Token aus meta wurde bereits vom Client gespeichert.
        }
    }

    func confirmLoginCode(_ code: String) async throws {
        let data = try await api.send("POST", "/api/user/auth/app/v1/auth/code/confirm", body: ["code": code])
        let resp = try? JSONDecoder().decode(AuthResponse.self, from: data)
        guard resp?.meta?.is_authenticated == true else {
            throw APIError.http(401, APIErrorBody(error_code: "incorrect_code", message: nil, meta: nil))
        }
    }

    func logout() async {
        _ = try? await api.send("DELETE", "/api/user/auth/app/v1/auth/session")
        await api.setToken(nil)
    }

    func hasSession() async -> Bool {
        guard await api.token != nil else { return false }
        do {
            try await api.send("GET", "/api/backoffice/v2/customer_portal/core/")
            return true
        } catch let e as APIError where e.statusCode == 401 || e.statusCode == 403 {
            await api.setToken(nil)
            return false
        } catch {
            return true // offline – Session behalten
        }
    }

    func dashboard() async throws -> DashboardData {
        try await api.get("/api/backoffice/v2/customer_portal/dashboard_data/")
    }

    func vehicles() async throws -> [Vehicle] {
        try await api.get("/api/backoffice/v2/customer/license_plate/")
    }

    func deleteVehicle(id: String) async throws {
        try await api.send("DELETE", "/api/backoffice/v2/customer/license_plate/\(id)/")
    }

    func updateVehicleDescription(id: String, description: String) async throws {
        try await api.send("PUT", "/api/backoffice/v2/customer/license_plate/\(id)/description/", body: ["description": description])
    }

    func setPayPerUse(plate: LicensePlate, enabled: Bool) async throws {
        let body = ["license_plate": plate.license_plate, "license_plate_country": plate.license_plate_country]
        if enabled {
            try await api.send("POST", "/api/backoffice/v2/customer_portal/pay_per_use/get_or_create/", body: body)
        } else {
            try await api.send("PUT", "/api/backoffice/v2/customer_portal/pay_per_use/delete_if_exists/", body: body)
        }
    }

    func addPayPerUsePlate(_ plate: LicensePlate) async throws {
        try await setPayPerUse(plate: plate, enabled: true)
    }

    func billing() async throws -> BillingData {
        try await api.get("/api/invoice/v2/customer_portal/billing_data/")
    }

    func customer() async throws -> Customer {
        try await api.get("/api/backoffice/v2/customer/self/")
    }

    func updateCustomer(_ c: Customer) async throws {
        let data = try JSONEncoder().encode(c)
        let dict = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        try await api.send("PUT", "/api/backoffice/v2/customer/update/", body: dict)
    }

    func accessCardPNG() async throws -> Data {
        try await api.send("GET", "/api/backoffice/v2/customer_portal/door_opener_qr_code/")
    }

    func fetchData(path: String) async throws -> Data { try await api.send("GET", path) }

    func terminateContract(id: String, end: Date) async throws {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        try await api.send("PUT", "/api/backoffice/v2/garage_contract/\(id)/terminate/", body: ["end": f.string(from: end)])
    }

    func contractEditData(id: String) async throws -> ContractEditData {
        try await api.get("/api/backoffice/v2/customer_portal/contract/\(id)/update/")
    }

    func updateContractPlates(id: String, plates: [LicensePlate]) async throws {
        let list = plates.map { ["license_plate": $0.license_plate, "license_plate_country": $0.license_plate_country] }
        try await api.send("PUT", "/api/backoffice/v2/customer_portal/contract/\(id)/license_plates/", body: ["license_plates": list])
    }
}

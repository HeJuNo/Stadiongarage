import Foundation

/// Demo-Modus: öffentliche Daten kommen live von der API, der Kundenbereich aus Beispieldaten
/// (Struktur entspricht den Mock-Antworten des Web-Portals).
actor DemoPortalService: PortalService {
    private let live: LivePortalService
    private var loggedIn = false
    private var plates: [LicensePlate] = [
        .init(license_plate: "G:DEMO1", license_plate_country: "A", pay_per_use_enabled: true),
        .init(license_plate: "GU:PARK7", license_plate_country: "A", pay_per_use_enabled: false),
    ]
    private var descriptions: [String: String] = ["1": "Familienauto"]
    private var contractEnd: Date?
    private var contractPlateIDs: Set<String> = ["A-G:DEMO1", "A-GU:PARK7"]
    private var customerData = Customer(email: "demo@example.at", first_name: "Max", last_name: "Mustermann",
                                        address: "Ivica-Osim-Platz 1", zip_code: "8041", city: "Graz", country: "AT",
                                        business: false, company_name: nil, uid: nil, phonenumber: "+43 660 1234567")

    init(live: LivePortalService) { self.live = live }

    func providerData() async throws -> ProviderData { try await live.providerData() }
    func products() async throws -> [Garage] { try await live.products() }

    func requestLoginCode(email: String) async throws {}
    func confirmLoginCode(_ code: String) async throws { loggedIn = true }
    func logout() async { loggedIn = false }
    func hasSession() async -> Bool { loggedIn }

    private func d(_ s: String) -> Date { APIDate.parse(s) ?? .now }

    private func demoContract() -> GarageContract {
        GarageContract(
            id: "c1", name: "Dauerparker", bookable: "public",
            garage: GarageRef(name: "Stadiongarage", street: "Ivica-Osim-Platz", number: "1", zip_code: "8041", city: "Graz"),
            group_limit: 2, license_plates: plates.filter { contractPlateIDs.contains($0.id) }, price: Money(amount: 100),
            next_price: nil, reference: "SG-2026-00417", withdrawable: false,
            start: d("2026-01-01"), end: contractEnd, minimum_duration_months: nil, notice_period_months: 0,
            qr_src: QRCode.png(for: "DEMO-CONTRACT-SG-2026-00417").map { "data:image/png;base64," + $0.base64EncodedString() })
    }

    func dashboard() async throws -> DashboardData {
        try await Task.sleep(for: .milliseconds(300))
        let contract = demoContract()
        let session = ParkingSession(
            id: "s1", garage_name: "Stadiongarage", price: Money(amount: Decimal(string: "4.40")!),
            duration_in_seconds: 2 * 3600 + 14 * 60, start_time: Date.now.addingTimeInterval(-(2 * 3600 + 14 * 60)),
            license_plate: plates.first, type: "ppu")
        let contractSession = ParkingSession(
            id: "s2", garage_name: "Stadiongarage - Merkur Arena", price: Money(amount: 0),
            duration_in_seconds: 9 * 3600 + 5 * 60, start_time: Date.now.addingTimeInterval(-(9 * 3600 + 5 * 60)),
            license_plate: plates.last, type: "contract")
        let request = ContractRequest(
            id: "r1", status: "waiting_list", name: "P+R Werktags",
            garage: contract.garage, group_limit: 1, license_plates: [plates[0]], start: d("2027-01-01"),
            price: Money(amount: 80))
        return DashboardData(
            payment_method: PaymentMethod(method_type: "card", card_summary: "4242", brand: "visa"),
            open_costs: [Money(amount: Decimal(string: "12.80")!)],
            garage_contracts: [contract], open_parking_sessions: [session, contractSession],
            pay_per_use_license_plates: plates, pay_per_use_garage_count: 1,
            contract_requests: [request])
    }

    func vehicles() async throws -> [Vehicle] {
        plates.enumerated().map { i, p in
            Vehicle(id: "\(i + 1)", license_plate: p.license_plate, license_plate_country: p.license_plate_country,
                    description: descriptions["\(i + 1)"], pay_per_use_enabled: p.pay_per_use_enabled,
                    garage_contracts: [VehicleContractRef(id: "c1", name: "Dauerparker", group_limit: 2,
                                                          garage: GarageRef(name: "Stadiongarage"))])
        }
    }

    func deleteVehicle(id: String) async throws {
        if let i = Int(id), plates.indices.contains(i - 1) {
            contractPlateIDs.remove(plates[i - 1].id)
            plates.remove(at: i - 1)
        }
    }

    func updateVehicleDescription(id: String, description: String) async throws { descriptions[id] = description }

    func setPayPerUse(plate: LicensePlate, enabled: Bool) async throws {
        if let i = plates.firstIndex(where: { $0.id == plate.id }) { plates[i].pay_per_use_enabled = enabled }
    }

    func addPayPerUsePlate(_ plate: LicensePlate) async throws {
        var p = plate; p.pay_per_use_enabled = true
        if !plates.contains(where: { $0.id == p.id }) { plates.append(p) }
    }

    func billing() async throws -> BillingData {
        let cal = Calendar.current
        let invoices: [Invoice] = (0..<6).map { i in
            let date = cal.date(byAdding: .month, value: -i, to: cal.date(from: DateComponents(year: 2026, month: 11, day: 1))!)!
            return Invoice(id: "\(i)", invoice_number: String(format: "INV-2026-%03d", 120 - i), invoice_date: date,
                           invoice_type: "invoice", product_category: i == 1 ? "pay_per_use" : "contract",
                           period_start: date, period_end: cal.date(byAdding: .month, value: 1, to: date),
                           costs: Money(amount: i == 1 ? Decimal(string: "17.60")! : 100),
                           status: i == 0 ? "open" : "cleared", pdf_url: nil)
        }
        let unpaid = [UnpaidSession(id: "u1", license_plate: plates.first, garage_name: "Stadiongarage",
                                    entry_date_time: Date.now.addingTimeInterval(-86400 * 3),
                                    exit_date_time: Date.now.addingTimeInterval(-86400 * 3 + 3 * 3600),
                                    price: Money(amount: Decimal(string: "6.60")!))]
        return BillingData(payment_method: PaymentMethod(method_type: "card", card_summary: "4242", brand: "visa"),
                           open_costs: [Money(amount: Decimal(string: "12.80")!)],
                           unpaid_parking_sessions: unpaid, invoices: invoices, archived_invoices: [])
    }

    func customer() async throws -> Customer { customerData }
    func updateCustomer(_ c: Customer) async throws { customerData = c }

    func accessCardPNG() async throws -> Data {
        QRCode.png(for: "DEMO-STADIONGARAGE-ACCESS-0417") ?? Data()
    }

    func fetchData(path: String) async throws -> Data { Data() }

    func terminateContract(id: String, end: Date) async throws { contractEnd = end }

    func contractEditData(id: String) async throws -> ContractEditData {
        ContractEditData(garage_contract: demoContract(), license_plates: plates)
    }

    func updateContractPlates(id: String, plates newPlates: [LicensePlate]) async throws {
        for p in newPlates where !plates.contains(where: { $0.id == p.id }) {
            var n = p; n.pay_per_use_enabled = false; plates.append(n)
        }
        contractPlateIDs = Set(newPlates.map(\.id))
    }
}

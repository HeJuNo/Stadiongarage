import Foundation

// MARK: - Grundtypen

/// Betrag + Währung. Die API liefert Beträge mal als String ("100.00"), mal als Zahl.
struct Money: Codable, Hashable {
    var amount: Decimal
    var currency: String

    init(amount: Decimal, currency: String = "EUR") {
        self.amount = amount
        self.currency = currency
    }

    enum CodingKeys: String, CodingKey { case amount, currency }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        currency = (try? c.decode(String.self, forKey: .currency)) ?? "EUR"
        amount = c.lenientDecimal(.amount) ?? 0
    }

    var formatted: String {
        amount.formatted(.currency(code: currency).locale(Locale(identifier: "de_AT")))
    }
}

struct LicensePlate: Codable, Hashable, Identifiable {
    var license_plate: String
    var license_plate_country: String
    var pay_per_use_enabled: Bool?

    var id: String { "\(license_plate_country)-\(license_plate)" }
    /// Portal speichert z. B. "G:WIPA100" – der Doppelpunkt trennt Bezirk und Nummer.
    var display: String { license_plate.replacingOccurrences(of: ":", with: " ") }
}

struct Location: Codable, Hashable {
    var latitude: Double
    var longitude: Double
}

struct GarageRef: Codable, Hashable {
    var name: String?
    var street: String?
    var number: String?
    var zip_code: String?
    var city: String?

    var addressLine: String {
        let s = [street, number].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        let c = [zip_code, city].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        return [s, c].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

// MARK: - Öffentliche Daten

struct ProviderData: Codable {
    struct Address: Codable {
        var address1: String?
        var address2: String?
        var name: String?
        var city: String?
        var zip_code: String?
        var vat_id: String?
    }
    struct GeneralData: Codable {
        var contact_email: String?
        var contact_phone_number: String?
        var contact_website: String?
        var default_currency: String?
        var primary_address: Address?
    }
    struct Link: Codable { var title: String?; var url: String? }
    struct Links: Codable { var terms_and_conditions: Link?; var privacy_policy: Link? }
    struct Image: Codable { var url: String? }

    var website_title: String?
    var general_data: GeneralData?
    var links: Links?
    var images: [String: Image]?

    var logoURL: URL? { images?["logo_large"]?.url.flatMap(URL.init(string:)) }
}

struct ContractTemplate: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var description: String?
    var min_contract_period: Int?
    var termination_period: Int?
    var price: Money
    var next_price: NextPrice?
    var bookable: String?
    var approval_required: Bool?
}

struct NextPrice: Codable, Hashable {
    var valid_from: String?
    var amount: Decimal?
    var currency: String?

    enum CodingKeys: String, CodingKey { case valid_from, amount, currency }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        valid_from = try? c.decode(String.self, forKey: .valid_from)
        currency = try? c.decode(String.self, forKey: .currency)
        amount = c.lenientDecimal(.amount)
    }
    var money: Money? { amount.map { Money(amount: $0, currency: currency ?? "EUR") } }
}

struct Garage: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var street: String?
    var number: String?
    var zip_code: String?
    var city: String?
    var location: Location?
    var contract_templates: [ContractTemplate]?

    var addressLine: String {
        GarageRef(name: name, street: street, number: number, zip_code: zip_code, city: city).addressLine
    }
}

struct ProductsResponse: Codable {
    var garages: [Garage]
}

// MARK: - Authentifizierung (django-allauth headless)

struct AuthMeta: Codable {
    var is_authenticated: Bool?
    var session_token: String?
}

struct AuthUser: Codable {
    var id: String?
    var display: String?
    var email: String?
}

struct AuthResponse: Codable {
    struct DataPart: Codable { var user: AuthUser? }
    var data: DataPart?
    var meta: AuthMeta?
}

// MARK: - Kundenbereich

struct GarageContract: Codable, Hashable, Identifiable {
    var id: String
    var name: String?
    var bookable: String?
    var garage: GarageRef?
    var group_limit: Int?
    var license_plates: [LicensePlate]?
    var price: Money?
    var next_price: NextPrice?
    var reference: String?
    var withdrawable: Bool?
    var start: Date?
    var end: Date?
    var minimum_duration_months: Int?
    var notice_period_months: Int?
    /// Zugangscode des Vertrags als `data:image/png;base64,…` (oder URL)
    var qr_src: String?
}

/// Antwort von `customer_portal/contract/<id>/update/`: der Vertrag plus alle Kennzeichen des Kunden.
struct ContractEditData: Codable {
    var garage_contract: GarageContract
    var license_plates: [LicensePlate]?
}

struct ContractRequest: Codable, Hashable, Identifiable {
    var id: String
    var status: String?
    var name: String?
    var garage: GarageRef?
    var group_limit: Int?
    var license_plates: [LicensePlate]?
    var start: Date?
    var price: Money?

    var statusText: String {
        switch status {
        case "pending": return "In Prüfung"
        case "waiting_list": return "Warteliste"
        case "declined": return "Abgelehnt"
        default: return status ?? "–"
        }
    }
}

struct ParkingSession: Codable, Hashable, Identifiable {
    var id: String
    var garage_name: String?
    var price: Money?
    var duration_in_seconds: Int?
    var start_time: Date?
    var license_plate: LicensePlate?
    var type: String?
}

struct PaymentMethod: Codable, Hashable {
    var method_type: String?
    var card_summary: String?
    var brand: String?
}

struct DashboardData: Codable {
    var payment_method: PaymentMethod?
    var open_costs: [Money]?
    var garage_contracts: [GarageContract]?
    var open_parking_sessions: [ParkingSession]?
    var pay_per_use_license_plates: [LicensePlate]?
    var pay_per_use_garage_count: Int?
    var contract_requests: [ContractRequest]?
}

struct VehicleContractRef: Codable, Hashable {
    var id: String?
    var name: String?
    var group_limit: Int?
    var garage: GarageRef?
}

struct Vehicle: Codable, Hashable, Identifiable {
    var id: String
    var license_plate: String
    var license_plate_country: String
    var description: String?
    var pay_per_use_enabled: Bool?
    var garage_contracts: [VehicleContractRef]?

    var plate: LicensePlate {
        LicensePlate(license_plate: license_plate, license_plate_country: license_plate_country, pay_per_use_enabled: pay_per_use_enabled)
    }
}

struct Invoice: Codable, Hashable, Identifiable {
    var id: String
    var invoice_number: String?
    var invoice_date: Date?
    var invoice_type: String?
    var product_category: String?
    var period_start: Date?
    var period_end: Date?
    var costs: Money?
    var status: String?
    var pdf_url: String?

    enum CodingKeys: String, CodingKey {
        case id, invoice_number, invoice_date, invoice_type, product_category, period_start, period_end, costs, status, pdf_url
    }

    init(id: String, invoice_number: String?, invoice_date: Date?, invoice_type: String?, product_category: String?,
         period_start: Date?, period_end: Date?, costs: Money?, status: String?, pdf_url: String?) {
        self.id = id; self.invoice_number = invoice_number; self.invoice_date = invoice_date
        self.invoice_type = invoice_type; self.product_category = product_category
        self.period_start = period_start; self.period_end = period_end
        self.costs = costs; self.status = status; self.pdf_url = pdf_url
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.lenientString(.id) ?? UUID().uuidString
        invoice_number = try? c.decode(String.self, forKey: .invoice_number)
        invoice_date = try? c.decode(Date.self, forKey: .invoice_date)
        invoice_type = try? c.decode(String.self, forKey: .invoice_type)
        product_category = try? c.decode(String.self, forKey: .product_category)
        period_start = try? c.decode(Date.self, forKey: .period_start)
        period_end = try? c.decode(Date.self, forKey: .period_end)
        // Aktuelle Rechnungen: costs = Objekt, archivierte: costs = Array
        if let m = try? c.decode(Money.self, forKey: .costs) {
            costs = m
        } else {
            costs = (try? c.decode([Money].self, forKey: .costs))?.first
        }
        status = try? c.decode(String.self, forKey: .status)
        pdf_url = try? c.decode(String.self, forKey: .pdf_url)
    }

    var statusText: String {
        switch status {
        case "cleared": return "Bezahlt"
        case "open": return "Offen"
        case "refunded": return "Erstattet"
        case "deducted": return "Verrechnet"
        case "uncollectible": return "Uneinbringlich"
        case "nonrefundable": return "Nicht erstattbar"
        default: return status ?? ""
        }
    }
}

struct UnpaidSession: Codable, Hashable, Identifiable {
    var id: String
    var license_plate: LicensePlate?
    var garage_name: String?
    var entry_date_time: Date?
    var exit_date_time: Date?
    var price: Money?
}

struct BillingData: Codable {
    var payment_method: PaymentMethod?
    var open_costs: [Money]?
    var unpaid_parking_sessions: [UnpaidSession]?
    var invoices: [Invoice]?
    var archived_invoices: [Invoice]?
}

struct Customer: Codable, Hashable {
    var email: String?
    var first_name: String?
    var last_name: String?
    var address: String?
    var zip_code: String?
    var city: String?
    var country: String?
    var business: Bool?
    var company_name: String?
    var uid: String?
    var phonenumber: String?

    var fullName: String {
        [first_name, last_name].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
    }
}

struct APIErrorBody: Codable {
    var error_code: String?
    var message: String?
    var meta: AuthMeta?
}

// MARK: - Lenient decoding helpers

extension KeyedDecodingContainer {
    func lenientDecimal(_ key: Key) -> Decimal? {
        if let s = try? decode(String.self, forKey: key) { return Decimal(string: s, locale: Locale(identifier: "en_US_POSIX")) }
        if let d = try? decode(Double.self, forKey: key) { return Decimal(d) }
        return nil
    }
    func lenientString(_ key: Key) -> String? {
        if let s = try? decode(String.self, forKey: key) { return s }
        if let i = try? decode(Int.self, forKey: key) { return String(i) }
        return nil
    }
}

enum APIDate {
    private static let formatters: [DateFormatter] = {
        ["yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX", "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX", "yyyy-MM-dd'T'HH:mm:ssXXXXX",
         "yyyy-MM-dd'T'HH:mm:ss.SSSSSS", "yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd"].map {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = $0.hasSuffix("XXXXX") ? nil : TimeZone(identifier: "Europe/Vienna")
            f.dateFormat = $0
            return f
        }
    }()

    static func parse(_ s: String) -> Date? {
        for f in formatters { if let d = f.date(from: s) { return d } }
        return nil
    }

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { dec in
            let c = try dec.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = parse(s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Unbekanntes Datumsformat: \(s)")
        }
        return d
    }()
}

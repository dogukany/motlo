import Foundation
import SwiftData

/// Something that happened to a vehicle: fuel, a service, a premium, a tax, a
/// bare reading. Its cost is optional, so an old service can be written down
/// without inventing one.
@Model
final class VehicleRecord {
    var id: UUID = UUID()
    var kindRaw: String = "other"
    /// Read and written through `date` (`StoredDay`).
    private(set) var day: Date = Date.now
    /// In the vehicle's `distanceUnit`.
    var odometer: Int?
    /// In ten-thousandths of the currency chosen in Settings (`Amount`); nil when unknown.
    var amount: Int?
    var notes: String?
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    /// Chosen by the owner in the expense form, never set on its own.
    @Relationship(deleteRule: .nullify)
    var trip: Trip?
    @Relationship(deleteRule: .cascade, inverse: \Attachment.record)
    var attachments: [Attachment]? = []

    init(vehicle: Vehicle, kind: RecordKind, date: Date = .now) {
        self.id = UUID()
        self.vehicle = vehicle
        self.kindRaw = kind.rawValue
        self.date = date
        self.createdAt = .now
    }
}

extension VehicleRecord {
    nonisolated var date: Date {
        get { StoredDay.read(day) }
        set { day = StoredDay.store(newValue) }
    }

    var kind: RecordKind {
        get { RecordKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }
}

/// Generic concepts; local names ("MTV", "Kasko") are String Catalog translations.
nonisolated enum RecordKind: String, CaseIterable, Sendable {
    case fuel, maintenance, repair, inspection, insurance, tax, parking, toll, wash, fine, odometer, other

    /// Everything but a bare reading.
    static let costKinds = allCases.filter { $0 != .odometer }
}

nonisolated extension Array where Element == VehicleRecord {
    /// Only records with a cost count; every amount is in the one currency, so they simply add up.
    var total: Int {
        reduce(0) { sum, record in Amount.add(sum, record.amount ?? 0) }
    }
}

// MARK: - Amounts

/// Amounts are whole numbers of ten-thousandths of their currency, whatever
/// the currency: ₺4.200,50 is 42_005_000, ¥4.200 is 42_000_000. The scale is
/// fixed, never looked up, so a stored amount means the same on every device
/// and iOS version and sums never drift. How many digits a currency shows comes
/// from the system and is used only to round what is typed and to show it.
nonisolated enum Amount {
    /// Room for every currency's minor unit (three digits for KWD, four for CLF).
    static let scale = 10_000

    /// A trillion of any currency: far beyond any real cost, and small enough
    /// that sums stay inside `Int`.
    static let limit = 1_000_000_000_000 * scale

    /// Rounded to the currency's own digits; 0 beyond `limit`, so a mistyped
    /// figure can't be saved.
    static func stored(_ amount: Decimal, currency: String) -> Int {
        var exact = amount
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, fractionDigits(currency: currency), .plain)
        var scaled = rounded * Decimal(scale)
        var whole = Decimal()
        NSDecimalRound(&whole, &scaled, 0, .plain)
        guard abs(whole) <= Decimal(limit) else { return 0 }
        return NSDecimalNumber(decimal: whole).intValue
    }

    static func decimal(_ stored: Int) -> Decimal {
        Decimal(stored) / Decimal(scale)
    }

    /// Stops at the largest `Int` instead of trapping.
    static func add(_ lhs: Int, _ rhs: Int) -> Int {
        let (sum, overflow) = lhs.addingReportingOverflow(rhs)
        return overflow ? (rhs > 0 ? .max : .min) : sum
    }

    /// For typing and showing only, never for storing.
    static func fractionDigits(currency: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.maximumFractionDigits
    }

    static func isWhole(_ stored: Int) -> Bool {
        stored % scale == 0
    }
}

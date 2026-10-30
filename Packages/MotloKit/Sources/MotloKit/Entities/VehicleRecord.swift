import Foundation
import SwiftData

extension MotloSchemaV1 {
    /// Something that happened to a vehicle: fuel, a service, a premium, a tax, a
    /// bare reading. Its cost is optional, so an old service can be written down
    /// without inventing one.
    @Model
    public final class VehicleRecord {
        public var id: UUID = UUID()
        public var kindRaw: String = "other"
        /// Read and written through `date` (`StoredDay`).
        public private(set) var day: Date = Date.now
        /// In the vehicle's `distanceUnit`.
        public var odometer: Int?
        /// In ten-thousandths of the currency chosen in Settings (`Amount`); nil when unknown.
        public var amount: Int?
        public var notes: String?
        public var createdAt: Date = Date.now

        @Relationship(deleteRule: .nullify)
        public var vehicle: Vehicle?
        @Relationship(deleteRule: .cascade, inverse: \Attachment.record)
        public var attachments: [Attachment]? = []

        public init(vehicle: Vehicle, kind: RecordKind, date: Date = .now) {
            self.id = UUID()
            self.vehicle = vehicle
            self.kindRaw = kind.rawValue
            self.date = date
            self.createdAt = .now
        }
    }
}

public typealias VehicleRecord = MotloSchemaV1.VehicleRecord

extension VehicleRecord {
    public var date: Date {
        get { StoredDay.read(day) }
        set { day = StoredDay.store(newValue) }
    }

    public var kind: RecordKind {
        get { RecordKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }
}

/// Generic concepts; local names ("MTV", "Kasko") are String Catalog translations.
public enum RecordKind: String, CaseIterable, Sendable {
    case fuel, maintenance, repair, inspection, insurance, tax, parking, toll, wash, fine, odometer, other

    /// Everything but a bare reading.
    public static let costKinds = allCases.filter { $0 != .odometer }
}

extension Array where Element == VehicleRecord {
    /// Only records with a cost count; every amount is in the one currency, so they simply add up.
    public var total: Int {
        reduce(0) { sum, record in Amount.add(sum, record.amount ?? 0) }
    }

    /// Nil when none has a cost, so readings and unpriced work never read as free ("₺0").
    public var costTotal: Int? {
        contains { $0.amount != nil } ? total : nil
    }
}

// MARK: - Draft

/// An expense as its form holds it: text as typed, nothing written until
/// `write`. What it opened with tells what changed. A bare reading is never
/// opened here: it is written by the Odometer sheet and has nothing to edit.
public struct RecordDraft {
    public var kind: RecordKind
    public var amount: String
    public var odometer: String
    public var date: Date
    public var notes: String

    private let record: VehicleRecord?
    private let currency: String
    /// Written back only if it was changed, so a currency with fewer digits
    /// never rounds a stored amount.
    private let openedAmount: String

    public init(record: VehicleRecord?, currency: String) {
        self.record = record
        self.currency = currency
        kind = record?.kind ?? .fuel
        amount = record?.amount.map { Money.text($0, currency: currency) } ?? ""
        openedAmount = amount
        odometer = record?.odometer.map(String.init) ?? ""
        date = record?.date ?? .now
        notes = record?.notes ?? ""
    }

    public var reading: Int? { NumberText.positiveInt(odometer) }

    public var hasChanges: Bool {
        amount != openedAmount || odometer != (record?.odometer.map(String.init) ?? "")
            || kind != (record?.kind ?? .fuel) || notes != (record?.notes ?? "")
            || !Calendar.current.isDate(date, inSameDayAs: record?.date ?? .now)
    }

    /// A reading must fit the car's others. The amount may stay blank (then
    /// what it cost isn't known), but something must have been typed or
    /// picked: a kind, a day, a note, a file.
    public func canSave(for vehicle: Vehicle, addsFiles: Bool) -> Bool {
        // Untouched, a new expense would be an empty row in History.
        if record == nil, !hasChanges, !addsFiles { return false }
        return reading.map { vehicle.readingFits($0, on: date, excluding: record) } ?? true
    }

    /// The record written to: the one opened, or a new one on `vehicle`.
    public func write(for vehicle: Vehicle, in context: ModelContext) -> VehicleRecord {
        let target = record ?? VehicleRecord(vehicle: vehicle, kind: kind)
        if record == nil { context.insert(target) }
        // Only when picked: a kind a newer motlo added reads as Other here and
        // would be overwritten with it.
        if record?.kind != kind { target.kind = kind }
        target.date = date
        target.odometer = reading
        if amount != openedAmount { target.amount = Money.stored(amount, currency: currency) }
        target.notes = notes.nonEmpty
        return target
    }
}

// MARK: - Amounts

/// Amounts are whole numbers of ten-thousandths of their currency, whatever
/// the currency: ₺4.200,50 is 42_005_000, ¥4.200 is 42_000_000. The scale is
/// fixed, never looked up, so a stored amount means the same on every device
/// and iOS version and sums never drift. How many digits a currency shows comes
/// from the system and is used only to round what is typed and to show it.
public enum Amount {
    /// Room for every currency's minor unit (three digits for KWD, four for CLF).
    public static let scale = 10_000

    /// A trillion of any currency: far beyond any real cost, and small enough
    /// that sums stay inside `Int`.
    public static let limit = 1_000_000_000_000 * scale

    /// Rounded to the currency's own digits; 0 beyond `limit`, so a mistyped
    /// figure can't be saved.
    public static func stored(_ amount: Decimal, currency: String) -> Int {
        var exact = amount
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, fractionDigits(currency: currency), .plain)
        var scaled = rounded * Decimal(scale)
        var whole = Decimal()
        NSDecimalRound(&whole, &scaled, 0, .plain)
        guard abs(whole) <= Decimal(limit) else { return 0 }
        return NSDecimalNumber(decimal: whole).intValue
    }

    public static func decimal(_ stored: Int) -> Decimal {
        Decimal(stored) / Decimal(scale)
    }

    /// Stops at the largest `Int` instead of trapping.
    public static func add(_ lhs: Int, _ rhs: Int) -> Int {
        let (sum, overflow) = lhs.addingReportingOverflow(rhs)
        return overflow ? (rhs > 0 ? .max : .min) : sum
    }

    /// For typing and showing only, never for storing.
    public static func fractionDigits(currency: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.maximumFractionDigits
    }

    public static func isWhole(_ stored: Int) -> Bool {
        stored % scale == 0
    }
}

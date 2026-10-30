import Foundation
import SwiftData

extension MotloSchemaV1 {
    @Model
    public final class Vehicle {
        public var id: UUID = UUID()
        public var nickname: String?
        public var make: String = ""
        public var model: String?
        public var modelYear: Int?
        public var plate: String?
        /// Chosen when the vehicle is added and never changed: readings are stored as typed, not converted.
        public var distanceUnitRaw: String = DistanceUnit.kilometers.rawValue
        public var createdAt: Date = Date.now

        @Relationship(deleteRule: .cascade, inverse: \VehicleRecord.vehicle)
        public var records: [VehicleRecord]? = []
        @Relationship(deleteRule: .cascade, inverse: \Document.vehicle)
        public var documents: [Document]? = []
        @Relationship(deleteRule: .cascade, inverse: \Reminder.vehicle)
        public var reminders: [Reminder]? = []

        public init(make: String = "", distanceUnit: DistanceUnit = .device) {
            self.id = UUID()
            self.make = make
            self.distanceUnitRaw = distanceUnit.rawValue
            self.createdAt = .now
        }
    }
}

public typealias Vehicle = MotloSchemaV1.Vehicle

public enum DistanceUnit: String, CaseIterable, Sendable {
    case kilometers, miles

    public static var device: DistanceUnit {
        Locale.current.measurementSystem == .metric ? .kilometers : .miles
    }
}

// MARK: - Names

extension Vehicle {
    public var distanceUnit: DistanceUnit { DistanceUnit(rawValue: distanceUnitRaw) ?? .kilometers }

    public var displayName: String {
        if let nickname = nickname?.nonEmpty { return nickname }
        if !makeAndModel.isEmpty { return makeAndModel }
        return plate?.trimmed ?? ""
    }

    /// Make, model and year, without repeating what the name already says.
    public var subtitle: String {
        let hasNickname = nickname?.nonEmpty != nil
        return [hasNickname ? makeAndModel : nil, modelYear.map(String.init)]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    private var makeAndModel: String {
        [make, model ?? ""].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// The plate as it is stored: upper case, single spaces, any script (a
    /// Turkish keyboard's İ becomes I, as plates write it).
    public static func cleanPlate(_ typed: String) -> String {
        typed.replacingOccurrences(of: "İ", with: "I").uppercased()
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

// MARK: - Draft

/// A vehicle as its form holds it: text as typed, nothing written until `write`.
public struct VehicleDraft {
    public var plate: String
    public var make: String
    public var model: String
    /// Text, as every number in motlo is typed (`NumberField`): read as it is
    /// typed, not only once the field is left, so Save never misses it.
    public var year: String
    /// Asked only when adding, and kept as the first reading.
    public var odometer = ""
    public var nickname: String
    public var unit = DistanceUnit.device

    private let vehicle: Vehicle?

    /// Model years motlo accepts: from the first cars anyone still drives to next year's.
    public static let years = 1900...(Calendar.current.component(.year, from: .now) + 1)

    public init(vehicle: Vehicle?) {
        self.vehicle = vehicle
        plate = vehicle?.plate ?? ""
        make = vehicle?.make ?? ""
        model = vehicle?.model ?? ""
        year = vehicle?.modelYear.map(String.init) ?? ""
        nickname = vehicle?.nickname ?? ""
    }

    public var modelYear: Int? { NumberText.positiveInt(year) }

    /// Asked, not dropped on saving: "20250" says nothing without it.
    public var yearFits: Bool { modelYear.map(Self.years.contains) ?? true }

    public var canSave: Bool { make.nonEmpty != nil && yearFits }

    public var hasChanges: Bool {
        plate != (vehicle?.plate ?? "") || make != (vehicle?.make ?? "") || model != (vehicle?.model ?? "")
            || year != (vehicle?.modelYear.map(String.init) ?? "") || !odometer.isEmpty
            || nickname != (vehicle?.nickname ?? "")
    }

    /// The vehicle written to: the one opened, or a new one with its first reading.
    public func write(in context: ModelContext) -> Vehicle {
        let target = vehicle ?? Vehicle(distanceUnit: unit)
        if vehicle == nil { context.insert(target) }
        target.make = make.trimmed
        target.model = model.nonEmpty
        target.modelYear = modelYear
        target.nickname = nickname.nonEmpty
        target.plate = Vehicle.cleanPlate(plate).nonEmpty
        if vehicle == nil, let reading = NumberText.positiveInt(odometer) {
            let record = VehicleRecord(vehicle: target, kind: .odometer)
            record.odometer = reading
            context.insert(record)
        }
        return target
    }
}

// MARK: - Records

extension Vehicle {
    /// Newest first; same-day records newest entered first.
    /// On the stored day, which sorts as the day does (noon UTC), without
    /// converting each one on every render.
    public var sortedRecords: [VehicleRecord] {
        (records ?? []).sorted { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
    }

    /// What the records in the month (or year…) of `date` cost.
    public func spent(in period: Calendar.Component, of date: Date) -> Int {
        (records ?? []).filter { Calendar.current.isDate($0.date, equalTo: date, toGranularity: period) }.total
    }

    /// The Garage's last five. Bare readings stay in History: the latest is
    /// the header's number, and each one would push an expense out.
    public var recentRecords: [VehicleRecord] {
        Array(sortedRecords.lazy.filter { $0.kind != .odometer }.prefix(5))
    }

    /// What this kind cost the last time it had a cost; the record being edited doesn't count.
    public func lastAmount(of kind: RecordKind, excluding record: VehicleRecord? = nil) -> Int? {
        sortedRecords.first { $0.kind == kind && $0.id != record?.id && $0.amount != nil }?.amount
    }
}

// MARK: - Readings

extension Vehicle {
    /// Not stored: the highest reading in the records. Readings are only ever
    /// added, so two phones writing at once never overwrite each other.
    public var odometer: Int? {
        datedReadings.map(\.value).max()
    }

    public var odometerDate: Date? {
        guard let odometer else { return nil }
        return datedReadings.filter { $0.value == odometer }.map(\.date).max()
    }

    /// Days from the last reading to `date`; 0 without one.
    public func daysSinceReading(to date: Date) -> Int {
        odometerDate.map { Due.daysLeft(until: date, now: $0) } ?? 0
    }

    /// How far the car went in a period: its highest reading in it less the
    /// highest before it, or, in the car's first period, the lowest in it.
    /// Nil without a reading in it, or when the readings show no distance.
    public func distance(in interval: DateInterval) -> Int? {
        let inside = datedReadings.filter { interval.contains($0.date) }.map(\.value)
        guard let top = inside.max() else { return nil }
        let before = datedReadings.filter { $0.date < interval.start }.map(\.value).max()
        guard let bottom = before ?? inside.min(), top > bottom else { return nil }
        return top - bottom
    }

    /// Readings only go up with time: none on an earlier day or the same day
    /// may be higher, none on a later day lower. A reading is corrected on
    /// its own record (`excluding`). The forms keep Save off until a typed
    /// reading fits (2026-10-27: same-day readings were left free, so 125 km
    /// fitted under the 55,000 km typed that morning).
    public func readingFits(_ reading: Int, on date: Date, excluding record: VehicleRecord? = nil) -> Bool {
        let bounds = readingBounds(on: date, excluding: record)
        return reading >= (bounds.floor ?? 0) && reading <= (bounds.ceiling ?? .max)
    }

    /// What a reading on that day must lie between, so a form can say which
    /// way it is off: the highest up to that day, the lowest after it.
    public func readingBounds(on date: Date, excluding record: VehicleRecord? = nil) -> (floor: Int?, ceiling: Int?) {
        let day = StoredDay.store(date)
        var floor: Int?, ceiling: Int?
        for other in records ?? [] where other.id != record?.id {
            guard let value = other.odometer else { continue }
            if other.day <= day { floor = max(floor ?? value, value) }
            if other.day > day { ceiling = min(ceiling ?? value, value) }
        }
        return (floor, ceiling)
    }

    /// While typed, said only once it has as many digits as the reading it
    /// must pass, or more: before that it is a number still being typed, not
    /// a mistake. Once left, wrong whenever it doesn't fit, so Save is never
    /// off unsaid.
    public func readingIsWrong(_ reading: Int?, on date: Date, excluding record: VehicleRecord? = nil,
                               isTyping: Bool) -> Bool {
        guard let reading, !readingFits(reading, on: date, excluding: record) else { return false }
        guard isTyping else { return true }
        let floor = readingBounds(on: date, excluding: record).floor ?? odometer ?? 0
        return String(reading).count >= String(floor).count
    }

    private var datedReadings: [(value: Int, date: Date)] {
        (records ?? []).compactMap { record in record.odometer.map { (value: $0, date: record.date) } }
    }
}

// MARK: - Documents and files

extension Vehicle {
    /// For the documents list: by kind, then soonest end first.
    public var sortedDocuments: [Document] {
        (documents ?? []).sorted { lhs, rhs in
            guard lhs.kind == rhs.kind else { return lhs.kind.order < rhs.kind.order }
            return (lhs.validUntil ?? .distantFuture, lhs.createdAt) < (rhs.validUntil ?? .distantFuture, rhs.createdAt)
        }
    }

    public var hasRegistration: Bool {
        (documents ?? []).contains { $0.kind == .registration }
    }

    public var files: [Attachment] {
        let fromDocuments = (documents ?? []).flatMap { $0.attachments ?? [] }
        let fromRecords = (records ?? []).flatMap { $0.attachments ?? [] }
        return (fromDocuments + fromRecords).sorted { $0.createdAt > $1.createdAt }
    }
}

private extension DocumentKind {
    var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

// MARK: - Coming up

/// What comes up for a car, nearest first: the end of each document the owner
/// asked to be reminded of, and every open reminder. Not stored; the Garage,
/// Coming Up and the notifications all read it, so they never disagree.
public enum UpcomingItem: Identifiable, Hashable {
    case document(Document)
    case reminder(Reminder)

    public var id: UUID {
        switch self {
        case let .document(document): document.id
        case let .reminder(reminder): reminder.id
        }
    }

    public var date: Date {
        switch self {
        case let .document(document): document.validUntil ?? .distantFuture
        case let .reminder(reminder): reminder.dueDate
        }
    }

    public var status: Due.Status { Due.status(until: date) }
}

extension Vehicle {
    public var openReminders: [Reminder] {
        (reminders ?? []).filter(\.isOpen)
    }

    public var upcoming: [UpcomingItem] {
        let documents = (documents ?? []).filter(\.comesUp).map(UpcomingItem.document)
        return (documents + openReminders.map(UpcomingItem.reminder)).sorted { $0.date < $1.date }
    }

    /// The Garage's few: everything due or close, then the reminders after it
    /// up to three rows. A document further off is in the Documents tab.
    public var comingUp: [UpcomingItem] {
        let all = upcoming
        let urgent = all.filter(\.status.isPressing)
        let later = all.filter { item in
            if case .reminder = item { item.status == .upcoming } else { false }
        }
        return urgent + later.prefix(max(0, 3 - urgent.count))
    }
}

// MARK: - The vehicles

/// The vehicles as `@Query(sort: \Vehicle.createdAt)` returns them: oldest first.
///
/// Without Pro: one vehicle and three open reminders; records are never
/// limited. What was added under Pro stays when it ends (nothing is deleted or
/// hidden), but only the oldest vehicle can change, and no reminder is added
/// past the limit.
extension Array where Element == Vehicle {
    /// The vehicle with this id, or the first one when it is gone.
    public func selected(_ id: String) -> Vehicle? {
        first { $0.id.uuidString == id } ?? first
    }

    public func canAddVehicle(isPro: Bool) -> Bool {
        isPro || isEmpty
    }

    /// Open ones count: a reminder done makes room for the next.
    public func canOpenReminder(isPro: Bool) -> Bool {
        isPro || reduce(0) { $0 + $1.openReminders.count } < 3
    }

    /// Read-only: any but the oldest, without Pro.
    public func isLocked(_ vehicle: Vehicle?, isPro: Bool) -> Bool {
        guard !isPro, let vehicle, let position = firstIndex(where: { $0.id == vehicle.id }) else { return false }
        return position > 0
    }
}

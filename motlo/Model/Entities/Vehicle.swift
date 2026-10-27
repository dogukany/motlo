import Foundation
import SwiftData

@Model
final class Vehicle {
    var id: UUID = UUID()
    var nickname: String?
    var make: String = ""
    var model: String?
    var modelYear: Int?
    var plate: String?
    /// Chosen when the vehicle is added and never changed: readings are stored as typed, not converted.
    var distanceUnitRaw: String = DistanceUnit.kilometers.rawValue
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \VehicleRecord.vehicle)
    var records: [VehicleRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \Document.vehicle)
    var documents: [Document]? = []
    @Relationship(deleteRule: .cascade, inverse: \Reminder.vehicle)
    var reminders: [Reminder]? = []

    init(make: String = "", distanceUnit: DistanceUnit = .device) {
        self.id = UUID()
        self.make = make
        self.distanceUnitRaw = distanceUnit.rawValue
        self.createdAt = .now
    }
}

nonisolated enum DistanceUnit: String, CaseIterable, Sendable {
    case kilometers, miles

    static var device: DistanceUnit {
        Locale.current.measurementSystem == .metric ? .kilometers : .miles
    }
}

// MARK: - Names

extension Vehicle {
    var distanceUnit: DistanceUnit { DistanceUnit(rawValue: distanceUnitRaw) ?? .kilometers }

    var displayName: String {
        if let nickname = nickname?.nonEmpty { return nickname }
        if !makeAndModel.isEmpty { return makeAndModel }
        return plate?.trimmed ?? ""
    }

    /// Make, model and year, without repeating what the name already says.
    var subtitle: String {
        let hasNickname = nickname?.nonEmpty != nil
        return [hasNickname ? makeAndModel : nil, modelYear.map(String.init)]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    private var makeAndModel: String {
        [make, model ?? ""].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " ")
    }
}

// MARK: - Records

extension Vehicle {
    /// Newest first; same-day records newest entered first.
    var sortedRecords: [VehicleRecord] {
        (records ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
    }

    func spent(inMonthOf date: Date) -> Int {
        spent(in: .month, of: date)
    }

    func spent(inYearOf date: Date) -> Int {
        spent(in: .year, of: date)
    }

    private func spent(in period: Calendar.Component, of date: Date) -> Int {
        (records ?? []).filter { Calendar.current.isDate($0.date, equalTo: date, toGranularity: period) }.total
    }

    /// Not stored: the highest reading in the records. Readings are only ever
    /// added, so two phones writing at once never overwrite each other.
    var odometer: Int? {
        datedReadings.map(\.value).max()
    }

    var odometerDate: Date? {
        guard let odometer else { return nil }
        return datedReadings.filter { $0.value == odometer }.map(\.date).max()
    }

    /// The highest reading less the highest from before the year; nil without one from before.
    func distance(inYearOf date: Date) -> Int? {
        guard let odometer,
              let start = Calendar.current.dateInterval(of: .year, for: date)?.start,
              let before = datedReadings.filter({ $0.date < start }).map(\.value).max()
        else { return nil }
        return max(0, odometer - before)
    }

    /// Readings only go up with time: none on an earlier day or the same day
    /// may be higher, none on a later day lower. A reading is corrected on
    /// its own record (`excluding`). The forms keep Save off until a typed
    /// reading fits (2026-10-27: same-day readings were left free, so 125 km
    /// fitted under the 55,000 km typed that morning).
    func readingFits(_ reading: Int, on date: Date, excluding record: VehicleRecord? = nil) -> Bool {
        let bounds = readingBounds(on: date, excluding: record)
        return reading >= (bounds.floor ?? 0) && reading <= (bounds.ceiling ?? .max)
    }

    /// What a reading on that day must lie between, so a form can say which
    /// way it is off: the highest up to that day, the lowest after it.
    func readingBounds(on date: Date, excluding record: VehicleRecord? = nil) -> (floor: Int?, ceiling: Int?) {
        let day = StoredDay.store(date)
        var floor: Int?, ceiling: Int?
        for other in records ?? [] where other.id != record?.id {
            guard let value = other.odometer else { continue }
            if other.day <= day { floor = max(floor ?? value, value) }
            if other.day > day { ceiling = min(ceiling ?? value, value) }
        }
        return (floor, ceiling)
    }

    private var datedReadings: [(value: Int, date: Date)] {
        (records ?? []).compactMap { record in record.odometer.map { (value: $0, date: record.date) } }
            .filter { $0.value > 0 }
    }
}

// MARK: - Documents and files

extension Vehicle {
    /// For the documents list: by kind, then soonest end first.
    var sortedDocuments: [Document] {
        (documents ?? []).sorted { lhs, rhs in
            guard lhs.kind == rhs.kind else { return lhs.kind.order < rhs.kind.order }
            return (lhs.validUntil ?? .distantFuture, lhs.createdAt) < (rhs.validUntil ?? .distantFuture, rhs.createdAt)
        }
    }

    /// For the Garage's rings: soonest end first, those without an end last.
    var documentsByEnd: [Document] {
        (documents ?? []).sorted { lhs, rhs in
            switch (lhs.validUntil, rhs.validUntil) {
            case let (left?, right?): left < right
            case (.some, nil): true
            case (nil, .some): false
            case (nil, nil): lhs.kind.order < rhs.kind.order
            }
        }
    }

    func renewable(_ kind: DocumentKind) -> [Document] {
        documentsByEnd.filter { $0.kind == kind && $0.canRenew }
    }

    var hasRegistration: Bool {
        (documents ?? []).contains { $0.kind == .registration }
    }

    var files: [Attachment] {
        let fromDocuments = (documents ?? []).flatMap { $0.attachments ?? [] }
        let fromRecords = (records ?? []).flatMap { $0.attachments ?? [] }
        return (fromDocuments + fromRecords).sorted { $0.createdAt > $1.createdAt }
    }
}

private extension DocumentKind {
    nonisolated var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

// MARK: - Coming up

/// What comes up for a car, nearest first: the end of each document the owner
/// asked to be reminded of, and every open reminder. Not stored; the Garage,
/// Coming Up and the notifications all read it, so they never disagree.
nonisolated enum UpcomingItem: Identifiable, Hashable {
    case document(Document)
    case reminder(Reminder)

    var id: UUID {
        switch self {
        case let .document(document): document.id
        case let .reminder(reminder): reminder.id
        }
    }

    var date: Date {
        switch self {
        case let .document(document): document.validUntil ?? .distantFuture
        case let .reminder(reminder): reminder.dueDate
        }
    }
}

extension Vehicle {
    var openReminders: [Reminder] {
        (reminders ?? []).filter(\.isOpen)
    }

    var upcoming: [UpcomingItem] {
        let documents = (documents ?? []).filter(\.comesUp).map(UpcomingItem.document)
        return (documents + openReminders.map(UpcomingItem.reminder)).sorted { $0.date < $1.date }
    }
}

// MARK: - Free plan

/// Without Pro: one vehicle and three open reminders; records are never
/// limited. What was added under Pro stays when it ends (nothing is deleted or
/// hidden), but only the oldest vehicle can change, and no reminder is added
/// past the limit.
nonisolated enum FreePlan {
    static let vehicleLimit = 1
    static let reminderLimit = 3

    static func canAddVehicle(toExisting count: Int, isPro: Bool) -> Bool {
        isPro || count < vehicleLimit
    }

    /// Open ones count: a reminder done makes room for the next.
    static func canAddReminder(toOpen count: Int, isPro: Bool) -> Bool {
        isPro || count < reminderLimit
    }
}

/// The vehicles as `@Query(sort: \Vehicle.createdAt)` returns them: oldest first.
extension Array where Element == Vehicle {
    /// The vehicle with this id, or the first one when it is gone.
    func selected(_ id: String) -> Vehicle? {
        first { $0.id.uuidString == id } ?? first
    }

    var openReminderCount: Int {
        reduce(0) { $0 + $1.openReminders.count }
    }

    func isLocked(_ vehicle: Vehicle, isPro: Bool) -> Bool {
        guard !isPro, let position = firstIndex(where: { $0.id == vehicle.id }) else { return false }
        return position >= FreePlan.vehicleLimit
    }
}

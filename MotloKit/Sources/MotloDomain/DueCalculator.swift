//
//  DueCalculator.swift
//  MotloDomain
//
//  Bir aracın sıradaki yükümlülük ve bakımlarını kayıtlardan hesaplar.
//  Saf fonksiyon: aynı girdi, aynı sonuç. Ekranlar, widget'lar ve bildirim
//  planlama buradan beslenir.
//

import Foundation

public enum DueStatus: Int, Comparable, Sendable {
    case overdue, soon, ok

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum DueSubject: Hashable, Sendable {
    case obligation(RecordKind, InsuranceCoverage?)
    case maintenance(MaintenanceItem)
}

public enum DueTrigger: Sendable {
    case date, distance
}

public struct DueItem: Identifiable, Hashable, Sendable {
    public var id: String { "\(vehicleID)-\(subject)" }
    public let vehicleID: UUID
    public let subject: DueSubject
    /// Tarihe bağlı son gün.
    public let dueDate: Date?
    /// Mesafeye bağlı sınır.
    public let dueDistance: Int?
    /// `dueDistance`'a tahminen ulaşılacak gün (km ortalaması yeterliyse).
    public let estimatedDistanceDate: Date?
    /// "Hangisi önce gelirse": tetikleyen koşul.
    public let trigger: DueTrigger
    public let status: DueStatus
    /// Negatifse geçmiş.
    public let daysLeft: Int?
    public let distanceLeft: Int?
    /// Kural önerisi; kullanıcı henüz bir kayıtla doğrulamadı.
    public let isSuggestion: Bool

    /// Sıralama için etkin tarih: son gün ya da tahmini km tarihi, hangisi önceyse.
    public var effectiveDate: Date? {
        [dueDate, estimatedDistanceDate].compactMap { $0 }.min()
    }
}

public struct DueCalculator: Sendable {
    public var rules: any CountryRules
    public var calendar: Calendar
    /// Bu kadar gün ya da mesafe kala durum "yaklaşıyor" olur.
    public var soonDays = 30
    public var soonDistance = 1_000

    public init(rules: any CountryRules, calendar: Calendar = .current) {
        self.rules = rules
        self.calendar = calendar
    }

    /// Son 365 gündeki okumalardan günlük ortalama. En az iki okuma ve aralarında
    /// yedi gün yoksa tahmin yapılmaz.
    public func dailyDistance(_ readings: [OdometerSnapshot], now: Date) -> Double? {
        let windowStart = calendar.date(byAdding: .day, value: -365, to: now) ?? now
        let recent = readings.filter { $0.date >= windowStart }.sorted { $0.date < $1.date }
        guard let first = recent.first, let last = recent.last else { return nil }
        let days = last.date.timeIntervalSince(first.date) / 86_400
        guard days >= 7, last.value > first.value else { return nil }
        return Double(last.value - first.value) / days
    }

    /// Bugünkü tahmini sayaç değeri; ortalama yoksa son okuma.
    public func currentDistance(_ readings: [OdometerSnapshot], now: Date) -> Int? {
        guard let last = readings.max(by: { $0.date < $1.date }) else { return nil }
        guard let perDay = dailyDistance(readings, now: now) else { return last.value }
        let days = max(0, now.timeIntervalSince(last.date) / 86_400)
        return last.value + Int((perDay * days).rounded())
    }

    public func dueItems(vehicle: VehicleSnapshot, records: [RecordSnapshot], readings: [OdometerSnapshot],
                         now: Date = .now) -> [DueItem] {
        let context = Context(calculator: self, vehicle: vehicle, now: now,
                              perDay: dailyDistance(readings, now: now),
                              odometer: currentDistance(readings, now: now))
        var items: [DueItem] = []
        items += insuranceItems(records, context)
        items += registrationItems(records, context)
        items += inspectionItems(records, vehicle, context)
        items += taxItems(records, vehicle, context)
        items += maintenanceItems(records, context)
        return items.sorted { lhs, rhs in
            if lhs.status != rhs.status { return lhs.status < rhs.status }
            return (lhs.effectiveDate ?? .distantFuture) < (rhs.effectiveDate ?? .distantFuture)
        }
    }

    // MARK: - Yükümlülükler

    /// Sigorta: kapsam başına en son poliçenin bitişi.
    private func insuranceItems(_ records: [RecordSnapshot], _ context: Context) -> [DueItem] {
        let byCoverage = Dictionary(grouping: records.filter { $0.kind == .insurance }) { $0.coverage ?? .other }
        return byCoverage.compactMap { coverage, list in
            guard let last = list.latest else { return nil }
            let due = last.expiryDate ?? last.nextDueDate ?? calendar.date(byAdding: .year, value: 1, to: last.date)
            return context.item(.obligation(.insurance, coverage), date: due)
        }
    }

    private func registrationItems(_ records: [RecordSnapshot], _ context: Context) -> [DueItem] {
        guard let last = records.filter({ $0.kind == .registration }).latest else { return [] }
        return [context.item(.obligation(.registration, nil), date: last.expiryDate ?? last.nextDueDate)].compactMap { $0 }
    }

    /// Muayene: kayıt varsa geçerlilik bitişi, yoksa ilk tescilden öneri.
    private func inspectionItems(_ records: [RecordSnapshot], _ vehicle: VehicleSnapshot, _ context: Context) -> [DueItem] {
        if let last = records.filter({ $0.kind == .inspection }).latest {
            let validity = rules.inspectionValidityMonths.flatMap { calendar.date(byAdding: .month, value: $0, to: last.date) }
            return [context.item(.obligation(.inspection, nil), date: last.expiryDate ?? last.nextDueDate ?? validity)].compactMap { $0 }
        }
        guard let registered = vehicle.firstRegistration,
              let due = rules.suggestedInspection(firstRegistration: registered, after: vehicle.trackingStart, calendar: calendar)
        else { return [] }
        return [context.item(.obligation(.inspection, nil), date: due, suggestion: true)].compactMap { $0 }
    }

    /// Vergi: taksit takvimi varsa takip başladıktan sonraki ilk ödenmemiş taksit,
    /// yoksa son vergi kaydının bildirdiği tarih.
    private func taxItems(_ records: [RecordSnapshot], _ vehicle: VehicleSnapshot, _ context: Context) -> [DueItem] {
        let payments = records.filter { $0.kind == .tax }
        let horizon = calendar.date(byAdding: .year, value: 2, to: context.now) ?? context.now
        let deadlines = rules.taxDeadlines(from: vehicle.trackingStart, to: horizon, calendar: calendar)

        guard !deadlines.isEmpty else {
            guard let last = payments.latest else { return [] }
            return [context.item(.obligation(.tax, nil), date: last.nextDueDate ?? last.expiryDate)].compactMap { $0 }
        }
        let unpaid = deadlines.first { deadline in
            let periodStart = calendar.date(byAdding: .month, value: -6, to: deadline) ?? deadline
            let periodEnd = calendar.date(byAdding: .day, value: 1, to: deadline) ?? deadline
            return !payments.contains { payment in
                (payment.date > periodStart && payment.date < periodEnd) || (payment.nextDueDate.map { $0 > deadline } ?? false)
            }
        }
        return [context.item(.obligation(.tax, nil), date: unpaid, suggestion: payments.isEmpty)].compactMap { $0 }
    }

    // MARK: - Bakım

    /// Katalogdaki her kalem için en son yapıldığı kayıt ve varsayılan aralık.
    private func maintenanceItems(_ records: [RecordSnapshot], _ context: Context) -> [DueItem] {
        MaintenanceItem.allCases.compactMap { item in
            guard let last = records.filter({ $0.items.contains(item) }).latest else { return nil }
            let interval = rules.defaultInterval(for: item)
            let date = last.nextDueDate ?? interval?.months.flatMap { calendar.date(byAdding: .month, value: $0, to: last.date) }
            let distance = last.nextDueMileage ?? interval?.distance.flatMap { step in last.mileage.map { $0 + step } }
            return context.item(.maintenance(item), date: date, distance: distance)
        }
    }

    // MARK: - Durum hesabı

    private struct Context {
        let calculator: DueCalculator
        let vehicle: VehicleSnapshot
        let now: Date
        let perDay: Double?
        let odometer: Int?

        func item(_ subject: DueSubject, date: Date?, distance: Int? = nil, suggestion: Bool = false) -> DueItem? {
            guard date != nil || distance != nil else { return nil }
            let calendar = calculator.calendar
            let today = calendar.startOfDay(for: now)
            let daysLeft = date.map { calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: $0)).day ?? 0 }
            let distanceLeft = distance.flatMap { limit in odometer.map { limit - $0 } }

            var distanceDate: Date?
            if let distanceLeft, let perDay, perDay > 0 {
                distanceDate = calendar.date(byAdding: .day, value: Int((Double(distanceLeft) / perDay).rounded()), to: now)
            }
            let daysToDistance = distanceDate.map { calendar.dateComponents([.day], from: today, to: $0).day ?? 0 }

            let trigger: DueTrigger
            if let date, let distanceDate {
                trigger = distanceDate < date ? .distance : .date
            } else if date == nil || (distanceLeft ?? 1) <= 0 {
                trigger = .distance
            } else {
                trigger = .date
            }

            let overdue = (daysLeft ?? 1) < 0 || (distanceLeft ?? 1) < 0
            let soon = (daysLeft ?? .max) <= calculator.soonDays
                || (distanceLeft ?? .max) <= calculator.soonDistance
                || (daysToDistance ?? .max) <= calculator.soonDays

            return DueItem(vehicleID: vehicle.id, subject: subject, dueDate: date, dueDistance: distance,
                           estimatedDistanceDate: distanceDate, trigger: trigger,
                           status: overdue ? .overdue : (soon ? .soon : .ok),
                           daysLeft: daysLeft, distanceLeft: distanceLeft, isSuggestion: suggestion)
        }
    }
}

private extension Array where Element == RecordSnapshot {
    var latest: RecordSnapshot? { self.max { $0.date < $1.date } }
}

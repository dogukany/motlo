#if DEBUG
import Foundation
import MotloKit
import SwiftData

/// `--demo`: two cars with over a year of records, papers and reminders, in a
/// store kept in memory, so every screen can be seen full without touching the
/// simulator's own data; it starts over on every launch. Days are counted back
/// from today, so something is always due, close or late. With `--pro` too,
/// the second car can be changed.
enum DemoData {
    static var isOn: Bool { CommandLine.arguments.contains("--demo") }

    static func container(_ schema: Schema) throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = container.mainContext
        seedCorolla(in: context)
        seedClio(in: context)
        try context.save()
        return container
    }

    private struct Entry {
        let kind: RecordKind
        let daysAgo: Int
        var lira: Int?
        var note: String?
        var readsKm = false
    }

    // MARK: - The cars

    private static func seedCorolla(in context: ModelContext) {
        let car = vehicle("Toyota", "Corolla", year: 2019, plate: "34 KLM 482", addedDaysAgo: 400)
        context.insert(car)
        // About 15,000 km a year, so every reading fits the ones around it.
        let km = { (daysAgo: Int) in 62_000 + (400 - daysAgo) * 42 }
        let stations = ["Shell", "Opet", "BP", nil, "Shell", "Petrol Ofisi"]
        let fills = [1_850, 2_100, 1_950, 2_240, 2_050, 1_780]
        for (index, daysAgo) in stride(from: 395, through: 2, by: -12).enumerated() {
            // Dearer as the year goes on.
            let lira = fills[index % fills.count] * (100 + (395 - daysAgo) / 16) / 100
            add(Entry(kind: .fuel, daysAgo: daysAgo, lira: lira, note: stations[index % stations.count], readsKm: true),
                to: car, km: km, in: context)
        }
        let entries = [
            Entry(kind: .insurance, daysAgo: 345, lira: 6_900, note: "Trafik sigortası"),
            Entry(kind: .maintenance, daysAgo: 330, lira: 2_900, note: "Yağ değişimi", readsKm: true),
            Entry(kind: .inspection, daysAgo: 300, lira: 1_850, note: "TÜVTÜRK", readsKm: true),
            Entry(kind: .tax, daysAgo: 270, lira: 3_120, note: "MTV"),
            Entry(kind: .toll, daysAgo: 200, lira: 260, note: "Avrasya Tüneli"),
            Entry(kind: .odometer, daysAgo: 180, readsKm: true),
            Entry(kind: .maintenance, daysAgo: 150, lira: 7_450, note: "Periyodik bakım", readsKm: true),
            Entry(kind: .insurance, daysAgo: 150, lira: 18_400, note: "Kasko"),
            Entry(kind: .wash, daysAgo: 130, lira: 300),
            Entry(kind: .fine, daysAgo: 110, lira: 2_167, note: "Hız cezası"),
            Entry(kind: .repair, daysAgo: 95, lira: 3_200, note: "Ön balata", readsKm: true),
            Entry(kind: .tax, daysAgo: 90, lira: 3_120, note: "MTV"),
            Entry(kind: .wash, daysAgo: 75, lira: 250),
            Entry(kind: .toll, daysAgo: 60, lira: 995, note: "Osmangazi Köprüsü"),
            Entry(kind: .parking, daysAgo: 40, lira: 120, note: "İSPARK"),
            Entry(kind: .wash, daysAgo: 22, lira: 250),
            Entry(kind: .parking, daysAgo: 18, lira: 90, note: "İSPARK"),
            Entry(kind: .parking, daysAgo: 5, lira: 150, note: "Havalimanı otoparkı"),
            Entry(kind: .odometer, daysAgo: 1, readsKm: true),
        ]
        for entry in entries { add(entry, to: car, km: km, in: context) }

        // Two policies, one ending within the month; an inspection good for two years.
        document(.insurance, "Trafik sigortası", issuer: "Anadolu Sigorta", number: "TR-4471-2290",
                 startedDaysAgo: 345, endsInDays: 20, for: car, in: context)
        document(.insurance, "Kasko", issuer: "Allianz", number: "KS-88120-7",
                 startedDaysAgo: 150, endsInDays: 215,
                 contacts: [("Acente · Ayşe Kaya", "0532 418 27 90"), ("Yol yardım", "0850 399 99 99")],
                 for: car, in: context)
        document(.inspection, nil, issuer: "TÜVTÜRK", startedDaysAgo: 300, endsInDays: 430, for: car, in: context)
        document(.registration, nil, number: "AB 123456", for: car, in: context)

        reminder(.maintenance, "Periyodik bakım", dueInDays: 40, everyMonths: 12, for: car, in: context)
        reminder(.tax, "MTV", dueInDays: 66, everyMonths: 6, for: car, in: context)
        reminder(.other, "Kış lastiği", dueInDays: 9, for: car, in: context)
        reminder(.other, "Silecek değişimi", dueInDays: -3, for: car, in: context)
    }

    private static func seedClio(in context: ModelContext) {
        let car = vehicle("Renault", "Clio", year: 2016, plate: "06 ABC 123", addedDaysAgo: 200)
        context.insert(car)
        let km = { (daysAgo: Int) in 131_000 + (200 - daysAgo) * 30 }
        for daysAgo in stride(from: 190, through: 8, by: -20) {
            add(Entry(kind: .fuel, daysAgo: daysAgo, lira: 1_450, readsKm: true), to: car, km: km, in: context)
        }
        add(Entry(kind: .maintenance, daysAgo: 60, lira: 2_600, note: "Yağ değişimi", readsKm: true),
            to: car, km: km, in: context)
        add(Entry(kind: .wash, daysAgo: 33, lira: 200), to: car, km: km, in: context)

        // Its policy ended last week: Coming Up shows it red, with Renew.
        document(.insurance, "Trafik sigortası", issuer: "Sompo", startedDaysAgo: 370, endsInDays: -5, for: car, in: context)
        document(.registration, nil, for: car, in: context)
        reminder(.maintenance, "Periyodik bakım", dueInDays: 120, everyMonths: 12, for: car, in: context)
    }

    // MARK: - Writing them

    private static func vehicle(_ make: String, _ model: String, year: Int, plate: String,
                                addedDaysAgo: Int) -> Vehicle {
        let car = Vehicle(make: make, distanceUnit: .kilometers)
        car.model = model
        car.modelYear = year
        car.plate = plate
        // The oldest is the one the free plan keeps.
        car.createdAt = day(-addedDaysAgo)
        return car
    }

    private static func add(_ entry: Entry, to car: Vehicle, km: (Int) -> Int, in context: ModelContext) {
        let record = VehicleRecord(vehicle: car, kind: entry.kind, date: day(-entry.daysAgo))
        record.amount = entry.lira.map { $0 * Amount.scale }
        record.odometer = entry.readsKm ? km(entry.daysAgo) : nil
        record.notes = entry.note
        context.insert(record)
    }

    private static func document(_ kind: DocumentKind, _ title: String?, issuer: String? = nil, number: String? = nil,
                                 startedDaysAgo: Int? = nil, endsInDays: Int? = nil,
                                 contacts: [(String, String)] = [],
                                 for car: Vehicle, in context: ModelContext) {
        let document = Document(kind: kind, vehicle: car)
        document.title = title
        document.issuer = issuer
        document.number = number
        document.validFrom = startedDaysAgo.map { day(-$0) }
        document.validUntil = endsInDays.map(day)
        context.insert(document)
        for (position, contact) in contacts.enumerated() {
            context.insert(Contact(name: contact.0, phone: contact.1, position: position, document: document))
        }
    }

    private static func reminder(_ kind: ReminderKind, _ name: String, dueInDays: Int, everyMonths: Int? = nil,
                                 for car: Vehicle, in context: ModelContext) {
        let reminder = Reminder(kind: kind, vehicle: car)
        reminder.name = name
        reminder.dueDate = day(dueInDays)
        reminder.repeatMonths = everyMonths
        context.insert(reminder)
    }

    /// Today moved by this many days.
    private static func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
    }
}
#endif

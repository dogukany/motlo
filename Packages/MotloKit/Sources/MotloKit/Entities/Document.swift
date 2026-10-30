import Foundation
import SwiftData

extension MotloSchemaV1 {
    /// A paper the car has: its registration, an insurance policy, an inspection,
    /// anything else. Only how long it is valid; what was paid for it is a record.
    /// Renewing moves the same document on to its next period.
    @Model
    public final class Document {
        public var id: UUID = UUID()
        public var kindRaw: String = "other"
        /// The owner's name for it ("Kasko", "Full coverage"): how cover splits
        /// into policies differs by country, so motlo doesn't name them.
        public var title: String?
        /// The insurer, the inspection station.
        public var issuer: String?
        public var number: String?
        /// Read and written through `validFrom` and `validUntil` (`StoredDay`).
        public private(set) var startDay: Date?
        public private(set) var endDay: Date?
        public var remindsBeforeExpiry: Bool = false
        public var notes: String?
        public var createdAt: Date = Date.now

        @Relationship(deleteRule: .nullify)
        public var vehicle: Vehicle?
        @Relationship(deleteRule: .cascade, inverse: \Attachment.document)
        public var attachments: [Attachment]? = []
        @Relationship(deleteRule: .cascade, inverse: \Contact.document)
        public var contacts: [Contact]? = []

        public init(kind: DocumentKind, vehicle: Vehicle) {
            self.id = UUID()
            self.kindRaw = kind.rawValue
            self.vehicle = vehicle
            self.remindsBeforeExpiry = kind.hasPeriod
            self.createdAt = .now
        }
    }
}

public typealias Document = MotloSchemaV1.Document

/// Generic: no country's papers are built in; "Ruhsat" is a translation.
public enum DocumentKind: String, CaseIterable, Sendable {
    case registration, insurance, inspection, other

    /// A policy or an inspection: a start and an end, renewed period after period.
    public var hasPeriod: Bool { self == .insurance || self == .inspection }
}

extension Document {
    public var validFrom: Date? {
        get { startDay.map { StoredDay.read($0) } }
        set { startDay = newValue.map { StoredDay.store($0) } }
    }

    public var validUntil: Date? {
        get { endDay.map { StoredDay.read($0) } }
        set { endDay = newValue.map { StoredDay.store($0) } }
    }

    public var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    public var canRenew: Bool { validUntil != nil }

    public var sortedContacts: [Contact] {
        (contacts ?? []).sorted { $0.position < $1.position }
    }

    /// In the Garage and as notifications.
    public var comesUp: Bool { validUntil != nil && remindsBeforeExpiry }

    /// What is left of its period, 1 to 0, as the documents list's bars show
    /// it; 0 once it has passed, nil with no end.
    /// A period with no start is taken as a year.
    public func leftOfPeriod(now: Date = .now) -> Double? {
        guard let end = validUntil else { return nil }
        let start = validFrom ?? Calendar.current.date(byAdding: .year, value: -1, to: end) ?? end
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return min(1, max(0, end.timeIntervalSince(now) / total))
    }
}

// MARK: - Contacts

extension MotloSchemaV1 {
    /// Someone to call about a policy: the agent, the insurer's claims or
    /// roadside line. A row of its own rather than a list inside the document,
    /// so two iPhones adding one each keep both.
    @Model
    public final class Contact {
        public var id: UUID = UUID()
        /// Who it is ("Agent", "Roadside assistance").
        public var name: String?
        public var phone: String = ""
        /// CloudKit keeps no order for a relationship; the owner's order is kept here.
        public var position: Int = 0

        @Relationship(deleteRule: .nullify)
        public var document: Document?

        public init(name: String?, phone: String, position: Int, document: Document) {
            self.id = UUID()
            self.name = name
            self.phone = phone
            self.position = position
            self.document = document
        }
    }
}

public typealias Contact = MotloSchemaV1.Contact

extension Contact {
    /// A number to dial: digits and a leading plus, whatever spaces or dashes it was written with.
    public var callURL: URL? {
        let dialable = phone.filter { $0.isNumber || $0 == "+" }
        return dialable.isEmpty ? nil : URL(string: "tel:\(dialable)")
    }
}

// MARK: - Draft

/// A document as its form holds it: text as typed, nothing written until
/// `write`. Its kind was picked from the add menu, so the form never asks it.
public struct DocumentDraft: Equatable {
    public enum Mode: Equatable {
        case add(DocumentKind)
        case edit(Document)
        /// The same form with the dates moved on; then every field is written.
        case renew(Document)

        public var document: Document? {
            switch self {
            case .add: nil
            case let .edit(document), let .renew(document): document
            }
        }

        public var kind: DocumentKind {
            switch self {
            case let .add(kind): kind
            case let .edit(document), let .renew(document): document.kind
            }
        }

        public var isRenewing: Bool {
            if case .renew = self { true } else { false }
        }
    }

    public let mode: Mode
    public var title: String
    public var issuer: String
    public var number: String
    public var start: Date {
        // An end before the new start would be saved as a period of one day.
        didSet { if !endIsSet || end < start { end = Self.yearAfter(start) } }
    }
    public var end: Date
    /// Only a document without a period may have no end.
    public var expires: Bool
    public var reminds: Bool
    public var notes: String
    public var amount = ""
    public var odometer = ""
    public var contacts: [ContactDraft]
    /// Once the end is picked by hand, a new start no longer moves it.
    private var endIsSet: Bool

    public init(mode: Mode) {
        self.mode = mode
        let document = mode.document
        let start: Date, setEnd: Date?
        switch mode {
        case .add: (start, setEnd) = (.now, nil)
        case let .edit(document): (start, setEnd) = (document.validFrom ?? .now, document.validUntil)
        // Renewed, the next period starts the day this one ends and runs a year.
        case let .renew(document): (start, setEnd) = (document.validUntil ?? .now, nil)
        }
        title = document?.title ?? ""
        issuer = document?.issuer ?? ""
        number = document?.number ?? ""
        self.start = start
        end = setEnd ?? Self.yearAfter(start)
        endIsSet = setEnd != nil
        expires = mode.isRenewing || document?.validUntil != nil
        reminds = document?.remindsBeforeExpiry ?? mode.kind.hasPeriod
        notes = document?.notes ?? ""
        contacts = (document?.sortedContacts ?? []).map(ContactDraft.init)
    }

    public var kind: DocumentKind { mode.kind }

    /// The period's end as the owner picks it.
    public var pickedEnd: Date {
        get { end }
        set {
            end = newValue
            endIsSet = true
        }
    }

    public var hasEnd: Bool { kind.hasPeriod || expires }

    /// What was paid for a new or renewed period; once written, the expense is
    /// edited on its own screen.
    public var takesPayment: Bool {
        if case .edit = mode { return false }
        return kind.hasPeriod
    }

    public var reading: Int? { NumberText.positiveInt(odometer) }

    /// The day the expense is written on: the period's start, or today if it starts later.
    public var paidOn: Date { min(start, .now) }

    public func readingFits(_ vehicle: Vehicle) -> Bool {
        reading.map { vehicle.readingFits($0, on: paidOn) } ?? true
    }

    /// Only motlo's own kinds have a name without one.
    public func canSave(for vehicle: Vehicle) -> Bool {
        !(kind == .other && title.nonEmpty == nil) && readingFits(vehicle) && !contacts.lackNumber
    }

    /// The document written to: the one opened, or a new one on `vehicle`.
    public func write(for vehicle: Vehicle, currency: String, in context: ModelContext) -> Document {
        let target = mode.document ?? Document(kind: kind, vehicle: vehicle)
        if mode.document == nil { context.insert(target) }
        target.title = title.nonEmpty
        target.issuer = issuer.nonEmpty
        target.number = number.nonEmpty
        if kind.hasPeriod {
            target.validFrom = start
            target.validUntil = max(end, start)
        } else {
            target.validFrom = nil
            target.validUntil = expires ? end : nil
        }
        target.remindsBeforeExpiry = reminds
        target.notes = notes.nonEmpty
        if kind == .insurance { contacts.write(to: target, in: context) }
        if let payment = payment(for: vehicle, currency: currency) { context.insert(payment) }
        return target
    }

    /// What was paid for the period, as an ordinary expense: not linked to the
    /// document, so each can change or go on its own. Only if something was typed.
    private func payment(for vehicle: Vehicle, currency: String) -> VehicleRecord? {
        let paid = Money.stored(amount, currency: currency)
        guard takesPayment, paid != nil || reading != nil else { return nil }
        let expense = VehicleRecord(vehicle: vehicle, kind: kind == .insurance ? .insurance : .inspection, date: paidOn)
        expense.amount = paid
        expense.odometer = reading
        expense.notes = title.nonEmpty
        return expense
    }

    private static func yearAfter(_ date: Date) -> Date {
        Calendar.current.date(byAdding: .year, value: 1, to: date) ?? date
    }
}

/// A contact as it is typed; `contact` is the saved one it edits.
public struct ContactDraft: Identifiable, Equatable {
    public let id = UUID()
    public private(set) var contact: Contact?
    public var name = ""
    public var phone = ""

    public init() {}

    public init(_ contact: Contact) {
        self.contact = contact
        name = contact.name ?? ""
        phone = contact.phone
    }

    /// A number has digits; dashes or spaces alone can't be dialled.
    public var isCallable: Bool { phone.contains(where: \.isNumber) }

    /// Only what was typed tells a change.
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.phone == rhs.phone
    }
}

extension [ContactDraft] {
    /// A name typed without a number can't be called; Save waits for one.
    public var lackNumber: Bool {
        contains { ($0.name.nonEmpty != nil || $0.phone.nonEmpty != nil) && !$0.isCallable }
    }

    /// Edits the saved contacts in place, adds the new ones, deletes the removed.
    fileprivate func write(to document: Document, in context: ModelContext) {
        let kept = filter(\.isCallable)
        for old in document.contacts ?? [] where !kept.contains(where: { $0.contact === old }) {
            context.delete(old)
        }
        for (position, draft) in kept.enumerated() {
            if let contact = draft.contact {
                contact.name = draft.name.nonEmpty
                contact.phone = draft.phone.trimmed
                contact.position = position
            } else {
                context.insert(Contact(name: draft.name.nonEmpty, phone: draft.phone.trimmed, position: position,
                                       document: document))
            }
        }
    }
}

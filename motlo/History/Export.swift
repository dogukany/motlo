//
//  Export.swift
//  motlo
//
//  motlo Pro's export of a vehicle: every record as CSV for a spreadsheet,
//  written to a temporary file.
//

import Foundation
import MotloData
import MotloDomain

enum Export {
    /// Every record, oldest first. Dates are ISO 8601 and amounts use a decimal point, so
    /// any spreadsheet reads them.
    static func csv(of vehicle: Vehicle) -> URL? {
        let header = [
            String(localized: "Date"), String(localized: "Type"), String(localized: "Details"),
            String(localized: "Mileage"), String(localized: "Quantity"), String(localized: "Amount"),
            String(localized: "Currency"), String(localized: "Valid until"), String(localized: "Place"),
            String(localized: "Notes"),
        ]
        let rows = (vehicle.records ?? []).sorted { $0.date < $1.date }.map { record in
            let type = String(localized: record.kind.title)
            return [
                iso(record.date), type, record.title == type ? "" : record.title,
                record.mileage.map { String($0) } ?? "",
                record.quantity.map { NSDecimalNumber(decimal: $0).stringValue } ?? "",
                amount(record), record.currencyCode ?? "",
                record.validUntil.map(iso) ?? "", record.providerName ?? "", record.notes ?? "",
            ]
        }
        let text = ([header] + rows).map { $0.map(csvField).joined(separator: ",") }.joined(separator: "\r\n")
        // The byte order mark tells Excel the file is UTF-8.
        return write(Data(("\u{FEFF}" + text + "\r\n").utf8), name: vehicle.displayName, type: "csv")
    }

    // MARK: - Helpers

    private static func iso(_ date: Date) -> String {
        date.formatted(.iso8601.year().month().day())
    }

    private static func amount(_ record: VehicleRecord) -> String {
        guard let minor = record.amountMinor, let currency = record.currencyCode else { return "" }
        return NSDecimalNumber(decimal: Money.decimal(minor, currency: currency)).stringValue
    }

    private static func csvField(_ field: String) -> String {
        guard field.contains(where: { ",\"\n\r".contains($0) }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func write(_ data: Data, name: String, type: String) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(name.replacingOccurrences(of: "/", with: "-"))
            .appendingPathExtension(type)
        return (try? data.write(to: url)) == nil ? nil : url
    }
}

//
//  Export.swift
//  motlo
//
//  motlo Pro exports of a vehicle: its service history as a PDF to show a buyer,
//  and every record as CSV for a spreadsheet. Both are written to temporary files.
//

import MotloData
import MotloDomain
import UIKit

enum Export {
    /// Services, repairs and inspections, newest first, on A4 pages. Amounts are left out;
    /// a buyer needs what was done and when.
    static func serviceHistory(of vehicle: Vehicle) -> URL? {
        let unit = vehicle.distanceUnit
        let rows = (vehicle.records ?? [])
            .filter { [RecordKind.maintenance, .repair, .inspection].contains($0.kind) }
            .sorted { $0.date > $1.date }
            .map { record in
                let notes = record.notes.map { "<div class=\"note\">\(escaped($0))</div>" } ?? ""
                return "<tr><td>\(day(record.date))</td><td>\(escaped(record.title))\(notes)</td>"
                    + "<td class=\"number\">\(record.mileage.map(unit.format) ?? "")</td>"
                    + "<td class=\"place\">\(escaped(record.providerName ?? ""))</td></tr>"
            }
        let details = [
            vehicle.modelYear.map { String($0) },
            vehicle.fuel.map { String(localized: $0.title) },
            vehicle.odometerHistory.latest.map { unit.format($0.value) },
        ]
            .compactMap { $0 }.joined(separator: " · ")
        let html = """
            <html><head><style>
            body { font-family: -apple-system, Helvetica; font-size: 10pt; color: #1c1c1e; }
            h1 { font-size: 20pt; margin: 0 0 4pt; }
            .vehicle { font-size: 12pt; margin: 0; }
            .details { color: #6e6e73; margin: 2pt 0 18pt; }
            table { width: 100%; border-collapse: collapse; }
            th { text-align: left; color: #6e6e73; font-weight: normal; border-bottom: 1pt solid #c7c7cc; padding: 4pt; }
            td { vertical-align: top; border-bottom: 0.5pt solid #e5e5ea; padding: 6pt 4pt; }
            .number { text-align: right; white-space: nowrap; }
            .place { padding-left: 14pt; }
            .note { color: #6e6e73; font-size: 9pt; }
            .footer { color: #8e8e93; font-size: 8pt; margin-top: 18pt; }
            </style></head><body>
            <h1>\(escaped(String(localized: "Service history")))</h1>
            <p class="vehicle"><b>\(escaped(vehicle.displayName))</b> · \(escaped(vehicle.plate))</p>
            <p class="details">\(escaped(details))</p>
            <table><tr><th width="17%">\(String(localized: "Date"))</th><th width="43%">\(String(localized: "Work done"))</th>
            <th width="16%" class="number">\(String(localized: "Mileage"))</th>
            <th width="24%" class="place">\(String(localized: "Workshop"))</th></tr>
            \(rows.joined())</table>
            <p class="footer">\(escaped(String(localized: "Entered by the owner in motlo. Created on \(day(.now)).")))</p>
            </body></html>
            """
        return write(pdf(html), name: String(localized: "\(vehicle.displayName) service history"), type: "pdf")
    }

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

    /// HTML laid out on as many A4 pages as it needs.
    private static func pdf(_ html: String) -> Data {
        let renderer = A4Renderer()
        renderer.addPrintFormatter(UIMarkupTextPrintFormatter(markupText: html), startingAtPageAt: 0)
        let pages = renderer.numberOfPages
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: pages))
        return UIGraphicsPDFRenderer(bounds: A4Renderer.page).pdfData { context in
            for page in 0..<pages {
                context.beginPage()
                renderer.drawPage(at: page, in: context.pdfContextBounds)
            }
        }
    }

    private static func day(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .omitted)
    }

    private static func iso(_ date: Date) -> String {
        date.formatted(.iso8601.year().month().day())
    }

    private static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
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

/// UIKit prints to the renderer's paper; here that is A4 with margins.
nonisolated private final class A4Renderer: UIPrintPageRenderer {
    static let page = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)

    override var paperRect: CGRect { Self.page }
    override var printableRect: CGRect { Self.page.insetBy(dx: 42, dy: 48) }
}

//
//  RecordsExport.swift
//  motlo
//
//  A car's records to take out of motlo, as a spreadsheet (CSV) or as a
//  service history to hand on with the car (PDF): every record, newest
//  first, with its kind, cost, reading, fuel and note. Taken as a snapshot
//  of plain strings when the screen draws, so the file can be written away
//  from the main actor when it is shared, and written only then.
//

import CoreTransferable
import UIKit
import UniformTypeIdentifiers

/// What is exported, as text, ready to write.
nonisolated struct RecordsExport: Sendable {
    let vehicleName: String
    let subtitle: String
    let summary: [(label: String, value: String)]
    let columns: [String]
    let rows: [[String]]

    @MainActor
    init(vehicle: Vehicle, currency: String) {
        let unit = vehicle.distanceUnit
        vehicleName = vehicle.displayName
        subtitle = [vehicle.subtitle.nonEmpty, vehicle.plate?.nonEmpty].compactMap { $0 }.joined(separator: " · ")
        let records = vehicle.sortedRecords
        var summary: [(String, String)] = [
            (String(localized: "Records"), records.count.formatted()),
            (String(localized: "Total"), Money.format(records.total, currency: currency)),
        ]
        if let odometer = vehicle.odometer {
            summary.append((String(localized: "Odometer"), unit.format(odometer)))
        }
        self.summary = summary
        columns = [
            String(localized: "Date"), String(localized: "Category"), String(localized: "Amount"),
            String(localized: "Odometer"), String(localized: "Quantity"), String(localized: "Note"),
        ]
        rows = records.map { record in
            [
                record.date.formatted(date: .numeric, time: .omitted),
                record.document?.displayTitle ?? String(localized: record.kind.title),
                record.amount.map { Money.format($0, currency: currency) } ?? "",
                record.odometer.map(unit.format) ?? "",
                record.quantity.flatMap { quantity in record.quantityUnit.map { $0.format(quantity) } } ?? "",
                record.notes ?? "",
            ]
        }
    }

    private var fileStem: String {
        let name = vehicleName.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }.joined(separator: "-")
        return "motlo-\(name.isEmpty ? "records" : name)"
    }

    // MARK: - CSV

    /// Comma-separated, every field quoted, with a byte-order mark so a
    /// spreadsheet opens accented letters right.
    func writeCSV() throws -> URL {
        let lines = ([columns] + rows).map { fields in
            fields.map(Self.csvField).joined(separator: ",")
        }
        let url = FileManager.default.temporaryDirectory.appending(path: "\(fileStem).csv")
        try ("\u{FEFF}" + lines.joined(separator: "\r\n")).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// Quoted, and a note that starts like a formula ("=", "+", "-", "@")
    /// kept as text, so a spreadsheet never runs it.
    private static func csvField(_ text: String) -> String {
        let safe = text.first.map { "=+-@".contains($0) } == true ? "'" + text : text
        return "\"\(safe.replacingOccurrences(of: "\"", with: "\"\""))\""
    }

    // MARK: - PDF

    private static var title: [NSAttributedString.Key: Any] { [.font: UIFont.systemFont(ofSize: 22, weight: .bold)] }
    private static var muted: [NSAttributedString.Key: Any] {
        [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.secondaryLabel]
    }
    private static var head: [NSAttributedString.Key: Any] { [.font: UIFont.systemFont(ofSize: 9, weight: .semibold)] }
    private static var body: [NSAttributedString.Key: Any] { [.font: UIFont.systemFont(ofSize: 9)] }

    /// A4, the car and its totals at the top, then the records as a table,
    /// on as many pages as they need.
    func writePDF() throws -> URL {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margin: CGFloat = 40
        let widths: [CGFloat] = [70, 110, 80, 75, 60, 120]
        let url = FileManager.default.temporaryDirectory.appending(path: "\(fileStem).pdf")

        let (title, muted, head, body) = (Self.title, Self.muted, Self.head, Self.body)

        try UIGraphicsPDFRenderer(bounds: page).writePDF(to: url) { context in
            var y: CGFloat = 0
            func newPage() {
                context.beginPage()
                y = margin
            }
            func row(_ fields: [String], _ attributes: [NSAttributedString.Key: Any]) {
                var x = margin
                var height: CGFloat = 12
                for (field, width) in zip(fields, widths) {
                    let box = (field as NSString).boundingRect(
                        with: CGSize(width: width - 6, height: 60), options: .usesLineFragmentOrigin,
                        attributes: attributes, context: nil)
                    height = max(height, ceil(box.height))
                }
                if y + height > page.height - margin {
                    newPage()
                    // Each page starts with the column names.
                    if fields != columns { row(columns, head) }
                }
                for (field, width) in zip(fields, widths) {
                    (field as NSString).draw(with: CGRect(x: x, y: y, width: width - 6, height: height),
                                             options: .usesLineFragmentOrigin, attributes: attributes, context: nil)
                    x += width
                }
                y += height + 6
            }

            newPage()
            (vehicleName as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: title)
            y += 30
            if !subtitle.isEmpty {
                (subtitle as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: muted)
                y += 18
            }
            let totals = summary.map { "\($0.label): \($0.value)" }.joined(separator: "   ")
            (totals as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: muted)
            y += 28
            row(columns, head)
            for fields in rows { row(fields, body) }
            let footer = "motlo · \(Date.now.formatted(date: .long, time: .omitted))"
            (footer as NSString).draw(at: CGPoint(x: margin, y: page.height - margin + 12), withAttributes: muted)
        }
        return url
    }
}

nonisolated extension RecordsExport {
    /// The CSV, written when it is shared.
    struct CSV: Transferable {
        let export: RecordsExport

        static var transferRepresentation: some TransferRepresentation {
            FileRepresentation(exportedContentType: .commaSeparatedText) { item in
                SentTransferredFile(try item.export.writeCSV())
            }
        }
    }

    /// The PDF service history, written when it is shared.
    struct PDF: Transferable {
        let export: RecordsExport

        static var transferRepresentation: some TransferRepresentation {
            FileRepresentation(exportedContentType: .pdf) { item in
                SentTransferredFile(try item.export.writePDF())
            }
        }
    }
}

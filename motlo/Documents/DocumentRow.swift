//
//  DocumentRow.swift
//  motlo
//
//  A document in the Garage. As a reminder: its name, who it is with and the
//  day it ends, and how long is left, orange once it is close and red once it
//  has passed. As a document: its kind under its own name, who it is with and
//  how many files it keeps.
//

import SwiftUI

struct DocumentRow: View {
    let document: VehicleDocument
    var asReminder = false

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: document.kind.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: document.title)
                if !detail.isEmpty {
                    Text(verbatim: detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let end = document.reminderDate, let days = document.daysLeft {
                Text(verbatim: Due.remainingText(daysLeft: days, until: end))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Due.status(daysLeft: days).style)
                    .figure()
                    .layoutPriority(1)
            }
        }
        .lineLimit(1)
        .foregroundStyle(Color.primary)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        if asReminder {
            return [document.provider, document.endDate?.short].compactMap { $0 }.joined(separator: " · ")
        }
        let count = document.files?.count ?? 0
        return [
            document.name?.nonEmpty == nil ? nil : String(localized: document.kind.title),
            document.provider,
            count > 0 ? String(localized: "\(count) files") : nil,
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
    }
}

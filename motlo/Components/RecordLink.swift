//
//  RecordLink.swift
//  motlo
//
//  A record in a card's rows, the same in the Garage and in Records: it opens
//  in full, except a bare reading, which has nothing more to show, and it is
//  deleted from its context menu.
//

import SwiftData
import SwiftUI

struct RecordLink: View {
    let record: VehicleRecord

    @Environment(\.modelContext) private var context
    @State private var failure: PersistenceFailure?

    var body: some View {
        Group {
            if record.kind == .odometer {
                label
            } else {
                NavigationLink(value: record) { label }
                    .buttonStyle(.plain)
            }
        }
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive, action: delete)
        }
        .persistenceAlert($failure)
    }

    private var label: some View {
        RecordRow(record: record)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(.rect)
    }

    private func delete() {
        do {
            try context.deleteAndSave(record)
        } catch {
            failure = PersistenceFailure(error, action: .delete)
        }
    }
}

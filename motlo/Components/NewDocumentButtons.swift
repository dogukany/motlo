//
//  NewDocumentButtons.swift
//  motlo
//
//  The direct ways to add a car's papers, by what they are: liability and
//  comprehensive insurance, the inspection, and the registration while it has
//  none. The Documents list adds, under them, any other policy or paper. What
//  is picked here is what it is; its form does not ask again, and its files
//  are added in that form.
//

import SwiftUI

struct NewDocumentButtons: View {
    let vehicle: Vehicle
    /// Also any other policy or paper: only in the Documents list.
    var includesOthers = false

    @Environment(AppRouter.self) private var router

    var body: some View {
        button(.insurance, .liability)
        button(.insurance, .comprehensive)
        button(.inspection)
        if !vehicle.hasRegistration { button(.registration) }
        if includesOthers {
            Divider()
            button(.insurance, .other)
            button(.other)
        }
    }

    private func button(_ kind: DocumentKind, _ coverage: InsuranceCoverage? = nil) -> some View {
        Button { router.sheet = .document(vehicle, kind, coverage) } label: {
            Label {
                Text(coverage?.title ?? kind.title)
            } icon: {
                Image(systemName: coverage?.systemImage ?? kind.systemImage)
            }
        }
    }
}

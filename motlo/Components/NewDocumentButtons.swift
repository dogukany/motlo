//
//  NewDocumentButtons.swift
//  motlo
//
//  The direct ways to add a car's papers, by what they are, the same in every
//  country: a policy (named by its owner, "Kasko" or "Full coverage": how
//  cover is split into policies differs from country to country), the
//  inspection, and the registration while it has none. The Documents list
//  adds, under them, any other paper. What is picked here is what it is; its
//  form does not ask again, and its files are added in that form. A policy or an inspection
//  the car already has is renewed rather than added again: a second one
//  beside it would leave the old end coming up as past, though it was
//  renewed. So the car's own policies come first, each to renew.
//

import SwiftUI

struct NewDocumentButtons: View {
    let vehicle: Vehicle
    /// Also any other paper: only in the Documents list.
    var includesOthers = false

    @Environment(AppRouter.self) private var router

    var body: some View {
        ForEach(vehicle.renewable(.insurance), id: \.id) { renewButton($0) }
        button(.insurance)
        if let inspection = vehicle.renewable(.inspection).last {
            renewButton(inspection)
        } else {
            button(.inspection)
        }
        if !vehicle.hasRegistration { button(.registration) }
        if includesOthers {
            Divider()
            button(.other)
        }
    }

    /// A new paper of this kind.
    private func button(_ kind: DocumentKind) -> some View {
        Button { router.sheet = .document(vehicle, kind) } label: {
            Label {
                Text(kind.title)
            } icon: {
                Image(systemName: kind.systemImage)
            }
        }
    }

    /// One of the car's papers, renewed: its name, and when it ends under it.
    private func renewButton(_ document: Document) -> some View {
        Button { router.sheet = .renewing(document) } label: {
            Label {
                Text(verbatim: document.displayTitle)
            } icon: {
                Image(systemName: document.systemImage)
            }
            // A menu shows a button's second text under its title.
            if let end = document.validUntil {
                Text("Renew · ends \(end.short)")
            }
        }
    }
}

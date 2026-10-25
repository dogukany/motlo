//
//  NewDocumentButtons.swift
//  motlo
//
//  The direct ways to add a car's papers, by what they are, the same in every
//  country: a policy (named by its owner, "Kasko" or "Full coverage": how
//  cover is split into policies differs from country to country), an
//  inspection, and the registration while it has none. The Documents list
//  adds, under them, any other paper. What is picked here is what it is; its
//  form does not ask again, and its files are added in that form. Every one
//  adds: renewing is done on the paper itself (its row in Coming Up, its
//  detail, its ring in the Garage), and the form for a new policy or
//  inspection offers the car's own to renew instead.
//

import SwiftUI

struct NewDocumentButtons: View {
    let vehicle: Vehicle
    /// Also any other paper: only in the Documents list.
    var includesOthers = false

    @Environment(AppRouter.self) private var router

    var body: some View {
        button(.insurance)
        button(.inspection)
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
}

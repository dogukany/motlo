//
//  EmptyGarage.swift
//  motlo
//
//  The Garage with no vehicle in it: what motlo is for and the one button that
//  starts it.
//

import SwiftUI

struct EmptyGarage: View {
    let add: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            MascotBadge(size: 112)
            VStack(spacing: 6) {
                Text("Your garage is empty").font(.title2.weight(.semibold))
                Text("Add your car to keep track of what it costs.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button("Add Vehicle", action: add)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.canvas)
    }
}

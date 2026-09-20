//
//  EmptyGarage.swift
//  motlo
//
//  The Garage with no vehicle in it: what motlo is for, and the one button
//  that starts it.
//

import SwiftUI

struct EmptyGarage: View {
    @Binding var sheet: GarageSheet?

    var body: some View {
        ContentUnavailableView {
            Label("Your garage is empty", systemImage: "car")
        } description: {
            Text("Add your car and motlo keeps its dates, its services and what it costs you.")
        } actions: {
            Button("Add Vehicle") { sheet = .vehicle(nil) }
                .buttonStyle(.borderedProminent)
        }
        .navigationTitle("Garage")
    }
}

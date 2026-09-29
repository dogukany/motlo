//
//  NoVehicle.swift
//  motlo
//
//  Shown on the tabs that need a vehicle before they can show anything.
//

import SwiftUI

struct NoVehicle: View {
    var body: some View {
        ContentUnavailableView("No vehicle yet", systemImage: "car",
                               description: Text("Add your vehicle in the Garage first."))
    }
}

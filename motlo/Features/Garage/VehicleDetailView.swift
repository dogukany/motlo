//
//  VehicleDetailView.swift
//  motlo
//
//  Bir aracın tam durumu — GAR-03.
//

import SwiftUI

struct VehicleDetailView: View {
    let vehicle: VehicleSummary

    var body: some View {
        ScrollView {
            VehicleCard(vehicle: vehicle)
                .padding(16)
        }
        .background(MotloColor.paper)
        .navigationTitle(vehicle.plate)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        VehicleDetailView(vehicle: .example)
    }
}

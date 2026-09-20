//
//  DistanceSetting.swift
//  motlo
//
//  Kilometres or miles. motlo stores kilometres whatever the owner reads, so
//  this is a reading preference: switching it converts nothing and loses
//  nothing. Left alone it follows the region the phone is set to.
//

import MotloDomain
import SwiftUI

enum DistanceSetting: String, CaseIterable, Identifiable {
    case automatic, kilometers, miles

    var id: String { rawValue }

    var unit: DistanceUnit {
        switch self {
        case .kilometers: .kilometers
        case .miles: .miles
        case .automatic: Locale.current.measurementSystem == .metric ? .kilometers : .miles
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .automatic: "Automatic"
        case .kilometers: "Kilometers"
        case .miles: "Miles"
        }
    }
}

/// The unit distances are shown and typed in, on any screen that needs one.
@propertyWrapper
struct Distance: DynamicProperty {
    @AppStorage("distanceUnit") private var setting = DistanceSetting.automatic

    var wrappedValue: DistanceUnit { setting.unit }
}

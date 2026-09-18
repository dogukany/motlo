//
//  SharedDefaults.swift
//  motlo
//
//  Settings the widget reads too, kept in the App Group.
//

import Foundation
import MotloData

extension UserDefaults {
    static let shared = UserDefaults(suiteName: MotloStore.appGroup) ?? .standard
}

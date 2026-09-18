//
//  AppLink.swift
//  motlo
//
//  Links from the widgets into the app.
//

import Foundation

enum AppLink {
    static let pro = URL(string: "motlo://pro")!

    static func vehicle(_ id: UUID) -> URL {
        URL(string: "motlo://vehicle/\(id.uuidString)")!
    }
}

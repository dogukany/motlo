//
//  Snapshots.swift
//  MotloDomain
//
//  Plain values the calculations read. They mirror the stored models without
//  depending on them, so every rule here is testable without a database.
//

import Foundation

public struct OdometerSnapshot: Hashable, Sendable {
    public let date: Date
    public let value: Int

    public init(date: Date, value: Int) {
        self.date = date
        self.value = value
    }
}

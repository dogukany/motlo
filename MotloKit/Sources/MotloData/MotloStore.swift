//
//  MotloStore.swift
//  MotloData
//
//  Uygulamanın tek veri deposu. iCloud senkronizasyonu kapalı; açıldığında
//  yalnızca `cloudKitDatabase` değişir, modeller zaten uyumlu.
//

import SwiftData

public enum MotloStore {
    public static let models: [any PersistentModel.Type] = [
        Vehicle.self, VehicleRecord.self, OdometerReading.self, VehicleDocument.self,
    ]

    public static func container(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}

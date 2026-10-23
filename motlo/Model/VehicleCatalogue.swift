//
//  VehicleCatalogue.swift
//  motlo
//
//  What to suggest while someone types in their car. Taking a suggestion keeps
//  "Mercedes-Benz", "mercedes" and "Merecdes" from becoming three different
//  cars, and the same for models; ignoring it keeps what was typed.
//
//  One list for everyone, alphabetical: which cars are common depends on where
//  the owner lives and motlo does not ask. The lists are manufacturers' own
//  line-ups, and they will always be behind — nothing has to be picked from
//  them, so a missing model is never a dead end.
//

import Foundation

nonisolated enum VehicleCatalogue {
    /// Alphabetical, in the spelling the manufacturer uses.
    static let makes = [
        "Alfa Romeo", "Audi", "BMW", "BYD", "Chery", "Chevrolet", "Citroën", "Cupra", "Dacia",
        "DS", "Fiat", "Ford", "Honda", "Hyundai", "Isuzu", "Iveco", "Jaguar", "Jeep", "Kia",
        "Land Rover", "Lexus", "Mazda", "Mercedes-Benz", "MG", "Mini", "Mitsubishi", "Nissan",
        "Opel", "Peugeot", "Porsche", "Renault", "Seat", "Škoda", "Smart", "SsangYong", "Subaru",
        "Suzuki", "Tesla", "Togg", "Toyota", "Volkswagen", "Volvo",
    ]

    /// What to offer for what has been typed: names that start with it first,
    /// then names that contain it, accents and case aside. Everything while
    /// nothing is typed; nothing once the typed text is already a name here.
    static func suggestions(for typed: String, in options: [String]) -> [String] {
        let query = typed.trimmed
        guard !query.isEmpty else { return options }
        let loose: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        if options.contains(where: { $0.compare(query, options: loose) == .orderedSame }) { return [] }
        let starting = options.filter { $0.range(of: query, options: loose.union(.anchored)) != nil }
        let containing = options.filter { !starting.contains($0) && $0.range(of: query, options: loose) != nil }
        return starting + containing
    }

    /// The models motlo knows for a make, or nothing at all for one it does not.
    static func models(for make: String) -> [String] {
        let key = makes.first { $0.caseInsensitiveCompare(make) == .orderedSame } ?? make
        return models[key] ?? []
    }

    private static let models: [String: [String]] = [
        "Alfa Romeo": [
            "147", "156", "159", "4C", "Brera", "Giulia", "Giulietta", "GT", "Junior", "MiTo",
            "Stelvio", "Tonale",
        ],
        "Audi": [
            "A1", "A3", "A4", "A5", "A6", "A7", "A8", "e-tron GT", "Q2", "Q3", "Q4 e-tron", "Q5",
            "Q7", "Q8", "R8", "RS3", "RS6", "S3", "TT",
        ],
        "BMW": [
            "1 Series", "2 Series", "3 Series", "4 Series", "5 Series", "6 Series", "7 Series",
            "8 Series", "i3", "i4", "iX", "iX1", "iX3", "M2", "M3", "M4", "M5", "X1", "X2", "X3",
            "X4", "X5", "X6", "X7", "Z4",
        ],
        "BYD": [
            "Atto 3", "Dolphin", "Han", "Seal", "Seal U", "Sealion 7", "Song Plus", "Tang",
            "Yuan Plus",
        ],
        "Chery": [
            "Arrizo", "Omoda 5", "Tiggo 2", "Tiggo 4", "Tiggo 7", "Tiggo 8",
        ],
        "Chevrolet": [
            "Aveo", "Camaro", "Captiva", "Cruze", "Equinox", "Malibu", "Silverado", "Spark",
            "Tahoe", "Trax",
        ],
        "Citroën": [
            "Berlingo", "C1", "C3", "C3 Aircross", "C4", "C4 X", "C5 Aircross", "C5 X", "ë-C4",
            "Jumper", "Jumpy",
        ],
        "Cupra": [
            "Ateca", "Born", "Formentor", "Leon", "Tavascan", "Terramar",
        ],
        "Dacia": [
            "Dokker", "Duster", "Jogger", "Lodgy", "Logan", "Sandero", "Sandero Stepway", "Spring",
        ],
        "DS": [
            "DS 3", "DS 4", "DS 7", "DS 9",
        ],
        "Fiat": [
            "500", "500e", "500L", "500X", "600", "Bravo", "Doblò", "Ducato", "Egea", "Fiorino",
            "Linea", "Panda", "Punto", "Tipo", "Toro",
        ],
        "Ford": [
            "Connect", "EcoSport", "Explorer", "F-150", "Fiesta", "Focus", "Kuga", "Mondeo",
            "Mustang", "Mustang Mach-E", "Puma", "Ranger", "Tourneo Connect", "Tourneo Courier",
            "Transit", "Transit Custom",
        ],
        "Honda": [
            "Accord", "City", "Civic", "CR-V", "e:Ny1", "HR-V", "Jazz", "Pilot", "ZR-V",
        ],
        "Hyundai": [
            "Accent", "Bayon", "Elantra", "H-1", "i10", "i20", "i30", "Ioniq 5", "Ioniq 6", "Kona",
            "Santa Fe", "Staria", "Tucson",
        ],
        "Isuzu": [
            "D-Max", "MU-X", "N-Series", "Trooper",
        ],
        "Iveco": [
            "Daily", "Eurocargo", "S-Way",
        ],
        "Jaguar": [
            "E-Pace", "F-Pace", "F-Type", "I-Pace", "XE", "XF", "XJ",
        ],
        "Jeep": [
            "Avenger", "Cherokee", "Compass", "Gladiator", "Grand Cherokee", "Renegade",
            "Wrangler",
        ],
        "Kia": [
            "Carnival", "Ceed", "Cerato", "EV3", "EV6", "EV9", "Niro", "Picanto", "Rio", "Sorento",
            "Soul", "Sportage", "Stonic",
        ],
        "Land Rover": [
            "Defender", "Discovery", "Discovery Sport", "Freelander", "Range Rover",
            "Range Rover Evoque", "Range Rover Sport", "Range Rover Velar",
        ],
        "Lexus": [
            "CT", "ES", "GX", "IS", "LS", "LX", "NX", "RX", "RZ", "UX",
        ],
        "Mazda": [
            "2", "3", "6", "CX-3", "CX-30", "CX-5", "CX-60", "CX-9", "MX-5", "MX-30",
        ],
        "Mercedes-Benz": [
            "A-Class", "B-Class", "C-Class", "CLA", "CLS", "E-Class", "EQA", "EQB", "EQC", "EQE",
            "EQS", "G-Class", "GLA", "GLB", "GLC", "GLE", "GLS", "S-Class", "Sprinter", "V-Class",
            "Vito",
        ],
        "MG": [
            "Cyberster", "HS", "Marvel R", "MG3", "MG4", "MG5", "MG7", "ZS",
        ],
        "Mini": [
            "Aceman", "Clubman", "Convertible", "Cooper", "Countryman", "Paceman",
        ],
        "Mitsubishi": [
            "ASX", "Colt", "Eclipse Cross", "L200", "Lancer", "Outlander", "Pajero", "Space Star",
        ],
        "Nissan": [
            "Almera", "Ariya", "Juke", "Leaf", "Micra", "Navara", "Note", "Patrol", "Primera",
            "Qashqai", "X-Trail",
        ],
        "Opel": [
            "Astra", "Combo", "Corsa", "Crossland", "Frontera", "Grandland", "Insignia", "Mokka",
            "Vivaro", "Zafira",
        ],
        "Peugeot": [
            "108", "208", "2008", "308", "3008", "408", "508", "5008", "Boxer", "e-208", "e-2008",
            "Expert", "Partner", "Rifter",
        ],
        "Porsche": [
            "718 Boxster", "718 Cayman", "911", "Cayenne", "Macan", "Panamera", "Taycan",
        ],
        "Renault": [
            "Arkana", "Austral", "Captur", "Clio", "Duster", "Fluence", "Kadjar", "Kangoo",
            "Master", "Megane", "Megane E-Tech", "Scenic", "Symbol", "Talisman", "Trafic", "Zoe",
        ],
        "Seat": [
            "Alhambra", "Arona", "Ateca", "Ibiza", "Leon", "Mii", "Tarraco", "Toledo",
        ],
        "Škoda": [
            "Elroq", "Enyaq", "Fabia", "Kamiq", "Karoq", "Kodiaq", "Octavia", "Rapid", "Scala",
            "Superb", "Yeti",
        ],
        "Smart": [
            "#1", "#3", "Forfour", "Fortwo",
        ],
        "SsangYong": [
            "Korando", "Musso", "Rexton", "Tivoli", "Torres",
        ],
        "Subaru": [
            "BRZ", "Crosstrek", "Forester", "Impreza", "Legacy", "Levorg", "Outback", "XV",
        ],
        "Suzuki": [
            "Across", "Baleno", "Celerio", "Ignis", "Jimny", "S-Cross", "Swift", "Vitara",
        ],
        "Tesla": [
            "Cybertruck", "Model 3", "Model S", "Model X", "Model Y",
        ],
        "Togg": [
            "T10F", "T10X",
        ],
        "Toyota": [
            "Auris", "Avensis", "Aygo", "Aygo X", "bZ4X", "C-HR", "Camry", "Corolla",
            "Corolla Cross", "Highlander", "Hilux", "Land Cruiser", "Proace", "Proace City",
            "Prius", "RAV4", "Supra", "Yaris", "Yaris Cross",
        ],
        "Volkswagen": [
            "Amarok", "Arteon", "Caddy", "Golf", "ID. Buzz", "ID.3", "ID.4", "ID.5", "ID.7",
            "Jetta", "Passat", "Polo", "Sharan", "T-Cross", "T-Roc", "Taigo", "Tiguan", "Touareg",
            "Touran", "Transporter", "Up",
        ],
        "Volvo": [
            "C40", "EC40", "EX30", "EX40", "EX90", "S60", "S90", "V40", "V60", "V90", "XC40",
            "XC60", "XC90",
        ],
    ]
}

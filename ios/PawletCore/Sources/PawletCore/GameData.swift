import Foundation

/// Android ile ortak oyun verisi (game-data.json). Kimlikler değişmez, yalnız eklenir.
public struct GameData: Decodable {
    public let schemaVersion: Int
    public let defaults: Defaults
    public let needs: NeedRules
    public let levels: Levels
    public let moods: Moods
    public let economy: Economy
    public let quests: QuestRules

    public static func bundled() throws -> GameData {
        guard let url = Bundle.module.url(forResource: "game-data", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(GameData.self, from: Data(contentsOf: url))
    }
}

public struct NeedValues: Decodable, Equatable {
    public let food: Double
    public let fun: Double
    public let energy: Double
}

public struct Defaults: Decodable {
    public let needs: NeedValues
    public let coins: Int
    public let level: Int
    public let xp: Int
    public let sleepHour: Int
    public let wakeHour: Int
    public let hourlyNap: Bool
}

public struct ActionRule: Decodable {
    public let food: Double?
    public let fun: Double?
    public let energy: Double?
    public let xp: Int
    public let quest: String?
    public let eatAnimMs: Int?
    public let happyMs: Int?
    public let cooldownMs: Int?
    public let napMs: Int?
}

public struct NeedRules: Decodable {
    public let decayPerHour: NeedValues
    public let sleepEnergyPerHour: Double
    public let chargingFoodPerHour: Double
    public let maxCatchUpHours: Double
    public let actions: [String: ActionRule]
}

public struct Levels: Decodable {
    public let xpToNext: String
    public let levelUpCoins: Int
    public let questClaimXp: Int
    public let gameXp: Int
}

public struct MoodInfo: Decodable {
    public let index: Int
    public let id: String
    public let label: String
    public let color: String
}

public struct Moods: Decodable {
    public let states: [MoodInfo]
}

public struct Economy: Decodable {
    public struct Premium: Decodable { public let productId: String }
    public let startCoins: Int
    public let gameReward: String
    public let dailyAllQuestsBonus: Int
    public let premium: Premium
    public let lockedKeys: [String]
}

public struct QuestInfo: Decodable {
    public let index: Int
    public let id: String
    public let title: String
    public let target: Int
    public let reward: Int
}

public struct QuestRules: Decodable {
    public struct TestVector: Decodable {
        public let date: String
        public let seed: Int64
        public let order: [Int]
        public let today: [Int]
    }
    public struct Selection: Decodable { public let testVectors: [TestVector] }
    public let pool: [QuestInfo]
    public let perDay: Int
    public let selection: Selection
}

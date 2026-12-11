import Foundation

/// Cihazda saklanan oyuncu kaydı.
public struct SaveState: Codable, Equatable {
    public var food: Double
    public var fun: Double
    public var energy: Double
    public var updatedAt: Date
    public var firstOpen: Date
    public var xp: Int
    public var level: Int
    public var coins: Int
    public var premium = false
    public var unlocked: Set<String> = []
    public var sleepHour: Int
    public var wakeHour: Int
    public var hourlyNap: Bool
    /// "yyyyMMdd_görevId" -> ilerleme
    public var questProgress: [String: Int] = [:]
    /// "yyyyMMdd_görevId"
    public var questClaimed: Set<String> = []
    /// "yyyyMMdd" günlük 3/3 bonusu alınan günler
    public var dailyBonusDays: Set<String> = []

    public init(defaults d: Defaults, now: Date) {
        food = d.needs.food
        fun = d.needs.fun
        energy = d.needs.energy
        updatedAt = now
        firstOpen = now
        xp = d.xp
        level = d.level
        coins = d.coins
        sleepHour = d.sleepHour
        wakeHour = d.wakeHour
        hourlyNap = d.hourlyNap
    }
}

public protocol SaveStore {
    func load() -> SaveState?
    func save(_ state: SaveState)
}

public final class UserDefaultsSaveStore: SaveStore {
    private let defaults: UserDefaults
    private let key = "pawlet.save.v1"
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    public func load() -> SaveState? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SaveState.self, from: data)
    }
    public func save(_ state: SaveState) {
        if let data = try? JSONEncoder().encode(state) { defaults.set(data, forKey: key) }
    }
}

public final class MemorySaveStore: SaveStore {
    public var state: SaveState?
    public init(_ state: SaveState? = nil) { self.state = state }
    public func load() -> SaveState? { state }
    public func save(_ state: SaveState) { self.state = state }
}

/// Pil durumu. iOS'ta yalnız uygulama açıkken okunabilir.
public protocol DeviceStatus {
    var batteryPercent: Int { get }
    var isCharging: Bool { get }
}

public struct FixedDevice: DeviceStatus {
    public var batteryPercent: Int
    public var isCharging: Bool
    public init(batteryPercent: Int = 100, isCharging: Bool = false) {
        self.batteryPercent = batteryPercent
        self.isCharging = isCharging
    }
}

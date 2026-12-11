import Foundation

/// Ruh hali, Android Mood sırasıyla aynı (game-data.json > moods.states).
public enum PetMood: Int, CaseIterable {
    case sleeping = 0, awake, eating, happy, hungry, tired, napping, bored
    public var isAsleep: Bool { self == .sleeping || self == .napping }
}

public enum PetAction: String, CaseIterable {
    case feed, play, pet, rest, groom, treat, pounce
}

/// Ada, bildirim ve Dynamic Island için oyun olayları.
public enum GameEvent: Equatable {
    case levelUp(Int)
    case questDone(id: String, reward: Int)
    case dailyBonus(Int)
}

/// Oyunun çekirdeği: ihtiyaçlar, ruh hali, altın, seviye, günlük görevler, kilitler.
/// Android: Needs, Mood, Coins, Quests, Store sınıflarının karşılığı.
public final class Game {
    public let data: GameData
    public private(set) var state: SaveState
    public var device: DeviceStatus
    public var calendar: Calendar
    private let store: SaveStore
    private let now: () -> Date

    public var happyUntil = Date.distantPast
    public var eatUntil = Date.distantPast
    public var napUntil = Date.distantPast
    private var lastPet = Date.distantPast
    private var lastPounce = Date.distantPast
    private var lastSaved = Date.distantPast
    public private(set) var events: [GameEvent] = []

    public init(
        data: GameData,
        store: SaveStore,
        device: DeviceStatus = FixedDevice(),
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.data = data
        self.store = store
        self.device = device
        self.calendar = calendar
        self.now = now
        state = store.load() ?? SaveState(defaults: data.defaults, now: now())
    }

    // MARK: İhtiyaçlar

    /// Geçen süreye göre tokluk, neşe ve enerjiyi günceller (en çok 72 saat yakalar).
    public func update() {
        let t = now()
        var hours = t.timeIntervalSince(state.updatedAt) / 3600
        if hours < 0.0005 { return }
        state.updatedAt = t
        hours = min(hours, data.needs.maxCatchUpHours)
        let decay = data.needs.decayPerHour
        state.food += decay.food * hours
        if device.isCharging { state.food += data.needs.chargingFoodPerHour * hours }
        state.fun += decay.fun * hours
        state.energy += isSleepTime(t) ? data.needs.sleepEnergyPerHour * hours : decay.energy * hours
        clamp()
        if t.timeIntervalSince(lastSaved) > 60 { save() }
    }

    public func perform(_ action: PetAction) {
        guard let rule = data.needs.actions[action.rawValue] else { return }
        let t = now()
        if action == .pounce {
            if t.timeIntervalSince(lastPounce) < Double(rule.cooldownMs ?? 0) / 1000 { return }
            lastPounce = t
            update()
            state.fun += rule.fun ?? 0
            state.energy += rule.energy ?? 0
            clamp()
            addXp(rule.xp)
            return
        }
        if action == .pet {
            update()
            let cooldown = Double(rule.cooldownMs ?? 0) / 1000
            if t.timeIntervalSince(lastPet) > cooldown {
                lastPet = t
                addQuest("pet")
                state.fun += rule.fun ?? 0
                clamp()
                addXp(rule.xp)
            }
            happyUntil = t + ms(rule.happyMs)
            save()
            return
        }
        if let quest = rule.quest { addQuest(quest) }
        update()
        state.food += rule.food ?? 0
        state.fun += rule.fun ?? 0
        state.energy += rule.energy ?? 0
        clamp()
        addXp(rule.xp)
        if let m = rule.eatAnimMs { eatUntil = t + ms(m) }
        if let m = rule.happyMs { happyUntil = t + ms(m) } else if action == .treat { happyUntil = t + 2.5 }
        if let m = rule.napMs { napUntil = t + ms(m) }
        save()
    }

    private func clamp() {
        state.food = min(100, max(0, state.food))
        state.fun = min(100, max(0, state.fun))
        state.energy = min(100, max(0, state.energy))
    }

    private func ms(_ value: Int?) -> TimeInterval { Double(value ?? 0) / 1000 }

    // MARK: Ruh hali

    public func isSleepTime(_ date: Date) -> Bool {
        let h = calendar.component(.hour, from: date)
        let s = state.sleepHour, w = state.wakeHour
        return s > w ? (h >= s || h < w) : (h >= s && h < w)
    }

    public var mood: PetMood {
        let t = now()
        if t < happyUntil { return .happy }
        if t < eatUntil { return .eating }
        update()
        if device.isCharging { return .eating }
        if t < napUntil { return .napping }
        if device.batteryPercent <= 15 || state.food < 15 { return .hungry }
        if isSleepTime(t) { return .sleeping }
        if device.batteryPercent < 30 || state.energy < 15 { return .tired }
        if state.fun < 15 { return .bored }
        if state.hourlyNap && calendar.component(.minute, from: t) >= 30 { return .napping }
        return .awake
    }

    public func moodLabel(_ m: PetMood) -> String {
        data.moods.states.first { $0.index == m.rawValue }?.label ?? ""
    }

    /// Kaçıncı gün (ilk açılış 1. gün).
    public var day: Int { Int(now().timeIntervalSince(state.firstOpen) / 86_400) + 1 }

    // MARK: Altın ve seviye

    public static func xpToNext(level: Int) -> Int { 40 + 20 * level }

    public func addXp(_ amount: Int) {
        state.xp += amount
        while state.xp >= Self.xpToNext(level: state.level) {
            state.xp -= Self.xpToNext(level: state.level)
            state.level += 1
            state.coins += data.levels.levelUpCoins
            events.append(.levelUp(state.level))
        }
        save()
    }

    public func addCoins(_ amount: Int) {
        state.coins += amount
        save()
    }

    public func spend(_ amount: Int) -> Bool {
        guard state.coins >= amount else { return false }
        state.coins -= amount
        save()
        return true
    }

    // MARK: Günlük görevler

    public func dayKey(_ date: Date? = nil) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date ?? now())
        return String(format: "%04d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Bugünün görevleri (havuz sıra numaraları), Android ile birebir.
    public static func questOrder(seed: Int64, poolSize: Int) -> [Int] {
        var rnd = JavaRandom(seed: seed)
        var list = Array(0..<poolSize)
        rnd.shuffle(&list)
        return list
    }

    public var todayQuests: [QuestInfo] {
        let order = Self.questOrder(seed: Int64(dayKey()) ?? 0, poolSize: data.quests.pool.count)
        return order.prefix(data.quests.perDay).map { data.quests.pool[$0] }
    }

    public func progress(_ quest: QuestInfo) -> Int { state.questProgress["\(dayKey())_\(quest.id)"] ?? 0 }
    public func isDone(_ quest: QuestInfo) -> Bool { progress(quest) >= quest.target }
    public func isClaimed(_ quest: QuestInfo) -> Bool { state.questClaimed.contains("\(dayKey())_\(quest.id)") }

    /// max: puan görevi için en yüksek değeri tut.
    public func addQuest(_ id: String, amount: Int = 1, max useMax: Bool = false) {
        guard let quest = todayQuests.first(where: { $0.id == id }) else { return }
        let key = "\(dayKey())_\(id)"
        let wasDone = isDone(quest)
        let old = state.questProgress[key] ?? 0
        state.questProgress[key] = useMax ? Swift.max(old, amount) : old + amount
        if !wasDone && isDone(quest) { events.append(.questDone(id: id, reward: quest.reward)) }
        let today = dayKey()
        if todayQuests.allSatisfy(isDone) && !state.dailyBonusDays.contains(today) {
            state.dailyBonusDays.insert(today)
            state.coins += data.economy.dailyAllQuestsBonus
            events.append(.dailyBonus(data.economy.dailyAllQuestsBonus))
        }
        save()
    }

    @discardableResult
    public func claim(_ quest: QuestInfo) -> Bool {
        guard isDone(quest), !isClaimed(quest) else { return false }
        state.questClaimed.insert("\(dayKey())_\(quest.id)")
        state.coins += quest.reward
        addXp(data.levels.questClaimXp)
        return true
    }

    // MARK: Kilitler

    public func has(_ key: String) -> Bool {
        !data.economy.lockedKeys.contains(key) || state.premium || state.unlocked.contains(key)
    }

    public func unlock(_ key: String) {
        state.unlocked.insert(key)
        save()
    }

    public func setPremium(_ value: Bool) {
        state.premium = value
        save()
    }

    public func setSleepHours(sleep: Int, wake: Int, hourlyNap: Bool) {
        state.sleepHour = sleep
        state.wakeHour = wake
        state.hourlyNap = hourlyNap
        save()
    }

    public func takeEvents() -> [GameEvent] {
        defer { events.removeAll() }
        return events
    }

    public func save() {
        lastSaved = now()
        store.save(state)
    }
}

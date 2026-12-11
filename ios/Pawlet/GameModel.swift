import SwiftUI
import UIKit
import PawletCore

/// iPhone pil durumu (yalnız uygulama açıkken okunur).
struct PhoneBattery: DeviceStatus {
    var batteryPercent: Int {
        let level = UIDevice.current.batteryLevel
        return level < 0 ? 100 : Int(level * 100)
    }
    var isCharging: Bool {
        let s = UIDevice.current.batteryState
        return s == .charging || s == .full
    }
}

@MainActor
final class GameModel: ObservableObject {
    let game: Game
    @Published var tick = 0
    @Published var toast: String?

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let data = try! GameData.bundled()
        game = Game(data: data, store: UserDefaultsSaveStore(), device: PhoneBattery())
        // Ekran görüntüsü için: birkaç eylem yapılmış hali göster.
        if ProcessInfo.processInfo.arguments.contains("-pawletDemo") {
            for action in [PetAction.feed, .play, .pet, .feed] { game.perform(action) }
            _ = game.takeEvents()
        }
    }

    func perform(_ action: PetAction) {
        game.perform(action)
        refresh()
    }

    func claim(_ quest: QuestInfo) {
        game.claim(quest)
        refresh()
    }

    func refresh() {
        game.update()
        if let event = game.takeEvents().last { toast = Self.text(event) }
        tick += 1
    }

    static func text(_ event: GameEvent) -> String {
        switch event {
        case .levelUp(let level): return "Seviye \(level)! +50 altın"
        case .questDone(_, let reward): return "Görev tamam! +\(reward) altın"
        case .dailyBonus(let bonus): return "Günlük hedef tamam · +\(bonus) altın"
        }
    }
}

import UIKit

/// Android NativeIsland karşılığı: iOS'ta Canlı Etkinlik / Dynamic Island. (Geçici iskelet)
enum NativeIsland {
    static func supported() -> Bool { false }
    static func notifAllowed() -> Bool { false }
    static func promotedApi() -> Bool { false }
    static func canPromote() -> Bool { false }
    static func show(_ e: Island.Ev) {}
    static func cancel() {}
    static func settings() {}
}

/// Android CatWidget karşılığı: ana ekran widget'ını yeniler. (Geçici iskelet)
enum CatWidget {
    static func refresh() {}
}

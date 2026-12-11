import Foundation
import ActivityKit

// Uygulama ve widget uzantısının ikisi de derler. Uygulamadaki Android adlı tiplerle
// (Island, Mood, Color...) çakışmasın diye adlar "Pawlet" ile başlar; SwiftUI kullanılmaz.

/// Canlı Etkinlik (Dynamic Island / kilit ekranı) verisi. Android NativeIsland bildiriminin karşılığı.
struct PawletActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Island.CAT kategorisi ("charge", "hunger"...)
        var cat: String
        var title: String
        var sub: String
        /// sağdaki kısa metin (Android setShortCriticalText)
        var right: String
        /// kategori rengi (ARGB Int)
        var color: Int
        /// 0...1; negatifse ilerleme halkası yok
        var progress: Double
        /// Island.A_* canlandırma türü
        var anim: Int
        /// ruh hali (Mood.get), metni ve rengi
        var mood: Int
        var moodText: String
        var moodColor: Int
        /// güncelleme zamanı (ms): hayvan resmi yeniden okunsun
        var at: Int
    }
    var name: String = "Pawlet"
}

/// Uygulama ile widget arasında paylaşılan App Group verisinin adları.
enum PawletShared {
    static let appGroup = "group.com.pawlet.islandpet"
    /// SharedPreferences.p anahtar öneki (AndroidRuntime.swift ile aynı)
    static let prefsPrefix = "p."
    /// ana ekran widget'ının hayvan resmi (300x300 nokta, 2x piksel)
    static let petFile = "widget_pet.png"
    /// Canlı Etkinlik için küçük hayvan başı (60x60 nokta, 2x piksel)
    static let headFile = "island_head.png"

    // SharedPreferences.p anahtarları (önek olmadan)
    static let K_ST = "w_st"
    static let K_MOOD = "w_mood"
    static let K_MOODCOL = "w_moodCol"
    static let K_LINE = "w_line"
    static let K_FOOD = "w_food"
    static let K_FUN = "w_fun"
    static let K_ENERGY = "w_energy"
    static let K_AT = "w_at"

    static func containerURL() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }
    static func fileURL(_ name: String) -> URL? { containerURL()?.appendingPathComponent(name) }

    /// Android Needs.color
    static func needColor(_ v: Double) -> Int { v > 50 ? 0xFF8FB38A : v > 25 ? 0xFFC9A45C : 0xFFC97B6E }
}

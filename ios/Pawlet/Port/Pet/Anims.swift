import UIKit

/// Adadaki hayvan animasyonları. 5 tanesi ücretsiz; diğerleri reklamla (ya da Premium ile) açılır. Aynı anda en fazla 5 tanesi seçili olur. (Android Anims.java)
enum Anims {
    static let ALL = -1, MAX = 5
    // id, ad, tür (-1 hepsi; 0 kedi,1 köpek,2 tavşan,3 tilki,4 panda,5 penguen), süre (sn), simge
    static var ID = ["run", "ball", "hop", "peek", "yawn", "fly", "flip", "dance", "peekb", "look", "stroll", "tail", "nod", "wave", "sneeze", "hearts", "zoom", "sing", "stars", "fish", "bone", "pant", "carrot", "superhop", "dive", "bamboo", "roll", "waddle", "slide"]
    static var NAME = ["Koşu", "Yumak", "Zıplama", "Gözetleme", "Esneme", "Kelebek kovalama", "Takla", "Dans", "Aşağıdan bakış", "Etrafa bakınma", "Gezinti", "Kuyruk kovalama", "Uyuklama", "Selam", "Hapşırma", "Kalp yağmuru", "Çılgın koşu", "Şarkı", "Yıldız yakalama", "Balık avı", "Kemik", "Dil çıkarma", "Havuç", "Süper zıplama", "Kar dalışı", "Bambu", "Yuvarlanma", "Paytak yürüyüş", "Göbek kayması"]
    static var ICON = ["🏃", "🧶", "⬆", "👀", "🥱", "🦋", "🤸", "💃", "🙈", "🔍", "🚶", "🌀", "😴", "👋", "🤧", "💕", "⚡", "🎵", "⭐", "🐟", "🦴", "👅", "🥕", "🚀", "❄", "🎋", "🐼", "🐧", "🛷"]
    static var SP = [Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, Anims.ALL, 0, 1, 1, 2, 2, 3, 4, 4, 5, 5]
    static var DUR: [CGFloat] = [4.6, 5, 1.8, 4.2, 2.4, 5.5, 2.2, 4.2, 3.6, 3, 6, 3.2, 3.5, 2.6, 2.6, 3.5, 4.5, 4, 4.5, 4.5, 4.5, 3, 4, 2.2, 3.2, 4, 1.6, 5, 3.6]
    static let DEF = "run,ball,hop,peek,yawn"
    static func idx(_ id: String) -> Int {
        for i in 0..<ID.count where ID[i] == id { return i }
        return -1
    }
    static func free(_ i: Int) -> Bool { i < 5 }
    static func has(_ i: Int) -> Bool { Anims.free(i) || Store.premium() || SharedPreferences.p.getBoolean("unl_an_" + ID[i], false) }
    static func unlock(_ i: Int) { SharedPreferences.p.edit().putBoolean("unl_an_" + ID[i], true).apply() }
    static func fits(_ i: Int, _ species: Int) -> Bool { SP[i] == ALL || SP[i] == species }
    static func selected() -> [String] {
        var r: [String] = []
        let v: String = SharedPreferences.p.getString("anims", DEF)
        for s in v.components(separatedBy: ",") where idx(s) >= 0 { r.append(s) }
        return r
    }
    static func save(_ l: [String]) { SharedPreferences.p.edit().putString("anims", l.joined(separator: ",")).apply() }
    /** seçili ve bu türe uyan animasyonlar (boşsa ücretsizler) */
    static func active(_ species: Int) -> [Int] {
        var r: [Int] = []
        for s in selected() {
            let i = idx(s)
            if i >= 0 && has(i) && fits(i, species) { r.append(i) }
        }
        if r.isEmpty { for i in 0..<5 { r.append(i) } }
        return r
    }
    static func unlockedCount() -> Int {
        var n = 0
        for i in 0..<ID.count where has(i) { n += 1 }
        return n
    }
}

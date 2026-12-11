import UIKit

/// Oda eşyaları: 120x60 birimlik odada x konumuyla durur. Çizim RoomArt'ta. (Android Furniture.java)
/// Not: Java'daki LinkedHashMap<String,Float> için sıralı küçük bir eşlem Furniture.LinkedHashMap olarak eklendi
/// (Java metot adlarıyla: get, put, remove, containsKey, keySet, entrySet, isEmpty, size).
enum Furniture {
    static var IDS = ["house", "bowl", "window", "clock", "shelf", "art", "tv", "rug", "plant", "cushion", "lamp", "tree", "aqua", "water", "fire", "books"]
    static var NAMES = ["Kedi evi", "Mama kabı", "Pencere", "Saat", "Raf", "Tablo", "Televizyon", "Halı", "Saksı", "Minder", "Lambader", "Tırmalama ağacı", "Akvaryum", "Su kabı", "Şömine", "Kitaplık"]
    static var W: [CGFloat] = [24, 10, 24, 8, 20, 14, 20, 42, 8, 14, 8, 16, 18, 7, 22, 14]
    static var KIND: [Int] = [1, 1, 0, 0, 0, 0, 1, 2, 1, 1, 1, 1, 1, 1, 1, 1] // 0 duvar, 1 zemin, 2 halı
    static let DEF = "house:72,bowl:46,water:58,window:12,clock:53,rug:22,plant:108,shelf:86"
    static var WALLS: [Int] = [0xFFE9DCC6, 0xFFB9C9B0, 0xFF9FB6CC, 0xFFD4A58E, 0xFFC2B3D6, 0xFF3A3F55]
    static var WALL_N = ["Krem", "Adaçayı", "Gök", "Kiremit", "Lila", "Gece"]
    static var FLOORS: [Int] = [0xFFB07A4E, 0xFFD8B184, 0xFFA9ADB3, 0xFF7E9A7A, 0xFFC98E8E]
    static var FLOOR_N = ["Meşe", "Açık ahşap", "Taş", "Yeşil", "Pembe"]

    static func idx(_ id: String) -> Int { IDS.firstIndex(of: id) ?? -1 }
    static func required(_ id: String) -> Bool { id == "house" || id == "bowl" }
    static func key(_ id: String) -> String { "it_" + id }

    static func load() -> LinkedHashMap<String, CGFloat> {
        let m = LinkedHashMap<String, CGFloat>()
        let s = SharedPreferences.p.getString("room", DEF)
        for part in s.components(separatedBy: ",") {
            let a = part.components(separatedBy: ":")
            if a.count == 2 && idx(a[0]) >= 0, let v = Double(a[1].trimmingCharacters(in: .whitespaces)) { m.put(a[0], CGFloat(v)) }
        }
        if !m.containsKey("house") { m.put("house", 70) }
        if !m.containsKey("bowl") { m.put("bowl", 43) }
        return m
    }

    static func save(_ m: LinkedHashMap<String, CGFloat>) {
        var b = ""
        for e in m.entrySet() {
            if !b.isEmpty { b += "," }
            b += e.key + ":" + String(jround(e.value))
        }
        SharedPreferences.p.edit().putString("room", b).apply()
    }

    static var WPAT = ["Düz", "Çizgili", "Puantiye", "Tuğla", "Lambri"]
    static var FPAT = ["Parke", "Dama", "Halıfleks"]

    static func top(_ id: String) -> CGFloat {
        switch id {
        case "window": return 2.5
        case "clock": return 5.4
        case "shelf": return 11.5
        case "art": return 6.6
        case "tv": return 15
        case "rug": return 44.2
        case "plant": return 22.5
        case "cushion": return 35.6
        case "lamp": return 8.5
        case "tree": return 13.6
        case "aqua": return 19.8
        case "house": return 11.6
        case "bowl": return 36.3
        case "water": return 37
        case "fire": return 17.8
        case "books": return 11.5
        default: return 34
        }
    }

    static func bottom(_ id: String) -> CGFloat {
        switch id {
        case "window": return 27
        case "clock": return 20
        case "shelf": return 22.3
        case "art": return 20.5
        case "rug": return 56.2
        default: return 41.2
        }
    }

    /// Java LinkedHashMap karşılığı: ekleme sırasını korur.
    final class LinkedHashMap<K: Hashable, V> {
        private(set) var keys: [K] = []
        private var vals: [K: V] = [:]
        init() {}

        func get(_ k: K) -> V? { vals[k] }
        func put(_ k: K, _ v: V) { if vals[k] == nil { keys.append(k) }; vals[k] = v }
        func remove(_ k: K) { if vals.removeValue(forKey: k) != nil { keys.removeAll { $0 == k } } }
        func containsKey(_ k: K) -> Bool { vals[k] != nil }
        func keySet() -> [K] { keys }
        func entrySet() -> [(key: K, value: V)] { keys.compactMap { k in vals[k].map { (key: k, value: $0) } } }
        func isEmpty() -> Bool { keys.isEmpty }
        func size() -> Int { keys.count }
        func toString() -> String { "{" + entrySet().map { "\($0.key)=\($0.value)" }.joined(separator: ", ") + "}" }
    }
}

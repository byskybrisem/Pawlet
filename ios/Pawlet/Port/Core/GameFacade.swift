import UIKit
import Combine
import PawletCore

// Android'deki Needs, Mood, Coins, Quests, Store, Hub, Island sınıflarının Java adlarıyla
// iOS karşılığı. Mantık PawletCore.Game'de (test edildi); burası yalnız köprü.
// Kural: Java'daki Context parametresi düşer. Needs.feed(c) -> Needs.feed()

/// SwiftUI ekranlarını yenilemek için ortak sinyal.
final class AppBus: ObservableObject {
    static let shared = AppBus()
    @Published var tick = 0
    func bump() {
        if Thread.isMainThread { tick &+= 1 } else { DispatchQueue.main.async { self.tick &+= 1 } }
    }
}

enum Core {
    static let game: Game = {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let g = Game(data: try! GameData.bundled(),
                     store: UserDefaultsSaveStore(defaults: SharedPreferences.p.d),
                     device: PhoneBattery())
        if ProcessInfo.processInfo.arguments.contains("-pawletDemo") {
            for a in [PetAction.feed, .play, .pet, .feed] { g.perform(a) }
            _ = g.takeEvents()
        }
        return g
    }()

    /// Oyun olaylarını Java'daki gibi adaya iletir ve ekranları yeniler.
    static func flush() {
        for e in game.takeEvents() {
            switch e {
            case .levelUp(let level):
                Needs.leveledAt = JSys.currentTimeMillis()
                Island.post("level", Island.A_STAR, "Seviye \(level)!", "Harika bakıyorsun · +50 altın", "★", 0xFFF2C14E, -1, 5000, 0)
            case .questDone(let id, let reward):
                let i = Quests.ID.firstIndex(of: id) ?? 0
                Island.post("goal", Island.A_STAR, "Görev tamam!", "\(Quests.TITLE[i]) · +\(reward) altın", "✓", 0xFF8FD18A, 1, 4500, 0)
            case .dailyBonus(let bonus):
                Island.post("goal", Island.A_COIN, "Günlük hedef tamam", "3/3 görev · +\(bonus) altın bonus", "+\(bonus)", 0xFFF2C14E, 1, 5500, 0)
            }
        }
        AppBus.shared.bump()
    }

    static func ms(_ d: Date) -> Int { d == .distantPast ? 0 : Int(d.timeIntervalSince1970 * 1000) }
    static func date(_ ms: Int) -> Date { Date(timeIntervalSince1970: Double(ms) / 1000) }
}

enum Needs {
    static var food: CGFloat { CGFloat(Core.game.state.food) }
    static var fun: CGFloat { CGFloat(Core.game.state.fun) }
    static var energy: CGFloat { CGFloat(Core.game.state.energy) }
    static var xp: Int { Core.game.state.xp }
    static var level: Int { Core.game.state.level }
    static var leveledAt = 0

    static func update() { Core.game.update() }
    static func save() { Core.game.save() }
    static func feed() { act(.feed) }
    static func play() { act(.play) }
    static func pet() { act(.pet) }
    static func rest() { act(.rest); Mood.refresh() }
    static func groom() { act(.groom) }
    static func treat() { act(.treat) }
    static func pounce() { act(.pounce) }
    static func color(_ v: CGFloat) -> Int { v > 50 ? 0xFF8FB38A : v > 25 ? 0xFFC9A45C : 0xFFC97B6E }
    static func need(_ l: Int) -> Int { Game.xpToNext(level: l) }
    static func addXp(_ n: Int) { Core.game.addXp(n); Core.flush() }
    static func days() -> Int { Core.game.update(); return Core.game.day }
    private static func act(_ a: PetAction) { Core.game.perform(a); Core.flush() }
}

enum Mood {
    static let TXT = ["Uyuyor", "Uyanık", "Yemek yiyor", "Mutlu!", "Acıktı", "Yorgun", "Şekerleme", "Sıkıldı"]
    static let COL = [0xFFA8B8D0, 0xFFC9CDD4, 0xFFA9C4A0, 0xFFD9C08A, 0xFFD9A08A, 0xFFA0A3AA, 0xFFA8B8D0, 0xFFB9A3D0]

    static var happyUntil: Int { get { Core.ms(Core.game.happyUntil) } set { Core.game.happyUntil = Core.date(newValue) } }
    static var eatUntil: Int { get { Core.ms(Core.game.eatUntil) } set { Core.game.eatUntil = Core.date(newValue) } }
    static var napUntil: Int { get { Core.ms(Core.game.napUntil) } set { Core.game.napUntil = Core.date(newValue) } }

    static func bat() -> Int { Core.game.device.batteryPercent }
    static func charging() -> Bool { Core.game.device.isCharging }
    static func sleepTime() -> Bool { Core.game.isSleepTime(Date()) }

    private static var cacheAt = 0, cache = 1
    static func get() -> Int {
        let now = JSys.currentTimeMillis()
        if now < happyUntil { return 3 }
        if now < eatUntil { return 2 }
        if now - cacheAt < 1000 { return cache }
        cacheAt = now
        Core.game.update()
        cache = Core.game.mood.rawValue
        return cache
    }
    static func refresh() { cacheAt = 0 }
    static func asleep(_ st: Int) -> Bool { st == 0 || st == 6 }

    // Ayarlar ekranı için (Android: "sleep", "wake", "nap" anahtarları)
    static var sleepHour: Int { Core.game.state.sleepHour }
    static var wakeHour: Int { Core.game.state.wakeHour }
    static var nap: Bool { Core.game.state.hourlyNap }
    static func setSleep(_ sleep: Int, _ wake: Int, _ nap: Bool) {
        Core.game.setSleepHours(sleep: sleep, wake: wake, hourlyNap: nap); refresh(); Core.flush()
    }

    static func until(_ st: Int) -> String {
        let minute = Calendar.current.component(.minute, from: Date())
        if st == 6 { return "uyanmasına \(60 - minute) dk" }
        if st == 0 { return "sabah \(wakeHour):00'de uyanır" }
        if st == 4 { return "mama ister" }
        if st == 7 { return "oyun ister" }
        if st == 5 { return "dinlenmeli" }
        if st == 1 && nap { return "şekerlemeye \(30 - minute) dk" }
        return ""
    }
}

enum Coins {
    static func get() -> Int { Core.game.state.coins }
    static func add(_ n: Int) { Core.game.addCoins(n); Core.flush() }
    @discardableResult static func spend(_ n: Int) -> Bool { let ok = Core.game.spend(n); Core.flush(); return ok }
}

enum Quests {
    static let ID = ["feed", "play", "pet", "game", "score", "anim", "treat"]
    private static var pool: [QuestInfo] { Core.game.data.quests.pool }
    static var TITLE: [String] { pool.map(\.title) }
    static var TARGET: [Int] { pool.map(\.target) }
    static var REWARD: [Int] { pool.map(\.reward) }

    static func day() -> String { Core.game.dayKey() }
    static func today() -> [Int] { Core.game.todayQuests.compactMap { ID.firstIndex(of: $0.id) } }
    static func prog(_ i: Int) -> Int { Core.game.progress(pool[i]) }
    static func done(_ i: Int) -> Bool { Core.game.isDone(pool[i]) }
    static func claimed(_ i: Int) -> Bool { Core.game.isClaimed(pool[i]) }
    static func isToday(_ i: Int) -> Bool { today().contains(i) }
    static func inc(_ id: String) { add(id, 1, false) }
    static func add(_ id: String, _ n: Int, _ max: Bool) { Core.game.addQuest(id, amount: n, max: max); Core.flush() }
    @discardableResult static func claim(_ i: Int) -> Bool { let ok = Core.game.claim(pool[i]); Core.flush(); return ok }
    static func doneCount() -> Int { today().filter(done).count }
    static func check() {}
}

enum Store {
    static var LOCKED: Set<String> { Set(Core.game.data.economy.lockedKeys) }
    static func premium() -> Bool { Core.game.state.premium }
    static func setPremium(_ v: Bool) { Core.game.setPremium(v); Core.flush() }
    static func has(_ key: String) -> Bool { Core.game.has(key) }
    static func unlock(_ key: String) { Core.game.unlock(key); Core.flush() }
    static func lockedLeft() -> Int { LOCKED.filter { !has($0) }.count }
}

/// Ekranlar arası anlık durum (Android Hub). iOS'ta erişilebilirlik servisi yok: svc hep nil.
enum Hub {
    static var fgPkg = ""
    static var editing = false
    static var noteText = ""
    static var noteAt = 0
    static var noteColor = 0xFFD9A08A
    static func note(_ t: String, _ col: Int) { noteText = t; noteColor = col; noteAt = JSys.currentTimeMillis() }
    static var svc: AnyObject? = nil
    static var cutout = "Dynamic Island"
}

enum Crash {
    static func install() {}
    static func log(_ whereText: String, _ e: Error?) {
        let msg = "\(whereText) · \(e.map { "\($0)" } ?? "")"
        SharedPreferences.p.edit().putString("crash", msg).apply()
    }
}

enum Diag { static func add(_ s: String) {} }

/// iOS'ta uygulama kullanım süresi okunamaz; Android ekranları boş veriyle çalışsın diye.
enum Usage {
    static func key(_ pk: String?) -> String? { nil }
    static func name(_ k: String) -> String { k == "ig" ? "Instagram" : "TikTok" }
    static func get(_ k: String) -> [Int] { [0, 0, 0, 0] }
    static func sess(_ k: String) -> Int { 0 }
    static func resetIn(_ k: String) -> Int { 0 }
    static func limitMin(_ k: String) -> Int { SharedPreferences.p.getInt("lim_" + k, 0) }
    static func dayTotal(_ ago: Int) -> [Int] { [0, 0, 0, 0] }
    static func fmt(_ sec: Int) -> String { let h = sec / 3600, mi = sec / 60 % 60; return h > 0 ? "\(h) sa \(mi) dk" : "\(mi) dk" }
    static func save() {}
    @discardableResult static func tick(_ fg: String, _ screenOn: Bool) -> Bool { false }
    static func reel(_ k: String) {}
}

/// Akıllı Ada olayları (Android Island). iOS'ta: uygulama içi ada + Canlı Etkinlik (Dynamic Island).
enum Island {
    static let CAT = ["charge", "battery", "hunger", "happy", "goal", "reward", "remind", "level", "social"]
    static let CAT_N = ["Şarj", "Düşük pil", "Açlık ve ihtiyaçlar", "Mutluluk", "Günlük hedefler", "Oyun ödülleri", "Hatırlatmalar", "Seviye atlama", "Sosyal medya süresi"]
    static let A_EAT = 0, A_HUNGRY = 1, A_HAPPY = 2, A_COIN = 3, A_STAR = 4, A_BELL = 5, A_SLEEPY = 6, A_FULL = 7

    final class Ev {
        var cat = "", title = "", sub = "", right = ""
        var anim = 0, color = 0
        var progress: CGFloat = -1
        var start = 0, dur = 0
    }

    static var cur: Ev?
    static var lastBy = [Int](repeating: 0, count: 9)
    /// Uygulama içi ada çizimi yeni olayı göstersin (Android InApp.listener).
    static var inAppListener: (() -> Void)?

    static func sp() -> SharedPreferences { SharedPreferences.p }
    static func on() -> Bool { sp().getBoolean("isl_on", true) }
    static func catOn(_ cat: String) -> Bool { sp().getBoolean("isl_cat_" + cat, true) }
    static func mode() -> Int { sp().getInt("isl_mode", 0) }
    static func intensity() -> Int { sp().getInt("isl_anim", 1) }
    static func idx(_ cat: String) -> Int { CAT.firstIndex(of: cat) ?? 0 }

    @discardableResult
    static func post(_ cat: String, _ anim: Int, _ title: String, _ sub: String, _ right: String, _ color: Int,
                     _ progress: CGFloat, _ durMs: Int, _ cooldownMs: Int) -> Bool {
        if !on() || !catOn(cat) { return false }
        let now = JSys.currentTimeMillis(), i = idx(cat)
        if cooldownMs > 0 && now - lastBy[i] < cooldownMs { return false }
        lastBy[i] = now
        let e = Ev()
        e.cat = cat; e.anim = anim; e.title = title; e.sub = sub; e.right = right
        e.color = color; e.progress = progress; e.start = now; e.dur = durMs
        let m = mode()
        if NativeIsland.supported() && (m == 0 || m == 2 || m == 3) { NativeIsland.show(e) }
        cur = e
        inAppListener?()
        AppBus.shared.bump()
        return true
    }

    static func active() -> Bool { guard let e = cur else { return false }; return JSys.currentTimeMillis() - e.start < e.dur + 600 }
    static func dismiss() { if let e = cur { e.dur = max(0, JSys.currentTimeMillis() - e.start - 100) } }

    static func preview(_ k: Int) {
        let lv = battery(), low = min(lv, 15)
        switch k {
        case 0: post("charge", A_EAT, "Şarja takıldı", "Mama zamanı! Afiyetle yiyorum", "%\(lv)", 0xFF8FD18A, CGFloat(lv) / 100, 6000, 0)
        case 1: post("battery", A_HUNGRY, "Pil %\(low)", "Karnım guruldadı… şarja takar mısın?", "%\(low)", 0xFFE57373, CGFloat(low) / 100, 6000, 0)
        case 2: post("hunger", A_HUNGRY, "Acıktım!", "Tokluk %\(jround(Needs.food)) · beni besle", "🍖", 0xFFF0B45A, -1, 5500, 0)
        case 3: post("happy", A_HAPPY, "Çok mutluyum", "Sevgin için teşekkürler ♥", "♥", 0xFFF08AA8, -1, 4500, 0)
        case 4: post("goal", A_STAR, "Günlük hedef tamam", "3/3 görev · +60 altın", "✓", 0xFF8FD18A, 1, 5500, 0)
        case 5: post("reward", A_COIN, "Oyun ödülü", "Balon Patlatma · +45 altın", "+45", 0xFFF2C14E, -1, 5000, 0)
        case 6: post("remind", A_BELL, "Mola zamanı", "Instagram sınırına 5 dk kaldı", "⏰", 0xFF9FB4E8, 0.8, 5500, 0)
        case 7: post("level", A_STAR, "Seviye \(Needs.level)!", "Yeni animasyonlar seni bekliyor", "★", 0xFFF2C14E, -1, 5000, 0)
        default: break
        }
    }
    static func battery() -> Int { Mood.bat() }
}

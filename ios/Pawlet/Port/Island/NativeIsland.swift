import UIKit
import ActivityKit
import UserNotifications
import WidgetKit

/// Android NativeIsland karşılığı: yerel ada = iOS Canlı Etkinlik (Dynamic Island + kilit ekranı).
/// Android'deki bildirim kanalı ve Intent iOS'ta yok; settings() uygulama ayarlarını açar.
/// Farklar: supported() bildirim iznini şart koşmaz (Canlı Etkinlik izinsiz çalışır);
/// süreli olaylar (şarj dışı) Android'deki setTimeoutAfter gibi max(4 sn, süre+2 sn) sonra kapanır.
enum NativeIsland {
    static let CH = "island_live"
    static let ID = 4711

    private static var notifCache = false
    private static var endWork: DispatchWorkItem?

    /// Bildirim izni (önbellekten; her çağrıda arka planda yenilenir)
    static func notifAllowed() -> Bool {
        UNUserNotificationCenter.current().getNotificationSettings { s in
            let ok = s.authorizationStatus == .authorized || s.authorizationStatus == .provisional
                || s.authorizationStatus == .ephemeral
            DispatchQueue.main.async { NativeIsland.notifCache = ok }
        }
        return notifCache
    }

    /// iOS 17'de Canlı Etkinlik API'si her zaman var (Android: Android 16+)
    static func promotedApi() -> Bool { true }

    /// Kullanıcı Canlı Etkinliklere izin veriyor mu
    static func canPromote() -> Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    static func supported() -> Bool { canPromote() }

    static func show(_ e: Island.Ev) {
        if !canPromote() { return }
        // olaydaki yüz ifadesiyle küçük baş resmi (IslandArt.expanded ile aynı göz/ağız)
        var eye = 3, mouth = 0
        switch e.anim {
        case Island.A_EAT: eye = 0; mouth = 1
        case Island.A_HUNGRY: eye = 2
        case Island.A_HAPPY, Island.A_COIN, Island.A_STAR: eye = 3; mouth = 1
        case Island.A_BELL: eye = 0
        case Island.A_SLEEPY: eye = 1
        default: eye = 3
        }
        CatWidget.head(eye, mouth)
        let st = Mood.get()
        let state = PawletActivityAttributes.ContentState(
            cat: e.cat, title: e.title, sub: e.sub, right: e.right, color: e.color,
            progress: Double(e.progress), anim: e.anim, mood: st, moodText: Mood.TXT[st], moodColor: Mood.COL[st],
            at: JSys.currentTimeMillis())
        let ongoing = e.cat == "charge"
        let timeout = ongoing ? 0 : max(4000, e.dur + 2000)
        let stale: Date? = ongoing ? nil : Date().addingTimeInterval(Double(timeout) / 1000)
        let content = ActivityContent(state: state, staleDate: stale)
        endWork?.cancel(); endWork = nil
        Task { @MainActor in
            do {
                if let a = Activity<PawletActivityAttributes>.activities.first {
                    await a.update(content)
                } else {
                    _ = try Activity<PawletActivityAttributes>.request(attributes: PawletActivityAttributes(),
                                                                       content: content, pushType: nil)
                }
            } catch {
                Crash.log("yerel ada", error)
            }
        }
        if timeout > 0 {
            let w = DispatchWorkItem { NativeIsland.cancel() }
            endWork = w
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(timeout), execute: w)
        }
    }

    static func cancel() {
        endWork?.cancel(); endWork = nil
        Task {
            for a in Activity<PawletActivityAttributes>.activities {
                await a.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    /// Uygulamanın iOS ayarlarını açar (Canlı Etkinlik ve bildirim izinleri orada)
    static func settings() {
        guard let u = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(u)
    }
}

/// Android CatWidget karşılığı. Widget uzantısı hayvanı çizmez: burada Pet.draw ile çizilen resim
/// App Group kapsayıcısına PNG olarak, durum bilgisi SharedPreferences.p'ye yazılır.
/// Fark: Android art() tüm kartı tek resim çizer; burada yalnız hayvan + arka daire çizilir,
/// yazılar ve çubuklar widget'ta SwiftUI ile aynı yerlere konur. Instagram/TikTok satırı yok.
enum CatWidget {
    static func refresh() {
        let st = Mood.get()
        let u = Mood.until(st)
        SharedPreferences.p.edit()
            .putInt(PawletShared.K_ST, st)
            .putString(PawletShared.K_MOOD, Mood.TXT[st])
            .putInt(PawletShared.K_MOODCOL, Mood.COL[st])
            .putString(PawletShared.K_LINE, (u.isEmpty ? "" : u + " · ") + "pil %\(Mood.bat())")
            .putFloat(PawletShared.K_FOOD, Needs.food)
            .putFloat(PawletShared.K_FUN, Needs.fun)
            .putFloat(PawletShared.K_ENERGY, Needs.energy)
            .putLong(PawletShared.K_AT, JSys.currentTimeMillis())
            .apply()
        write(art(300, 300), PawletShared.petFile)
        let sl = Mood.asleep(st)
        head(sl ? 1 : st == 5 ? 2 : st == 3 ? 3 : 0, (st == 4 || st == 2) ? 1 : 0)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Hayvan resmi: Android art() içindeki koyu daire + hayvan + uyku "z"leri.
    /// Android'de daire merkezi (146, H/2+6); burada resmin ortası (W/2, H/2). 2x piksel.
    static func art(_ W: Int, _ H: Int) -> Bitmap {
        let S: CGFloat = 2
        let b = Bitmap.createBitmap(ji(CGFloat(W) * S), ji(CGFloat(H) * S), .ARGB_8888)
        let k = Canvas(b)
        k.scale(S, S)
        let p = Paint(Paint.ANTI_ALIAS_FLAG)
        let st = Mood.get()
        let ps = Toon.pose(1.2, Mood.asleep(st) ? 1 : st == 5 ? 2 : st == 3 ? 3 : 0, st == 4 ? 1 : 0, 0)
        ps.lie = Mood.asleep(st)
        ps.shadow = false
        let cx = CGFloat(W) / 2, cy = CGFloat(H) / 2
        p.setColor(0xFF0F0F12)
        k.drawCircle(cx, cy, 124, p)
        Pet.draw(k, cx, cy + 96, Pet.pixel() ? 220 : 212, ps)
        if Mood.asleep(st) {
            p.setColor(0xFFA8B8D0); p.setTextSize(30); k.drawText("z", cx + 90, cy - 66, p)
            p.setTextSize(22); k.drawText("z", cx + 112, cy - 94, p)
        }
        return b
    }

    /// Canlı Etkinlik için küçük baş (PetView.drawPill'deki baş çizimi, H = 60)
    static func head(_ eye: Int, _ mouth: Int) {
        let S: CGFloat = 2, H: CGFloat = 60
        let b = Bitmap.createBitmap(ji(H * S), ji(H * S), .ARGB_8888)
        let k = Canvas(b)
        k.scale(S, S)
        let sz = H * 0.94
        let ps = Toon.pose(1.2, eye, mouth, 0)
        ps.head = true
        ps.shadow = false
        Pet.draw(k, H / 2, H / 2 + sz * 0.49, Pet.pixel() ? sz * 1.05 : sz, ps)
        write(b, PawletShared.headFile)
    }

    private static func write(_ b: Bitmap, _ name: String) {
        guard let url = PawletShared.fileURL(name), let data = b.uiImage()?.pngData() else { return }
        do { try data.write(to: url, options: .atomic) } catch { Crash.log("widget", error) }
    }
}

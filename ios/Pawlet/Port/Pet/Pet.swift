import UIKit

/// Seçilen tarza göre (çizgi film / piksel) hayvanı çizer. (Android Pet.java)
/// Not: Java WeakHashMap<Object,Bitmap> → zayıf anahtarlı NSMapTable (kimlik eşitliği).
enum Pet {
    static var q: Paint = { let p = Paint(); p.setFilterBitmap(false); return p }()
    static var lowres = false
    static var sh = Paint(Paint.ANTI_ALIAS_FLAG)
    static func pixel() -> Bool { SharedPreferences.p.getInt("style", 0) == 1 }
    static func species() -> Int { SharedPreferences.p.getInt("species", 0) }
    static func invalidate() { Toon.invalidate(); Pix.invalidate(); Mood.refresh() }
    static func draw(_ c: Canvas, _ cx: CGFloat, _ bot: CGFloat, _ size: CGFloat, _ ps: Pose) { draw(c, cx, bot, size, ps, nil) }
    static var bufs = NSMapTable<AnyObject, Bitmap>.weakToStrongObjects()
    /** owner: her görünüm kendi ara bitmap'ini kullanır (aynı bitmap bir karede birden çok yerde değişirse görüntü bozulur ve takılır) */
    static func draw(_ c: Canvas, _ cx: CGFloat, _ bot: CGFloat, _ size: CGFloat, _ ps: Pose, _ owner: AnyObject?) {
        if !pixel() { Toon.draw(c, cx, bot, size, ps); return }
        if species() != 6 { // hazır hayvanlar: aynı çizim, düşük çözünürlükte keskin piksel
            if lowres { Toon.aa = false; Toon.draw(c, cx, bot, size, ps); Toon.aa = true; return }
            var b: Bitmap? = owner == nil ? nil : bufs.object(forKey: owner)
            if b == nil {
                b = Bitmap.createBitmap(112, 96, .ARGB_8888)
                if let owner { bufs.setObject(b, forKey: owner) }
            }
            guard let bm = b else { return }
            bm.eraseColor(0)
            Toon.aa = false
            do {
                defer { Toon.aa = true }
                Toon.draw(Canvas(bm), 56, 86, 44, ps)
            }
            let k = size / 44
            c.drawBitmap(bm, nil, RectF(cx - 56 * k, bot - 86 * k, cx + 56 * k, bot + 10 * k), q)
            return
        }
        Pix.ensure()
        if ps.head || ps.lie {
            var s = min(size * 0.78 / CGFloat(Pix.hh), size * 1.05 / CGFloat(Pix.hw))
            if ps.lie { s *= 0.8 }
            let w = CGFloat(Pix.hw) * s, h = CGFloat(Pix.hh) * s
            if ps.shadow { sh.setColor(0x38000000); c.drawOval(cx - w * 0.42, bot - h * 0.06, cx + w * 0.42, bot + h * 0.05, sh) }
            Pix.drawHead(c, q, cx - w / 2, bot - h, s, ps.eye, ps.mouth, ps.look > 0 ? 1 : (ps.look < 0 ? -1 : 0))
            return
        }
        let f = ps.walk >= 0 ? ji(ps.walk * 6) % 6 : 0
        let s = size / CGFloat(Pix.FH), w = CGFloat(Pix.FW) * s
        if ps.shadow { sh.setColor(0x38000000); c.drawOval(cx - w * 0.32, bot - size * 0.05, cx + w * 0.32, bot + size * 0.03, sh) }
        c.save()
        if ps.face < 0 { c.scale(-1, 1, cx, 0) }
        c.drawBitmap(Pix.sheet, Rect(f * Pix.FW, 0, f * Pix.FW + Pix.FW, Pix.FH), RectF(cx - w / 2, bot - size, cx + w / 2, bot), q)
        c.restore()
    }
    static func icon(_ spc: Int) -> Bitmap {
        if !pixel() { return Toon.headFor(spc) }
        if spc == 6 || (spc < 0 && species() == 6) { return Pix.headFor(spc) }
        let b = Toon.headFor(spc)
        let w = max(8, b.getWidth() / 5), h = max(8, b.getHeight() / 5)
        let s = Bitmap.createScaledBitmap(b, w, h, false)
        return Bitmap.createScaledBitmap(s, w * 5, h * 5, false)
    }
}

import UIKit

/// Uygulama içi ada: Android PetView (kapalı ada + Akıllı Ada genişlemesi + animasyonlar) ve
/// PetAccessibility'deki ada yerleşimi (apply/cutout/expand/collapsed, dokunma) birebir.
/// iOS başka uygulamaların üstüne çizemediği için ada uygulama penceresinin en üstünde,
/// Dynamic Island hizasında durur.
/// Farklar / atlananlar:
/// - Erişilebilirlik servisi, pil yayını, sosyal medya süre sayacı, Reels sayımı, uygulamadan atma,
///   yatay ekran kayıtları ve "Adayı düzenle" (sürükleme/boyut) modu iOS'ta yok.
/// - Kapalı adanın sağ yazısındaki Instagram/TikTok dönüşümlü sayaç yok (Usage iOS'ta boş).
/// - Görünüm hep genişlemiş boyutta durur; dokunma yalnız çizilen ada şeklinde alınır (point(inside:)).
/// - Kamera deliği yerine Dynamic Island: yükseklik Android formülüyle (en çok 44), genişlik
///   adanın iki yanında 2H pay bırakır (Android 1.5H; iOS adası çok daha geniş).
/// - Gecikmeli yeniden çizim tek iş öğesiyle yapılır (üst üste zamanlayıcı birikmesin).
/// - Hayvan paneli (togglePanel): ada yalnız poke() yapar ve onTogglePanel'i çağırır; paneli ana ekran açar.
final class IslandOverlayView: CanvasView {
    // Dynamic Island donanım ölçüsü (nokta, dikey ekran)
    static let DI_W: CGFloat = 126
    static let DI_H: CGFloat = 37
    static let DI_Y: CGFloat = 11

    let p = Paint(Paint.ANTI_ALIAS_FLAG)
    let t0 = JSys.currentTimeMillis()
    /// kapalı adanın boyu ve merkezi (görünüm içinde). 0 ise görünümün tamamı adadır ve genişlemez
    var cw: CGFloat = 0, ch: CGFloat = 0, ccx: CGFloat = 0
    var onCollapsed: (() -> Void)?
    var screenOn = true
    var screenAt = 0
    var forceAt: CGFloat = -99
    var forceAnim = -1
    var acts = [0, 1, 2, 3, 4]
    var actsAt = 0
    var actsSp = -1
    /// Olay yokken adaya dokununca (Android togglePanel): hayvan panelini ana ekran açar.
    var onTogglePanel: (() -> Void)?
    var expanded = false
    private var shape = CGRect.zero
    private var frameWork: DispatchWorkItem?
    private var prefObs: NSObjectProtocol?

    private static weak var shared: IslandOverlayView?

    /// Adayı pencerenin en üstüne ekler (bir kez); Island.inAppListener'ı bağlar.
    @discardableResult
    static func attach(to window: UIWindow) -> IslandOverlayView {
        if let v = shared, v.superview === window { v.apply(); return v }
        shared?.removeFromSuperview()
        let v = IslandOverlayView()
        v.layer.zPosition = 1000
        v.isAccessibilityElement = true
        v.accessibilityLabel = "Pawlet adası"
        v.accessibilityTraits = .button
        v.onCollapsed = { [weak v] in v?.collapsed() }
        v.setOnClickListener { [weak v] in v?.click() }
        window.addSubview(v)
        shared = v
        v.apply()
        Island.inAppListener = { [weak v] in
            DispatchQueue.main.async { v?.expand() }
        }
        return v
    }

    func geometry(_ w: CGFloat, _ h: CGFloat, _ cx: CGFloat) { cw = w; ch = h; ccx = cx; invalidate() }
    func sec() -> CGFloat { CGFloat(JSys.currentTimeMillis() - t0) / 1000 }
    func poke() { Mood.happyUntil = JSys.currentTimeMillis() + 3000; Needs.pet(); play(2) }
    /// bir animasyonu hemen oynat (önizleme)
    func play(_ anim: Int) { forceAnim = anim; forceAt = sec(); invalidate() }

    static func ease(_ x0: CGFloat) -> CGFloat { let x = max(0, min(1, x0)); return x * x * (3 - 2 * x) }
    static func cl(_ x: CGFloat) -> CGFloat { max(0, min(1, x)) }
    static func lerp(_ a: CGFloat, _ b: CGFloat, _ k: CGFloat) -> CGFloat { a + (b - a) * k }
    /// Java float % karşılığı
    private static func fm(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a.truncatingRemainder(dividingBy: b) }
    private func ease(_ x: CGFloat) -> CGFloat { IslandOverlayView.ease(x) }
    private func cl(_ x: CGFloat) -> CGFloat { IslandOverlayView.cl(x) }
    private func lerp(_ a: CGFloat, _ b: CGFloat, _ k: CGFloat) -> CGFloat { IslandOverlayView.lerp(a, b, k) }
    private func fm(_ a: CGFloat, _ b: CGFloat) -> CGFloat { IslandOverlayView.fm(a, b) }

    func spring(_ x: CGFloat, _ in_: Int) -> CGFloat {
        if in_ == 0 { let q = cl(x / 0.35); return 1 - (1 - q) * (1 - q) * (1 - q) }
        let z: Double = in_ == 1 ? 0.5 : 0.3, w = 15.0, xd = Double(x)
        return CGFloat(1 - exp(-z * w * xd) * cos(w * (1 - z * z).squareRoot() * xd))
    }

    // MARK: - yerleşim (PetAccessibility.apply / cutout / expand / collapsed)

    func apply() {
        guard let host = superview else { return }
        let sp = SharedPreferences.p
        let scW = host.bounds.width
        if scW <= 0 { return }
        var lw = CGFloat(sp.getInt("w", 170)), lh = CGFloat(sp.getInt("h", 34))
        var ly = CGFloat(sp.getInt("y", 6)), lx = CGFloat(sp.getInt("x", 0))
        // kamera (Dynamic Island) konumu: kullanıcı elle taşımadıysa
        if sp.getBoolean("isl_cut", true) && !sp.contains("x") && !sp.contains("y") {
            let top = host.safeAreaInsets.top
            if UIDevice.current.userInterfaceIdiom == .phone && top >= 51 {
                let rW = IslandOverlayView.DI_W, rH = IslandOverlayView.DI_H, rTop = IslandOverlayView.DI_Y
                lh = max(lh, min(44, rH + 8))
                lw = max(lw, rW + lh * 4)
                lx = 0
                ly = max(0, rTop + rH / 2 - lh / 2)
                Hub.cutout = "Dynamic Island"
            } else {
                Hub.cutout = top > 24 ? "Çentik" : "Çentik yok"
            }
        }
        lw = min(lw, scW)
        let mx0 = max(0, (scW - lw) / 2)
        lx = max(-mx0, min(mx0, lx))
        let pillCx = scW / 2 + lx
        // genişlemiş ada (PetAccessibility.expand)
        let ew = min(scW - 16, 360)
        let eh = min(max(CGFloat(ji(lh * 2.2)), 72), 96)
        let mx = (scW - ew) / 2
        let ox = max(-mx, min(mx, pillCx - scW / 2))
        let left = mx + ox
        let f = CGRect(x: left, y: ly, width: ew, height: max(eh, lh))
        if frame != f { frame = f }
        geometry(lw, lh, pillCx - left)
        isHidden = !sp.getBoolean("on", true)
        host.bringSubviewToFront(self)
    }

    /// Akıllı Ada olayı geldi: genişlemeye başla
    func expand() {
        if Hub.editing || !SharedPreferences.p.getBoolean("on", true) { Island.cur = nil; return }
        apply()
        expanded = true
        frameWork?.cancel(); frameWork = nil
        invalidate()
    }

    func collapsed() { if !expanded { return }; expanded = false; apply() }

    /// Android: v.setOnClickListener(x->{if(Hub.editing)return; if(Island.active())Island.dismiss(); else togglePanel();})
    func click() {
        if Hub.editing { return }
        if Island.active() { Island.dismiss(); invalidate() } else { poke(); onTogglePanel?() }
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        !isHidden && shape.insetBy(dx: -4, dy: -4).contains(point)
    }

    override func onAttachedToWindow() {
        if prefObs == nil {
            // Android onSharedPreferenceChanged → apply()
            prefObs = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil,
                                                             queue: .main) { [weak self] _ in
                if !Hub.editing { self?.apply() }
            }
        }
    }

    override func onDetachedFromWindow() {
        if let o = prefObs { NotificationCenter.default.removeObserver(o); prefObs = nil }
        frameWork?.cancel(); frameWork = nil
    }

    private func schedule(_ ms: Int) {
        frameWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.setNeedsDisplay() }
        frameWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(max(0, ms)), execute: w)
    }

    // MARK: - çizim (PetView.draw2)

    override func onDraw(_ c: Canvas) { draw2(c) }

    func draw2(_ c: Canvas) {
        let VW = CGFloat(getWidth()), VH = CGFloat(getHeight())
        if VW <= 0 { return }
        let t = sec()
        let now = JSys.currentTimeMillis()
        if now - screenAt > 1000 { screenAt = now; screenOn = UIApplication.shared.applicationState != .background }
        let expandable = cw > 0
        let CW = expandable ? cw : VW, CH = expandable ? ch : VH, CX = expandable ? ccx : VW / 2
        var ev: Island.Ev? = expandable ? Island.cur : nil
        var e: CGFloat = 0
        if let ev0 = ev {
            let el = CGFloat(now - ev0.start) / 1000, total = CGFloat(ev0.dur) / 1000
            let in_ = Island.intensity()
            if el < total {
                e = spring(el, in_)
            } else {
                let q = (el - total) / 0.32
                e = 1 - ease(q)
                if q >= 1 {
                    if Island.cur === ev0 { Island.cur = nil }
                    ev = nil; e = 0
                    post { [weak self] in self?.onCollapsed?() }
                }
            }
        }
        guard let evv = ev, e > 0.002 else {
            let frame_ = drawPill(c, CX - CW / 2, 0, CW, CH, t, 1)
            shape = CGRect(x: CX - CW / 2, y: 0, width: CW, height: CH)
            schedule(screenOn ? frame_ : 1000)
            return
        }
        // genişleyen ada: yaylı, esneyerek büyür / küçülür
        let k = cl(e)
        let w = min(VW, lerp(CW, VW, e)), h = min(VH, lerp(CH, VH, e))
        let cx = lerp(CX, VW / 2, k)
        let l = max(0, min(VW - w, cx - w / 2))
        let r = min(h / 2, lerp(CH / 2, VH * 0.42, k))
        p.setColor(0xFF000000)
        c.drawRoundRect(l, 0, l + w, h, r, r, p)
        if e < 0.35 {
            let sc = c.save()
            let clip = Path()
            clip.addRoundRect(l, 0, l + w, h, r, r, .CW)
            c.clipPath(clip)
            drawPill(c, cx - CW / 2, (h - CH) / 2, CW, CH, t, 1 - e / 0.35)
            c.restoreToCount(sc)
        }
        IslandArt.expanded(c, p, l, 0, w, h, evv, t, cl((e - 0.45) / 0.4))
        shape = CGRect(x: l, y: 0, width: w, height: h).union(CGRect(x: CX - CW / 2, y: 0, width: CW, height: CH))
        frameWork?.cancel(); frameWork = nil
        postInvalidateOnAnimation()
    }

    // MARK: - kapalı ada

    var bx: CGFloat = 0, jump: CGFloat = 0, rot: CGFloat = 0, tilt: CGFloat = 0, face: CGFloat = 0
    var walk: CGFloat = -1, dx: CGFloat = 0, dy: CGFloat = 0, pivot: CGFloat = 0
    var eye = 0, mouth = 0, look = 0
    var body = false, hide = false, lie = false
    var say: String?

    /// kapalı adayı çizer; bir sonraki kare için ms döner
    @discardableResult
    func drawPill(_ c: Canvas, _ L0: CGFloat, _ T0: CGFloat, _ W: CGFloat, _ H: CGFloat, _ t: CGFloat, _ alpha: CGFloat) -> Int {
        let st = Mood.get()
        let sc = alpha < 1 ? c.saveLayerAlpha(L0, T0, L0 + W, T0 + H, ji(255 * alpha)) : c.save()
        c.translate(L0, T0)
        p.setStyle(.FILL); p.setColor(0xFF000000); c.drawRoundRect(0, 0, W, H, H / 2, H / 2, p)
        let sp = Pet.species()
        let pix = Pet.pixel()
        let sz = H * 0.94, px = H / 26, r = sz * 0.4
        let cx = max(H * 0.7, r + H * 0.25), cy = H / 2
        let sl = Mood.asleep(st)
        body = false; hide = false; lie = false; bx = cx; jump = 0; rot = 0; tilt = 0; face = 0; walk = -1
        dx = 0; dy = 0; pivot = 0; eye = -1; mouth = 0; look = 0; say = nil
        switch st {
        case 0, 6: dy = fm(t, 2) < 1 ? 0 : px
        case 1: dy = fm(t, 1.4) < 0.7 ? 0 : -px
        case 3: dy = -abs(sin(t * 9)) * H * 0.12
        case 4: dx = ji(t * 10) % 2 == 0 ? px : -px
        case 5: dy = px
        case 2: dy = ji(t * 5) % 2 == 0 ? 0 : px
        case 7: look = ji(t / 1.2) % 2 == 0 ? -1 : 1
        default: break
        }
        // ---- animasyon seçimi
        var running = false
        c.save()
        let clip = Path()
        clip.addRoundRect(0, 0, W, H, H / 2, H / 2, .CW)
        c.clipPath(clip)
        let forced = forceAnim >= 0 && t - forceAt < Anims.DUR[forceAnim] + 0.2
        if forced || (!Hub.editing && !sl && st != 2) {
            let nw = JSys.currentTimeMillis()
            if nw - actsAt > 3000 || actsSp != sp { acts = Anims.active(sp); actsAt = nw; actsSp = sp }
            if !acts.isEmpty || forced {
                let in_ = Island.intensity()
                let slot = CGFloat(in_ == 0 ? 16 : in_ == 1 ? 9 : 6) * ((st == 4 || st == 5) ? 2 : 1)
                let n = ji(t / slot)
                var k = fm(t, slot)
                var a = acts.isEmpty ? 0 : acts[n % acts.count]
                if !forced && (st == 4 || st == 5) {
                    let id = Anims.ID[a]
                    if !(id == "yawn" || id == "nod" || id == "look" || id == "stroll" || id == "peek") {
                        a = st == 5 ? Anims.idx("nod") : Anims.idx("look")
                    }
                }
                if forced { a = forceAnim; k = t - forceAt }
                if a >= 0 && k < Anims.DUR[a] { running = true; anim(c, Anims.ID[a], k, t, W, H, cx, cy, r, px, sp) }
            }
        }
        if st == 3 && !body { walk = t * 3 }
        if eye < 0 {
            if sl { eye = 1 } else if st == 5 { eye = 2 } else if st == 3 { eye = 3 }
            else if fm(t, 4) < 0.15 && look == 0 { eye = 0 + 1 } else { eye = 0 }
        }
        let mo = mouth == 1 || st == 4 || (st == 2 && ji(t * 5) % 2 == 0)
        let ps = Toon.pose(t, eye, mo ? 1 : 0, CGFloat(look))
        ps.walk = walk; ps.lie = lie; ps.shadow = false; ps.tilt = tilt
        if body {
            let bs = H * 0.88, bot = H * 0.985 + jump
            ps.head = false; ps.face = face == 0 ? 1 : face
            c.save()
            c.rotate(rot, bx, bot - bs * (pivot > 0 ? pivot : 0.4))
            Pet.draw(c, bx, bot, bs, ps, self)
            c.restore()
        } else {
            ps.head = true; ps.face = walk >= 0 && face != 0 ? face : 0
            c.save()
            c.rotate(rot, cx + dx, rot >= 20 && rot <= 340 ? cy + dy : cy + dy + sz / 2)
            Pet.draw(c, cx + dx, cy + sz * 0.49 + dy, pix ? sz * 1.05 : sz, ps, self)
            c.restore()
        }
        over(c, t, W, H)
        c.restore()
        let tx = cx + r * 1.05
        if sl {
            p.setColor(0xFFA8B8D0)
            for i in 0..<2 {
                let k = fm(t * 0.6 + CGFloat(i) * 0.5, 1)
                p.setAlpha(ji(255 * (1 - k))); p.setTextSize(H * (0.22 + k * 0.15))
                c.drawText("z", tx + k * r * 0.5, cy - r * 0.1 - k * r * 0.8, p)
            }
            p.setAlpha(255)
        }
        if st == 3 && !running {
            p.setColor(0xFFF08AA8); let k = fm(t * 0.9, 1); p.setAlpha(ji(255 * (1 - k)))
            IslandArt.heart(c, p, tx, cy - k * r, H * 0.1); p.setAlpha(255)
        }
        if st == 5 && !running {
            p.setColor(0xFF8FA9C4); let k = fm(t * 0.7, 1)
            let y0 = cy - r * 0.5 + k * r * 0.6
            c.drawRect(cx + r * 0.8, y0, cx + r * 0.8 + px, y0 + px * 1.5, p)
        }
        // ---- sağdaki yazı
        let L = cx + r * 1.3, Rr = W - H * 0.45
        let now = JSys.currentTimeMillis()
        c.save(); c.clipRect(L, 0, Rr, H); p.setTextSize(H * 0.40)
        let base = H / 2 - (p.ascent() + p.descent()) / 2
        if let s = say {
            p.setColor(0xFFFFE9A8); p.setTextAlign(.RIGHT); c.drawText(s, Rr, base, p)
        } else if now - Hub.noteAt < 7000 {
            let m = Hub.noteText
            p.setColor(Hub.noteColor)
            let w = p.measureText(m), k = CGFloat(now - Hub.noteAt) / 1000
            if w <= Rr - L {
                p.setTextAlign(.RIGHT); c.drawText(m, Rr, base, p)
            } else {
                let off = fm(max(0, k - 1) * H * 1.6, w + H)
                c.drawText(m, L - off, base, p); c.drawText(m, L - off + w + H, base, p)
            }
        } else if hide {
        } else {
            p.setColor(Mood.COL[st]); p.setTextAlign(.RIGHT); c.drawText(Mood.TXT[st], Rr, base, p)
        }
        p.setTextAlign(.LEFT); c.restore()
        let low = min(Needs.food, min(Needs.fun, Needs.energy))
        if low < 25 {
            p.setColor(Needs.color(low)); let a = 0.5 + 0.5 * sin(t * 4); p.setAlpha(ji(120 + 135 * a))
            c.drawCircle(W - H * 0.25, H / 2, H * 0.07, p); p.setAlpha(255)
        }
        var frame_ = sl ? 120 : running ? 33 : 66
        if Hub.editing {
            p.setStyle(.STROKE); p.setStrokeWidth(max(2, H * 0.05)); p.setColor(0xFFC9CDD4)
            p.setPathEffect(DashPathEffect([H * 0.18, H * 0.12], fm(t * H, H * 0.3)))
            let s2 = p.getStrokeWidth() / 2
            c.drawRoundRect(s2, s2, W - s2, H - s2, H / 2, H / 2, p)
            p.setPathEffect(nil); p.setStyle(.FILL); frame_ = 33
        }
        c.restoreToCount(sc)
        return frame_
    }

    // önde çizilecek süsler (hayvandan sonra)
    var ovKind = -1
    var ovX: CGFloat = 0, ovY: CGFloat = 0, ovS: CGFloat = 0, ovR: CGFloat = 0, ovK: CGFloat = 0

    func over(_ c: Canvas, _ t: CGFloat, _ W: CGFloat, _ H: CGFloat) {
        switch ovKind {
        case 1: IslandArt.fish(c, p, ovX, ovY, ovS, ovR)
        case 2: IslandArt.bone(c, p, ovX, ovY, ovS, ovR)
        case 3: IslandArt.carrot(c, p, ovX, ovY, ovS, ovK)
        case 4: IslandArt.bamboo(c, p, ovX, ovY, ovS, ovR)
        default: break
        }
        ovKind = -1
    }

    func dust(_ c: Canvas, _ x: CGFloat, _ H: CGFloat, _ dir: CGFloat, _ t: CGFloat) {
        p.setColor(0x55C9CDD4)
        for i in 0..<3 {
            let q = fm(t * 4 + CGFloat(i) * 0.33, 1)
            c.drawCircle(x - dir * (H * 0.28 + q * H * 0.3), H * 0.9 - q * H * 0.1, H * 0.05 * (1 - q), p)
        }
    }

    func notes(_ c: Canvas, _ x: CGFloat, _ H: CGFloat, _ k: CGFloat) {
        p.setTextSize(H * 0.3)
        for i in 0..<2 {
            let q = fm(k * 0.8 + CGFloat(i) * 0.5, 1)
            p.setColor(i == 0 ? 0xFFC9B6F2 : 0xFF9FD8F2); p.setAlpha(ji(255 * (1 - q)))
            c.drawText(i == 0 ? "♪" : "♫", x + H * CGFloat(i) * 0.2, H * 0.75 - q * H * 0.55, p)
        }
        p.setAlpha(255)
    }

    /// tek bir animasyonun bu karedeki durumu. k: animasyon başından beri geçen sn
    func anim(_ c: Canvas, _ id: String, _ k: CGFloat, _ t: CGFloat, _ W: CGFloat, _ H: CGFloat,
              _ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ px: CGFloat, _ sp: Int) {
        let end = W - H * 0.95, half = max(H * 0.5, end - cx)
        let PI = CGFloat.pi
        switch id {
        case "run":
            body = true; hide = true; walk = t * 5.5
            if k < 2 { bx = cx + half * ease(k / 2); face = 1 }
            else if k < 2.4 { bx = cx + half; face = k < 2.2 ? 1 : -1; walk = -1; jump = -sin((k - 2) / 0.4 * PI) * H * 0.08 }
            else if k < 4.4 { bx = cx + half * (1 - ease((k - 2.4) / 2)); face = -1 }
            else { bx = cx; face = 1; walk = -1 }
            if walk >= 0 { dust(c, bx, H, face, t) }
        case "zoom":
            body = true; hide = true
            let q = fm(k / 1.5, 1)
            let back = ji(k / 1.5) % 2 == 1
            bx = cx + half * (back ? 1 - ease(q) : ease(q)); face = back ? -1 : 1; walk = t * 9
            dust(c, bx, H, face, t); dust(c, bx, H, face, t + 0.15)
            if k > 4.2 { walk = -1; eye = 3 }
        case "ball":
            body = true; hide = true
            let bp = abs(sin(k * PI / 1.25))
            let ballX = cx + H * 0.45 + bp * half * 0.8
            let bounce = abs(sin(k * PI * 2 / 1.25)) * H * 0.25 * bp
            let ballY = H * 0.86 - bounce
            bx = cx + (ballX - cx - H * 0.45) * 0.45; face = 1; walk = bp > 0.2 && bp < 0.9 ? t * 4 : -1
            if bp < 0.2 { jump = -(1 - bp / 0.2) * H * 0.1; mouth = 1 }
            IslandArt.ball(c, p, ballX, ballY, H * 0.09, k * 400)
        case "hop":
            dy = -abs(sin(k * PI / 0.45)) * H * (sp == 2 ? 0.22 : 0.15); if k > 1.35 { dy = 0 }; eye = 3
        case "superhop":
            body = true
            let q = cl(k / 1.6)
            jump = -sin(q * PI) * H * 0.55; if k < 0.25 { jump = H * 0.04 }
            eye = 3; mouth = q > 0 && q < 1 ? 1 : 0
            if q >= 1 && k < 2 {
                p.setColor(0x66FFFFFF)
                let d = (k - 1.6) / 0.4
                for i in stride(from: -1, through: 1, by: 2) {
                    c.drawCircle(bx + CGFloat(i) * H * (0.2 + d * 0.3), H * 0.92, H * 0.05 * (1 - d), p)
                }
            }
        case "peek":
            let hide2 = -(cx + r * 1.2)
            if k < 0.5 { dx = hide2 * (k / 0.5) }
            else if k < 1.1 { dx = hide2 }
            else if k < 1.5 { dx = hide2 + (hide2 * -0.55) * ((k - 1.1) / 0.4) }
            else if k < 3.4 { dx = hide2 * 0.45; rot = 14; look = ji((k - 1.5) / 0.6) % 2 == 0 ? 1 : -1 }
            else { dx = hide2 * 0.45 * (1 - min(1, (k - 3.4) / 0.6)) }
            if k >= 3.4 { rot = 14 * (1 - min(1, (k - 3.4) / 0.6)) }
            dy = 0
        case "peekb":
            if k < 0.4 { dy = H * (k / 0.4) }
            else if k < 0.9 { dy = H }
            else if k < 1.2 { dy = H - H * 0.55 * ((k - 0.9) / 0.3) }
            else if k < 3.0 { dy = H * 0.45; look = ji((k - 1.2) / 0.5) % 2 == 0 ? -1 : 1 }
            else { dy = H * 0.45 * (1 - (k - 3.0) / 0.6) }
        case "look":
            look = ji(k / 0.75) % 2 == 0 ? -1 : 1
        case "yawn":
            rot = sin(k * PI * 3) * 8 * (k < 1.8 ? 1 : 0)
            mouth = k > 0.6 && k < 1.6 ? 1 : 0; eye = k > 0.6 && k < 1.6 ? 1 : -1
        case "stroll":
            body = true
            let a = Double(k) / 6 * Double.pi * 2
            bx = cx + CGFloat(sin(a)) * H * 0.7; walk = k * 2.2; face = cos(a) >= 0 ? 1 : -1
        case "fly":
            body = true; hide = true
            let wave = 0.5 + 0.5 * sin(k * 1.4 - 1.5)
            let fx = cx + H * 0.5 + wave * half * 0.9
            let fy = H * 0.28 + sin(k * 4) * H * 0.1
            bx = cx + (fx - H * 0.45 - cx) * 0.8; face = 1; walk = t * 3
            let j = fm(k, 1.8)
            if j > 1.3 { jump = -sin((j - 1.3) / 0.5 * PI) * H * 0.16; walk = -1; mouth = 1 }
            IslandArt.butterfly(c, p, fx, fy, H * 0.09, abs(sin(t * 18)))
        case "flip":
            body = true
            let q = min(1, k / 1.1)
            jump = -sin(q * PI) * H * 0.22; rot = q < 1 ? 360 * ease(q) : 0; eye = 3
            if k > 1.0 {
                let e = (k - 1) / 1.2
                p.setColor(0xFFFFE07A); p.setAlpha(ji(255 * (1 - e)))
                for i in 0..<5 {
                    let an = Double(i) / 5.0 * Double.pi * 2
                    let sx = cx + CGFloat(cos(an)) * H * (0.3 + e * 0.35)
                    let sy = H * 0.55 + CGFloat(sin(an)) * H * (0.2 + e * 0.25)
                    IslandArt.star(c, p, sx, sy, H * 0.06)
                }
                p.setAlpha(255)
            }
        case "roll":
            rot = 360 * ease(k / 1.4)
        case "dance":
            body = true; tilt = sin(k * 7) * 12; jump = -abs(sin(k * 7)) * H * 0.07
            face = ji(k / 1.05) % 2 == 0 ? 1 : -1; eye = 3; mouth = 1; notes(c, cx + H * 0.35, H, k)
        case "sing":
            tilt = sin(k * 3) * 8; mouth = ji(k * 3) % 2; eye = 3; notes(c, cx + r * 0.9, H, k)
        case "tail":
            body = true; face = sin(k * 9) > 0 ? 1 : -1; bx = cx + sin(k * 9) * H * 0.12; walk = t * 6
            if k > 2.6 { walk = -1; rot = sin(k * 20) * 6; eye = 1 }
            p.setStyle(.STROKE); p.setStrokeWidth(H * 0.02); p.setColor(0x66FFFFFF)
            c.drawArc(cx - H * 0.5, H * 0.6, cx + H * 0.5, H * 1.1, k * 300, 200, false, p); p.setStyle(.FILL)
        case "nod":
            eye = k < 3 ? 1 : 0
            dy = k < 3 ? max(0, sin(k * 2.2)) * px * 3 : -px * 2
            rot = k < 3 ? sin(k * 2.2) * 5 : 0
            if k < 3 {
                p.setColor(0xFFA8B8D0); p.setTextSize(H * 0.24)
                let q = fm(k * 0.7, 1)
                p.setAlpha(ji(255 * (1 - q)))
                c.drawText("z", cx + r * 0.9 + q * r * 0.4, cy - q * r * 0.7, p); p.setAlpha(255)
            }
        case "wave":
            body = true; tilt = k < 1.8 ? sin(k * 12) * 10 : 0
            jump = k < 0.4 ? -sin(k / 0.4 * PI) * H * 0.1 : 0; eye = 3; mouth = 1; say = "Selam!"
        case "sneeze":
            if k < 1.1 { rot = -10 * ease(k / 1.1); mouth = 1; eye = k > 0.6 ? 1 : 0 }
            else if k < 1.5 {
                rot = 14; dx = sin(k * 90) * px * 1.5; eye = 1
                let q = k - 1.1
                IslandArt.puff(c, p, cx + r * 1.1 + q * H, cy, H * 0.1 * (1 + q * 3), ji(220 * (1 - q / 0.4)))
            } else { look = 1; say = "Hapşu!" }
        case "hearts":
            eye = 3; mouth = 1
            for i in 0..<4 {
                let q = fm(k * 0.6 + CGFloat(i) * 0.25, 1)
                p.setColor(i % 2 == 0 ? 0xFFF08AA8 : 0xFFE0647A); p.setAlpha(ji(255 * (1 - q)))
                IslandArt.heart(c, p, cx + r * (0.6 + CGFloat(i) * 0.4), H * 0.85 - q * H * 0.8, H * 0.08)
            }
            p.setAlpha(255); hide = true
        case "stars":
            body = true; hide = true
            let xs: [CGFloat] = [0.25, 0.7, 0.45]
            let i = min(2, ji(k / 1.5))
            let q = fm(k, 1.5) / 1.5
            let sx = cx + half * xs[i], sy = -H * 0.1 + q * H * 0.7
            bx = cx + (sx - cx) * ease(q * 1.4); face = sx >= cx ? 1 : -1; walk = q < 0.65 ? t * 4 : -1
            if q > 0.7 { jump = -sin((q - 0.7) / 0.3 * PI) * H * 0.18; mouth = 1; eye = 3 }
            p.setColor(0xFFFFE07A)
            if q < 0.85 {
                IslandArt.star(c, p, sx, sy, H * 0.08)
            } else {
                p.setAlpha(ji(255 * (1 - q) / 0.15))
                for s in 0..<4 {
                    let a = Double(s) * 1.57
                    IslandArt.star(c, p, sx + CGFloat(cos(a)) * H * 0.15, sy + CGFloat(sin(a)) * H * 0.15, H * 0.04)
                }
                p.setAlpha(255)
            }
        case "fish":
            body = true; hide = true
            let fx = cx + H * 1.1
            if k < 1.4 {
                let q = k / 1.4
                ovKind = 1; ovX = fx; ovY = H * 0.95 - sin(q * PI) * H * 0.7; ovS = H * 0.1; ovR = -60 + q * 120
                jump = H * 0.04; eye = 0; look = 1
            } else if k < 2.2 {
                let q = (k - 1.4) / 0.8
                bx = cx + (fx - H * 0.3 - cx) * ease(q); jump = -sin(q * PI) * H * 0.25; face = 1; mouth = 1
            } else {
                bx = fx - H * 0.3; face = 1; eye = 3
                ovKind = 1; ovX = bx + H * 0.28; ovY = H * 0.62; ovS = H * 0.09; ovR = sin(t * 12) * 15
            }
        case "bone":
            body = true; hide = true
            let bxx = cx + half * 0.7
            if k < 0.8 {
                ovKind = 2; ovX = bxx; ovY = -H * 0.1 + ease(k / 0.8) * H * 0.95; ovS = H * 0.1; ovR = k * 200
            } else if k < 2.3 {
                let q = (k - 0.8) / 1.5
                bx = cx + (bxx - H * 0.3 - cx) * ease(q); walk = t * 5; face = 1
                ovKind = 2; ovX = bxx; ovY = H * 0.85; ovS = H * 0.1; ovR = 0
            } else {
                bx = bxx - H * 0.3; face = 1; eye = 3; jump = -abs(sin(k * 8)) * H * 0.06
                ovKind = 2; ovX = bx + H * 0.3; ovY = H * 0.62 + jump; ovS = H * 0.1; ovR = 10
            }
        case "pant":
            mouth = ji(k / 0.18) % 2 == 0 ? 1 : 0; dy = mouth == 1 ? 0 : -px; eye = 3
        case "carrot":
            mouth = ji(k * 5) % 2; eye = k > 2.5 ? 3 : 0
            let rem = 1 - cl(k / 3.5)
            if rem > 0.05 { ovKind = 3; ovX = cx + r * 0.55; ovY = cy + r * 0.35; ovS = H * 0.18; ovK = rem }
        case "bamboo":
            mouth = ji(k * 4) % 2; eye = k > 3 ? 3 : 0
            ovKind = 4; ovX = cx + r * 0.6; ovY = cy + r * 0.3; ovS = H * 0.25 * (1 - cl(k / 4) * 0.6); ovR = -35
        case "dive":
            body = true; hide = true
            let dxx = cx + H * 0.9
            if k < 1.1 {
                let q = k / 1.1
                bx = cx + (dxx - cx) * q
                let arc = -sin(q * PI * 0.75) * H * 0.35
                jump = arc + (q > 0.6 ? (q - 0.6) * H * 1.4 : 0)
                rot = q > 0.5 ? (q - 0.5) * 180 : 0; pivot = 0.5; face = 1
            } else if k < 2.2 {
                bx = dxx; jump = H
                let d = (k - 1.1) / 1.1
                for i in 0..<5 {
                    p.setColor(0xFFE8ECF2); p.setAlpha(ji(255 * (1 - d)))
                    let x = dxx + CGFloat(i - 2) * H * 0.12 * (1 + d)
                    let y = H * 0.9 - sin(d * PI) * H * (0.2 + 0.1 * CGFloat(i % 2))
                    c.drawCircle(x, y, H * 0.05, p)
                }
                p.setAlpha(255)
            } else {
                let q = (k - 2.2) / 1
                bx = dxx; jump = H * 0.5 * (1 - ease(q)); face = -1; eye = 3
                IslandArt.puff(c, p, dxx, H * 0.95, H * 0.1, 200)
            }
        case "waddle":
            body = true; tilt = sin(k * 9) * 12; bx = cx + sin(k * 1.25) * H * 0.6; face = cos(k * 1.25) >= 0 ? 1 : -1
        case "slide":
            body = true; hide = true
            if k < 0.4 {
                jump = -sin(k / 0.4 * PI) * H * 0.08
            } else if k < 3 {
                lie = true
                let q = (k - 0.4) / 2.6
                bx = cx + half * sin(q * PI); face = q < 0.5 ? 1 : -1
                p.setColor(0x55FFFFFF)
                for i in 0..<3 {
                    let lx = bx - face * H * (0.45 + CGFloat(i) * 0.15)
                    let ly = H * 0.7 + CGFloat(i) * H * 0.07
                    c.drawRect(lx - H * 0.08, ly, lx + H * 0.08, ly + H * 0.02, p)
                }
            }
            eye = 3
        default: break
        }
    }
}

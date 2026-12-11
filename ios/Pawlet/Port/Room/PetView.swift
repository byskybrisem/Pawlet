import UIKit

/// Kameranın yanındaki ada: hayvan + durum yazısı. Akıllı Ada olayında yaylı bir animasyonla genişler. (Android PetView.java)
/// iOS farkları: Java'daki `in` değişkeni Swift anahtar sözcüğü olduğu için `inn`. Ekran açık mı (PowerManager)
/// yerine uygulamanın arka planda olup olmadığına bakılır. onDraw'daki try/catch (Crash.log) Swift'te yok.
/// onCollapsed: Java Runnable -> (() -> Void)?. Usage iOS'ta hep boş (sosyal medya satırı görünmez).
final class PetView: CanvasView {
    let p = Paint(Paint.ANTI_ALIAS_FLAG); let t0 = JSys.currentTimeMillis()
    /// kapalı adanın boyu ve merkezi (görünüm içinde). 0 ise görünümün tamamı adadır ve genişlemez
    var cw: CGFloat = 0, ch: CGFloat = 0, ccx: CGFloat = 0; var onCollapsed: (() -> Void)?; var screenOn = true; var screenAt = 0
    var forceAt: CGFloat = -99; var forceAnim = -1; var acts: [Int] = [0, 1, 2, 3, 4]; var actsAt = 0; var actsSp = -1

    init() { super.init(frame: .zero) }
    required init?(coder: NSCoder) { super.init(coder: coder) }

    func geometry(_ w: CGFloat, _ h: CGFloat, _ cx: CGFloat) { cw = w; ch = h; ccx = cx; invalidate() }
    func sec() -> CGFloat { CGFloat(JSys.currentTimeMillis() - t0) / 1000 }
    func poke() { Mood.happyUntil = JSys.currentTimeMillis() + 3000; Needs.pet(); play(2) }
    /// bir animasyonu hemen oynat (önizleme)
    func play(_ anim: Int) { forceAnim = anim; forceAt = sec(); invalidate() }
    static func ease(_ x0: CGFloat) -> CGFloat { let x = max(0, min(1, x0)); return x * x * (3 - 2 * x) }
    static func cl(_ x: CGFloat) -> CGFloat { max(0, min(1, x)) }
    static func lerp(_ a: CGFloat, _ b: CGFloat, _ k: CGFloat) -> CGFloat { a + (b - a) * k }
    /// Java float % (bölünenin işaretini korur)
    private static func fm(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a.truncatingRemainder(dividingBy: b) }
    func spring(_ x: CGFloat, _ inn: Int) -> CGFloat {
        if inn == 0 { let q = PetView.cl(x / 0.35); return 1 - (1 - q) * (1 - q) * (1 - q) }
        let z: Double = inn == 1 ? 0.5 : 0.3, w: Double = 15, xd = Double(x)
        return CGFloat(1 - exp(-z * w * xd) * cos(w * (1 - z * z).squareRoot() * xd))
    }

    override func onDraw(_ c: Canvas) { draw2(c) }

    func draw2(_ c: Canvas) {
        let VW = CGFloat(getWidth()), VH = CGFloat(getHeight()); if VW <= 0 { return }
        let t = sec(); let now = JSys.currentTimeMillis()
        if now - screenAt > 1000 { screenAt = now; screenOn = UIApplication.shared.applicationState != .background }
        let expandable = cw > 0; let CW = expandable ? cw : VW, CH = expandable ? ch : VH, CX = expandable ? ccx : VW / 2
        var ev: Island.Ev? = expandable ? Island.cur : nil; var e: CGFloat = 0
        if let cur = ev {
            let el = CGFloat(now - cur.start) / 1000, total = CGFloat(cur.dur) / 1000; let inn = Island.intensity()
            if el < total { e = spring(el, inn) }
            else {
                let q = (el - total) / 0.32; e = 1 - PetView.ease(q)
                if q >= 1 { if Island.cur === cur { Island.cur = nil }; ev = nil; e = 0; if let oc = onCollapsed { post(oc) } }
            }
        }
        guard let evx = ev, e > 0.002 else {
            let fr = drawPill(c, CX - CW / 2, 0, CW, CH, t, 1); postInvalidateDelayed(screenOn ? fr : 1000); return
        }
        // genişleyen ada: yaylı, esneyerek büyür / küçülür
        let k = PetView.cl(e); let w = min(VW, PetView.lerp(CW, VW, e)), h = min(VH, PetView.lerp(CH, VH, e))
        let cx = PetView.lerp(CX, VW / 2, k); let l = max(0, min(VW - w, cx - w / 2))
        let r = min(h / 2, PetView.lerp(CH / 2, VH * 0.42, k)); p.setColor(0xFF000000); c.drawRoundRect(l, 0, l + w, h, r, r, p)
        if e < 0.35 {
            let sc = c.save(); let clip = Path(); clip.addRoundRect(l, 0, l + w, h, r, r, .CW); c.clipPath(clip)
            drawPill(c, cx - CW / 2, (h - CH) / 2, CW, CH, t, 1 - e / 0.35); c.restoreToCount(sc)
        }
        IslandArt.expanded(c, p, l, 0, w, h, evx, t, PetView.cl((e - 0.45) / 0.4))
        postInvalidateOnAnimation()
    }

    // ---------------- kapalı ada ----------------
    var bx: CGFloat = 0, jump: CGFloat = 0, rot: CGFloat = 0, tilt: CGFloat = 0, face: CGFloat = 0, walk: CGFloat = 0, dx: CGFloat = 0, dy: CGFloat = 0, pivot: CGFloat = 0
    var eye = 0, mouth = 0, look = 0; var body = false, hide = false, lie = false; var say: String?

    /// kapalı adayı çizer; bir sonraki kare için ms döner
    @discardableResult
    func drawPill(_ c: Canvas, _ L0: CGFloat, _ T0: CGFloat, _ W: CGFloat, _ H: CGFloat, _ t: CGFloat, _ alpha: CGFloat) -> Int {
        let st = Mood.get()
        let sc = alpha < 1 ? c.saveLayerAlpha(L0, T0, L0 + W, T0 + H, ji(255 * alpha)) : c.save(); c.translate(L0, T0)
        p.setStyle(.FILL); p.setColor(0xFF000000); c.drawRoundRect(0, 0, W, H, H / 2, H / 2, p)
        let sp = Pet.species(); let pix = Pet.pixel()
        let sz = H * 0.94, px = H / 26, r = sz * 0.4, cx = max(H * 0.7, r + H * 0.25), cy = H / 2
        let sl = Mood.asleep(st)
        body = false; hide = false; lie = false; bx = cx; jump = 0; rot = 0; tilt = 0; face = 0; walk = -1; dx = 0; dy = 0; pivot = 0; eye = -1; mouth = 0; look = 0; say = nil
        switch st {
        case 0, 6: dy = PetView.fm(t, 2) < 1 ? 0 : px
        case 1: dy = PetView.fm(t, 1.4) < 0.7 ? 0 : -px
        case 3: dy = -abs(sin(t * 9)) * H * 0.12
        case 4: dx = ji(t * 10) % 2 == 0 ? px : -px
        case 5: dy = px
        case 2: dy = ji(t * 5) % 2 == 0 ? 0 : px
        case 7: look = ji(t / 1.2) % 2 == 0 ? -1 : 1
        default: break
        }
        // ---- animasyon seçimi
        var running = false; c.save(); let clip = Path(); clip.addRoundRect(0, 0, W, H, H / 2, H / 2, .CW); c.clipPath(clip)
        let forced = forceAnim >= 0 && t - forceAt < Anims.DUR[forceAnim] + 0.2
        if forced || (!Hub.editing && !sl && st != 2) {
            let nw = JSys.currentTimeMillis(); if nw - actsAt > 3000 || actsSp != sp { acts = Anims.active(sp); actsAt = nw; actsSp = sp }
            let inn = Island.intensity()
            let slotBase: CGFloat = inn == 0 ? 16 : inn == 1 ? 9 : 6
            let slot = slotBase * ((st == 4 || st == 5) ? 2 : 1)
            let n = ji(t / slot); var k = PetView.fm(t, slot); var a = acts.isEmpty ? 0 : acts[n % acts.count]
            if !forced && (st == 4 || st == 5) {
                let id = Anims.ID[a]
                if !(id == "yawn" || id == "nod" || id == "look" || id == "stroll" || id == "peek") { a = st == 5 ? Anims.idx("nod") : Anims.idx("look") }
            }
            if forced { a = forceAnim; k = t - forceAt }
            if k < Anims.DUR[a] { running = true; anim(c, Anims.ID[a], k, t, W, H, cx, cy, r, px, sp) }
        }
        if st == 3 && !body { walk = t * 3 }
        if eye < 0 { if sl { eye = 1 } else if st == 5 { eye = 2 } else if st == 3 { eye = 3 } else if PetView.fm(t, 4) < 0.15 && look == 0 { eye = 0 + 1 } else { eye = 0 } }
        let pm = (mouth == 1 || st == 4 || (st == 2 && ji(t * 5) % 2 == 0)) ? 1 : 0
        let ps = Toon.pose(t, eye, pm, CGFloat(look)); ps.walk = walk; ps.lie = lie; ps.shadow = false; ps.tilt = tilt
        if body {
            let bs = H * 0.88, bot = H * 0.985 + jump; ps.head = false; ps.face = face == 0 ? 1 : face
            let pv: CGFloat = pivot > 0 ? pivot : 0.4
            c.save(); c.rotate(rot, bx, bot - bs * pv); Pet.draw(c, bx, bot, bs, ps, self); c.restore()
        } else {
            ps.head = true; ps.face = walk >= 0 && face != 0 ? face : 0
            let py = rot >= 20 && rot <= 340 ? cy + dy : cy + dy + sz / 2
            c.save(); c.rotate(rot, cx + dx, py); Pet.draw(c, cx + dx, cy + sz * 0.49 + dy, pix ? sz * 1.05 : sz, ps, self); c.restore()
        }
        over(c, t, W, H); c.restore()
        let tx = cx + r * 1.05
        if sl {
            p.setColor(0xFFA8B8D0)
            for i in 0..<2 {
                let k = PetView.fm(t * 0.6 + CGFloat(i) * 0.5, 1)
                p.setAlpha(ji(255 * (1 - k))); p.setTextSize(H * (0.22 + k * 0.15)); c.drawText("z", tx + k * r * 0.5, cy - r * 0.1 - k * r * 0.8, p)
            }
            p.setAlpha(255)
        }
        if st == 3 && !running { p.setColor(0xFFF08AA8); let k = PetView.fm(t * 0.9, 1); p.setAlpha(ji(255 * (1 - k))); IslandArt.heart(c, p, tx, cy - k * r, H * 0.1); p.setAlpha(255) }
        if st == 5 && !running {
            p.setColor(0xFF8FA9C4); let k = PetView.fm(t * 0.7, 1); let yy = cy - r * 0.5 + k * r * 0.6
            c.drawRect(cx + r * 0.8, yy, cx + r * 0.8 + px, yy + px * 1.5, p)
        }
        // ---- sağdaki yazı
        let L = cx + r * 1.3, Rr = W - H * 0.45; let now = JSys.currentTimeMillis()
        c.save(); c.clipRect(L, 0, Rr, H); p.setTextSize(H * 0.40); let base = H / 2 - (p.ascent() + p.descent()) / 2
        let sk = Usage.key(Hub.fgPkg)
        if let s = say { p.setColor(0xFFFFE9A8); p.setTextAlign(.RIGHT); c.drawText(s, Rr, base, p) }
        else if now - Hub.noteAt < 7000 {
            let m = Hub.noteText; p.setColor(Hub.noteColor); let w = p.measureText(m), k = CGFloat(now - Hub.noteAt) / 1000
            if w <= Rr - L { p.setTextAlign(.RIGHT); c.drawText(m, Rr, base, p) }
            else { let off = PetView.fm(max(0, k - 1) * H * 1.6, w + H); c.drawText(m, L - off, base, p); c.drawText(m, L - off + w + H, base, p) }
        }
        else if hide {}
        else if let skk = sk, SharedPreferences.p.getBoolean("pillSocial", true) {
            let v = Usage.get(skk); let lim = Usage.limitMin(skk); let ss = Usage.sess(skk)
            let a = String(v[1]) + (skk == "ig" ? " Reels" : " video"), b = lim > 0 ? "\(ss / 60)/\(lim) dk" : Usage.fmt(v[0])
            let slot = ji(t / 3) % 2; let k = min(1, PetView.fm(t, 3) / 0.35)
            p.setTextAlign(.RIGHT); let col = lim > 0 && CGFloat(ss) >= CGFloat(lim * 60) * 0.8 ? 0xFFD9A08A : 0xFFC9CDD4
            let cur = slot == 0 ? a : b, prev = slot == 0 ? b : a
            if k < 1 { p.setColor(col); p.setAlpha(ji(255 * (1 - k))); c.drawText(prev, Rr, base - k * H * 0.8, p) }
            p.setColor(col); p.setAlpha(ji(255 * k)); c.drawText(cur, Rr, base + (1 - k) * H * 0.8, p); p.setAlpha(255)
        }
        else { p.setColor(Mood.COL[st]); p.setTextAlign(.RIGHT); c.drawText(Mood.TXT[st], Rr, base, p) }
        p.setTextAlign(.LEFT); c.restore()
        let low = min(Needs.food, min(Needs.fun, Needs.energy))
        if low < 25 { p.setColor(Needs.color(low)); let a = 0.5 + 0.5 * sin(t * 4); p.setAlpha(ji(120 + 135 * a)); c.drawCircle(W - H * 0.25, H / 2, H * 0.07, p); p.setAlpha(255) }
        var fr = sl ? 120 : running ? 33 : 66
        if Hub.editing {
            p.setStyle(.STROKE); p.setStrokeWidth(max(2, H * 0.05)); p.setColor(0xFFC9CDD4); p.setPathEffect(DashPathEffect([H * 0.18, H * 0.12], PetView.fm(t * H, H * 0.3)))
            let sw = p.getStrokeWidth()
            c.drawRoundRect(sw / 2, sw / 2, W - sw / 2, H - sw / 2, H / 2, H / 2, p); p.setPathEffect(nil); p.setStyle(.FILL); fr = 33
        }
        c.restoreToCount(sc); return fr
    }

    // önde çizilecek süsler (hayvandan sonra)
    var ovKind = -1; var ovX: CGFloat = 0, ovY: CGFloat = 0, ovS: CGFloat = 0, ovR: CGFloat = 0, ovK: CGFloat = 0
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
            let q = PetView.fm(t * 4 + CGFloat(i) * 0.33, 1)
            c.drawCircle(x - dir * (H * 0.28 + q * H * 0.3), H * 0.9 - q * H * 0.1, H * 0.05 * (1 - q), p)
        }
    }
    func notes(_ c: Canvas, _ x: CGFloat, _ H: CGFloat, _ k: CGFloat) {
        p.setTextSize(H * 0.3)
        for i in 0..<2 {
            let q = PetView.fm(k * 0.8 + CGFloat(i) * 0.5, 1)
            p.setColor(i == 0 ? 0xFFC9B6F2 : 0xFF9FD8F2); p.setAlpha(ji(255 * (1 - q)))
            c.drawText(i == 0 ? "♪" : "♫", x + H * CGFloat(i) * 0.2, H * 0.75 - q * H * 0.55, p)
        }
        p.setAlpha(255)
    }

    /// tek bir animasyonun bu karedeki durumu. k: animasyon başından beri geçen sn
    func anim(_ c: Canvas, _ id: String, _ k: CGFloat, _ t: CGFloat, _ W: CGFloat, _ H: CGFloat, _ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ px: CGFloat, _ sp: Int) {
        let PI = CGFloat.pi
        let end = W - H * 0.95, half = max(H * 0.5, end - cx)
        switch id {
        case "run":
            body = true; hide = true; walk = t * 5.5
            if k < 2 { bx = cx + half * PetView.ease(k / 2); face = 1 }
            else if k < 2.4 { bx = cx + half; face = k < 2.2 ? 1 : -1; walk = -1; jump = -sin((k - 2) / 0.4 * PI) * H * 0.08 }
            else if k < 4.4 { bx = cx + half * (1 - PetView.ease((k - 2.4) / 2)); face = -1 }
            else { bx = cx; face = 1; walk = -1 }
            if walk >= 0 { dust(c, bx, H, face, t) }
        case "zoom":
            body = true; hide = true
            let q = PetView.fm(k / 1.5, 1); let back = ji(k / 1.5) % 2 == 1
            bx = cx + half * (back ? 1 - PetView.ease(q) : PetView.ease(q)); face = back ? -1 : 1; walk = t * 9
            dust(c, bx, H, face, t); dust(c, bx, H, face, t + 0.15)
            if k > 4.2 { walk = -1; eye = 3 }
        case "ball":
            body = true; hide = true
            let bp = abs(sin(k * PI / 1.25))
            let ballX = cx + H * 0.45 + bp * half * 0.8
            let ballY = H * 0.86 - abs(sin(k * PI * 2 / 1.25)) * H * 0.25 * bp
            bx = cx + (ballX - cx - H * 0.45) * 0.45; face = 1; walk = bp > 0.2 && bp < 0.9 ? t * 4 : -1
            if bp < 0.2 { jump = -(1 - bp / 0.2) * H * 0.1; mouth = 1 }
            IslandArt.ball(c, p, ballX, ballY, H * 0.09, k * 400)
        case "hop":
            let hk: CGFloat = sp == 2 ? 0.22 : 0.15
            dy = -abs(sin(k * PI / 0.45)) * H * hk; if k > 1.35 { dy = 0 }; eye = 3
        case "superhop":
            body = true; let q = PetView.cl(k / 1.6); jump = -sin(q * PI) * H * 0.55; if k < 0.25 { jump = H * 0.04 }
            eye = 3; mouth = q > 0 && q < 1 ? 1 : 0
            if q >= 1 && k < 2 {
                p.setColor(0x66FFFFFF); let d = (k - 1.6) / 0.4
                for i in stride(from: -1, through: 1, by: 2) { c.drawCircle(bx + CGFloat(i) * H * (0.2 + d * 0.3), H * 0.92, H * 0.05 * (1 - d), p) }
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
            let on: CGFloat = k < 1.8 ? 1 : 0
            rot = sin(k * PI * 3) * 8 * on; mouth = k > 0.6 && k < 1.6 ? 1 : 0; eye = k > 0.6 && k < 1.6 ? 1 : -1
        case "stroll":
            body = true; let a = k / 6 * PI * 2; bx = cx + sin(a) * H * 0.7; walk = k * 2.2; face = cos(a) >= 0 ? 1 : -1
        case "fly":
            body = true; hide = true
            let fx = cx + H * 0.5 + (0.5 + 0.5 * sin(k * 1.4 - 1.5)) * half * 0.9
            let fy = H * 0.28 + sin(k * 4) * H * 0.1
            bx = cx + (fx - H * 0.45 - cx) * 0.8; face = 1; walk = t * 3
            let j = PetView.fm(k, 1.8)
            if j > 1.3 { jump = -sin((j - 1.3) / 0.5 * PI) * H * 0.16; walk = -1; mouth = 1 }
            IslandArt.butterfly(c, p, fx, fy, H * 0.09, abs(sin(t * 18)))
        case "flip":
            body = true; let q = min(1, k / 1.1); jump = -sin(q * PI) * H * 0.22; rot = q < 1 ? 360 * PetView.ease(q) : 0; eye = 3
            if k > 1.0 {
                let e = (k - 1) / 1.2; p.setColor(0xFFFFE07A); p.setAlpha(ji(255 * (1 - e)))
                for i in 0..<5 {
                    let an = CGFloat(Double(i) / 5.0 * Double.pi * 2)
                    IslandArt.star(c, p, cx + cos(an) * H * (0.3 + e * 0.35), H * 0.55 + sin(an) * H * (0.2 + e * 0.25), H * 0.06)
                }
                p.setAlpha(255)
            }
        case "roll":
            rot = 360 * PetView.ease(k / 1.4)
        case "dance":
            body = true; tilt = sin(k * 7) * 12; jump = -abs(sin(k * 7)) * H * 0.07; face = ji(k / 1.05) % 2 == 0 ? 1 : -1; eye = 3; mouth = 1
            notes(c, cx + H * 0.35, H, k)
        case "sing":
            tilt = sin(k * 3) * 8; mouth = ji(k * 3) % 2; eye = 3; notes(c, cx + r * 0.9, H, k)
        case "tail":
            body = true; face = sin(k * 9) > 0 ? 1 : -1; bx = cx + sin(k * 9) * H * 0.12; walk = t * 6
            if k > 2.6 { walk = -1; rot = sin(k * 20) * 6; eye = 1 }
            p.setStyle(.STROKE); p.setStrokeWidth(H * 0.02); p.setColor(0x66FFFFFF); c.drawArc(cx - H * 0.5, H * 0.6, cx + H * 0.5, H * 1.1, k * 300, 200, false, p); p.setStyle(.FILL)
        case "nod":
            eye = k < 3 ? 1 : 0; dy = k < 3 ? max(0, sin(k * 2.2)) * px * 3 : -px * 2; rot = k < 3 ? sin(k * 2.2) * 5 : 0
            if k < 3 {
                p.setColor(0xFFA8B8D0); p.setTextSize(H * 0.24); let q = PetView.fm(k * 0.7, 1); p.setAlpha(ji(255 * (1 - q)))
                c.drawText("z", cx + r * 0.9 + q * r * 0.4, cy - q * r * 0.7, p); p.setAlpha(255)
            }
        case "wave":
            body = true; tilt = k < 1.8 ? sin(k * 12) * 10 : 0; jump = k < 0.4 ? -sin(k / 0.4 * PI) * H * 0.1 : 0; eye = 3; mouth = 1; say = "Selam!"
        case "sneeze":
            if k < 1.1 { rot = -10 * PetView.ease(k / 1.1); mouth = 1; eye = k > 0.6 ? 1 : 0 }
            else if k < 1.5 {
                rot = 14; dx = sin(k * 90) * px * 1.5; eye = 1
                let kk = k - 1.1
                IslandArt.puff(c, p, cx + r * 1.1 + kk * H, cy, H * 0.1 * (1 + kk * 3), ji(220 * (1 - kk / 0.4)))
            }
            else { look = 1; say = "Hapşu!" }
        case "hearts":
            eye = 3; mouth = 1
            for i in 0..<4 {
                let q = PetView.fm(k * 0.6 + CGFloat(i) * 0.25, 1)
                p.setColor(i % 2 == 0 ? 0xFFF08AA8 : 0xFFE0647A); p.setAlpha(ji(255 * (1 - q)))
                IslandArt.heart(c, p, cx + r * (0.6 + CGFloat(i) * 0.4), H * 0.85 - q * H * 0.8, H * 0.08)
            }
            p.setAlpha(255); hide = true
        case "stars":
            body = true; hide = true
            let xs: [CGFloat] = [0.25, 0.7, 0.45]; let i = min(2, ji(k / 1.5)); let q = PetView.fm(k, 1.5) / 1.5
            let sx = cx + half * xs[i]; let sy = -H * 0.1 + q * H * 0.7
            bx = cx + (sx - cx) * PetView.ease(q * 1.4); face = sx >= cx ? 1 : -1; walk = q < 0.65 ? t * 4 : -1
            if q > 0.7 { jump = -sin((q - 0.7) / 0.3 * PI) * H * 0.18; mouth = 1; eye = 3 }
            p.setColor(0xFFFFE07A)
            if q < 0.85 { IslandArt.star(c, p, sx, sy, H * 0.08) }
            else {
                p.setAlpha(ji(255 * (1 - q) / 0.15))
                for s in 0..<4 {
                    let a = CGFloat(Double(s) * 1.57)
                    IslandArt.star(c, p, sx + cos(a) * H * 0.15, sy + sin(a) * H * 0.15, H * 0.04)
                }
                p.setAlpha(255)
            }
        case "fish":
            body = true; hide = true; let fx = cx + H * 1.1
            if k < 1.4 { let q = k / 1.4; ovKind = 1; ovX = fx; ovY = H * 0.95 - sin(q * PI) * H * 0.7; ovS = H * 0.1; ovR = -60 + q * 120; jump = H * 0.04; eye = 0; look = 1 }
            else if k < 2.2 { let q = (k - 1.4) / 0.8; bx = cx + (fx - H * 0.3 - cx) * PetView.ease(q); jump = -sin(q * PI) * H * 0.25; face = 1; mouth = 1 }
            else { bx = fx - H * 0.3; face = 1; eye = 3; ovKind = 1; ovX = bx + H * 0.28; ovY = H * 0.62; ovS = H * 0.09; ovR = sin(t * 12) * 15 }
        case "bone":
            body = true; hide = true; let bxx = cx + half * 0.7
            if k < 0.8 { ovKind = 2; ovX = bxx; ovY = -H * 0.1 + PetView.ease(k / 0.8) * H * 0.95; ovS = H * 0.1; ovR = k * 200 }
            else if k < 2.3 { let q = (k - 0.8) / 1.5; bx = cx + (bxx - H * 0.3 - cx) * PetView.ease(q); walk = t * 5; face = 1; ovKind = 2; ovX = bxx; ovY = H * 0.85; ovS = H * 0.1; ovR = 0 }
            else { bx = bxx - H * 0.3; face = 1; eye = 3; jump = -abs(sin(k * 8)) * H * 0.06; ovKind = 2; ovX = bx + H * 0.3; ovY = H * 0.62 + jump; ovS = H * 0.1; ovR = 10 }
        case "pant":
            mouth = ji(k / 0.18) % 2 == 0 ? 1 : 0; dy = mouth == 1 ? 0 : -px; eye = 3
        case "carrot":
            mouth = ji(k * 5) % 2; eye = k > 2.5 ? 3 : 0; let rem = 1 - PetView.cl(k / 3.5)
            if rem > 0.05 { ovKind = 3; ovX = cx + r * 0.55; ovY = cy + r * 0.35; ovS = H * 0.18; ovK = rem }
        case "bamboo":
            mouth = ji(k * 4) % 2; eye = k > 3 ? 3 : 0; ovKind = 4; ovX = cx + r * 0.6; ovY = cy + r * 0.3; ovS = H * 0.25 * (1 - PetView.cl(k / 4) * 0.6); ovR = -35
        case "dive":
            body = true; hide = true; let dxx = cx + H * 0.9
            if k < 1.1 {
                let q = k / 1.1; bx = cx + (dxx - cx) * q
                let sink: CGFloat = q > 0.6 ? (q - 0.6) * H * 1.4 : 0
                jump = -sin(q * PI * 0.75) * H * 0.35 + sink; rot = q > 0.5 ? (q - 0.5) * 180 : 0; pivot = 0.5; face = 1
            }
            else if k < 2.2 {
                bx = dxx; jump = H; let d = (k - 1.1) / 1.1
                for i in 0..<5 {
                    p.setColor(0xFFE8ECF2); p.setAlpha(ji(255 * (1 - d)))
                    let ox = CGFloat(i - 2) * H * 0.12 * (1 + d)
                    let oy = H * 0.9 - sin(d * PI) * H * (0.2 + 0.1 * CGFloat(i % 2))
                    c.drawCircle(dxx + ox, oy, H * 0.05, p)
                }
                p.setAlpha(255)
            }
            else { let q = (k - 2.2) / 1; bx = dxx; jump = H * 0.5 * (1 - PetView.ease(q)); face = -1; eye = 3; IslandArt.puff(c, p, dxx, H * 0.95, H * 0.1, 200) }
        case "waddle":
            body = true; tilt = sin(k * 9) * 12; bx = cx + sin(k * 1.25) * H * 0.6; face = cos(k * 1.25) >= 0 ? 1 : -1
        case "slide":
            body = true; hide = true
            if k < 0.4 { jump = -sin(k / 0.4 * PI) * H * 0.08 }
            else if k < 3 {
                lie = true; let q = (k - 0.4) / 2.6; bx = cx + half * sin(q * PI); face = q < 0.5 ? 1 : -1
                p.setColor(0x55FFFFFF)
                for i in 0..<3 {
                    let lx = bx - face * H * (0.45 + CGFloat(i) * 0.15); let ly = H * 0.7 + CGFloat(i) * H * 0.07
                    c.drawRect(lx - H * 0.08, ly, lx + H * 0.08, ly + H * 0.02, p)
                }
            }
            eye = 3
        default: break
        }
    }
}

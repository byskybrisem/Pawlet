import UIKit
import PawletCore

/// Hayvanın odası. Dokun: sev / mama koy / yumak at / yürü. Düzenleme modunda eşyaları sürükle. Birim: 120x60
/// (Android RoomView.java)
/// iOS farkları: onMeasure (yükseklik = genişlik/2) yerine sizeThatFits; ana ekran yüksekliği genişliğin yarısı vermeli.
/// requestDisallowInterceptTouchEvent yerine sürüklerken üstteki UIScrollView kaydırması kapatılır.
/// Çizgi film modunda durağan katman ekran ölçeğinde (displayScale) çizilir ki retina ekranda bulanık olmasın.
/// onChange: Java Runnable -> (() -> Void)?. Ad çakışması: Java `frame` alanı -> frame_ (UIView.frame).
final class RoomView: CanvasView {
    let p = Paint(); let dash = Paint(Paint.ANTI_ALIAS_FLAG); var rnd = JavaRandom(Int.random(in: Int.min...Int.max))
    var catX: CGFloat = 40, targetX: CGFloat = 40, ballX: CGFloat = 60, ballV: CGFloat = 0, heartT: CGFloat = -9, foodUntil: CGFloat = 0, lastPlay: CGFloat = -9
    var last: Int
    let t0: Int
    var idleUntil: CGFloat = 0, lookAt: CGFloat = 0; var faceLeft = false
    var items = Furniture.LinkedHashMap<String, CGFloat>(); var wall = 0, floor = 0; var editing = false; var drag: String?; var dragOff: CGFloat = 0; var onChange: (() -> Void)?
    var fx: [[CGFloat]] = [] // {tür,x,y,vx,vy,doğum,ömür}
    private weak var lockedScroll: UIScrollView?

    init() {
        last = JSys.currentTimeMillis(); t0 = last
        super.init(frame: .zero)
        p.setAntiAlias(false); dash.setStyle(.STROKE); bp.setFilterBitmap(false); reload()
    }
    required init?(coder: NSCoder) {
        last = JSys.currentTimeMillis(); t0 = last
        super.init(coder: coder)
        p.setAntiAlias(false); dash.setStyle(.STROKE); bp.setFilterBitmap(false); reload()
    }

    func reload() {
        items = Furniture.load(); let sp = SharedPreferences.p
        wall = sp.getInt("wall", 0); floor = sp.getInt("floor", 0); wpat = sp.getInt("wallPat", 0); fpat = sp.getInt("floorPat", 0); invalidate()
    }
    var u: CGFloat = 0
    /// Android onMeasure: yükseklik genişliğin yarısı
    override func sizeThatFits(_ size: CGSize) -> CGSize { CGSize(width: size.width, height: (size.width / 2).rounded(.down)) }
    func house() -> CGFloat { (items.get("house") ?? 0) + 12 }
    func bowl() -> CGFloat { (items.get("bowl") ?? 0) + 5 }
    func sec() -> CGFloat { CGFloat(JSys.currentTimeMillis() - t0) / 1000 }
    func burst(_ type: Int, _ x: CGFloat, _ y: CGFloat, _ n: Int) {
        let t = sec()
        for _ in 0..<max(0, n) {
            let px = x + rnd.nextFloat() * 4 - 2
            let vx = (rnd.nextFloat() - 0.5) * 6
            let vy = -4 - rnd.nextFloat() * 4
            let life = 1.2 + rnd.nextFloat() * 0.6
            fx.append([CGFloat(type), px, y, vx, vy, t, life])
        }
    }
    func hit(_ x: CGFloat, _ y: CGFloat) -> String? {
        var best: String? = nil
        for id in items.keySet() {
            let i = Furniture.idx(id); let ix = items.get(id) ?? 0
            if x >= ix - 1 && x <= ix + Furniture.W[i] + 1 && y >= Furniture.top(id) - 1 && y <= Furniture.bottom(id) + 1 {
                if best == nil || Furniture.KIND[i] != 2 { best = id }
            }
        }
        return best
    }
    /// Android getParent().requestDisallowInterceptTouchEvent karşılığı
    private func disallowScroll(_ on: Bool) {
        if on {
            var v = superview
            while let s = v { if let sc = s as? UIScrollView { lockedScroll = sc; sc.isScrollEnabled = false; return }; v = s.superview }
        } else { lockedScroll?.isScrollEnabled = true; lockedScroll = nil }
    }

    override func onTouchEvent(_ e: MotionEvent) -> Bool {
        let x = e.getX() / u, y = e.getY() / u; let t = sec()
        if editing {
            switch e.getActionMasked() {
            case MotionEvent.ACTION_DOWN:
                drag = hit(x, y)
                if let d = drag { dragOff = x - (items.get(d) ?? 0); disallowScroll(true); performHapticFeedback(4) } // 4: CLOCK_TICK
                return true
            case MotionEvent.ACTION_MOVE:
                if let d = drag { let w = Furniture.W[Furniture.idx(d)]; items.put(d, max(d == "house" ? 3 : 0, min(120 - w, x - dragOff))); invalidate() }
                return true
            default:
                if drag != nil { Furniture.save(items); drag = nil; onChange?() }
                disallowScroll(false)
                return true
            }
        }
        if e.getAction() != MotionEvent.ACTION_DOWN { return true }
        if abs(x - catX) < 11 && y > 24 { Needs.pet(); heartT = t; burst(0, catX, 26, 4); performHapticFeedback(4) }
        else if abs(x - ballX) < 6 && y > 32 {
            let dir: CGFloat = x < ballX ? 1 : -1
            ballV = dir * CGFloat(55 + rnd.nextInt(30))
            if t - lastPlay > 6 { Needs.play(); lastPlay = t }
            burst(2, ballX, 36, 3)
        }
        else if abs(x - bowl()) < 7 && y > 30 && y < 42 {
            foodUntil = t + 25; targetX = bowl() + (catX < bowl() ? -7 : 7); Needs.feed(); Quests.inc("treat"); burst(1, bowl(), 35, 6)
        }
        else if y > 40 { targetX = max(10, min(110, x)); idleUntil = 0 }
        onChange?(); return true
    }

    var stat: Bitmap?, frame_: Bitmap?; var statC: Canvas?, frameC: Canvas?; var statKey = 0; let bp = Paint()
    var wpat = 0, fpat = 0

    private static func sgn(_ v: CGFloat) -> CGFloat { v > 0 ? 1 : v < 0 ? -1 : 0 }

    override func onDraw(_ c: Canvas) {
        u = CGFloat(getWidth()) / 120; if getWidth() == 0 { return }
        let now = JSys.currentTimeMillis(); let dt = min(0.05, CGFloat(now - last) / 1000); last = now; let t = sec()
        let st = Mood.get(); let sleep = Mood.asleep(st); let h = RoomArt.hour(); let pix = Pet.pixel()
        let wc = Furniture.WALLS[max(0, min(Furniture.WALLS.count - 1, wall))], fc = Furniture.FLOORS[max(0, min(Furniture.FLOORS.count - 1, floor))]
        // iOS: çizgi film modunda durağan katman ekran ölçeğinde
        let ds = max(1, traitCollection.displayScale)
        let bw = pix ? 240 : ji(CGFloat(getWidth()) * ds), bh = pix ? 120 : ji(CGFloat(getHeight()) * ds); let k: CGFloat = pix ? 2 : u * ds
        // durağan katman: duvar, zemin, eşyalar (değişince ya da 5 dakikada bir yeniden çizilir)
        var hs = Hasher()
        hs.combine(items.toString()); hs.combine(wall); hs.combine(floor); hs.combine(wpat); hs.combine(fpat); hs.combine(pix); hs.combine(bw); hs.combine(bh); hs.combine(ji(h * 12))
        var key = hs.finalize(); if key == 0 { key = 1 }
        if stat == nil || stat!.getWidth() != bw || stat!.getHeight() != bh {
            let b = Bitmap.createBitmap(bw, bh, .ARGB_8888); stat = b; statC = Canvas(b); statKey = 0
        }
        if key != statKey, let sc = statC {
            statKey = key; sc.drawColor(0, .CLEAR); sc.save(); sc.scale(k, k); RoomArt.use(sc, !pix)
            RoomArt.background(wc, wpat, fc, fpat, h)
            if let wx = items.get("window") { RoomArt.windowLight(wx, h) }
            for pass in 0..<3 {
                for e in items.entrySet() {
                    let kd = Furniture.KIND[Furniture.idx(e.key)]
                    if (pass == 0 && kd == 0) || (pass == 1 && kd == 2) || (pass == 2 && kd == 1) { RoomArt.item(e.key, e.value, h) }
                }
            }
            sc.restore()
        }
        guard let statB = stat else { return }
        let g: Canvas
        if pix {
            if frame_ == nil { let b = Bitmap.createBitmap(240, 120, .ARGB_8888); frame_ = b; frameC = Canvas(b) }
            g = frameC!; g.drawBitmap(statB, 0, 0, nil)
        } else { g = c; g.drawBitmap(statB, nil, RectF(0, 0, CGFloat(getWidth()), CGFloat(getHeight())), nil) }
        let gk: CGFloat = pix ? 2 : u
        g.save(); g.scale(gk, gk); RoomArt.use(g, !pix)
        RoomArt.food = t < foodUntil || st == 2
        for e in items.entrySet() { RoomArt.anim(e.key, e.value, t, h) }
        // yumak
        ballX += ballV * dt; ballV *= CGFloat(pow(0.25, Double(dt))); if abs(ballV) < 1 { ballV = 0 }
        if ballX < 4 { ballX = 4; ballV = -ballV * 0.6 }
        if ballX > 116 { ballX = 116; ballV = -ballV * 0.6 }
        p.setAntiAlias(!pix); p.setStyle(.FILL); p.setColor(0x40000000); g.drawOval(ballX - 2.6, 48, ballX + 2.6, 49.2, p)
        p.setShader(RadialGradient(ballX - 0.8, 45, 3, 0xFFE2A2A2, 0xFF9A5C5C, .CLAMP)); g.drawCircle(ballX, 46.2, 2.4, p); p.setShader(nil)
        p.setStyle(.STROKE); p.setStrokeWidth(0.3); p.setColor(0xFF844C4C)
        g.save(); g.rotate(ballX * 25, ballX, 46.2)
        g.drawArc(ballX - 1.6, 44.6, ballX + 1.6, 47.8, 0, 180, false, p); g.drawLine(ballX - 2, 45.4, ballX + 2, 46.8, p); g.drawArc(ballX - 2, 45, ballX + 1, 48, 200, 120, false, p)
        g.restore()
        p.setStyle(.FILL)
        // davranış
        if !editing {
            if sleep { targetX = house() }
            else if st == 4 || st == 2 || t < foodUntil { targetX = bowl() + (catX < bowl() ? -7 : 7) }
            else if abs(ballV) > 3 { targetX = ballX + (ballV > 0 ? -5 : 5) }
            else if t > idleUntil && abs(catX - targetX) < 1 {
                let r = rnd.nextInt(5)
                if r == 0 { targetX = CGFloat(10 + rnd.nextInt(100)) }
                else if r == 1 && !items.isEmpty() {
                    let ks = items.keySet(); let id = ks[rnd.nextInt(ks.count)]
                    if Furniture.KIND[Furniture.idx(id)] == 1 {
                        let ix = (items.get(id) ?? 0) + Furniture.W[Furniture.idx(id)] / 2
                        let side: CGFloat = rnd.nextBoolean() ? -9 : 9
                        targetX = max(10, min(110, ix + side)); lookAt = ix
                    }
                }
                else { idleUntil = t + 2 + CGFloat(rnd.nextInt(4)) }
            }
            if st == 7 && abs(ballV) < 1 && rnd.nextInt(240) == 0 { ballV = (rnd.nextBoolean() ? 1 : -1) * 40 }
        }
        let sp: CGFloat = abs(ballV) > 3 ? 40 : 16; let d = targetX - catX; let moving = !editing && abs(d) > 0.8
        if moving { catX += RoomView.sgn(d) * min(abs(d), sp * dt); faceLeft = d < 0 }
        if !moving && !editing && abs(ballX - catX) < 5 && abs(ballV) < 3 && !sleep && rnd.nextInt(90) == 0 { ballV = (faceLeft ? -1 : 1) * 45 }
        let custom = pix && Pet.species() == 6; Pet.lowres = pix
        if sleep && !moving && !editing {
            let ps = Toon.pose(t, 1, 0, 0); ps.lie = true; Pet.draw(g, house(), 40.6, custom ? 20 : 18, ps)
            p.setColor(0xFF7E8EB0); p.setAntiAlias(!pix)
            for i in 0..<3 {
                let kk = RoomArt.fm(t * 0.5 + CGFloat(i) * 0.33, 1)
                p.setAlpha(ji(255 * (1 - kk))); p.setTextSize(2.5 + kk * 2); g.drawText("z", house() + 6 + kk * 5, 30 - kk * 9, p)
            }
            p.setAlpha(255)
        } else {
            let jump: CGFloat = (t - heartT < 0.6) ? -sin((t - heartT) / 0.6 * .pi) * 4 : 0
            let eat = !moving && (st == 2 || t < foodUntil) && abs(catX - bowl()) < 9
            var look: CGFloat = 0; if !moving && lookAt > 0 { look = RoomView.sgn(lookAt - catX) * (faceLeft ? -1 : 1) }
            let eye = t - heartT < 1.6 || st == 3 ? 3 : st == 5 ? 2 : (RoomArt.fm(t, 4) < 0.15 ? 1 : 0)
            let mouth = eat && ji(t * 4) % 2 == 0 ? 1 : 0
            let ps = Toon.pose(t, eye, mouth, look)
            ps.face = moving || eat ? (faceLeft ? -1 : 1) : (lookAt > 0 ? RoomView.sgn(lookAt - catX) : 1); if ps.face == 0 { ps.face = 1 }
            if moving { ps.walk = t * (sp > 20 ? 3.6 : 2.3) } else if st == 3 { ps.walk = t * 3 }
            Pet.draw(g, catX, 49.5 + jump, custom ? 28 : 24, ps)
            if eat && rnd.nextInt(14) == 0 { burst(1, catX + (faceLeft ? -3 : 3), 38, 1) }
        }
        Pet.lowres = false
        // efektler
        p.setAntiAlias(!pix)
        var keep: [[CGFloat]] = []
        for f in fx {
            let a = (t - f[5]) / f[6]; if a >= 1 { continue }
            keep.append(f)
            let x = f[1] + f[3] * a * f[6]
            let y = f[2] + f[4] * a * f[6] + (f[0] == 1 ? 9 * a * a : 0)
            let al = ji(255 * (1 - a))
            if f[0] == 0 {
                p.setColor(0xFFE0647A); p.setAlpha(al)
                let hp = Path(); hp.moveTo(x, y + 2.6); hp.cubicTo(x - 3, y + 0.6, x - 1.6, y - 1.4, x, y); hp.cubicTo(x + 1.6, y - 1.4, x + 3, y + 0.6, x, y + 2.6); g.drawPath(hp, p)
            } else if f[0] == 1 { p.setColor(0xFFB8743E); p.setAlpha(al); g.drawOval(x, y, x + 0.9, y + 0.8, p) }
            else {
                p.setColor(0xFFFFE48A); p.setAlpha(al); let s2 = (1 - a) * 1.2
                g.drawRect(x - s2 / 4, y - s2, x + s2 / 4, y + s2, p); g.drawRect(x - s2, y - s2 / 4, x + s2, y + s2 / 4, p)
            }
        }
        fx = keep
        p.setAlpha(255)
        // gece/akşam ışığı, sonra parlayan şeyler üste
        RoomArt.use(g, !pix); RoomArt.tintAll(h)
        for e in items.entrySet() { let id = e.key; if id == "lamp" || id == "fire" || id == "tv" { RoomArt.anim(id, e.value, t, h) } }
        g.restore()
        if pix, let fb = frame_ { c.drawBitmap(fb, nil, Rect(0, 0, getWidth(), getHeight()), bp) }
        if editing {
            dash.setStrokeWidth(max(2, 0.35 * u)); dash.setPathEffect(DashPathEffect([1.2 * u, 0.8 * u], RoomArt.fm(t * 3 * u, 2 * u)))
            for id in items.keySet() {
                let i = Furniture.idx(id); let ix = items.get(id) ?? 0
                dash.setColor(id == drag ? 0xFFFFFFFF : 0xCC5A6070)
                c.drawRoundRect((ix - 0.8) * u, (Furniture.top(id) - 0.8) * u, (ix + Furniture.W[i] + 0.8) * u, (Furniture.bottom(id) + 0.8) * u, u, u, dash)
            }
        }
        postInvalidateOnAnimation()
    }

    static func lighten(_ c: Int, _ d: Int) -> Int {
        Color.rgb(max(0, min(255, Color.red(c) + d)), max(0, min(255, Color.green(c) + d)), max(0, min(255, Color.blue(c) + d)))
    }
}

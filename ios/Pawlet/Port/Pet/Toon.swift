import UIKit

/// Hayvanları vektörle (yumuşak çizgi film) çizer: tüm vücut, nefes, kuyruk, kulak, yürüme. (Android Toon.java)
/// Not: Java'daki `synchronized` yerine özyinelemeli bir kilit kullanılır (paylaşılan statik çizim durumu yüzünden).
enum Toon {
    static var SPECIES = ["Kedi", "Köpek", "Tavşan", "Tilki", "Panda", "Penguen", "Benim hayvanım"]
    static var DEF_PAL = [0, 5, 3, 1, -1, -1, 4]
    static var DEF_EYE = [0, 3, 3, 1, 3, 3, 1]
    static var PAL: [[Int]] = [[0xFF8A8D96, 0xFF6C6F78, 0xFFC9CBD0, 0], [0xFFD9965E, 0xFFB0703F, 0xFFF3E1C8, 0], [0xFF3A3A41, 0xFF26262C, 0xFF6A6A73, 0],
                               [0xFFEDEBE6, 0xFFCFCCC6, 0xFFFFFFFF, 0], [0xFFE3C9A0, 0xFFC4A77C, 0xFFF7EBD7, 0], [0xFF8C6448, 0xFF6A4A35, 0xFFC9AA8C, 0], [0xFF7B879A, 0xFF5F6A7C, 0xFFB4BCC9, 0]]
    static var EYES = [0xFF6FB0E0, 0xFF8DBA6A, 0xFFE0BC55, 0xFF9A7552]
    static var PAT_N = ["Düz", "Tekir", "Benekli", "Çoraplı"]
    static var EAR_N = ["Katlanmış", "Sivri", "Sarkık", "Uzun", "Yuvarlak"]
    static var TAIL_N = ["İnce", "Kısa", "Ponpon", "Gür"]
    static var MUZ_N = ["Kedi", "Köpek", "Tavşan", "Tilki"]
    static var ACC_N = ["Yok", "Fiyonk", "Tasma", "Bere", "Gözlük"]
    static var SP_EAR = [0, 2, 3, 1, 4, -1]
    static var SP_TAIL = [0, 1, 2, 3, 4, -1]
    static var SP_MUZ = [0, 1, 2, 3, 0, 4]
    static let OUT = 0xFF24222A, PINK = 0xFFEBA3A6, NOSE = 0xFF3A2E30, BEAK = 0xFFEBA24A, WH = 0xFFFFFFFF
    static var species = 0
    static var dirty = true
    static var cur = Look()

    /// Java'daki `for(int s=-1;s<=1;s+=2)` döngüleri için
    private static let SIDES: [CGFloat] = [-1, 1]
    private static let lock = NSRecursiveLock()

    static func invalidate() { dirty = true }
    static func ensure() {
        if !dirty { return }
        let s = SharedPreferences.p.getInt("species", 0)
        load(s, cur, true); species = s; dirty = false
    }
    static func cl(_ v: Int, _ n: Int) -> Int { max(0, min(n - 1, v)) }
    static func load(_ spc: Int, _ L: Look, _ pr: Bool) {
        let sp = SharedPreferences.p
        let dp = DEF_PAL[spc] < 0 ? 0 : DEF_PAL[spc]
        let pal = pr ? sp.getInt("pal", dp) : dp, eye = pr ? sp.getInt("eye", DEF_EYE[spc]) : DEF_EYE[spc]
        L.pat = pr ? sp.getInt("pattern", spc == 0 ? 1 : 0) : (spc == 0 ? 1 : 0)
        L.acc = pr ? sp.getInt("acc", 0) : 0
        L.spc = spc
        let P = PAL[cl(pal, PAL.count)]
        L.F = P[0]; L.FD = P[1]; L.BL = P[2]
        if spc == 4 { L.F = 0xFFF3F1EC; L.FD = 0xFF2C2C33; L.BL = 0xFFFBFAF7 }
        if spc == 5 { L.F = 0xFF30333D; L.FD = 0xFF23252D; L.BL = 0xFFF6F5F0 }
        L.EYE = EYES[cl(eye, 4)]
        if spc == 6 { L.ear = sp.getInt("c_ear", 1); L.tail = sp.getInt("c_tail", 0); L.muz = sp.getInt("c_muz", 0) }
        else { L.ear = SP_EAR[spc]; L.tail = SP_TAIL[spc]; L.muz = SP_MUZ[spc] }
    }
    static func pose(_ t: CGFloat, _ eye: Int, _ mouth: Int, _ look: CGFloat) -> Pose {
        let p = Pose(); p.t = t; p.eye = eye; p.mouth = mouth; p.look = look; return p
    }
    static func headFor(_ spc: Int) -> Bitmap {
        let l = Look(); load(spc, l, spc == 6)
        let b = Bitmap.createBitmap(128, 128, .ARGB_8888)
        let ps = pose(0, 0, 0, 0); ps.shadow = false
        drawWith(l, Canvas(b), 62, 122, 104, ps)
        return b
    }

    // ---------- çizim
    static var p = Paint(Paint.ANTI_ALIAS_FLAG)
    static var c: Canvas!
    static var L: Look!
    static var S: Pose!
    static var ol = false
    static var aa = true

    static func draw(_ cv: Canvas, _ cx: CGFloat, _ bot: CGFloat, _ size: CGFloat, _ ps: Pose) { ensure(); drawWith(cur, cv, cx, bot, size, ps) }
    static func drawWith(_ l: Look, _ cv: Canvas, _ cx: CGFloat, _ bot: CGFloat, _ size: CGFloat, _ ps: Pose) {
        lock.lock(); defer { lock.unlock() }
        c = cv; L = l; S = ps; p.setAntiAlias(aa); c.save(); c.translate(cx, bot); c.scale(size / 100, size / 100)
        if S.face < 0 { c.scale(-1, 1) }
        if S.shadow { p.setStyle(.FILL); p.setColor(0x38000000); c.drawOval(-30, -4, 30, 3, p) }
        ol = true; figure(); ol = false; figure(); c.restore(); c = nil
    }
    static func fillOrLine(_ col: Int) {
        if ol { p.setStyle(.STROKE); p.setStrokeWidth(5); p.setStrokeJoin(.ROUND); p.setColor(OUT) }
        else { p.setStyle(.FILL); p.setColor(col) }
    }
    static func ov(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ col: Int) { fillOrLine(col); c.drawOval(x - rx, y - ry, x + rx, y + ry, p) }
    static func pth(_ a: Path, _ col: Int) { fillOrLine(col); c.drawPath(a, p) }
    static func rr(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ rad: CGFloat, _ col: Int) { fillOrLine(col); c.drawRoundRect(l, t, r, b, rad, rad, p) }
    static func ln(_ a: Path, _ w: CGFloat, _ col: Int) {
        p.setStyle(.STROKE); p.setStrokeCap(.ROUND); p.setStrokeJoin(.ROUND); p.setStrokeWidth(ol ? w + 5 : w); p.setColor(ol ? OUT : col); c.drawPath(a, p)
    }
    static func dov(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ col: Int) {
        if ol { return }
        p.setStyle(.FILL); p.setColor(col); c.drawOval(x - rx, y - ry, x + rx, y + ry, p)
    }
    static func dln(_ a: Path, _ w: CGFloat, _ col: Int) {
        if ol { return }
        p.setStyle(.STROKE); p.setStrokeCap(.ROUND); p.setStrokeJoin(.ROUND); p.setStrokeWidth(w); p.setColor(col); c.drawPath(a, p)
    }
    static func dseg(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ w: CGFloat, _ col: Int) {
        let a = Path(); a.moveTo(x0, y0); a.lineTo(x1, y1); dln(a, w, col)
    }
    static func dpth(_ a: Path, _ col: Int) {
        if ol { return }
        p.setStyle(.FILL); p.setColor(col); c.drawPath(a, p)
    }
    static func shade(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) {
        if ol { return }
        c.save(); let a = Path(); a.addOval(x - rx, y - ry, x + rx, y + ry, .CW); c.clipPath(a)
        p.setStyle(.FILL); p.setColor(0x14000000); c.drawOval(x - rx * 1.4, y + ry * 0.55, x + rx * 1.4, y + ry * 2.4, p)
        p.setColor(0x26FFFFFF); c.drawOval(x - rx * 0.85, y - ry * 0.92, x + rx * 0.15, y - ry * 0.28, p); c.restore()
    }
    static func dark(_ a: Int, _ k: CGFloat) -> Int {
        Color.rgb(ji(CGFloat(Color.red(a)) * k), ji(CGFloat(Color.green(a)) * k), ji(CGFloat(Color.blue(a)) * k))
    }
    static func sn(_ v: Double) -> CGFloat { CGFloat(sin(v)) }

    static func figure() {
        let t = S.t, br = sn(Double(t * 2.4))
        let w = S.walk >= 0, peng = L.spc == 5
        let bob: CGFloat = w ? -abs(sn(Double(S.walk) * Double.pi * 2)) * 3.5 : br * 0.8
        if peng { penguin(br, w) } else {
            if L.tail >= 0 { tail(t, w) }
            if !S.lie { legs(w) }
            body(br)
        }
        c.save(); c.translate(S.lie ? 4 : 0, bob + (S.lie ? 12 : 0)); c.rotate(S.tilt + (S.lie ? 8 : 0), 0, -40); head(t); c.restore()
    }
    static func legs(_ w: Bool) {
        let back = L.spc == 4 ? L.FD : dark(L.F, 0.85), front = L.spc == 4 ? L.FD : L.F
        let xs: [CGFloat] = [-17, 17, -7, 7], ph: [CGFloat] = [0, 0.5, 0.5, 0]
        for i in 0..<4 {
            let lift: CGFloat = w ? max(0, sn(Double(S.walk + ph[i]) * Double.pi * 2)) * 5 : 0
            let x = xs[i]
            rr(x - 5.2, -17 - lift, x + 5.2, -lift, 5, i < 2 ? back : front)
            if !ol && L.pat == 3 && L.spc != 4 { p.setColor(L.BL); c.drawRoundRect(x - 5.2, -6.5 - lift, x + 5.2, -lift, 4.5, 4.5, p) }
            if !ol && i >= 2 {
                dseg(x - 1.6, -2.6 - lift, x - 1.6, -0.8 - lift, 1.1, 0x55000000)
                dseg(x + 1.6, -2.6 - lift, x + 1.6, -0.8 - lift, 1.1, 0x55000000)
            }
        }
    }
    static func body(_ br: CGFloat) {
        let cy: CGFloat = S.lie ? -13 : -21, rx: CGFloat = S.lie ? 31 : 24
        let ry: CGFloat = (S.lie ? 13 : 16) * (1 + br * 0.025)
        ov(0, cy, rx, ry, L.F)
        if ol { return }
        dov(0, cy + 3, rx * 0.5, ry * 0.72, L.BL)
        if L.pat == 1 {
            for s in SIDES { for k: CGFloat in [-1, 0, 1] { dseg(s * (rx - 1.5), cy - 4 + k * 6, s * (rx - 8), cy - 3 + k * 6, 2.6, L.FD) } }
        }
        if L.pat == 2 { dov(-13, cy - 4, 5.5, 4.2, L.FD); dov(15, cy + 3, 4.2, 3.6, L.FD) }
        shade(0, cy, rx, ry)
    }
    static func tail(_ t: CGFloat, _ w: Bool) {
        var spd: CGFloat = L.tail == 1 ? 11 : 4.5
        let amp: CGFloat = L.tail == 1 ? 22 : 12
        if w { spd *= 1.7 }
        let a = sn(Double(t * spd)) * amp, ox: CGFloat = 15, oy: CGFloat = S.lie ? -12 : -23
        c.save(); c.rotate(a, ox, oy); let pa = Path()
        switch L.tail {
        case 0:
            pa.moveTo(ox, oy); pa.quadTo(ox + 25, oy + 3, ox + 22, oy - 23); ln(pa, 7.5, L.F)
            if L.pat == 1 && !ol { dseg(ox + 17, oy - 2, ox + 22, oy - 5, 2.4, L.FD); dseg(ox + 21, oy - 12, ox + 25, oy - 13, 2.4, L.FD) }
        case 1:
            pa.moveTo(ox, oy); pa.quadTo(ox + 11, oy - 3, ox + 15, oy - 17); ln(pa, 8.5, L.F)
        case 2:
            ov(ox + 7, oy + 5, 8.5, 8.5, L.BL)
            if !ol { shade(ox + 7, oy + 5, 8.5, 8.5) }
        case 3:
            pa.moveTo(ox - 2, oy + 3); pa.cubicTo(ox + 15, oy + 11, ox + 36, oy - 1, ox + 31, oy - 27); pa.cubicTo(ox + 24, oy - 14, ox + 12, oy - 7, ox - 2, oy - 6); pa.close(); pth(pa, L.F)
            if !ol { c.save(); c.clipPath(pa); p.setStyle(.FILL); p.setColor(L.BL); c.drawCircle(ox + 32, oy - 25, 11, p); c.restore() }
        default:
            ov(ox + 3, oy + 3, 6.5, 6.5, L.FD)
        }
        c.restore()
    }
    static func penguin(_ br: CGFloat, _ w: Bool) {
        let sw: CGFloat = w ? sn(Double(S.walk) * Double.pi * 2) * 7 : 0
        c.save(); c.rotate(sw, 0, 0)
        for s in SIDES {
            let lift: CGFloat = w ? max(0, sn(Double(S.walk + (s > 0 ? 0.5 : 0)) * Double.pi * 2)) * 4 : 0
            ov(s * 10, -3.5 - lift, 8.5, 4.2, BEAK)
        }
        for s in SIDES {
            let sway: CGFloat = w ? sn(Double(S.walk) * Double.pi * 4) * 12 : br * 4
            c.save(); c.rotate(s * (16 + sway), s * 25, -46); ov(s * 29, -32, 7, 16, L.F); c.restore()
        }
        ov(0, -33, 29, 30 * (1 + br * 0.02), L.F); dov(0, -28, 20, 23, L.BL); shade(0, -33, 29, 30); c.restore()
    }
    static func twitch(_ t: CGFloat) -> CGFloat {
        let k = t.truncatingRemainder(dividingBy: 5)
        return k < 0.3 ? sn(Double(k / 0.3) * Double.pi) * 14 : 0
    }
    static func head(_ t: CGFloat) {
        let peng = L.spc == 5
        let hy: CGFloat = -56, rx: CGFloat = peng ? 30 : 36, ry: CGFloat = peng ? 27 : 31, tw = twitch(t)
        for s in SIDES {
            let a = Path()
            switch L.ear {
            case 0:
                a.moveTo(s * 9, -80); a.quadTo(s * 19, -96, s * 32, -83); a.quadTo(s * 35, -74, s * 26, -73); a.quadTo(s * 18, -74, s * 9, -80); a.close(); pth(a, L.F)
                let f = Path(); f.moveTo(s * 14, -82); f.quadTo(s * 22, -87, s * 28, -79); dln(f, 2, dark(L.F, 0.8))
            case 1:
                c.save(); c.rotate(s * tw * 0.6, s * 20, -78)
                a.moveTo(s * 7, -78); a.lineTo(s * 23, -104); a.quadTo(s * 27, -107, s * 30, -102); a.lineTo(s * 36, -68); a.close(); pth(a, L.F)
                if !ol {
                    let inn = Path(); inn.moveTo(s * 13, -80); inn.lineTo(s * 24, -98); inn.lineTo(s * 30, -75); inn.close()
                    dpth(inn, L.spc == 3 ? dark(L.F, 0.7) : PINK)
                }
                c.restore()
            case 3:
                let rot: CGFloat = s * (7 + tw * 0.5 + sn(Double(t * 1.3)) * 2)
                c.save(); c.rotate(rot, s * 12, -80); ov(s * 14, -103, 8.5, 25, L.F); dov(s * 14, -101, 4.2, 18, PINK)
                if !ol { shade(s * 14, -103, 8.5, 25) }
                c.restore()
            case 4:
                ov(s * 25, -82, 10.5, 10.5, L.spc == 4 ? L.FD : L.F); dov(s * 25, -81.5, 5.5, 5.5, L.spc == 4 ? 0xFF45454E : PINK)
            default:
                break
            }
        }
        ov(0, hy, rx, ry, L.F)
        if L.muz == 3 {
            let a = Path(); a.moveTo(-35, -62); a.quadTo(-46, -42, -18, -32); a.lineTo(18, -32); a.quadTo(46, -42, 35, -62); a.close(); pth(a, L.F)
        }
        if L.ear == 2 {
            for s in SIDES {
                let rot: CGFloat = s * (-10 + sn(Double(t * 3)) * 5)
                c.save(); c.rotate(rot, s * 28, -78); ov(s * 34, -60, 9.5, 19, L.FD)
                if !ol { shade(s * 34, -60, 9.5, 19) }
                c.restore()
            }
        }
        if ol { return }
        // desen + yüz maskesi
        if L.pat == 1 && L.spc != 4 && !peng { dseg(0, -86, 0, -78, 2.8, L.FD); dseg(-7, -85, -6, -79, 2.6, L.FD); dseg(7, -85, 6, -79, 2.6, L.FD) }
        if L.pat == 2 && L.spc != 4 && !peng { dov(18, -73, 8, 6, L.FD) }
        if peng { dov(-10, -55, 13, 14, L.BL); dov(10, -55, 13, 14, L.BL); dov(0, -45, 16, 10, L.BL) }
        if L.muz == 3 {
            let a = Path(); a.moveTo(-40, -49); a.quadTo(-18, -47, 0, -41); a.quadTo(18, -47, 40, -49); a.quadTo(28, -31, 0, -30); a.quadTo(-28, -31, -40, -49); a.close()
            c.save()
            let clp = Path(); clp.addOval(-36, -87, 36, -25, .CW)
            let tf = Path(); tf.moveTo(-35, -62); tf.quadTo(-46, -42, -18, -32); tf.lineTo(18, -32); tf.quadTo(46, -42, 35, -62); tf.close()
            clp.op(tf, .UNION); c.clipPath(clp); dpth(a, L.BL); c.restore()
        }
        if L.spc == 4 { for s in SIDES { c.save(); c.rotate(s * -28, s * 14, -55); dov(s * 14, -55, 8.5, 10.5, L.FD); c.restore() } }
        shade(0, hy, rx, ry)
        for s in SIDES { dov(s * 23, -45, 5.5, 3.2, 0x66F08A8A) }
        // burun / ağız
        var my: CGFloat = -42
        switch L.muz {
        case 1:
            dov(0, -43, 14, 9.5, L.BL); dov(0, -49, 6, 4.2, NOSE); dov(-2, -50, 1.7, 1.1, 0x88FFFFFF); my = -38
            if S.mouth == 0 {
                let m = Path(); m.moveTo(0, -45); m.lineTo(0, -41); m.quadTo(-3, -38, -6, -40); m.moveTo(0, -41); m.quadTo(3, -38, 6, -40); dln(m, 1.7, OUT)
            }
        case 2:
            dov(-3.6, -43.5, 4.6, 4, L.BL); dov(3.6, -43.5, 4.6, 4, L.BL); dov(0, -47.5, 2.8, 2, PINK)
            if S.mouth == 0 { p.setStyle(.FILL); p.setColor(WH); c.drawRoundRect(-2.2, -41, 2.2, -36.5, 1, 1, p); dseg(0, -41, 0, -37, 0.8, 0x55000000) }
            my = -37
        case 4:
            let b = Path(); b.moveTo(-6.5, -49); b.lineTo(6.5, -49); b.lineTo(0, -40); b.close(); dpth(b, BEAK); dseg(-6.5, -49, 6.5, -49, 0.8, 0x55000000)
            my = -37
        default:
            let n = Path(); n.moveTo(-3.4, -48.5); n.lineTo(3.4, -48.5); n.lineTo(0, -45); n.close(); dpth(n, L.spc == 4 || L.muz == 3 ? NOSE : PINK)
            if S.mouth == 0 {
                let m = Path(); m.moveTo(0, -45); m.quadTo(-1, -41, -5, -42); m.moveTo(0, -45); m.quadTo(1, -41, 5, -42); dln(m, 1.7, OUT)
            }
            if L.muz == 0 { for s in SIDES { dseg(s * 20, -47, s * 34, -49.5, 1.1, 0x50000000); dseg(s * 20, -44, s * 34, -43, 1.1, 0x50000000) } }
        }
        if S.mouth == 1 { dov(0, my + 1, 4.8, 4.2, 0xFF5A2A30); dov(0, my + 2.6, 3.2, 2, 0xFFEA8C90) }
        // gözler
        let ex: CGFloat = peng ? 10 : 13, ey: CGFloat = -57, lx = S.look * 2.3
        for s in SIDES {
            let x = s * ex
            switch S.eye {
            case 1:
                let a = Path(); a.moveTo(x - 5, ey); a.quadTo(x, ey + 4.5, x + 5, ey); dln(a, 2.3, OUT)
            case 3:
                let a = Path(); a.moveTo(x - 5, ey + 2); a.quadTo(x, ey - 5, x + 5, ey + 2); dln(a, 2.5, OUT)
            default:
                dov(x, ey, 6.3, 7.5, OUT); dov(x, ey + 0.6, 5.1, 6.2, L.EYE); dov(x + lx, ey + 1, 3.4, 4.6, 0xFF121216)
                dov(x - 1.9 + lx * 0.5, ey - 2.7, 2.1, 2.1, WH); dov(x + 2.1 + lx * 0.5, ey + 2.5, 0.95, 0.95, WH)
                if S.eye == 2 {
                    c.save(); let clp = Path(); clp.addOval(x - 6.5, ey - 8, x + 6.5, ey + 8, .CW); c.clipPath(clp); p.setStyle(.FILL)
                    p.setColor(L.spc == 4 ? L.FD : peng ? L.BL : L.F); c.drawRect(x - 7, ey - 9, x + 7, ey - 0.5, p); c.restore()
                    dseg(x - 6, ey - 0.5, x + 6, ey - 0.5, 1.9, OUT)
                }
            }
        }
        // aksesuar
        p.setStrokeWidth(1.6)
        switch L.acc {
        case 1:
            let a = Path(); a.moveTo(21, -82); a.lineTo(10, -90); a.lineTo(11, -74); a.close(); a.moveTo(21, -82); a.lineTo(32, -90); a.lineTo(31, -74); a.close()
            dpth(a, 0xFFDB6F7B); dln(a, 1.4, OUT); dov(21, -82, 3.4, 3.4, 0xFFC25664)
        case 2:
            p.setStyle(.FILL); p.setColor(0xFFC4524F); c.drawRoundRect(-17, -29, 17, -24, 2.5, 2.5, p); dov(0, -22, 4, 4, 0xFFE6B83F); dseg(-2.5, -21, 2.5, -21, 0.9, 0x88000000)
        case 3:
            let a = Path(); a.moveTo(-31, -71); a.quadTo(0, -106, 31, -71); a.close(); dpth(a, 0xFF5E7FA8)
            p.setStyle(.FILL); p.setColor(0xFF4A6890); c.drawRoundRect(-32, -76, 32, -68, 3.5, 3.5, p); dov(0, -94, 5.5, 5.5, 0xFFEDEDEF)
        case 4:
            p.setStyle(.STROKE); p.setStrokeWidth(1.9); p.setColor(OUT); c.drawCircle(-ex, ey, 8.6, p); c.drawCircle(ex, ey, 8.6, p); dseg(-ex + 8.6, ey - 1, ex - 8.6, ey - 1, 1.9, OUT)
            p.setStyle(.FILL); p.setColor(0x22FFFFFF); c.drawCircle(-ex, ey, 8, p); c.drawCircle(ex, ey, 8, p)
        default:
            break
        }
    }
}

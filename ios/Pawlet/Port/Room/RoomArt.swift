import UIKit
import PawletCore

/// Odanın detaylı çizimi. Birim: 120x60 (duvar 0-40, zemin 40-60). Tuval önceden birim ölçeğine getirilir.
/// Aynı çizim çizgi film modunda yumuşak, piksel modunda düşük çözünürlükte (kenar yumuşatmasız) çizilir.
/// (Android RoomArt.java) Ek: fm() Java'nın float % işlemi (truncatingRemainder).
enum RoomArt {
    static var p = Paint()
    static var c: Canvas!
    static var R = JavaRandom(Int.random(in: Int.min...Int.max))
    static var food = false
    static let OL = 0xFF241E22

    /// Java float % (bölünenin işaretini korur)
    static func fm(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a.truncatingRemainder(dividingBy: b) }

    static func use(_ cv: Canvas, _ aa: Bool) { c = cv; p.setAntiAlias(aa); p.setShader(nil); p.setStyle(.FILL) }

    // ---- yardımcılar
    static func rect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ col: Int) { p.setShader(nil); p.setColor(col); c.drawRect(l, t, r, b, p) }
    static func rr(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ rad: CGFloat, _ col: Int) { p.setShader(nil); p.setColor(col); c.drawRoundRect(l, t, r, b, rad, rad, p) }
    static func ov(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ col: Int) { p.setShader(nil); p.setColor(col); c.drawOval(l, t, r, b, p) }
    static func vg(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ top: Int, _ bot: Int) {
        p.setColor(0xFF000000); p.setShader(LinearGradient(0, t, 0, b, top, bot, .CLAMP)); c.drawRect(l, t, r, b, p); p.setShader(nil)
    }
    static func hg(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ a: Int, _ z: Int) {
        p.setColor(0xFF000000); p.setShader(LinearGradient(l, 0, r, 0, a, z, .CLAMP)); c.drawRect(l, t, r, b, p); p.setShader(nil)
    }
    static func vgr(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ rad: CGFloat, _ top: Int, _ bot: Int) {
        p.setColor(0xFF000000); p.setShader(LinearGradient(0, t, 0, b, top, bot, .CLAMP)); c.drawRoundRect(l, t, r, b, rad, rad, p); p.setShader(nil)
    }
    static func vgo(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ top: Int, _ bot: Int) {
        p.setColor(0xFF000000); p.setShader(LinearGradient(0, t, 0, b, top, bot, .CLAMP)); c.drawOval(l, t, r, b, p); p.setShader(nil)
    }
    static func glow(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ col: Int) {
        p.setColor(0xFF000000); p.setShader(RadialGradient(x, y, r, col, col & 0x00FFFFFF, .CLAMP)); c.drawCircle(x, y, r, p); p.setShader(nil)
    }
    static func line(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ w: CGFloat, _ col: Int) {
        p.setShader(nil); p.setStyle(.STROKE); p.setStrokeWidth(w); p.setStrokeCap(.ROUND); p.setColor(col); c.drawLine(x0, y0, x1, y1, p); p.setStyle(.FILL)
    }
    static func stroke(_ r: RectF, _ rad: CGFloat, _ w: CGFloat, _ col: Int) {
        p.setShader(nil); p.setStyle(.STROKE); p.setStrokeWidth(w); p.setColor(col); c.drawRoundRect(r, rad, rad, p); p.setStyle(.FILL)
    }
    static func poly(_ col: Int, _ xy: CGFloat...) {
        let a = Path(); a.moveTo(xy[0], xy[1])
        var i = 2
        while i < xy.count { a.lineTo(xy[i], xy[i + 1]); i += 2 }
        a.close(); p.setShader(nil); p.setColor(col); c.drawPath(a, p)
    }
    static func shadow(_ cx: CGFloat, _ w: CGFloat) {
        p.setColor(0xFF000000); p.setShader(RadialGradient(cx, 41, w / 2, 0x66000000, 0x00000000, .CLAMP))
        c.save(); c.scale(1, 0.22, cx, 41); c.drawCircle(cx, 41, w / 2, p); c.restore(); p.setShader(nil)
    }
    static func mix(_ a: Int, _ b: Int, _ k: CGFloat) -> Int {
        let aa = ji(CGFloat(Color.alpha(a)) + CGFloat(Color.alpha(b) - Color.alpha(a)) * k)
        let rr = ji(CGFloat(Color.red(a)) + CGFloat(Color.red(b) - Color.red(a)) * k)
        let gg = ji(CGFloat(Color.green(a)) + CGFloat(Color.green(b) - Color.green(a)) * k)
        let bb = ji(CGFloat(Color.blue(a)) + CGFloat(Color.blue(b) - Color.blue(a)) * k)
        return Color.argb(aa, rr, gg, bb)
    }
    static func sh(_ a: Int, _ k: CGFloat) -> Int { k >= 0 ? mix(a, 0xFFFFFFFF, k) : mix(a, 0xFF000000, -k) }

    // ---- zaman
    static func hour() -> CGFloat {
        let k = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return CGFloat(k.hour ?? 0) + CGFloat(k.minute ?? 0) / 60
    }
    static func night(_ h: CGFloat) -> Bool { h < 6 || h >= 20.5 }
    static func sky(_ h: CGFloat) -> [Int] {
        if h < 5.5 || h >= 20.5 { return [0xFF0B1230, 0xFF1D2A52] }
        if h < 7.5 { return [0xFF4F64A0, 0xFFF5B98E] }
        if h < 17.5 { return [0xFF5E9BD8, 0xFFC4E4F7] }
        return [0xFF34407A, 0xFFF4875A]
    }
    static func tint(_ h: CGFloat) -> Int {
        if night(h) { return 0x70060C24 }
        if h < 7.5 { return 0x1CFF9A60 }
        if h >= 17.5 { return 0x2AFF7840 }
        return 0
    }
    /// 0 açık, 1 yağmur, 2 kar
    static func weather() -> Int {
        let now = Date()
        let m = Calendar.current.component(.month, from: now) - 1 // Java ayı 0'dan başlar
        if m == 11 || m <= 1 { return 2 }
        let doy = Calendar.current.ordinality(of: .day, in: .year, for: now) ?? 1
        return (doy * 7) % 5 == 0 ? 1 : 0
    }

    // ---- arka plan (duvar + zemin)
    static func background(_ wall: Int, _ wpat: Int, _ floor: Int, _ fpat: Int, _ h: CGFloat) {
        vg(0, 0, 120, 40, sh(wall, 0.10), sh(wall, -0.12))
        R.setSeed(7)
        switch wpat {
        case 1:
            var x: CGFloat = 0
            while x < 120 { rect(x, 0, x + 3.2, 38, sh(wall, 0.06)); rect(x + 3.2, 0, x + 3.6, 38, sh(wall, -0.05)); x += 8 }
        case 2:
            var y = 3, i = 0
            while y < 37 {
                var x = CGFloat(i % 2) * 4
                while x < 120 { ov(x + 1.2, CGFloat(y), x + 2.6, CGFloat(y) + 1.4, sh(wall, 0.12)); x += 8 }
                y += 5; i += 1
            }
        case 3:
            var y = 0, i = 0
            while y < 38 {
                var x = CGFloat(i % 2) * 5 - 5
                let fy = CGFloat(y)
                while x < 120 { rr(x + 0.3, fy + 0.3, x + 9.7, fy + 3.7, 0.6, sh(wall, (R.nextFloat() - 0.5) * 0.12)); x += 10 }
                y += 4; i += 1
            }
        case 4:
            vg(0, 22, 120, 38, sh(wall, -0.18), sh(wall, -0.28))
            var x: CGFloat = 0
            while x < 120 { rect(x, 22, x + 0.35, 38, sh(wall, -0.36)); x += 6 }
            rect(0, 21.4, 120, 22.4, sh(wall, 0.05))
        default:
            for _ in 0..<160 {
                let x = R.nextFloat() * 120, y = R.nextFloat() * 37
                rect(x, y, x + 0.5, y + 0.5, sh(wall, (R.nextFloat() - 0.5) * 0.08))
            }
        }
        // tavan gölgesi ve süpürgelik
        vg(0, 0, 120, 5, 0x33000000, 0x00000000)
        vg(0, 37.2, 120, 40.2, 0xFFE9E3D8, 0xFFB9B2A6); rect(0, 37.2, 120, 37.6, 0xFFFFFFFF); rect(0, 40, 120, 40.6, 0x55000000)
        // zemin
        let f0 = floor; vg(0, 40.4, 120, 60, sh(f0, -0.15), sh(f0, 0.06))
        R.setSeed(11)
        switch fpat {
        case 1:
            for y in 0..<4 { for x in 0..<20 { if (x + y) % 2 == 0 { let yy = 40.6 + CGFloat(y) * 5; rect(CGFloat(x * 6), yy, CGFloat(x * 6 + 6), yy + 5, 0x18FFFFFF) } } }
            for y in 0..<4 { rect(0, 45.6 + CGFloat(y) * 5, 120, 45.8 + CGFloat(y) * 5, 0x22000000) }
        case 2:
            for _ in 0..<500 {
                let x = R.nextFloat() * 120, y = 40.6 + R.nextFloat() * 19.4
                rect(x, y, x + 0.4, y + 0.4, R.nextBoolean() ? 0x14FFFFFF : 0x16000000)
            }
        default:
            for row in 0..<5 {
                let y = 40.6 + CGFloat(row) * 4
                let off = CGFloat(row % 2) * 9
                var x = -18 + off
                while x < 120 {
                    let col = sh(f0, (R.nextFloat() - 0.5) * 0.14); rect(x, y, x + 18, y + 4, col)
                    for _ in 0..<2 {
                        let gy = y + 1 + R.nextFloat() * 2.4
                        let gx0 = x + 2 + R.nextFloat() * 6
                        let gx1 = x + 8 + R.nextFloat() * 8
                        rect(gx0, gy, gx1, gy + 0.25, sh(col, -0.12))
                    }
                    rect(x + 17.7, y, x + 18, y + 4, 0x44000000)
                    x += 18
                }
                rect(0, y + 3.8, 120, y + 4, 0x33000000)
            }
        }
        vg(0, 40.4, 120, 43.5, 0x55000000, 0x00000000) // duvar dibi gölgesi
    }

    /// pencereden düşen ışık
    static func windowLight(_ wx: CGFloat, _ h: CGFloat) {
        if night(h) { p.setColor(0x123C5AAA) } else { p.setColor(h >= 17.5 || h < 7.5 ? 0x22FFB070 : 0x1EFFF4D0) }
        let a = Path(); a.moveTo(wx + 1, 26.5); a.lineTo(wx + 23, 26.5); a.lineTo(wx + 33, 56); a.lineTo(wx + 9, 56); a.close()
        p.setShader(nil); c.drawPath(a, p)
    }
    static func tintAll(_ h: CGFloat) { let t = tint(h); if t != 0 { p.setShader(nil); p.setColor(t); c.drawRect(0, 0, 120, 60, p) } }

    // ---- eşyalar (durağan kısım)
    static func item(_ id: String, _ x: CGFloat, _ h: CGFloat) {
        let n = night(h)
        switch id {
        case "window":
            let s = sky(h); vg(x + 1.5, 6, x + 22.5, 24.5, s[0], s[1])
            if n {
                R.setSeed(3)
                for _ in 0..<14 { let sx = x + 2 + R.nextFloat() * 20, sy = 7 + R.nextFloat() * 12; rect(sx, sy, sx + 0.45, sy + 0.45, 0xCCFFFFFF) }
                ov(x + 15, 8.5, x + 19.5, 13, 0xFFF0EBD8); ov(x + 16.4, 8, x + 20.4, 12.4, s[0])
            } else {
                let sy: CGFloat = h < 7.5 || h >= 17.5 ? 18 : 9
                glow(x + 17, sy + 2, 6, 0x66FFF0C0); ov(x + 15, sy, x + 19, sy + 4, 0xFFFFE9A8)
            }
            // uzak tepeler / şehir
            poly(n ? 0xFF141A33 : 0xFF7FA58A, x + 1.5, 24.5, x + 1.5, 20, x + 6, 17.5, x + 11, 19.5, x + 16, 16.5, x + 22.5, 19, x + 22.5, 24.5)
            poly(n ? 0xFF0F1428 : 0xFF5F8A6E, x + 1.5, 24.5, x + 1.5, 22, x + 8, 20.5, x + 14, 22.5, x + 22.5, 21, x + 22.5, 24.5)
            if n { R.setSeed(5); for i in 0..<5 { let wx = x + 3 + CGFloat(i) * 4; rect(wx, 21.5, wx + 0.6, 22.2, 0xFFF2D49A) } }
            // çerçeve
            p.setColor(0xFFF1ECE4); let fr = RectF(x + 0.8, 5.3, x + 23.2, 25.2); stroke(fr, 0.4, 1.4, 0xFFEDE7DD)
            rect(x + 11.5, 6, x + 12.5, 24.5, 0xFFE5DED2); rect(x + 1.5, 14.6, x + 22.5, 15.5, 0xFFE5DED2)
            rect(x + 0.1, 4.6, x + 23.9, 5.4, 0xFFD8D0C2)
            vgr(x - 1.2, 24.6, x + 25.2, 26.6, 0.4, 0xFFF4EFE8, 0xFFC7BFB2); rect(x - 1.2, 26.4, x + 25.2, 26.9, 0x33000000)
            // perdeler
            for si in 0..<2 {
                let cx = si == 0 ? x - 2 : x + 20
                for k in 0..<3 {
                    let sx = cx + CGFloat(k) * 1.6
                    vg(sx, 3, sx + 1.6, 27.5, k % 2 == 0 ? 0xFFB7646E : 0xFF9C4F5A, k % 2 == 0 ? 0xFF8E4652 : 0xFF7A3C47)
                }
            }
            rect(x - 3, 2.6, x + 27, 3.4, 0xFF6B4A3A); ov(x - 3.6, 2.3, x - 2.2, 3.7, 0xFF8A6A50); ov(x + 26.2, 2.3, x + 27.6, 3.7, 0xFF8A6A50)
        case "clock":
            ov(x - 0.6, 5.4, x + 8.6, 14.6, 0xFF5A3E2E); vgo(x, 6, x + 8, 14, 0xFF7A5640, 0xFF4E3526); ov(x + 0.9, 6.9, x + 7.1, 13.1, 0xFFF3EEE2)
            for i in 0..<12 {
                let a = CGFloat(Double(i) / 12.0 * Double.pi * 2)
                let r1: CGFloat = 2.6, r2: CGFloat = i % 3 == 0 ? 2.0 : 2.3
                line(x + 4 + sin(a) * r1, 10 - cos(a) * r1, x + 4 + sin(a) * r2, 10 - cos(a) * r2, 0.25, 0xFF3A3236)
            }
        case "shelf":
            shadowWall(x, 20.6, 20); vgr(x, 19, x + 20, 20.8, 0.3, 0xFF9A6E4E, 0xFF6B4A33); rect(x + 2, 20.8, x + 3, 22.3, 0xFF5A3E2C); rect(x + 17, 20.8, x + 18, 22.3, 0xFF5A3E2C)
            let bc = [0xFF8C4A4A, 0xFF3E6A8C, 0xFFC9A45C, 0xFF5E8C5A, 0xFF7A5A8C]
            var bx = x + 1
            for i in 0..<5 {
                let bh = CGFloat(5 + (i * 7 % 3)), bw = 1.5 + CGFloat(i % 2) * 0.5
                vg(bx, 19 - bh, bx + bw, 19, sh(bc[i], 0.12), sh(bc[i], -0.15)); rect(bx, 19 - bh + 1, bx + bw, 19 - bh + 1.4, 0x66FFFFFF); bx += bw + 0.25
            }
            c.save(); c.rotate(-14, bx + 1, 19); vg(bx, 14.5, bx + 1.6, 19, 0xFF4E7A9A, 0xFF34566E); c.restore()
            vgr(x + 13.5, 15.5, x + 18, 19, 0.6, 0xFFC67B55, 0xFF8E4E34); rect(x + 13.2, 15.2, x + 18.3, 16.2, 0xFFD48A62)
            for i in 0..<5 { let lx = x + 14 + CGFloat(i) * 0.9; ov(lx - 1, 11.5 + CGFloat(i % 2) * 1.2, lx + 1.2, 15.8, i % 2 == 0 ? 0xFF5E9B5E : 0xFF4A8350) }
        case "art":
            shadowWall(x, 20.5, 14); vgr(x - 0.4, 6.6, x + 14.4, 20.4, 0.5, 0xFFC9A45C, 0xFF8C6A30); _ = sky(12); vg(x + 1, 7.6, x + 13, 19.4, 0xFFF2C79A, 0xFF8EC2E0)
            poly(0xFF6E8CA8, x + 1, 15, x + 4.5, 10, x + 7, 13, x + 9.5, 9.5, x + 13, 14, x + 13, 15); poly(0xFFEFF3F7, x + 4.5, 10, x + 3.6, 11.3, x + 5.4, 11.3)
            vg(x + 1, 15, x + 13, 19.4, 0xFF5E8EAE, 0xFF3E6A8C); rect(x + 3, 16.2, x + 7, 16.5, 0x55FFFFFF); rect(x + 8, 17.4, x + 11, 17.7, 0x44FFFFFF); ov(x + 9.6, 8.4, x + 11.6, 10.4, 0xFFFFE9A8)
        case "tv":
            shadow(x + 10, 22); vgr(x + 2, 32.5, x + 18, 41, 0.6, 0xFF7A5640, 0xFF4E3526); rect(x + 3, 36.2, x + 17, 36.6, 0x55000000); rect(x + 4, 40.6, x + 5.5, 41.4, 0xFF2E2620); rect(x + 14.5, 40.6, x + 16, 41.4, 0xFF2E2620)
            ov(x + 8.5, 34, x + 11.5, 35.4, 0xFF3A2E28); vgr(x - 0.3, 18.4, x + 20.3, 32.4, 1.2, 0xFF2C2C33, 0xFF15151A); rr(x + 1, 19.6, x + 19, 31.2, 0.8, 0xFF0A0A0C)
            line(x + 6, 18.4, x + 4, 15, 0.3, 0xFF55555E); line(x + 14, 18.4, x + 16, 15, 0.3, 0xFF55555E)
        case "rug":
            vgo(x, 44.2, x + 42, 56.2, 0xFF6E3E4A, 0xFF4E2A36); ov(x + 2, 45.4, x + 40, 55, 0xFF8A5462); ov(x + 4.5, 46.3, x + 37.5, 54.1, 0xFF6E3E4A)
            p.setStyle(.STROKE); p.setStrokeWidth(0.4); p.setColor(0xFFD9B06A); c.drawOval(x + 7, 47.2, x + 35, 53.2, p); p.setStyle(.FILL)
            ov(x + 17, 48.8, x + 25, 51.6, 0xFFD9B06A); ov(x + 18.5, 49.4, x + 23.5, 51, 0xFF8A5462)
            var fx = x + 1
            while fx < x + 41 {
                let k = (fx - x - 21) / 21, yy = sqrt(max(0, 1 - k * k))
                line(fx, 50.2 + yy * 6, fx, 50.9 + yy * 6, 0.3, 0xFFE5D2B0)
                fx += 1.3
            }
        case "plant":
            shadow(x + 4, 10); vgr(x + 0.8, 33, x + 7.2, 41, 0.8, 0xFFD38556, 0xFF9A5233); rect(x + 0.3, 32.3, x + 7.7, 34, 0xFFDE9566); rect(x + 0.3, 33.6, x + 7.7, 34, 0x33000000); rect(x + 1.5, 34.5, x + 2.2, 40, 0x22FFFFFF)
        case "cushion":
            shadow(x + 7, 15); vgr(x, 35.6, x + 14, 41.2, 2.4, 0xFF9E7CB4, 0xFF5E4278); vgr(x + 0.8, 35.8, x + 13.2, 38.6, 2, 0x55FFFFFF, 0x00FFFFFF)
            ov(x + 3.2, 37.6, x + 4.2, 38.6, 0xFF4E3466); ov(x + 9.8, 37.6, x + 10.8, 38.6, 0xFF4E3466)
        case "lamp":
            shadow(x + 4, 9); vgr(x + 1, 39.6, x + 7, 41.2, 0.6, 0xFF5A5A62, 0xFF2E2E34); hg(x + 3.6, 15, x + 4.4, 39.6, 0xFF8A8A93, 0xFF3A3A42)
            let s = Path(); s.moveTo(x + 1.4, 8.5); s.lineTo(x + 6.6, 8.5); s.lineTo(x + 8.3, 15.2); s.lineTo(x - 0.3, 15.2); s.close()
            p.setColor(0xFF000000); p.setShader(LinearGradient(x, 0, x + 8, 0, n ? 0xFFFFE6B0 : 0xFFE8D6B8, n ? 0xFFF2C879 : 0xFFB8A27E, .CLAMP)); c.drawPath(s, p); p.setShader(nil)
            rect(x - 0.3, 14.8, x + 8.3, 15.3, 0x33000000)
        case "tree":
            shadow(x + 8, 18); vgr(x - 0.5, 38.2, x + 16.5, 41.3, 0.8, 0xFFB7A68C, 0xFF8A7A66)
            let posts: [[CGFloat]] = [[x + 3, 22, x + 5.6, 38.2], [x + 11, 30, x + 13.6, 38.2]]
            for pp in posts {
                hg(pp[0], pp[1], pp[2], pp[3], 0xFFD9C49A, 0xFFA8946C)
                var y = pp[1] + 0.6
                while y < pp[3] { line(pp[0], y, pp[2], y + 0.5, 0.25, 0x55705A3A); y += 1.1 }
            }
            vgr(x - 0.5, 19.6, x + 9.5, 22.6, 0.8, 0xFFB7A68C, 0xFF8A7A66); vgr(x + 7.5, 27.6, x + 16.5, 30.6, 0.8, 0xFFB7A68C, 0xFF8A7A66)
            vgr(x + 0.5, 13.6, x + 8.5, 20, 1.2, 0xFFB7A68C, 0xFF8A7A66); ov(x + 2, 15.4, x + 7, 20.4, 0xFF3A3028)
        case "aqua":
            shadow(x + 9, 20); vgr(x + 0.6, 33.8, x + 17.4, 41.2, 0.6, 0xFF6B4A36, 0xFF3E2A1E); rect(x + 1.2, 36.8, x + 16.8, 37.1, 0x44000000)
            rr(x - 0.3, 20.4, x + 18.3, 34.2, 0.6, 0xFF9AB2C2); vg(x + 0.4, 21.6, x + 17.6, 33.6, 0xFF4E8FB8, 0xFF1E4E6E)
            R.setSeed(9)
            for _ in 0..<40 {
                let gx = x + 0.4 + R.nextFloat() * 17.2
                let gy0 = 32.2 + R.nextFloat() * 1.2
                let gy1 = 32.9 + R.nextFloat() * 1.2
                ov(gx, gy0, gx + 0.7, gy1, R.nextBoolean() ? 0xFFD8C49A : 0xFFB89E76)
            }
            for i in 0..<3 { let px = x + 2.5 + CGFloat(i) * 0.9; line(px, 32.5, px + CGFloat(i - 1) * 0.8, 25.5 + CGFloat(i), 0.7, i % 2 == 0 ? 0xFF4E9B5E : 0xFF3E7F4C) }
            ov(x + 12, 30.5, x + 15.5, 33, 0xFF8E8A84); rect(x + 0.4, 21.6, x + 17.6, 22.2, 0x66C9E8F8); rect(x - 0.6, 19.8, x + 18.6, 20.6, 0xFF2E2E34)
        case "house":
            shadow(x + 12, 32); vgr(x, 23, x + 24, 40.8, 0.6, 0xFFB58A62, 0xFF8A6244)
            var y: CGFloat = 25.5
            while y < 40 { rect(x, y, x + 24, y + 0.3, 0x33000000); rect(x, y + 0.3, x + 24, y + 0.6, 0x22FFFFFF); y += 2.6 }
            let roof = Path(); roof.moveTo(x - 3, 23.6); roof.lineTo(x + 12, 11.6); roof.lineTo(x + 27, 23.6); roof.close()
            p.setColor(0xFF000000); p.setShader(LinearGradient(0, 11.6, 0, 23.6, 0xFFB4524C, 0xFF7E3430, .CLAMP)); c.drawPath(roof, p); p.setShader(nil)
            for r in 0..<4 {
                let yy = 14.5 + CGFloat(r) * 2.4
                let hw = (yy - 11.6) * 1.25
                var sx = x + 12 - hw
                while sx < x + 12 + hw { ov(sx, yy, sx + 2.4, yy + 2, 0x22000000); sx += 2.2 }
            }
            line(x - 3, 23.6, x + 12, 11.6, 0.6, 0xFF5E2420); line(x + 27, 23.6, x + 12, 11.6, 0.6, 0xFF5E2420)
            p.setColor(0xFF000000); p.setShader(RadialGradient(x + 12, 40, 8, 0xFF050507, 0xFF26201C, .CLAMP)); c.drawRoundRect(x + 6.5, 28, x + 17.5, 40.8, 5.5, 5.5, p); p.setShader(nil)
            vgr(x + 7.2, 37.6, x + 16.8, 40.6, 1.2, 0xFF7A6EA8, 0xFF4E4478)
            rr(x + 8.6, 24.4, x + 15.4, 26.6, 0.5, 0xFFE8C77A); rect(x + 9.6, 25.2, x + 14.4, 25.6, 0xFF8A6A30)
        case "bowl":
            shadow(x + 5, 12)
            let b = Path(); b.moveTo(x - 0.3, 37); b.lineTo(x + 10.3, 37); b.lineTo(x + 9, 40.8); b.lineTo(x + 1, 40.8); b.close()
            p.setColor(0xFF000000); p.setShader(LinearGradient(x, 0, x + 10, 0, 0xFFC4CDD6, 0xFF6E7A86, .CLAMP)); c.drawPath(b, p); p.setShader(nil)
            ov(x - 0.3, 36.3, x + 10.3, 37.8, 0xFF8E9AA6); rect(x + 1.6, 38.2, x + 2.4, 40, 0x66FFFFFF); ov(x + 1, 36.6, x + 9, 37.6, 0xFF4A525C)
        case "water":
            shadow(x + 3.5, 8); vgr(x, 37.6, x + 7, 40.8, 1, 0xFF5A8AC0, 0xFF2E5A8C); ov(x + 0.4, 37, x + 6.6, 38.4, 0xFF9ED0EE); rect(x + 1.2, 37.4, x + 3, 37.7, 0xCCFFFFFF)
        case "fire":
            shadow(x + 11, 26); vgr(x, 19.5, x + 22, 41, 0.4, 0xFFB8A496, 0xFF7E6A5E)
            R.setSeed(4)
            for y in 0..<5 {
                var bx = x + CGFloat(y % 2) * 2.2
                let fy = CGFloat(y) * 4
                while bx < x + 22 { rr(bx + 0.2, 20.6 + fy, bx + 4.2, 24.2 + fy, 0.3, sh(0xFFA08070, (R.nextFloat() - 0.5) * 0.2)); bx += 4.4 }
            }
            vgr(x - 1.2, 17.8, x + 23.2, 20.2, 0.5, 0xFF8A6A50, 0xFF5A4232); rr(x + 5, 26, x + 17, 41, 3, 0xFF140E0C); vg(x + 5.5, 34, x + 16.5, 41, 0x00000000, 0x66000000)
            rr(x + 6.5, 38.6, x + 15.5, 40.2, 0.6, 0xFF5A3A26); c.save(); c.rotate(-8, x + 11, 39); rr(x + 7, 37.4, x + 15, 38.8, 0.6, 0xFF6E4A30); c.restore()
        case "books":
            shadow(x + 7, 16); vgr(x, 11.5, x + 14, 41.2, 0.4, 0xFF7A5640, 0xFF4E3526); rect(x + 0.8, 12.3, x + 13.2, 40.4, 0xFF2E2018)
            let bc = [0xFF8C4A4A, 0xFF3E6A8C, 0xFFC9A45C, 0xFF5E8C5A, 0xFF7A5A8C, 0xFFB86E4A, 0xFFE0D6C0]
            R.setSeed(2)
            for s in 0..<4 {
                let sy = 12.3 + CGFloat(s) * 7.1, bot = sy + 6.6
                var bx = x + 1
                while bx < x + 12.4 {
                    let bw = 0.9 + R.nextFloat() * 0.8, bh = 4 + R.nextFloat() * 2.2
                    let col = bc[R.nextInt(bc.count)]
                    if bx + bw > x + 13.2 { break }
                    vg(bx, bot - bh, bx + bw, bot, sh(col, 0.1), sh(col, -0.2)); rect(bx, bot - bh + 0.6, bx + bw, bot - bh + 0.9, 0x55FFFFFF); bx += bw + 0.1
                }
                rect(x + 0.8, bot, x + 13.2, bot + 0.5, 0xFF6B4A33)
            }
        case "mouse": break // hareketli, RoomView çizer
        default: break
        }
    }

    static func shadowWall(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat) {
        p.setColor(0xFF000000); p.setShader(LinearGradient(0, y, 0, y + 2.5, 0x44000000, 0x00000000, .CLAMP)); c.drawRect(x + 0.5, y, x + w - 0.5, y + 2.5, p); p.setShader(nil)
    }

    // ---- eşyaların hareketli kısımları (her karede)
    static func anim(_ id: String, _ x: CGFloat, _ t: CGFloat, _ h: CGFloat) {
        let n = night(h)
        switch id {
        case "window":
            c.save(); c.clipRect(x + 1.5, 6, x + 22.5, 24.5)
            if !n {
                for i in 0..<2 {
                    let cx = x + fm(t * 0.6 + CGFloat(i * 13), 30) - 4, cy = 9 + CGFloat(i) * 4
                    ov(cx, cy, cx + 5, cy + 1.8, 0xCCFFFFFF); ov(cx + 1.2, cy - 0.9, cx + 3.8, cy + 1.2, 0xCCFFFFFF)
                }
            } else {
                let tw = sin(t * 2) * 0.5 + 0.5
                rect(x + 5, 9, x + 5.5, 9.5, mix(0x44FFFFFF, 0xFFFFFFFF, tw))
            }
            let w = weather()
            if w == 2 {
                R.setSeed(1)
                for i in 0..<26 {
                    let sp = 2 + R.nextFloat() * 2
                    let sx = x + 1.5 + fm(R.nextFloat() * 21 + sin(t + CGFloat(i)) * 1.2, 21)
                    let sy = 6 + fm(R.nextFloat() * 18.5 + t * sp, 18.5)
                    ov(sx, sy, sx + 0.6, sy + 0.6, 0xEEFFFFFF)
                }
            } else if w == 1 {
                R.setSeed(1)
                for _ in 0..<30 {
                    let sx = x + 1.5 + R.nextFloat() * 21
                    let sy = 6 + fm(R.nextFloat() * 18.5 + t * 22, 18.5)
                    line(sx, sy, sx - 0.4, sy + 1.6, 0.2, 0x99C8DDF0)
                }
            }
            c.restore(); rect(x + 1.5, 6, x + 5, 24.5, 0x10FFFFFF)
        case "clock":
            let k = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
            let hr12 = (k.hour ?? 0) % 12, mn = k.minute ?? 0, sc = k.second ?? 0
            let mi = CGFloat((Double(mn) + Double(sc) / 60.0) / 60 * Double.pi * 2)
            let hr = CGFloat((Double(hr12) + Double(mn) / 60.0) / 12 * Double.pi * 2)
            let se = CGFloat(Double(sc) / 60.0 * Double.pi * 2)
            line(x + 4, 10, x + 4 + sin(hr) * 1.6, 10 - cos(hr) * 1.6, 0.5, 0xFF2A2428); line(x + 4, 10, x + 4 + sin(mi) * 2.4, 10 - cos(mi) * 2.4, 0.35, 0xFF2A2428)
            line(x + 4, 10, x + 4 + sin(se) * 2.5, 10 - cos(se) * 2.5, 0.15, 0xFFC0504D); ov(x + 3.6, 9.6, x + 4.4, 10.4, 0xFF2A2428)
            let sw = sin(t * .pi) * 14
            c.save(); c.rotate(sw, x + 4, 14.4); line(x + 4, 14.4, x + 4, 18.5, 0.3, 0xFF8A6A40); ov(x + 3, 18, x + 5, 20, 0xFFD9B06A); c.restore()
        case "tv":
            let sc: [[Int]] = [[0xFF5EA0D8, 0xFF8ED07A], [0xFFF2A65A, 0xFFE8607A], [0xFF7A6ED8, 0xFF5EC8C8]]
            let k = ji(t / 5) % 3
            c.save(); c.clipRect(x + 1, 19.6, x + 19, 31.2)
            vg(x + 1, 19.6, x + 19, 31.2, sc[k][0], sc[k][1])
            let bx = x + 2 + fm(t * 5, 18)
            ov(bx, 24, bx + 3.5, 27.5, 0xFFFFFFFF); ov(bx + 0.8, 25, bx + 1.6, 25.8, 0xFF222222); ov(bx + 2, 25, bx + 2.8, 25.8, 0xFF222222)
            var y: CGFloat = 19.6
            while y < 31.2 { rect(x + 1, y, x + 19, y + 0.25, 0x14000000); y += 0.8 }
            rect(x + 1, 19.6, x + 8, 31.2, 0x14FFFFFF); c.restore(); glow(x + 10, 25, 14, n ? 0x445EA0D8 : 0x18FFFFFF)
        case "plant":
            let sw = sin(t * 1.1) * 0.6
            let lc = [0xFF4E8F54, 0xFF3F7A48, 0xFF5EA060]
            let L: [[CGFloat]] = [[4, 32, -3, 24], [4, 32, 0, 22.5], [4, 32, 3, 23.5], [4, 32, 6, 26], [4, 32, -1.5, 27], [4, 32, 8, 29]]
            for i in 0..<L.count {
                let tx = x + L[i][2] + sw * (1 + CGFloat(i) * 0.2), ty = L[i][3]
                line(x + L[i][0], L[i][1], tx, ty + 1.5, 0.35, 0xFF3A6A3E)
                c.save(); c.rotate((tx - x - 4) * 6, tx, ty + 1.5)
                vgo(tx - 1.6, ty - 1.2, tx + 1.6, ty + 2.8, lc[i % 3], sh(lc[i % 3], -0.25)); line(tx, ty - 0.8, tx, ty + 2.4, 0.15, 0x55FFFFFF)
                c.restore()
            }
        case "bowl":
            if food {
                R.setSeed(8)
                for i in 0..<9 {
                    let bx = x + 1.6 + R.nextFloat() * 6.4
                    let y0 = 35.9 + R.nextFloat() * 0.9
                    let y1 = 36.9 + R.nextFloat() * 0.9
                    ov(bx, y0, bx + 1.1, y1, i % 2 == 0 ? 0xFFB8743E : 0xFF9A5A2E)
                }
            }
        case "lamp":
            if n { glow(x + 4, 14, 22, 0x66FFD9A0) }
        case "fire":
            glow(x + 11, 34, n ? 20 : 10, n ? 0x88FF9A40 : 0x44FF9A40)
            c.save(); c.clipRect(x + 5, 26, x + 17, 39)
            for i in 0..<5 {
                let fx = x + 7 + CGFloat(i) * 2, ph = t * 8 + CGFloat(i) * 1.7
                let extra: CGFloat = i == 2 ? 2.5 : 0
                let fh = 5 + sin(ph) * 1.5 + extra
                let f = Path(); f.moveTo(fx - 1.6, 39); f.quadTo(fx - 1.8, 39 - fh * 0.6, fx + sin(ph * 0.7) * 0.6, 39 - fh); f.quadTo(fx + 1.8, 39 - fh * 0.6, fx + 1.6, 39); f.close()
                p.setColor(0xFF000000); p.setShader(LinearGradient(0, 39 - fh, 0, 39, 0xFFFFE07A, 0xFFE8602A, .CLAMP)); c.drawPath(f, p); p.setShader(nil)
            }
            c.restore()
        case "aqua":
            c.save(); c.clipRect(x + 0.4, 21.6, x + 17.6, 33.6)
            for i in 0..<6 { let lx = x + fm(t * 1.5 + CGFloat(i) * 3.1, 20) - 1; poly(0x10FFFFFF, lx, 21.6, lx + 1.4, 21.6, lx + 3, 33.6, lx + 1.6, 33.6) }
            for i in 0..<3 {
                let fi = CGFloat(i)
                let ph = fm(t * (0.16 + fi * 0.05) + fi * 0.33, 2)
                let back = ph > 1
                let fx = x + 2 + (back ? 2 - ph : ph) * 12.5
                let fy = 24 + fi * 2.6 + sin(t * 1.7 + fi) * 0.6
                let col = i == 0 ? 0xFFF09A3E : i == 1 ? 0xFFE9D28A : 0xFFE86A6A
                c.save(); if back { c.scale(-1, 1, fx + 1.2, 0) }
                vgo(fx, fy, fx + 2.6, fy + 1.5, sh(col, 0.2), sh(col, -0.2)); poly(col, fx, fy + 0.75, fx - 1.1, fy, fx - 1.1, fy + 1.5); ov(fx + 1.8, fy + 0.4, fx + 2.2, fy + 0.8, 0xFF111111)
                c.restore()
            }
            for i in 0..<4 {
                let by = 33 - fm(t * 3.5 + CGFloat(i) * 2.9, 11.5)
                let ox = CGFloat(i % 2) * 0.9
                ov(x + 13.4 + ox, by, x + 14 + ox, by + 0.6, 0xAAE0F4FF)
            }
            c.restore(); rect(x + 0.4, 21.6, x + 3, 33.6, 0x14FFFFFF)
        case "tree":
            let sw = sin(t * 2.6) * 10
            c.save(); c.rotate(sw, x + 15, 30.6); line(x + 15, 30.6, x + 15, 34, 0.25, 0xFFE5DDD0); ov(x + 14, 33.6, x + 16, 35.6, 0xFFE06A7A); c.restore()
        default: break
        }
    }

    /// oyuncak fare
    static func mouse(_ x: CGFloat, _ t: CGFloat, _ run: Bool, _ left: Bool) {
        c.save(); if left { c.scale(-1, 1, x, 0) }
        let b: CGFloat = run ? abs(sin(t * 20)) * 0.4 : 0
        shadow(x, 5); line(x - 2.2, 40.2, x - 4.2, 39.2 + sin(t * 10) * 0.6, 0.25, 0xFFD69696)
        vgo(x - 2.4, 37.8 - b, x + 2.2, 40.8 - b, 0xFFB7B9C2, 0xFF7E818C); ov(x + 0.4, 37.2 - b, x + 1.8, 38.6 - b, 0xFFE8A6A8)
        ov(x + 1.6, 38.8 - b, x + 2.1, 39.3 - b, 0xFF222222); ov(x + 2, 39.4 - b, x + 2.6, 40 - b, 0xFFE07A80)
        c.restore()
    }
}

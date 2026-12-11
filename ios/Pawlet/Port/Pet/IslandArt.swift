import UIKit

/// Akıllı Ada: genişlemiş adanın içi (hayvan tepkisi + başlık + sağda halka/değer) ve küçük süs çizimleri. (Android IslandArt.java)
/// Not: Island.Ev.right/title/sub iOS'ta String olabilir; Java'daki null denetimi String? üzerinden korunur.
enum IslandArt {
    static func cl(_ v: CGFloat) -> CGFloat { max(0, min(1, v)) }
    static func fit(_ p: Paint, _ s: String?, _ max: CGFloat) -> String {
        guard var s else { return "" }
        if p.measureText(s) <= max { return s }
        while s.count > 1 && p.measureText(s + "…") > max { s = String(s.dropLast()) }
        return s + "…"
    }
    static func expanded(_ c: Canvas, _ p: Paint, _ l: CGFloat, _ t: CGFloat, _ w: CGFloat, _ h: CGFloat, _ ev: Island.Ev, _ time: CGFloat, _ alpha: CGFloat) {
        if alpha <= 0.01 { return }
        let sc = c.saveLayerAlpha(l, t, l + w, t + h, ji(255 * alpha))
        let slide = (1 - alpha) * h * 0.35
        let T = Double(time)
        // hayvan
        let hx = l + h * 0.56 - slide, hs = h * 0.74, cy = t + h * 0.52
        var eye = 0, mouth = 0
        var rot: CGFloat = 0, dy: CGFloat = 0
        switch ev.anim {
        case Island.A_EAT:
            mouth = ji(time * 6) % 2
            eye = ji(time / 1.6) % 3 == 2 ? 3 : 0
            dy = mouth == 1 ? h * 0.012 : 0
            for i in 0..<3 {
                let q = (time * 1.4 + CGFloat(i) * 0.33).truncatingRemainder(dividingBy: 1)
                p.setColor(i % 2 == 0 ? 0xFFC9874A : 0xFFA0643A); p.setAlpha(ji(255 * (1 - q)))
                let kx = hx + h * 0.36 - q * h * 0.3, ky = cy + h * 0.2 - CGFloat(sin(Double(q) * Double.pi)) * h * 0.22
                c.drawOval(kx - h * 0.035, ky - h * 0.028, kx + h * 0.035, ky + h * 0.028, p)
            }
            p.setAlpha(255)
            // mama kabı
            p.setColor(0xFF5A8AC0); c.drawRoundRect(hx - h * 0.3, cy + h * 0.3, hx + h * 0.3, cy + h * 0.44, h * 0.05, h * 0.05, p)
            p.setColor(0xFFC9874A); c.drawOval(hx - h * 0.24, cy + h * 0.26, hx + h * 0.24, cy + h * 0.34, p)
        case Island.A_HUNGRY:
            eye = 2
            rot = CGFloat(sin(T * 18)) * (time.truncatingRemainder(dividingBy: 1.5) < 0.4 ? 4 : 0)
            p.setColor(0xCCF0B45A); p.setStyle(.STROKE); p.setStrokeWidth(h * 0.025)
            for i in 0..<2 {
                let yy = cy - h * 0.36 + CGFloat(i) * h * 0.09, xx = hx + h * 0.24
                let z = Path(); z.moveTo(xx, yy)
                for s in 1...4 {
                    let jag: CGFloat = (s % 2 == 0) ? 0 : -h * 0.04
                    z.lineTo(xx + CGFloat(s) * h * 0.035, yy + jag + CGFloat(sin(T * 8 + Double(i))) * h * 0.01)
                }
                c.drawPath(z, p)
            }
            p.setStyle(.FILL)
        case Island.A_HAPPY:
            eye = 3; mouth = 1
            dy = -abs(CGFloat(sin(T * 5))) * h * 0.05
            for i in 0..<3 {
                let q = (time * 0.7 + CGFloat(i) * 0.33).truncatingRemainder(dividingBy: 1)
                p.setColor(0xFFF08AA8); p.setAlpha(ji(255 * (1 - q)))
                heart(c, p, hx + h * (0.2 + CGFloat(i) * 0.15), cy - q * h * 0.5, h * 0.09)
            }
            p.setAlpha(255)
        case Island.A_COIN:
            eye = 3; mouth = 1
            for i in 0..<4 {
                let a = T * 2.5 + Double(i) * Double.pi / 2
                let cx = hx + CGFloat(cos(a)) * h * 0.42, yy = cy + CGFloat(sin(a)) * h * 0.16 - h * 0.05
                coin(c, p, cx, yy, h * 0.07, CGFloat(abs(cos(T * 4 + Double(i)))))
            }
        case Island.A_STAR:
            eye = 3; mouth = 1
            p.setColor(0xFFFFE07A)
            for i in 0..<5 {
                let a = T * 1.8 + Double(i) * Double.pi * 2 / 5
                let r = h * 0.06 * (0.7 + 0.3 * CGFloat(sin(T * 6 + Double(i))))
                star(c, p, hx + CGFloat(cos(a)) * h * 0.42, cy + CGFloat(sin(a)) * h * 0.3, r)
            }
        case Island.A_BELL:
            let sw = CGFloat(sin(T * 9)) * 22 * CGFloat(exp(-Double(time.truncatingRemainder(dividingBy: 2))))
            c.save(); c.rotate(sw, hx + h * 0.38, cy - h * 0.36); p.setColor(0xFFF2C14E)
            let b = Path(); let bx = hx + h * 0.38, by = cy - h * 0.36
            b.moveTo(bx - h * 0.1, by + h * 0.16); b.quadTo(bx - h * 0.1, by, bx, by); b.quadTo(bx + h * 0.1, by, bx + h * 0.1, by + h * 0.16); b.close()
            c.drawPath(b, p); c.drawCircle(bx, by + h * 0.19, h * 0.03, p); c.restore()
        case Island.A_SLEEPY:
            eye = 1
            p.setColor(0xFFA8B8D0); p.setTextSize(h * 0.18)
            for i in 0..<2 {
                let q = (time * 0.6 + CGFloat(i) * 0.5).truncatingRemainder(dividingBy: 1)
                p.setAlpha(ji(255 * (1 - q)))
                c.drawText("z", hx + h * 0.3 + q * h * 0.2, cy - h * 0.1 - q * h * 0.3, p)
            }
            p.setAlpha(255)
        default:
            eye = 3
        }
        let ps = Toon.pose(time, eye, mouth, 0); ps.head = true; ps.shadow = false
        c.save(); c.rotate(rot, hx, cy + hs * 0.4); Pet.draw(c, hx, cy + hs * 0.49 + dy, hs, ps, p); c.restore()
        // sağ blok
        let rx = l + w - h * 0.52 + slide * 0.3
        var right = l + w - h * 1.0
        let evRight: String? = ev.right
        if ev.progress >= 0 {
            let r = h * 0.27
            p.setStyle(.STROKE); p.setStrokeCap(.ROUND); p.setStrokeWidth(h * 0.07); p.setColor(0x33FFFFFF); c.drawCircle(rx, t + h / 2, r, p)
            p.setColor(ev.color)
            let sweep = 360 * cl(ev.progress) * cl(alpha * 1.3)
            c.drawArc(rx - r, t + h / 2 - r, rx + r, t + h / 2 + r, -90, sweep, false, p); p.setStyle(.FILL)
            if let er = evRight {
                p.setTextAlign(.CENTER); p.setTypeface(Typeface.DEFAULT_BOLD); p.setTextSize(h * (er.utf16.count > 3 ? 0.14 : 0.17)); p.setColor(0xFFFFFFFF)
                c.drawText(er, rx, t + h / 2 - (p.ascent() + p.descent()) / 2, p); p.setTextAlign(.LEFT); p.setTypeface(Typeface.DEFAULT)
            }
            if ev.cat == "charge" {
                p.setColor(ev.color)
                let bx = rx - r - h * 0.12, by = t + h / 2
                let z = Path()
                z.moveTo(bx + h * 0.03, by - h * 0.13); z.lineTo(bx - h * 0.05, by + h * 0.02); z.lineTo(bx, by + h * 0.02)
                z.lineTo(bx - h * 0.03, by + h * 0.13); z.lineTo(bx + h * 0.05, by - h * 0.02); z.lineTo(bx, by - h * 0.02); z.close()
                c.drawPath(z, p); right -= h * 0.12
            }
        } else if let er = evRight {
            p.setTextAlign(.CENTER); p.setTypeface(Typeface.DEFAULT_BOLD); p.setTextSize(h * 0.27); p.setColor(ev.color)
            c.drawText(er, rx, t + h / 2 - (p.ascent() + p.descent()) / 2, p); p.setTextAlign(.LEFT); p.setTypeface(Typeface.DEFAULT)
        }
        // yazılar
        let x0 = l + h * 1.1 - slide, mx = right - x0
        p.setTypeface(Typeface.DEFAULT_BOLD); p.setTextSize(h * 0.205); p.setColor(0xFFFFFFFF); c.drawText(fit(p, ev.title, mx), x0, t + h * 0.45, p)
        p.setTypeface(Typeface.DEFAULT); p.setTextSize(h * 0.155); p.setColor(0xFFB9BCC4); c.drawText(fit(p, ev.sub, mx), x0, t + h * 0.72, p)
        // kategori rengi: küçük üst ışık
        p.setColor(ev.color); p.setAlpha(150); c.drawRoundRect(x0, t + h * 0.13, x0 + h * 0.32, t + h * 0.155, h * 0.02, h * 0.02, p); p.setAlpha(255)
        c.restoreToCount(sc)
    }
    // ---- süsler
    static func heart(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        let a = Path(); a.moveTo(x, y + s)
        a.cubicTo(x - s * 1.2, y + s * 0.2, x - s * 0.7, y - s * 0.7, x, y - s * 0.15)
        a.cubicTo(x + s * 0.7, y - s * 0.7, x + s * 1.2, y + s * 0.2, x, y + s)
        c.drawPath(a, p)
    }
    static func star(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        let a = Path()
        for i in 0..<10 {
            let an = -Double.pi / 2 + Double(i) * Double.pi / 5
            let rr = i % 2 == 0 ? r : r * 0.45
            let px = x + CGFloat(cos(an)) * rr, py = y + CGFloat(sin(an)) * rr
            if i == 0 { a.moveTo(px, py) } else { a.lineTo(px, py) }
        }
        a.close(); c.drawPath(a, p)
    }
    static func coin(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ sq: CGFloat) {
        let rx = r * max(0.15, sq)
        p.setColor(0xFFC98E1E); c.drawOval(x - rx, y - r, x + rx, y + r, p)
        p.setColor(0xFFF2C14E); c.drawOval(x - rx * 0.8, y - r * 0.8, x + rx * 0.8, y + r * 0.8, p)
    }
    static func fish(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ rot: CGFloat) {
        c.save(); c.rotate(rot, x, y); p.setColor(0xFF6FA8DC); c.drawOval(x - s, y - s * 0.45, x + s * 0.6, y + s * 0.45, p)
        let tl = Path(); tl.moveTo(x + s * 0.5, y); tl.lineTo(x + s * 1.1, y - s * 0.45); tl.lineTo(x + s * 1.1, y + s * 0.45); tl.close(); c.drawPath(tl, p)
        p.setColor(0xFF1E2A38); c.drawCircle(x - s * 0.6, y - s * 0.08, s * 0.1, p); c.restore()
    }
    static func bone(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ rot: CGFloat) {
        c.save(); c.rotate(rot, x, y); p.setColor(0xFFF3EEE2); c.drawRoundRect(x - s, y - s * 0.18, x + s, y + s * 0.18, s * 0.1, s * 0.1, p)
        for i: CGFloat in [-1, 1] { for j: CGFloat in [-1, 1] { c.drawCircle(x + i * s, y + j * s * 0.2, s * 0.26, p) } }
        c.restore()
    }
    static func carrot(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ k: CGFloat) {
        let a = Path(); a.moveTo(x - s * 0.25, y); a.lineTo(x + s * 0.25, y); a.lineTo(x, y + s * 1.1 * k); a.close(); p.setColor(0xFFF08A2E); c.drawPath(a, p)
        p.setColor(0xFF5EA060)
        for i in -1...1 { c.save(); c.rotate(CGFloat(i) * 25, x, y); c.drawOval(x - s * 0.08, y - s * 0.5, x + s * 0.08, y, p); c.restore() }
    }
    static func bamboo(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ rot: CGFloat) {
        c.save(); c.rotate(rot, x, y); p.setColor(0xFF7DB85A); c.drawRoundRect(x - s * 0.09, y - s, x + s * 0.09, y + s, s * 0.05, s * 0.05, p)
        p.setColor(0xFF5A9A40)
        for i in -1...1 { let yy = y + CGFloat(i) * s * 0.6; c.drawRect(x - s * 0.1, yy, x + s * 0.1, yy + s * 0.06, p) }
        p.setColor(0xFF8ED06A); c.drawOval(x + s * 0.05, y - s * 0.9, x + s * 0.55, y - s * 0.72, p); c.restore()
    }
    static func butterfly(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ flap: CGFloat) {
        c.save(); c.translate(x, y); p.setColor(0xFFF2B84B); c.drawOval(-s * flap, -s, 0, s * 0.2, p); c.drawOval(0, -s, s * flap, s * 0.2, p)
        p.setColor(0xFFE88A3A); c.drawOval(-s * 0.7 * flap, 0, 0, s * 0.7, p); c.drawOval(0, 0, s * 0.7 * flap, s * 0.7, p)
        p.setColor(0xFF3A2E2A); c.drawRoundRect(-s * 0.13, -s * 0.7, s * 0.13, s * 0.7, s * 0.1, s * 0.1, p); c.restore()
    }
    static func ball(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ spin: CGFloat) {
        p.setShader(RadialGradient(x - r * 0.3, y - r * 0.3, r * 1.2, 0xFFF2B0B0, 0xFFB0585E, Shader.TileMode.CLAMP)); c.drawCircle(x, y, r, p); p.setShader(nil)
        p.setStyle(.STROKE); p.setStrokeWidth(r * 0.15); p.setColor(0xFF8A3E44)
        c.save(); c.rotate(spin, x, y); c.drawArc(x - r * 0.66, y - r * 0.66, x + r * 0.66, y + r * 0.66, 0, 180, false, p); c.restore()
        p.setStyle(.FILL)
    }
    static func puff(_ c: Canvas, _ p: Paint, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ alpha: Int) {
        p.setColor(0xFFE8ECF2); p.setAlpha(alpha)
        c.drawCircle(x, y, r, p); c.drawCircle(x + r * 0.8, y + r * 0.2, r * 0.7, p); c.drawCircle(x - r * 0.8, y + r * 0.25, r * 0.65, p)
        p.setAlpha(255)
    }
}

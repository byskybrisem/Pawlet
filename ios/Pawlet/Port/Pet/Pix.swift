import UIKit

/// Hayvanları çalışma anında piksel piksel çizer: kafa (şerit/widget) + 6 kareli koşu (oda/yükleme). (Android Pix.java)
/// Not: Java'daki `synchronized` blokları özyinelemeli kilitle korunur. `Bitmap.createBitmap(src,x,y,w,h)` katmanda
/// olmadığı için `crop` yardımcısıyla yapılır.
enum Pix {
    static var SPECIES = ["Kedi", "Köpek", "Tavşan", "Tilki", "Panda", "Penguen", "Benim çizimim"]
    static var DEF_PAL = [0, 5, 3, 1, -1, -1, 0]
    static var DEF_EYE = [0, 3, 3, 1, 3, 3, 0]
    static var PAL_N = ["Gri", "Turuncu", "Siyah", "Beyaz", "Krem", "Kahve", "Mavi gri"]
    static var PAL: [[Int]] = [[0xFF80838C, 0xFF686B74, 0xFFB6B8BE, 0xFFA0A3AB], [0xFFC48C5C, 0xFFA06C44, 0xFFE8D2B4, 0xFFD6A87E], [0xFF34343A, 0xFF242429, 0xFF5A5A62, 0xFF46464E],
                               [0xFFE2E0DC, 0xFFC4C2BE, 0xFFF5F4F0, 0xFFEDEBE7], [0xFFD6BE96, 0xFFB89E76, 0xFFF0E2C8, 0xFFE3CFAF], [0xFF7A5A42, 0xFF604432, 0xFFB09274, 0xFF94735A], [0xFF6E7888, 0xFF58616F, 0xFFA2AAB6, 0xFF8A93A1]]
    static var EYE_N = ["Mavi", "Yeşil", "Sarı", "Kahve"]
    static var EYES = [0xFF78B0D6, 0xFF8CAA6E, 0xFFCEB460, 0xFF96785A]
    static var PAT_N = ["Düz", "Tekir", "Benekli", "Çoraplı"]
    static let OUT = 0xFF1E1E24, PUP = 0xFF1C2C40, SHINE = 0xFFF5F5F8, PINK = 0xFFD69696, BEAK = 0xFFE0A050
    static let FW = 44, FH = 52, HB = 34 // kare boyutu; kafa tuvali
    // editör paleti (özel çizim) – '.' şeffaf, 0-f
    static var EDIT_DEF = [Pix.OUT, 0xFF80838C, 0xFF686B74, 0xFFB6B8BE, 0xFFC48C5C, 0xFFE8D2B4, 0xFF34343A, 0xFFF5F4F0, 0xFF7A5A42, 0xFFD6BE96, Pix.PINK, 0xFF78B0D6, 0xFF8CAA6E, Pix.PUP, Pix.SHINE, Pix.BEAK]
    static var EDIT = Pix.EDIT_DEF
    static func loadPal() {
        let v: String? = SharedPreferences.p.getString("epal", nil)
        for i in 0..<16 { EDIT[i] = EDIT_DEF[i] }
        if let v {
            let a = v.components(separatedBy: ",")
            if a.count == 16 { for i in 0..<16 { if let n = Int64(a[i], radix: 16) { EDIT[i] = Int(n & 0xFFFFFFFF) } } }
        }
    }
    static func savePal() {
        var b = ""
        for i in 0..<16 { if i > 0 { b += "," }; b += String(EDIT[i] & 0xFFFFFFFF, radix: 16) }
        SharedPreferences.p.edit().putString("epal", b).apply()
    }
    static let EW = 24, EH = 22
    // sonuç
    static var head: Bitmap!
    static var sheet: Bitmap!
    static var hw = 0, hh = 0, fur = 0, furD = 0
    static var mouthX = -1, mouthY = 0
    static var eyes: [[Int]] = []
    static var eyeMask: [Bool] = []
    static var species = 0
    static var dirty = true
    static func invalidate() { dirty = true }
    // çizim durumu
    static var cv: Canvas!
    static var pp = Paint()
    static var F = 0, FD = 0, BL = 0, FL = 0, EYE = 0, PAT = 0
    static var custom: Bitmap?
    private static let lock = NSRecursiveLock()

    static func ensure() {
        if !dirty && head != nil { return }
        lock.lock(); defer { lock.unlock() }
        if !dirty && head != nil { return }
        build(); dirty = false
    }
    /** önizleme: global durumu bozmadan bir türün kafasını üretir */
    static func headFor(_ spc: Int) -> Bitmap {
        lock.lock(); defer { lock.unlock() }
        let h0 = head, s0 = sheet, w0 = hw, h1 = hh, f0 = fur, fd0 = furD, mx = mouthX, my = mouthY, sp0 = species
        let m0 = eyeMask, e0 = eyes, d0 = dirty
        let sp = SharedPreferences.p
        make(spc, DEF_PAL[spc] < 0 ? 0 : DEF_PAL[spc], DEF_EYE[spc], spc == 0 ? 1 : 0, spc == 6 ? sp.getString("custom", nil) : nil, true)
        let out: Bitmap = head
        head = h0; sheet = s0; hw = w0; hh = h1; fur = f0; furD = fd0; mouthX = mx; mouthY = my; species = sp0; eyeMask = m0; eyes = e0; dirty = d0
        return out
    }
    static func build() {
        loadPal()
        let sp = SharedPreferences.p
        let spc = sp.getInt("species", 0)
        make(spc, sp.getInt("pal", DEF_PAL[spc] < 0 ? 0 : DEF_PAL[spc]), sp.getInt("eye", DEF_EYE[spc]), sp.getInt("pattern", spc == 0 ? 1 : 0), sp.getString("custom", nil), false)
    }
    static func make(_ spc: Int, _ pal: Int, _ eye: Int, _ pat: Int, _ cust: String?, _ headOnly: Bool) {
        species = spc
        EYE = EYES[max(0, min(3, eye))]; PAT = pat
        let pa = PAL[max(0, min(PAL.count - 1, pal))]
        F = pa[0]; FD = pa[1]; BL = pa[2]; FL = pa[3]
        if species == 4 { F = 0xFFEDEBE6; FD = 0xFF26262B; BL = 0xFFF7F6F2; FL = 0xFFE2E0DA }
        if species == 5 { F = 0xFF2A2C34; FD = 0xFF1F2128; BL = 0xFFF2F1EC; FL = 0xFF3A3C44 }
        custom = nil
        if species == 6 {
            custom = decode(cust)
            if let cb = custom { let d = dominant(cb); F = d[0]; FD = darker(F); BL = lighter(F); FL = BL } else { species = 0 }
        }
        pp.setAntiAlias(false); pp.setStyle(.FILL)
        // kafa
        let hb = Bitmap.createBitmap(HB, HB, .ARGB_8888); cv = Canvas(hb); mouthX = -1; drawHead(CGFloat(HB) / 2, CGFloat(HB - 12))
        outline(hb)
        let bb = bbox(hb)
        head = crop(hb, bb[0], bb[1], bb[2] - bb[0] + 1, bb[3] - bb[1] + 1); hw = head.getWidth(); hh = head.getHeight()
        if mouthX >= 0 { mouthX -= bb[0]; mouthY -= bb[1] }
        fur = F; furD = FD; findEyes()
        if headOnly { cv = nil; return }
        // koşu
        sheet = Bitmap.createBitmap(FW * 6, FH, .ARGB_8888)
        for i in 0..<6 {
            let f = Bitmap.createBitmap(FW, FH, .ARGB_8888); cv = Canvas(f); frame(i); outline(f)
            Canvas(sheet).drawBitmap(f, CGFloat(i * FW), 0, nil)
        }
        cv = nil
    }
    /// Java Bitmap.createBitmap(src,x,y,w,h) karşılığı
    private static func crop(_ src: Bitmap, _ x: Int, _ y: Int, _ w: Int, _ h: Int) -> Bitmap {
        let b = Bitmap.createBitmap(w, h, .ARGB_8888)
        var px = [Int](repeating: 0, count: w * h)
        src.getPixels(&px, 0, w, x, y, w, h)
        b.setPixels(px, 0, w, 0, 0, w, h)
        return b
    }
    /// Java `c>>>24`
    private static func al(_ v: Int) -> Int { (v >> 24) & 0xFF }

    // ---------- çizim yardımcıları (PIL ile aynı: uçlar dahil)
    static func E(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ col: Int) { pp.setColor(col); cv.drawOval(x0, y0, x1 + 1, y1 + 1, pp) }
    static func R(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ col: Int) { pp.setColor(col); cv.drawRect(x0, y0, x1 + 1, y1 + 1, pp) }
    static func P(_ x: CGFloat, _ y: CGFloat, _ col: Int) { R(x, y, x, y, col) }
    static func L(_ pts: [CGFloat], _ w: CGFloat, _ col: Int) {
        pp.setColor(col); pp.setStrokeWidth(w); pp.setStrokeCap(.ROUND); pp.setStyle(.STROKE)
        let pa = Path(); pa.moveTo(pts[0] + 0.5, pts[1] + 0.5)
        var i = 2
        while i < pts.count { pa.lineTo(pts[i] + 0.5, pts[i + 1] + 0.5); i += 2 }
        cv.drawPath(pa, pp); pp.setStyle(.FILL)
    }
    static func G(_ pts: [CGFloat], _ col: Int) {
        pp.setColor(col)
        let pa = Path(); pa.moveTo(pts[0], pts[1])
        var i = 2
        while i < pts.count { pa.lineTo(pts[i], pts[i + 1]); i += 2 }
        pa.close(); cv.drawPath(pa, pp)
    }
    static func eyesAt(_ hx: CGFloat, _ hy: CGFloat) {
        for ex in [hx - 6, hx + 2] { R(ex, hy - 2, ex + 3, hy + 1, EYE); R(ex + 1, hy - 1, ex + 2, hy + 1, PUP); P(ex, hy - 2, SHINE) }
    }
    // ---------- kafalar
    static func drawHead(_ hx: CGFloat, _ hy: CGFloat) {
        if let cb = custom { cv.drawBitmap(cb, CGFloat(jround(hx - CGFloat(EW) / 2)), CGFloat(jround(hy - CGFloat(EH) / 2)), nil); return }
        switch species {
        case 0: // kedi (kıvrık kulak)
            E(hx - 11, hy - 9, hx - 4, hy - 3, FD); E(hx + 3, hy - 10, hx + 10, hy - 4, FD); E(hx - 10, hy - 9, hx + 10, hy + 9, F); E(hx - 8, hy + 1, hx + 8, hy + 9, FL); E(hx - 3, hy + 2, hx + 3, hy + 7, BL)
            eyesAt(hx, hy); R(hx - 1, hy + 2, hx, hy + 3, PINK); P(hx - 2, hy + 5, OUT); P(hx + 1, hy + 5, OUT); R(hx - 1, hy + 4, hx, hy + 4, FD); P(hx - 7, hy + 3, PINK); P(hx + 6, hy + 3, PINK)
            if PAT == 1 { for x in [hx - 3, hx, hx + 3] { R(x, hy - 7 + (x == hx ? 0 : 1), x, hy - 5, FD) } }
            if PAT == 2 { E(hx + 3, hy - 7, hx + 6, hy - 5, FD) }
            mouthX = ji(hx - 1); mouthY = ji(hy + 5)
        case 1: // köpek (sarkık kulak)
            E(hx - 9, hy - 8, hx + 9, hy + 9, F); E(hx - 6, hy + 1, hx + 6, hy + 9, BL); eyesAt(hx, hy); R(hx - 2, hy + 2, hx + 1, hy + 3, OUT); P(hx - 1, hy + 2, 0xFF4A4A52); R(hx - 1, hy + 5, hx, hy + 5, OUT)
            E(hx - 13, hy - 8, hx - 7, hy + 5, FD); E(hx + 6, hy - 8, hx + 12, hy + 5, FD)
            if PAT == 2 { E(hx + 2, hy - 7, hx + 7, hy - 3, FD) }
            if PAT == 1 { R(hx - 1, hy - 8, hx, hy - 4, BL) }
            mouthX = ji(hx - 1); mouthY = ji(hy + 6)
        case 2: // tavşan (uzun kulak)
            E(hx - 7, hy - 22, hx - 2, hy - 5, F); E(hx + 2, hy - 22, hx + 7, hy - 5, F); E(hx - 6, hy - 19, hx - 3, hy - 8, PINK); E(hx + 3, hy - 19, hx + 6, hy - 8, PINK)
            E(hx - 9, hy - 8, hx + 9, hy + 9, F); E(hx - 5, hy + 2, hx + 5, hy + 8, BL); eyesAt(hx, hy); R(hx - 1, hy + 2, hx, hy + 3, PINK); R(hx - 1, hy + 5, hx, hy + 6, SHINE); P(hx - 7, hy + 3, PINK); P(hx + 6, hy + 3, PINK)
            if PAT == 2 { E(hx + 2, hy - 7, hx + 6, hy - 4, FD) }
            mouthX = ji(hx - 1); mouthY = ji(hy + 7)
        case 3: // tilki (sivri kulak)
            G([hx - 10, hy - 3, hx - 8, hy - 17, hx - 2, hy - 7], F); G([hx + 10, hy - 3, hx + 8, hy - 17, hx + 2, hy - 7], F)
            G([hx - 9, hy - 13, hx - 8, hy - 17, hx - 6, hy - 14], OUT); G([hx + 9, hy - 13, hx + 8, hy - 17, hx + 6, hy - 14], OUT)
            G([hx - 8, hy - 6, hx - 8, hy - 12, hx - 5, hy - 8], PINK); G([hx + 8, hy - 6, hx + 8, hy - 12, hx + 5, hy - 8], PINK)
            E(hx - 10, hy - 8, hx + 10, hy + 8, F); G([hx - 11, hy, hx, hy + 10, hx + 11, hy], BL); eyesAt(hx, hy); R(hx - 1, hy + 4, hx, hy + 5, OUT)
            mouthX = ji(hx - 1); mouthY = ji(hy + 7)
        case 4: // panda
            E(hx - 12, hy - 11, hx - 4, hy - 3, FD); E(hx + 4, hy - 11, hx + 12, hy - 3, FD); E(hx - 10, hy - 9, hx + 10, hy + 9, F); E(hx - 9, hy - 5, hx - 1, hy + 3, FD); E(hx + 1, hy - 5, hx + 9, hy + 3, FD)
            eyesAt(hx, hy); E(hx - 4, hy + 3, hx + 4, hy + 8, BL); R(hx - 1, hy + 3, hx, hy + 4, OUT); P(hx - 2, hy + 6, OUT); P(hx + 1, hy + 6, OUT)
            mouthX = ji(hx - 1); mouthY = ji(hy + 6)
        case 5: // penguen
            E(hx - 10, hy - 10, hx + 10, hy + 9, F); E(hx - 8, hy - 5, hx, hy + 8, BL); E(hx, hy - 5, hx + 8, hy + 8, BL); eyesAt(hx, hy); G([hx - 3, hy + 3, hx + 3, hy + 3, hx, hy + 7], BEAK); P(hx - 7, hy + 3, PINK); P(hx + 6, hy + 3, PINK)
            mouthX = ji(hx - 1); mouthY = ji(hy + 7)
        default:
            break
        }
    }
    // ---------- koşu kareleri
    static var FR = [45, 15, -25, -45, -5, 30]
    static var BK = [-50, -30, 10, 40, 15, -20]
    static var BOB = [-2, -1, 0, 0, -1, -2]
    static var HOP = [0, -3, -6, -6, -3, 0]
    static var WAD = [-8, -4, 4, 8, 4, -4]
    static func leg(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ l: CGFloat, _ col: Int, _ sock: Bool) {
        let r = Double(a) / 180 * Double.pi
        let px = CGFloat(Double(x) + Double(l) * sin(r)), py = CGFloat(Double(y) + Double(l) * cos(r))
        L([x, y, px, py], 4, col); E(px - 2, py - 1.5, px + 2, py + 1.5, sock ? BL : col)
    }
    /// kedi kuyruğu (ve varsayılan) noktaları
    private static func curlPts(_ bx0: CGFloat, _ by: CGFloat, _ t: CGFloat) -> [CGFloat] {
        var pts = [CGFloat](repeating: 0, count: 18)
        for k in 0..<9 {
            let u = CGFloat(k) / 8
            pts[2 * k] = bx0 + 1 - u * 7
            pts[2 * k + 1] = CGFloat(Double(by + 3 - u * 8) + 2 * sin(2 * Double.pi * (Double(t) + Double(u) * 0.5)) * Double(u))
        }
        return pts
    }
    static func frame(_ i: Int) {
        let t = CGFloat(i) / 6
        let legC = species == 4 ? FD : F, legD = species == 4 ? FD : FD
        let sock = PAT == 3
        if species == 5 {
            cv.save(); cv.rotate(CGFloat(WAD[i]), 22, 48)
            let by: CGFloat = 28
            E(13, by - 4, 31, by + 18, F); E(16, by, 28, by + 17, BL); E(10, by + 4, 15, by + 13, FD); E(29, by + 4, 34, by + 13, FD)
            R(15 + (i % 3 == 0 ? -1 : 0), by + 18, 19, by + 19, BEAK); R(25, by + 18, 29 + (i % 3 == 1 ? 1 : 0), by + 19, BEAK)
            cv.restore(); cv.save(); cv.rotate(CGFloat(WAD[i]), 22, 48); drawHead(22, by - 9); cv.restore()
            return
        }
        let hop = species == 2
        let bob = hop ? HOP[i] : BOB[i]
        let by = 33 + CGFloat(bob), bx0: CGFloat = 9, bx1: CGFloat = 27
        let fi = hop ? (i < 3 ? 0 : 3) : i, fi2 = hop ? fi : (i + 2) % 6
        let hk: CGFloat = hop ? 0.6 : 1
        leg(bx0 + 4, by + 6, CGFloat(BK[fi2]) * hk, 7, legD, sock); leg(bx1 - 3, by + 6, CGFloat(FR[fi2]) * hk, 7, legD, sock)
        // kuyruk
        switch species {
        case 0:
            L(curlPts(bx0, by, t), 4, FD)
        case 1:
            let w = CGFloat(sin(Double(t * 4) * Double.pi)) * 3
            L([bx0 + 1, by + 3, bx0 - 3, by - 2 + w, bx0 - 5, by - 5 + w], 3, F)
        case 2:
            E(bx0 - 3, by + 1, bx0 + 3, by + 7, BL)
        case 3:
            let w = CGFloat(sin(2 * Double.pi * Double(t))) * 2
            L([bx0 + 2, by + 4, bx0 - 4, by + 2 + w, bx0 - 9, by - 1 + w], 7, F); L([bx0 - 8, by + w, bx0 - 11, by - 2 + w], 5, BL)
        case 4:
            E(bx0 - 2, by + 2, bx0 + 2, by + 6, FD)
        default:
            L(curlPts(bx0, by, t), 4, FD)
        }
        E(bx0, by, bx1, by + 11, species == 4 ? BL : F); E(bx0 + 4, by + 6, bx1 - 3, by + 11, BL)
        if species == 4 { E(bx0 + 8, by - 1, bx1 - 2, by + 6, FD) }
        if PAT == 1 { var x = bx0 + 5; while x < bx1 - 3 { R(x, by + 1, x, by + 3, FD); x += 4 } }
        if PAT == 2 { E(bx0 + 4, by + 1, bx0 + 8, by + 4, FD); E(bx0 + 11, by + 2, bx0 + 14, by + 5, FD) }
        leg(bx0 + 5, by + 7, CGFloat(BK[fi]) * hk, 7, legC, sock); leg(bx1 - 4, by + 7, CGFloat(FR[fi]) * hk, 7, legC, sock)
        drawHead(31, by - 4)
    }
    // ---------- son işlemler
    static func outline(_ b: Bitmap) {
        let w = b.getWidth(), h = b.getHeight()
        var pxs = [Int](repeating: 0, count: w * h)
        b.getPixels(&pxs, 0, w, 0, 0, w, h)
        var o = pxs
        for y in 0..<h {
            for x in 0..<w {
                if al(pxs[y * w + x]) != 0 { continue }
                if (x > 0 && al(pxs[y * w + x - 1]) != 0) || (x < w - 1 && al(pxs[y * w + x + 1]) != 0)
                    || (y > 0 && al(pxs[(y - 1) * w + x]) != 0) || (y < h - 1 && al(pxs[(y + 1) * w + x]) != 0) { o[y * w + x] = OUT }
            }
        }
        // yarı saydamları temizle
        for i in 0..<o.count { if al(o[i]) != 0 { o[i] |= 0xFF000000 } }
        b.setPixels(o, 0, w, 0, 0, w, h)
    }
    static func bbox(_ b: Bitmap) -> [Int] {
        let w = b.getWidth(), h = b.getHeight()
        var x0 = w, y0 = h, x1 = 0, y1 = 0
        for y in 0..<h { for x in 0..<w where al(b.getPixel(x, y)) != 0 { x0 = min(x0, x); y0 = min(y0, y); x1 = max(x1, x); y1 = max(y1, y) } }
        if x1 < x0 { return [0, 0, w - 1, h - 1] }
        return [x0, y0, x1, y1]
    }
    static func isEye(_ c: Int) -> Bool {
        if c == PUP || c == SHINE || c == EDIT[11] || c == EDIT[12] || c == EDIT[13] || c == EDIT[14] { return true }
        for e in EYES where c == e { return true }
        return false
    }
    static func findEyes() {
        eyes.removeAll()
        eyeMask = [Bool](repeating: false, count: hw * hh)
        var l = [hw, hh, -1, -1], r = [hw, hh, -1, -1]
        for y in 0..<hh {
            for x in 0..<hw where isEye(head.getPixel(x, y)) {
                eyeMask[y * hw + x] = true
                if x < hw / 2 { l[0] = min(l[0], x); l[1] = min(l[1], y); l[2] = max(l[2], x); l[3] = max(l[3], y) }
                else { r[0] = min(r[0], x); r[1] = min(r[1], y); r[2] = max(r[2], x); r[3] = max(r[3], y) }
            }
        }
        if l[2] >= 0 { eyes.append(l) }
        if r[2] >= 0 { eyes.append(r) }
    }
    /// Not: Java HashMap gezinme sırası kopyalanamaz; eşitlikte belirli sonuç için renkler (32 bit işaretli) sıralı gezilir.
    static func dominant(_ b: Bitmap) -> [Int] {
        var m: [Int: Int] = [:]
        for y in 0..<b.getHeight() {
            for x in 0..<b.getWidth() {
                let c = b.getPixel(x, y)
                if al(c) == 0 || c == OUT || isEye(c) { continue }
                m[c, default: 0] += 1
            }
        }
        var best = 0xFF80838C, n = 0
        for k in m.keys.sorted(by: { Int32(truncatingIfNeeded: $0) < Int32(truncatingIfNeeded: $1) }) { if let v = m[k], v > n { n = v; best = k } }
        return [best]
    }
    static func darker(_ c: Int) -> Int { Color.rgb(ji(Double(Color.red(c)) * 0.8), ji(Double(Color.green(c)) * 0.8), ji(Double(Color.blue(c)) * 0.8)) }
    static func lighter(_ c: Int) -> Int {
        Color.rgb(min(255, ji(Double(Color.red(c)) * 1.25 + 20)), min(255, ji(Double(Color.green(c)) * 1.25 + 20)), min(255, ji(Double(Color.blue(c)) * 1.25 + 20)))
    }
    static func decode(_ s: String?) -> Bitmap? {
        guard let s else { return nil }
        let chars = Array(s)
        if chars.count != EW * EH { return nil }
        let b = Bitmap.createBitmap(EW, EH, .ARGB_8888)
        var any = false
        for i in 0..<chars.count {
            let ch = chars[i]
            if ch == "." { continue }
            guard let k = ch.hexDigitValue, k >= 0, k < 16 else { continue }
            b.setPixel(i % EW, i / EW, EDIT[k]); any = true
        }
        return any ? b : nil
    }
    /** şablon: mevcut hayvanın kafası editör paletine en yakın renklerle */
    static func template() -> String {
        ensure()
        var sb = ""
        let ox = (hw - EW) / 2, oy = (hh - EH) / 2
        for y in 0..<EH {
            for x in 0..<EW {
                let sx = x + ox, sy = y + oy
                let col = (sx >= 0 && sy >= 0 && sx < hw && sy < hh) ? head.getPixel(sx, sy) : 0
                if al(col) == 0 { sb += "."; continue }
                var bi = 0, bd = Int.max
                for k in 0..<EDIT.count {
                    let dr = Color.red(col) - Color.red(EDIT[k]), dg = Color.green(col) - Color.green(EDIT[k]), db = Color.blue(col) - Color.blue(EDIT[k])
                    let dd = dr * dr + dg * dg + db * db
                    if dd < bd { bd = dd; bi = k }
                }
                sb += String(bi, radix: 16)
            }
        }
        return sb
    }
    // ---------- şeritte/widget'ta kafa çizimi: eye 0 açık,1 kapalı,2 yarı,3 mutlu; mouth 1 açık; look -1/0/1
    static func drawHead(_ c: Canvas, _ p: Paint, _ left: CGFloat, _ top: CGFloat, _ s: CGFloat, _ eye: Int, _ mouth: Int, _ look: Int) {
        ensure()
        p.setFilterBitmap(false)
        let aa = p.isAntiAlias
        p.setAntiAlias(false)
        c.drawBitmap(head, nil, RectF(left, top, left + CGFloat(hw) * s, top + CGFloat(hh) * s), p)
        for e in eyes {
            let x0 = e[0], y0 = e[1], x1 = e[2], y1 = e[3], h = y1 - y0 + 1, w = x1 - x0 + 1
            if eye != 0 || look != 0 {
                for y in y0...y1 {
                    for x in x0...x1 where eyeMask[y * hw + x] {
                        let col = eye == 2 && y < y0 + h / 2 ? furD : eye == 0 ? EYE : fur
                        if eye == 2 && y >= y0 + h / 2 { continue }
                        px(c, p, left, top, s, x, y, col)
                    }
                }
            }
            if eye == 1 {
                let yy = y0 + max(1, h * 2 / 3)
                for x in x0...x1 { px(c, p, left, top, s, x, yy, OUT) }
            } else if eye == 3 {
                let yy = y0 + h / 2
                px(c, p, left, top, s, x0, yy + 1, OUT)
                for x in stride(from: x0 + 1, to: x1, by: 1) { px(c, p, left, top, s, x, yy, OUT) }
                px(c, p, left, top, s, x1, yy + 1, OUT)
            } else if eye == 0 && look != 0 {
                let pw = max(1, w / 2)
                let px0 = look < 0 ? x0 : x1 - pw + 1
                for y in stride(from: y0 + 1, through: y1, by: 1) {
                    for x in px0..<(px0 + pw) where eyeMask[y * hw + x] { px(c, p, left, top, s, x, y, PUP) }
                }
                px(c, p, left, top, s, look < 0 ? x1 : x0, y0, SHINE)
            }
        }
        if mouth == 1 && mouthX >= 0 {
            px(c, p, left, top, s, mouthX, mouthY, OUT); px(c, p, left, top, s, mouthX + 1, mouthY, OUT)
            px(c, p, left, top, s, mouthX, mouthY + 1, PINK); px(c, p, left, top, s, mouthX + 1, mouthY + 1, PINK)
        }
        p.setAntiAlias(aa)
    }
    static func px(_ c: Canvas, _ p: Paint, _ l: CGFloat, _ t: CGFloat, _ s: CGFloat, _ x: Int, _ y: Int, _ col: Int) {
        p.setColor(col); c.drawRect(l + CGFloat(x) * s, t + CGFloat(y) * s, l + CGFloat(x + 1) * s, t + CGFloat(y + 1) * s, p)
    }
}

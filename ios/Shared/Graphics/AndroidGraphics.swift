import UIKit

// Android grafik API'sinin CoreGraphics karşılığı. Java çizim kodu birebir taşınabilsin diye
// sınıf, metot ve sabit adları Android ile aynıdır. Birim: nokta (pt), Android dp = 1.

// MARK: - Sayı yardımcıları

/// Java (int) dönüşümü: sıfıra doğru keser, NaN/sonsuzda çökmez.
func ji(_ x: CGFloat) -> Int { x.isFinite ? Int(max(min(x, 2_147_483_647), -2_147_483_648)) : 0 }
func ji(_ x: Double) -> Int { ji(CGFloat(x)) }
/// Java Math.round(float).
func jround(_ x: CGFloat) -> Int { ji((x + 0.5).rounded(.down)) }
func jround(_ x: Double) -> Int { jround(CGFloat(x)) }

// MARK: - Color

enum Color {
    static let BLACK = 0xFF000000, WHITE = 0xFFFFFFFF, TRANSPARENT = 0
    static let RED = 0xFFFF0000, GREEN = 0xFF00FF00, BLUE = 0xFF0000FF, GRAY = 0xFF888888

    static func alpha(_ c: Int) -> Int { (c >> 24) & 0xFF }
    static func red(_ c: Int) -> Int { (c >> 16) & 0xFF }
    static func green(_ c: Int) -> Int { (c >> 8) & 0xFF }
    static func blue(_ c: Int) -> Int { c & 0xFF }
    static func rgb(_ r: Int, _ g: Int, _ b: Int) -> Int { argb(255, r, g, b) }
    static func argb(_ a: Int, _ r: Int, _ g: Int, _ b: Int) -> Int {
        ((a & 0xFF) << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF)
    }

    static func HSVToColor(_ hsv: [CGFloat]) -> Int { HSVToColor(255, hsv) }
    static func HSVToColor(_ a: Int, _ hsv: [CGFloat]) -> Int {
        var h = hsv.count > 0 ? hsv[0] : 0
        let s = max(0, min(1, hsv.count > 1 ? hsv[1] : 0)), v = max(0, min(1, hsv.count > 2 ? hsv[2] : 0))
        h = h.truncatingRemainder(dividingBy: 360); if h < 0 { h += 360 }
        let c = v * s, x = c * (1 - abs((h / 60).truncatingRemainder(dividingBy: 2) - 1)), m = v - c
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        switch h {
        case ..<60: (r, g, b) = (c, x, 0)
        case ..<120: (r, g, b) = (x, c, 0)
        case ..<180: (r, g, b) = (0, c, x)
        case ..<240: (r, g, b) = (0, x, c)
        case ..<300: (r, g, b) = (x, 0, c)
        default: (r, g, b) = (c, 0, x)
        }
        return argb(a, jround((r + m) * 255), jround((g + m) * 255), jround((b + m) * 255))
    }

    static func colorToHSV(_ col: Int, _ out: inout [CGFloat]) {
        let r = CGFloat(red(col)) / 255, g = CGFloat(green(col)) / 255, b = CGFloat(blue(col)) / 255
        let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
        var h: CGFloat = 0
        if d > 0 {
            if mx == r { h = 60 * ((g - b) / d).truncatingRemainder(dividingBy: 6) }
            else if mx == g { h = 60 * ((b - r) / d + 2) }
            else { h = 60 * ((r - g) / d + 4) }
        }
        if h < 0 { h += 360 }
        while out.count < 3 { out.append(0) }
        out[0] = h; out[1] = mx == 0 ? 0 : d / mx; out[2] = mx
    }

    static func cg(_ c: Int) -> CGColor {
        CGColor(srgbRed: CGFloat(red(c)) / 255, green: CGFloat(green(c)) / 255,
                blue: CGFloat(blue(c)) / 255, alpha: CGFloat(alpha(c)) / 255)
    }
    static func ui(_ c: Int) -> UIColor { UIColor(cgColor: cg(c)) }
}

// MARK: - Typeface

final class Typeface {
    static let NORMAL = 0, BOLD = 1, ITALIC = 2, BOLD_ITALIC = 3
    let weight: UIFont.Weight
    let mono: Bool
    let italic: Bool

    init(_ weight: UIFont.Weight, mono: Bool = false, italic: Bool = false) {
        self.weight = weight; self.mono = mono; self.italic = italic
    }

    static let DEFAULT = Typeface(.regular)
    static let DEFAULT_BOLD = Typeface(.bold)
    static let SANS_SERIF = Typeface(.regular)
    static let SERIF = Typeface(.regular)
    static let MONOSPACE = Typeface(.regular, mono: true)

    /// "sans-serif-medium" gibi Android aile adları.
    static func create(_ family: String?, _ style: Int) -> Typeface {
        let f = (family ?? "").lowercased()
        var w: UIFont.Weight = .regular
        if f.contains("medium") { w = .medium }
        else if f.contains("light") { w = .light }
        else if f.contains("thin") { w = .thin }
        else if f.contains("black") { w = .black }
        if style & BOLD != 0 { w = .bold }
        return Typeface(w, mono: f.contains("mono"), italic: style & ITALIC != 0)
    }
    static func create(_ base: Typeface?, _ style: Int) -> Typeface {
        let b = base ?? DEFAULT
        return Typeface(style & BOLD != 0 ? .bold : b.weight, mono: b.mono, italic: style & ITALIC != 0)
    }
    static func defaultFromStyle(_ style: Int) -> Typeface { create(DEFAULT, style) }

    func font(_ size: CGFloat) -> UIFont {
        let s = max(1, size)
        var f = mono ? UIFont.monospacedSystemFont(ofSize: s, weight: weight) : UIFont.systemFont(ofSize: s, weight: weight)
        if italic, let d = f.fontDescriptor.withSymbolicTraits(.traitItalic) { f = UIFont(descriptor: d, size: s) }
        return f
    }
}

// MARK: - Shader, PathEffect, Xfermode

class Shader {
    enum TileMode { case CLAMP, REPEAT, MIRROR }
    /// Geçerli kırpma alanını doldurur.
    func fill(_ ctx: CGContext) {}

    static func gradient(_ colors: [Int], _ positions: [CGFloat]?) -> CGGradient? {
        guard !colors.isEmpty else { return nil }
        let cols = (colors.count == 1 ? [colors[0], colors[0]] : colors).map { Color.cg($0) }
        var locs: [CGFloat]
        if let p = positions, p.count == cols.count { locs = p }
        else { locs = (0..<cols.count).map { CGFloat($0) / CGFloat(cols.count - 1) } }
        return CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: cols as CFArray, locations: &locs)
    }
}

final class LinearGradient: Shader {
    let p0: CGPoint, p1: CGPoint
    let g: CGGradient?
    init(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ c0: Int, _ c1: Int, _ tile: Shader.TileMode) {
        p0 = CGPoint(x: x0, y: y0); p1 = CGPoint(x: x1, y: y1); g = Shader.gradient([c0, c1], nil)
    }
    init(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ colors: [Int], _ positions: [CGFloat]?, _ tile: Shader.TileMode) {
        p0 = CGPoint(x: x0, y: y0); p1 = CGPoint(x: x1, y: y1); g = Shader.gradient(colors, positions)
    }
    override func fill(_ ctx: CGContext) {
        guard let g else { return }
        ctx.drawLinearGradient(g, start: p0, end: p1, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}

final class RadialGradient: Shader {
    let c: CGPoint, r: CGFloat
    let g: CGGradient?
    init(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ c0: Int, _ c1: Int, _ tile: Shader.TileMode) {
        c = CGPoint(x: cx, y: cy); self.r = max(0.0001, r); g = Shader.gradient([c0, c1], nil)
    }
    init(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ colors: [Int], _ positions: [CGFloat]?, _ tile: Shader.TileMode) {
        c = CGPoint(x: cx, y: cy); self.r = max(0.0001, r); g = Shader.gradient(colors, positions)
    }
    override func fill(_ ctx: CGContext) {
        guard let g else { return }
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: r,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}

class PathEffect {}
final class DashPathEffect: PathEffect {
    let intervals: [CGFloat], phase: CGFloat
    init(_ intervals: [CGFloat], _ phase: CGFloat) { self.intervals = intervals; self.phase = phase }
}

enum PorterDuff {
    enum Mode { case CLEAR, SRC, DST, SRC_OVER, DST_OVER, SRC_IN, DST_IN, SRC_OUT, DST_OUT, SRC_ATOP, DST_ATOP, XOR, MULTIPLY, SCREEN, ADD }
    static func blend(_ m: Mode) -> CGBlendMode {
        switch m {
        case .CLEAR: return .clear
        case .SRC: return .copy
        case .DST: return .destinationOver
        case .SRC_OVER: return .normal
        case .DST_OVER: return .destinationOver
        case .SRC_IN: return .sourceIn
        case .DST_IN: return .destinationIn
        case .SRC_OUT: return .sourceOut
        case .DST_OUT: return .destinationOut
        case .SRC_ATOP: return .sourceAtop
        case .DST_ATOP: return .destinationAtop
        case .XOR: return .xor
        case .MULTIPLY: return .multiply
        case .SCREEN: return .screen
        case .ADD: return .plusLighter
        }
    }
}
class Xfermode {}
final class PorterDuffXfermode: Xfermode {
    let mode: PorterDuff.Mode
    init(_ mode: PorterDuff.Mode) { self.mode = mode }
}

// MARK: - Paint

final class Paint {
    static let ANTI_ALIAS_FLAG = 1, FILTER_BITMAP_FLAG = 2, DITHER_FLAG = 4
    enum Style { case FILL, STROKE, FILL_AND_STROKE }
    enum Align { case LEFT, CENTER, RIGHT }
    enum Cap { case BUTT, ROUND, SQUARE }
    enum Join { case MITER, ROUND, BEVEL }

    var color = 0xFF000000
    var style: Style = .FILL
    var strokeWidth: CGFloat = 0
    var shader: Shader?
    var textSize: CGFloat = 12
    var textAlign: Align = .LEFT
    var typeface: Typeface = .DEFAULT
    var isAntiAlias = false
    /// Android 9+ varsayılanı: bitmap ölçeklenirken yumuşatılır.
    var filterBitmap = true
    var strokeCap: Cap = .BUTT
    var strokeJoin: Join = .MITER
    var pathEffect: PathEffect?
    var xfermode: Xfermode?
    var fakeBold = false
    var shadow: (radius: CGFloat, dx: CGFloat, dy: CGFloat, color: Int)?

    init() {}
    init(_ flags: Int) { isAntiAlias = flags & Paint.ANTI_ALIAS_FLAG != 0 }
    init(_ other: Paint) { set(other) }

    func set(_ o: Paint) {
        color = o.color; style = o.style; strokeWidth = o.strokeWidth; shader = o.shader
        textSize = o.textSize; textAlign = o.textAlign; typeface = o.typeface; isAntiAlias = o.isAntiAlias
        filterBitmap = o.filterBitmap; strokeCap = o.strokeCap; strokeJoin = o.strokeJoin
        pathEffect = o.pathEffect; xfermode = o.xfermode; fakeBold = o.fakeBold; shadow = o.shadow
    }
    func reset() { set(Paint()) }

    func setColor(_ c: Int) { color = c }
    func getColor() -> Int { color }
    func setAlpha(_ a: Int) { color = (color & 0xFFFFFF) | (max(0, min(255, a)) << 24) }
    func getAlpha() -> Int { (color >> 24) & 0xFF }
    func setARGB(_ a: Int, _ r: Int, _ g: Int, _ b: Int) { color = Color.argb(a, r, g, b) }
    func setStyle(_ s: Style) { style = s }
    func getStyle() -> Style { style }
    func setStrokeWidth(_ w: CGFloat) { strokeWidth = w }
    func getStrokeWidth() -> CGFloat { strokeWidth }
    @discardableResult func setShader(_ s: Shader?) -> Shader? { shader = s; return s }
    func getShader() -> Shader? { shader }
    func setTextSize(_ s: CGFloat) { textSize = s }
    func getTextSize() -> CGFloat { textSize }
    func setTextAlign(_ a: Align) { textAlign = a }
    @discardableResult func setTypeface(_ t: Typeface?) -> Typeface? { typeface = t ?? .DEFAULT; return t }
    func setAntiAlias(_ b: Bool) { isAntiAlias = b }
    func setFilterBitmap(_ b: Bool) { filterBitmap = b }
    func setDither(_ b: Bool) {}
    func setFlags(_ f: Int) { isAntiAlias = f & Paint.ANTI_ALIAS_FLAG != 0; filterBitmap = f & Paint.FILTER_BITMAP_FLAG != 0 }
    func setStrokeCap(_ c: Cap) { strokeCap = c }
    func setStrokeJoin(_ j: Join) { strokeJoin = j }
    @discardableResult func setPathEffect(_ e: PathEffect?) -> PathEffect? { pathEffect = e; return e }
    @discardableResult func setXfermode(_ x: Xfermode?) -> Xfermode? { xfermode = x; return x }
    func setFakeBoldText(_ b: Bool) { fakeBold = b }
    func setLetterSpacing(_ s: CGFloat) {}
    func setShadowLayer(_ radius: CGFloat, _ dx: CGFloat, _ dy: CGFloat, _ c: Int) {
        shadow = radius <= 0 ? nil : (radius, dx, dy, c)
    }
    func clearShadowLayer() { shadow = nil }

    var font: UIFont { typeface.font(textSize) }
    var textAttributes: [NSAttributedString.Key: Any] {
        var a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: Color.ui(color)]
        if style != .FILL || fakeBold {
            let w = fakeBold && style == .FILL ? textSize / 30 : max(strokeWidth, 0.5)
            a[.strokeColor] = Color.ui(color)
            a[.strokeWidth] = (style == .STROKE ? 1 : -1) * w / max(1, textSize) * 100
        }
        return a
    }
    func measureText(_ s: String) -> CGFloat { (s as NSString).size(withAttributes: [.font: font]).width }
    func measureText(_ s: String, _ start: Int, _ end: Int) -> CGFloat { measureText(Paint.sub(s, start, end)) }
    /// Android: taban çizgisinin üstü negatif.
    func ascent() -> CGFloat { -font.ascender }
    func descent() -> CGFloat { -font.descender }
    func getFontSpacing() -> CGFloat { font.lineHeight }
    func getTextBounds(_ s: String, _ start: Int, _ end: Int, _ out: Rect) {
        let w = measureText(Paint.sub(s, start, end))
        out.set(0, -ji(font.capHeight.rounded(.up)), ji(w.rounded(.up)), ji((-font.descender).rounded(.up)))
    }
    static func sub(_ s: String, _ start: Int, _ end: Int) -> String {
        let a = Array(s); let st = max(0, min(start, a.count)), en = max(st, min(end, a.count))
        return String(a[st..<en])
    }
}

// MARK: - Rect, RectF, PointF

final class RectF {
    var left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0
    init() {}
    init(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) { left = l; top = t; right = r; bottom = b }
    init(_ o: RectF) { set(o) }
    init(_ o: Rect) { set(CGFloat(o.left), CGFloat(o.top), CGFloat(o.right), CGFloat(o.bottom)) }
    func set(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) { left = l; top = t; right = r; bottom = b }
    func set(_ o: RectF) { set(o.left, o.top, o.right, o.bottom) }
    func width() -> CGFloat { right - left }
    func height() -> CGFloat { bottom - top }
    func centerX() -> CGFloat { (left + right) / 2 }
    func centerY() -> CGFloat { (top + bottom) / 2 }
    func isEmpty() -> Bool { left >= right || top >= bottom }
    func setEmpty() { set(0, 0, 0, 0) }
    func contains(_ x: CGFloat, _ y: CGFloat) -> Bool { left < right && top < bottom && x >= left && x < right && y >= top && y < bottom }
    func inset(_ dx: CGFloat, _ dy: CGFloat) { left += dx; top += dy; right -= dx; bottom -= dy }
    func offset(_ dx: CGFloat, _ dy: CGFloat) { left += dx; right += dx; top += dy; bottom += dy }
    func offsetTo(_ x: CGFloat, _ y: CGFloat) { offset(x - left, y - top) }
    func intersects(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) -> Bool { left < r && l < right && top < b && t < bottom }
    func union(_ x: CGFloat, _ y: CGFloat) { left = min(left, x); top = min(top, y); right = max(right, x); bottom = max(bottom, y) }
    func sort() { if left > right { swap(&left, &right) }; if top > bottom { swap(&top, &bottom) } }
    var cg: CGRect { CGRect(x: left, y: top, width: right - left, height: bottom - top) }
}

final class Rect {
    var left = 0, top = 0, right = 0, bottom = 0
    init() {}
    init(_ l: Int, _ t: Int, _ r: Int, _ b: Int) { left = l; top = t; right = r; bottom = b }
    init(_ o: Rect) { set(o.left, o.top, o.right, o.bottom) }
    func set(_ l: Int, _ t: Int, _ r: Int, _ b: Int) { left = l; top = t; right = r; bottom = b }
    func width() -> Int { right - left }
    func height() -> Int { bottom - top }
    func centerX() -> Int { (left + right) / 2 }
    func centerY() -> Int { (top + bottom) / 2 }
    func contains(_ x: Int, _ y: Int) -> Bool { left < right && top < bottom && x >= left && x < right && y >= top && y < bottom }
    var cg: CGRect { CGRect(x: left, y: top, width: right - left, height: bottom - top) }
}

final class PointF {
    var x: CGFloat = 0, y: CGFloat = 0
    init() {}
    init(_ x: CGFloat, _ y: CGFloat) { self.x = x; self.y = y }
    func set(_ x: CGFloat, _ y: CGFloat) { self.x = x; self.y = y }
}

// MARK: - Path

final class Path {
    enum Direction { case CW, CCW }
    enum Op { case DIFFERENCE, INTERSECT, UNION, XOR, REVERSE_DIFFERENCE }
    enum FillType { case WINDING, EVEN_ODD, INVERSE_WINDING, INVERSE_EVEN_ODD }

    private(set) var cg = CGMutablePath()
    var fillType: FillType = .WINDING
    private var started = false

    init() {}
    init(_ src: Path) { set(src) }
    func set(_ src: Path) { cg = src.cg.mutableCopy() ?? CGMutablePath(); fillType = src.fillType; started = src.started }
    func reset() { cg = CGMutablePath(); started = false; fillType = .WINDING }
    func rewind() { cg = CGMutablePath(); started = false }
    func isEmpty() -> Bool { cg.isEmpty }
    func setFillType(_ f: FillType) { fillType = f }
    func getFillType() -> FillType { fillType }
    var evenOdd: Bool { fillType == .EVEN_ODD || fillType == .INVERSE_EVEN_ODD }

    private func ensure() { if !started { cg.move(to: .zero); started = true } }
    private var cur: CGPoint { cg.isEmpty ? .zero : cg.currentPoint }

    func moveTo(_ x: CGFloat, _ y: CGFloat) { cg.move(to: CGPoint(x: x, y: y)); started = true }
    func rMoveTo(_ dx: CGFloat, _ dy: CGFloat) { let p = cur; moveTo(p.x + dx, p.y + dy) }
    func lineTo(_ x: CGFloat, _ y: CGFloat) { ensure(); cg.addLine(to: CGPoint(x: x, y: y)) }
    func rLineTo(_ dx: CGFloat, _ dy: CGFloat) { ensure(); let p = cur; cg.addLine(to: CGPoint(x: p.x + dx, y: p.y + dy)) }
    func quadTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
        ensure(); cg.addQuadCurve(to: CGPoint(x: x2, y: y2), control: CGPoint(x: x1, y: y1))
    }
    func rQuadTo(_ dx1: CGFloat, _ dy1: CGFloat, _ dx2: CGFloat, _ dy2: CGFloat) {
        ensure(); let p = cur; quadTo(p.x + dx1, p.y + dy1, p.x + dx2, p.y + dy2)
    }
    func cubicTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x3: CGFloat, _ y3: CGFloat) {
        ensure(); cg.addCurve(to: CGPoint(x: x3, y: y3), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
    }
    func rCubicTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x3: CGFloat, _ y3: CGFloat) {
        ensure(); let p = cur; cubicTo(p.x + x1, p.y + y1, p.x + x2, p.y + y2, p.x + x3, p.y + y3)
    }
    func close() { if started && !cg.isEmpty { cg.closeSubpath() } }

    func addRect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ d: Direction) {
        let pts = d == .CW ? [(l, t), (r, t), (r, b), (l, b)] : [(l, t), (l, b), (r, b), (r, t)]
        cg.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
        for p in pts.dropFirst() { cg.addLine(to: CGPoint(x: p.0, y: p.1)) }
        cg.closeSubpath(); started = true
    }
    func addRect(_ r: RectF, _ d: Direction) { addRect(r.left, r.top, r.right, r.bottom, d) }
    func addOval(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ d: Direction) {
        let o = CGRect(x: min(l, r), y: min(t, b), width: abs(r - l), height: abs(b - t))
        guard o.width > 0, o.height > 0 else { return }
        Path.arc(cg, o, 0, d == .CW ? 360 : -360, connect: false)
        cg.closeSubpath(); started = true
    }
    func addOval(_ r: RectF, _ d: Direction) { addOval(r.left, r.top, r.right, r.bottom, d) }
    func addCircle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ d: Direction) { addOval(x - r, y - r, x + r, y + r, d) }
    func addRoundRect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ d: Direction) {
        let o = CGRect(x: min(l, r), y: min(t, b), width: abs(r - l), height: abs(b - t))
        guard o.width > 0, o.height > 0 else { return }
        let cx = max(0, min(rx, o.width / 2 - 0.0001)), cy = max(0, min(ry, o.height / 2 - 0.0001))
        if cx <= 0 || cy <= 0 { addRect(o.minX, o.minY, o.maxX, o.maxY, d) } else {
            cg.addRoundedRect(in: o, cornerWidth: cx, cornerHeight: cy); started = true
        }
    }
    func addRoundRect(_ r: RectF, _ rx: CGFloat, _ ry: CGFloat, _ d: Direction) {
        addRoundRect(r.left, r.top, r.right, r.bottom, rx, ry, d)
    }
    /// radii: 8 değer (sol üst x,y; sağ üst; sağ alt; sol alt).
    func addRoundRect(_ r: RectF, _ radii: [CGFloat], _ d: Direction) {
        let o = r.cg.standardized
        guard o.width > 0, o.height > 0 else { return }
        func rad(_ i: Int) -> CGFloat { max(0, min(radii.count > i * 2 ? radii[i * 2] : 0, o.width / 2, o.height / 2)) }
        let tl = rad(0), tr = rad(1), br = rad(2), bl = rad(3)
        cg.move(to: CGPoint(x: o.minX + tl, y: o.minY))
        cg.addLine(to: CGPoint(x: o.maxX - tr, y: o.minY))
        if tr > 0 { cg.addArc(tangent1End: CGPoint(x: o.maxX, y: o.minY), tangent2End: CGPoint(x: o.maxX, y: o.minY + tr), radius: tr) }
        cg.addLine(to: CGPoint(x: o.maxX, y: o.maxY - br))
        if br > 0 { cg.addArc(tangent1End: CGPoint(x: o.maxX, y: o.maxY), tangent2End: CGPoint(x: o.maxX - br, y: o.maxY), radius: br) }
        cg.addLine(to: CGPoint(x: o.minX + bl, y: o.maxY))
        if bl > 0 { cg.addArc(tangent1End: CGPoint(x: o.minX, y: o.maxY), tangent2End: CGPoint(x: o.minX, y: o.maxY - bl), radius: bl) }
        cg.addLine(to: CGPoint(x: o.minX, y: o.minY + tl))
        if tl > 0 { cg.addArc(tangent1End: CGPoint(x: o.minX, y: o.minY), tangent2End: CGPoint(x: o.minX + tl, y: o.minY), radius: tl) }
        cg.closeSubpath(); started = true
    }
    func addArc(_ oval: RectF, _ start: CGFloat, _ sweep: CGFloat) {
        Path.arc(cg, oval.cg.standardized, start, sweep, connect: false); started = true
    }
    func addArc(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ start: CGFloat, _ sweep: CGFloat) {
        addArc(RectF(l, t, r, b), start, sweep)
    }
    func arcTo(_ oval: RectF, _ start: CGFloat, _ sweep: CGFloat, _ forceMoveTo: Bool) {
        Path.arc(cg, oval.cg.standardized, start, sweep, connect: !forceMoveTo && started); started = true
    }
    func arcTo(_ oval: RectF, _ start: CGFloat, _ sweep: CGFloat) { arcTo(oval, start, sweep, false) }
    func arcTo(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ start: CGFloat, _ sweep: CGFloat, _ forceMoveTo: Bool) {
        arcTo(RectF(l, t, r, b), start, sweep, forceMoveTo)
    }
    func addPath(_ p: Path) { cg.addPath(p.cg); if !p.cg.isEmpty { started = true } }
    func addPath(_ p: Path, _ dx: CGFloat, _ dy: CGFloat) {
        cg.addPath(p.cg, transform: CGAffineTransform(translationX: dx, y: dy)); if !p.cg.isEmpty { started = true }
    }
    func offset(_ dx: CGFloat, _ dy: CGFloat) {
        var t = CGAffineTransform(translationX: dx, y: dy)
        cg = cg.mutableCopy(using: &t) ?? cg
    }
    func transform(_ t: CGAffineTransform) { var m = t; cg = cg.mutableCopy(using: &m) ?? cg }
    func computeBounds(_ out: RectF, _ exact: Bool) {
        let b = cg.isEmpty ? .zero : cg.boundingBoxOfPath
        out.set(b.minX, b.minY, b.maxX, b.maxY)
    }
    @discardableResult func op(_ other: Path, _ op: Op) -> Bool {
        let rule: CGPathFillRule = evenOdd ? .evenOdd : .winding
        let r: CGPath
        switch op {
        case .UNION: r = cg.union(other.cg, using: rule)
        case .INTERSECT: r = cg.intersection(other.cg, using: rule)
        case .DIFFERENCE: r = cg.subtracting(other.cg, using: rule)
        case .REVERSE_DIFFERENCE: r = other.cg.subtracting(cg, using: rule)
        case .XOR: r = cg.symmetricDifference(other.cg, using: rule)
        }
        cg = r.mutableCopy() ?? CGMutablePath(); started = !cg.isEmpty
        return true
    }

    /// Android yayı: derece, saat yönü pozitif (y aşağı), 0° = saat 3.
    static func arc(_ path: CGMutablePath, _ o: CGRect, _ startDeg: CGFloat, _ sweepDeg: CGFloat, connect: Bool) {
        let rx = o.width / 2, ry = o.height / 2
        guard rx > 0, ry > 0 else { return }
        let t = CGAffineTransform(a: rx, b: 0, c: 0, d: ry, tx: o.midX, ty: o.midY)
        let sw = max(-360, min(360, sweepDeg))
        let s = startDeg * .pi / 180, e = (startDeg + sw) * .pi / 180
        let sp = CGPoint(x: cos(s), y: sin(s)).applying(t)
        if connect && !path.isEmpty { path.addLine(to: sp) } else { path.move(to: sp) }
        path.addArc(center: .zero, radius: 1, startAngle: s, endAngle: e, clockwise: sw < 0, transform: t)
    }
}

// MARK: - Bitmap

final class Bitmap {
    enum Config { case ARGB_8888, RGB_565, ALPHA_8 }
    let width: Int, height: Int
    let ctx: CGContext
    private(set) var recycled = false

    init(_ w: Int, _ h: Int) {
        width = max(1, w); height = max(1, h)
        ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
    }

    static func createBitmap(_ w: Int, _ h: Int, _ config: Config) -> Bitmap { Bitmap(w, h) }
    static func createBitmap(_ src: Bitmap) -> Bitmap {
        let b = Bitmap(src.width, src.height)
        memcpy(b.px, src.px, src.width * src.height * 4)
        return b
    }
    static func createScaledBitmap(_ src: Bitmap, _ w: Int, _ h: Int, _ filter: Bool) -> Bitmap {
        let b = Bitmap(w, h)
        let p = Paint(); p.filterBitmap = filter
        Canvas(b).drawBitmap(src, nil, RectF(0, 0, CGFloat(w), CGFloat(h)), p)
        return b
    }

    func getWidth() -> Int { width }
    func getHeight() -> Int { height }
    func isRecycled() -> Bool { recycled }
    func recycle() { recycled = true }
    func hasAlpha() -> Bool { true }

    private var px: UnsafeMutablePointer<UInt32> { ctx.data!.bindMemory(to: UInt32.self, capacity: width * height) }

    private static func unpremul(_ v: UInt32) -> Int {
        let a = Int(v >> 24)
        if a == 0 { return 0 }
        var r = Int((v >> 16) & 0xFF), g = Int((v >> 8) & 0xFF), b = Int(v & 0xFF)
        if a < 255 { r = min(255, (r * 255 + a / 2) / a); g = min(255, (g * 255 + a / 2) / a); b = min(255, (b * 255 + a / 2) / a) }
        return (a << 24) | (r << 16) | (g << 8) | b
    }
    private static func premul(_ c: Int) -> UInt32 {
        let a = (c >> 24) & 0xFF
        var r = (c >> 16) & 0xFF, g = (c >> 8) & 0xFF, b = c & 0xFF
        if a < 255 { r = (r * a + 127) / 255; g = (g * a + 127) / 255; b = (b * a + 127) / 255 }
        return UInt32(a) << 24 | UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b)
    }

    func getPixel(_ x: Int, _ y: Int) -> Int {
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return Bitmap.unpremul(px[y * width + x])
    }
    func setPixel(_ x: Int, _ y: Int, _ c: Int) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        px[y * width + x] = Bitmap.premul(c)
    }
    func eraseColor(_ c: Int) {
        let v = Bitmap.premul(c), p = px
        for i in 0..<(width * height) { p[i] = v }
    }
    func getPixels(_ out: inout [Int], _ offset: Int, _ stride: Int, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        for j in 0..<h { for i in 0..<w {
            let k = offset + j * stride + i
            if k >= 0 && k < out.count { out[k] = getPixel(x + i, y + j) }
        } }
    }
    func setPixels(_ src: [Int], _ offset: Int, _ stride: Int, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        for j in 0..<h { for i in 0..<w {
            let k = offset + j * stride + i
            if k >= 0 && k < src.count { setPixel(x + i, y + j, src[k]) }
        } }
    }
    func makeImage() -> CGImage? { ctx.makeImage() }
    func uiImage() -> UIImage? { makeImage().map { UIImage(cgImage: $0) } }
}

// MARK: - Canvas

final class Canvas {
    let ctx: CGContext
    private let w: CGFloat, h: CGFloat
    private var stack: [Bool] = []   // true: saydam katman

    init(_ ctx: CGContext, _ width: CGFloat, _ height: CGFloat) { self.ctx = ctx; w = width; h = height }
    convenience init(_ b: Bitmap) { self.init(b.ctx, CGFloat(b.width), CGFloat(b.height)) }

    func getWidth() -> Int { ji(w) }
    func getHeight() -> Int { ji(h) }

    // Durum
    @discardableResult func save() -> Int { let n = getSaveCount(); ctx.saveGState(); stack.append(false); return n }
    func getSaveCount() -> Int { stack.count + 1 }
    func restore() {
        guard let layer = stack.popLast() else { return }
        if layer { ctx.endTransparencyLayer() }
        ctx.restoreGState()
    }
    func restoreToCount(_ n: Int) { while getSaveCount() > max(1, n) { restore() } }
    @discardableResult func saveLayerAlpha(_ r: RectF?, _ alpha: Int) -> Int {
        let n = getSaveCount()
        ctx.saveGState()
        ctx.setAlpha(CGFloat(max(0, min(255, alpha))) / 255)
        if let r { ctx.beginTransparencyLayer(in: r.cg, auxiliaryInfo: nil) } else { ctx.beginTransparencyLayer(auxiliaryInfo: nil) }
        stack.append(true)
        return n
    }
    @discardableResult func saveLayerAlpha(_ r: RectF?, _ alpha: Int, _ flags: Int) -> Int { saveLayerAlpha(r, alpha) }
    @discardableResult func saveLayerAlpha(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ alpha: Int) -> Int {
        saveLayerAlpha(RectF(l, t, r, b), alpha)
    }
    @discardableResult func saveLayerAlpha(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ alpha: Int, _ flags: Int) -> Int {
        saveLayerAlpha(RectF(l, t, r, b), alpha)
    }
    @discardableResult func saveLayer(_ r: RectF?, _ p: Paint?) -> Int { saveLayerAlpha(r, p?.getAlpha() ?? 255) }
    @discardableResult func saveLayer(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ p: Paint?) -> Int {
        saveLayer(RectF(l, t, r, b), p)
    }

    // Dönüşümler
    func translate(_ dx: CGFloat, _ dy: CGFloat) { ctx.translateBy(x: dx, y: dy) }
    func scale(_ sx: CGFloat, _ sy: CGFloat) { ctx.scaleBy(x: sx, y: sy) }
    func scale(_ sx: CGFloat, _ sy: CGFloat, _ px: CGFloat, _ py: CGFloat) { translate(px, py); scale(sx, sy); translate(-px, -py) }
    func rotate(_ deg: CGFloat) { ctx.rotate(by: deg * .pi / 180) }
    func rotate(_ deg: CGFloat, _ px: CGFloat, _ py: CGFloat) { translate(px, py); rotate(deg); translate(-px, -py) }
    func skew(_ sx: CGFloat, _ sy: CGFloat) { ctx.concatenate(CGAffineTransform(a: 1, b: sy, c: sx, d: 1, tx: 0, ty: 0)) }
    func concat(_ t: CGAffineTransform) { ctx.concatenate(t) }

    // Kırpma
    @discardableResult func clipRect(_ r: RectF) -> Bool { ctx.clip(to: r.cg.standardized); return true }
    @discardableResult func clipRect(_ r: Rect) -> Bool { ctx.clip(to: r.cg.standardized); return true }
    @discardableResult func clipRect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) -> Bool { clipRect(RectF(l, t, r, b)) }
    @discardableResult func clipPath(_ p: Path) -> Bool {
        if p.cg.isEmpty { ctx.clip(to: .zero); return false }
        ctx.addPath(p.cg); ctx.clip(using: p.evenOdd ? .evenOdd : .winding); return true
    }
    @discardableResult func clipOutPath(_ p: Path) -> Bool {
        let big = CGMutablePath(); big.addRect(CGRect(x: -100_000, y: -100_000, width: 200_000, height: 200_000))
        big.addPath(p.cg); ctx.addPath(big); ctx.clip(using: .evenOdd); return true
    }
    @discardableResult func clipOutRect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) -> Bool {
        let p = Path(); p.addRect(l, t, r, b, .CW); return clipOutPath(p)
    }

    // Çizim çekirdeği
    private func render(_ path: CGPath, _ p: Paint, evenOdd: Bool = false, strokeOnly: Bool = false) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.setShouldAntialias(p.isAntiAlias)
        if let x = p.xfermode as? PorterDuffXfermode { ctx.setBlendMode(PorterDuff.blend(x.mode)) }
        if let s = p.shadow { ctx.setShadow(offset: CGSize(width: s.dx, height: s.dy), blur: s.radius, color: Color.cg(s.color)) }
        if !strokeOnly && (p.style == .FILL || p.style == .FILL_AND_STROKE) {
            if let sh = p.shader {
                ctx.saveGState()
                ctx.addPath(path); ctx.clip(using: evenOdd ? .evenOdd : .winding)
                ctx.setAlpha(CGFloat(p.getAlpha()) / 255)
                sh.fill(ctx)
                ctx.restoreGState()
            } else {
                ctx.setFillColor(Color.cg(p.color))
                ctx.addPath(path); ctx.fillPath(using: evenOdd ? .evenOdd : .winding)
            }
        }
        if strokeOnly || p.style == .STROKE || p.style == .FILL_AND_STROKE {
            ctx.setLineWidth(p.strokeWidth <= 0 ? 1 : p.strokeWidth)
            ctx.setLineCap(p.strokeCap == .ROUND ? .round : p.strokeCap == .SQUARE ? .square : .butt)
            ctx.setLineJoin(p.strokeJoin == .ROUND ? .round : p.strokeJoin == .BEVEL ? .bevel : .miter)
            if let d = p.pathEffect as? DashPathEffect, !d.intervals.isEmpty { ctx.setLineDash(phase: d.phase, lengths: d.intervals) }
            if let sh = p.shader {
                ctx.saveGState()
                ctx.addPath(path); ctx.replacePathWithStrokedPath(); ctx.clip()
                ctx.setAlpha(CGFloat(p.getAlpha()) / 255)
                sh.fill(ctx)
                ctx.restoreGState()
            } else {
                ctx.setStrokeColor(Color.cg(p.color))
                ctx.addPath(path); ctx.strokePath()
            }
        }
    }

    func drawPath(_ path: Path, _ p: Paint) { render(path.cg, p, evenOdd: path.evenOdd) }
    func drawRect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ p: Paint) {
        render(CGPath(rect: CGRect(x: l, y: t, width: r - l, height: b - t).standardized, transform: nil), p)
    }
    func drawRect(_ r: RectF, _ p: Paint) { drawRect(r.left, r.top, r.right, r.bottom, p) }
    func drawRect(_ r: Rect, _ p: Paint) { drawRect(CGFloat(r.left), CGFloat(r.top), CGFloat(r.right), CGFloat(r.bottom), p) }
    func drawOval(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ p: Paint) {
        let o = CGRect(x: l, y: t, width: r - l, height: b - t).standardized
        guard o.width > 0, o.height > 0 else { return }
        render(CGPath(ellipseIn: o, transform: nil), p)
    }
    func drawOval(_ r: RectF, _ p: Paint) { drawOval(r.left, r.top, r.right, r.bottom, p) }
    func drawCircle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ p: Paint) {
        guard r > 0 else { return }
        drawOval(cx - r, cy - r, cx + r, cy + r, p)
    }
    func drawRoundRect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ p: Paint) {
        let path = Path(); path.addRoundRect(l, t, r, b, rx, ry, .CW)
        if !path.isEmpty() { render(path.cg, p) }
    }
    func drawRoundRect(_ r: RectF, _ rx: CGFloat, _ ry: CGFloat, _ p: Paint) { drawRoundRect(r.left, r.top, r.right, r.bottom, rx, ry, p) }
    func drawArc(_ oval: RectF, _ start: CGFloat, _ sweep: CGFloat, _ useCenter: Bool, _ p: Paint) {
        let o = oval.cg.standardized
        guard o.width > 0, o.height > 0 else { return }
        let path = CGMutablePath()
        if useCenter { path.move(to: CGPoint(x: o.midX, y: o.midY)) }
        Path.arc(path, o, start, sweep, connect: useCenter)
        if useCenter { path.closeSubpath() }
        render(path, p)
    }
    func drawArc(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat, _ start: CGFloat, _ sweep: CGFloat, _ useCenter: Bool, _ p: Paint) {
        drawArc(RectF(l, t, r, b), start, sweep, useCenter, p)
    }
    func drawLine(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ p: Paint) {
        let path = CGMutablePath(); path.move(to: CGPoint(x: x0, y: y0)); path.addLine(to: CGPoint(x: x1, y: y1))
        render(path, p, strokeOnly: true)
    }
    func drawLines(_ pts: [CGFloat], _ p: Paint) {
        let path = CGMutablePath(); var i = 0
        while i + 3 < pts.count {
            path.move(to: CGPoint(x: pts[i], y: pts[i + 1])); path.addLine(to: CGPoint(x: pts[i + 2], y: pts[i + 3])); i += 4
        }
        render(path, p, strokeOnly: true)
    }
    func drawPoint(_ x: CGFloat, _ y: CGFloat, _ p: Paint) {
        let s = max(1, p.strokeWidth)
        let q = Paint(p); q.style = .FILL
        if p.strokeCap == .ROUND { drawCircle(x, y, s / 2, q) } else { drawRect(x - s / 2, y - s / 2, x + s / 2, y + s / 2, q) }
    }
    func drawPaint(_ p: Paint) {
        let q = Paint(p); q.style = .FILL
        render(CGPath(rect: ctx.boundingBoxOfClipPath, transform: nil), q)
    }
    func drawColor(_ c: Int) { let p = Paint(); p.color = c; drawPaint(p) }
    func drawColor(_ c: Int, _ mode: PorterDuff.Mode) {
        let p = Paint(); p.color = c; p.xfermode = PorterDuffXfermode(mode); drawPaint(p)
    }
    func drawARGB(_ a: Int, _ r: Int, _ g: Int, _ b: Int) { drawColor(Color.argb(a, r, g, b)) }
    func drawRGB(_ r: Int, _ g: Int, _ b: Int) { drawColor(Color.rgb(r, g, b)) }

    // Yazı: y taban çizgisidir.
    func drawText(_ s: String, _ x: CGFloat, _ y: CGFloat, _ p: Paint) {
        guard !s.isEmpty else { return }
        let attrs = p.textAttributes
        let ns = s as NSString
        let width = ns.size(withAttributes: attrs).width
        var dx = x
        if p.textAlign == .CENTER { dx -= width / 2 } else if p.textAlign == .RIGHT { dx -= width }
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.setShouldAntialias(true)
        if let xm = p.xfermode as? PorterDuffXfermode { ctx.setBlendMode(PorterDuff.blend(xm.mode)) }
        if let sh = p.shadow { ctx.setShadow(offset: CGSize(width: sh.dx, height: sh.dy), blur: sh.radius, color: Color.cg(sh.color)) }
        UIGraphicsPushContext(ctx)
        ns.draw(at: CGPoint(x: dx, y: y - p.font.ascender), withAttributes: attrs)
        UIGraphicsPopContext()
    }
    func drawText(_ s: String, _ start: Int, _ end: Int, _ x: CGFloat, _ y: CGFloat, _ p: Paint) {
        drawText(Paint.sub(s, start, end), x, y, p)
    }

    // Bitmap
    private func image(_ img: CGImage, _ dst: CGRect, _ p: Paint?) {
        guard dst.width != 0, dst.height != 0 else { return }
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.interpolationQuality = (p?.filterBitmap ?? true) ? .medium : .none
        if let p {
            ctx.setAlpha(CGFloat(p.getAlpha()) / 255)
            if let x = p.xfermode as? PorterDuffXfermode { ctx.setBlendMode(PorterDuff.blend(x.mode)) }
        }
        ctx.translateBy(x: dst.minX, y: dst.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: dst.width, height: dst.height))
    }
    func drawBitmap(_ b: Bitmap, _ x: CGFloat, _ y: CGFloat, _ p: Paint?) {
        guard let img = b.makeImage() else { return }
        image(img, CGRect(x: x, y: y, width: CGFloat(b.width), height: CGFloat(b.height)), p)
    }
    func drawBitmap(_ b: Bitmap, _ src: Rect?, _ dst: RectF, _ p: Paint?) {
        guard var img = b.makeImage() else { return }
        if let src {
            let r = src.cg.standardized.intersection(CGRect(x: 0, y: 0, width: b.width, height: b.height))
            guard !r.isEmpty, let c = img.cropping(to: r) else { return }
            img = c
        }
        image(img, dst.cg, p)
    }
    func drawBitmap(_ b: Bitmap, _ src: Rect?, _ dst: Rect, _ p: Paint?) { drawBitmap(b, src, RectF(dst), p) }
}

import UIKit

// Android View/zaman/ayar API'lerinin iOS karşılığı (çizim dışındakiler).

enum JSys {
    static func currentTimeMillis() -> Int { Int(Date().timeIntervalSince1970 * 1000) }
    static func nanoTime() -> Int { Int(ProcessInfo.processInfo.systemUptime * 1_000_000_000) }
}

enum SystemClock {
    static func uptimeMillis() -> Int { Int(ProcessInfo.processInfo.systemUptime * 1000) }
    static func elapsedRealtime() -> Int { uptimeMillis() }
}

// MARK: - SharedPreferences ("p")

final class SharedPreferences {
    /// Android'deki getSharedPreferences("p",0). Widget ile paylaşılır.
    static let p = SharedPreferences(UserDefaults(suiteName: "group.com.pawlet.islandpet") ?? .standard, "p.")
    let d: UserDefaults
    let prefix: String
    init(_ d: UserDefaults, _ prefix: String) { self.d = d; self.prefix = prefix }

    private func num(_ k: String) -> NSNumber? { d.object(forKey: prefix + k) as? NSNumber }
    func getInt(_ k: String, _ def: Int) -> Int { num(k)?.intValue ?? def }
    func getLong(_ k: String, _ def: Int) -> Int { num(k)?.intValue ?? def }
    func getFloat(_ k: String, _ def: CGFloat) -> CGFloat { num(k).map { CGFloat($0.doubleValue) } ?? def }
    func getBoolean(_ k: String, _ def: Bool) -> Bool { num(k)?.boolValue ?? def }
    func getString(_ k: String, _ def: String) -> String { d.string(forKey: prefix + k) ?? def }
    func getString(_ k: String, _ def: String?) -> String? { d.string(forKey: prefix + k) ?? def }
    func getStringSet(_ k: String, _ def: Set<String>) -> Set<String> {
        (d.array(forKey: prefix + k) as? [String]).map(Set.init) ?? def
    }
    func contains(_ k: String) -> Bool { d.object(forKey: prefix + k) != nil }
    func edit() -> Editor { Editor(self) }

    final class Editor {
        let sp: SharedPreferences
        init(_ sp: SharedPreferences) { self.sp = sp }
        private func put(_ k: String, _ v: Any?) -> Editor { sp.d.set(v, forKey: sp.prefix + k); return self }
        @discardableResult func putInt(_ k: String, _ v: Int) -> Editor { put(k, v) }
        @discardableResult func putLong(_ k: String, _ v: Int) -> Editor { put(k, v) }
        @discardableResult func putFloat(_ k: String, _ v: CGFloat) -> Editor { put(k, Double(v)) }
        @discardableResult func putBoolean(_ k: String, _ v: Bool) -> Editor { put(k, v) }
        @discardableResult func putString(_ k: String, _ v: String?) -> Editor { put(k, v) }
        @discardableResult func putStringSet(_ k: String, _ v: Set<String>) -> Editor { put(k, Array(v)) }
        @discardableResult func remove(_ k: String) -> Editor { sp.d.removeObject(forKey: sp.prefix + k); return self }
        @discardableResult func clear() -> Editor {
            for k in sp.d.dictionaryRepresentation().keys where k.hasPrefix(sp.prefix) { sp.d.removeObject(forKey: k) }
            return self
        }
        func apply() {}
        @discardableResult func commit() -> Bool { true }
    }
}

// MARK: - Runnable / Handler

final class Runnable {
    let block: () -> Void
    init(_ block: @escaping () -> Void) { self.block = block }
    func run() { block() }
}

enum Looper { static func getMainLooper() -> Int { 0 } }

/// Ana iş parçacığında gecikmeli iş (Android Handler).
final class Handler {
    private var items: [ObjectIdentifier: [DispatchWorkItem]] = [:]
    init() {}
    init(_ looper: Int) {}

    @discardableResult func post(_ r: Runnable) -> Bool { postDelayed(r, 0) }
    @discardableResult func post(_ f: @escaping () -> Void) -> Bool { post(Runnable(f)) }
    @discardableResult func postDelayed(_ f: @escaping () -> Void, _ ms: Int) -> Bool { postDelayed(Runnable(f), ms) }
    @discardableResult func postDelayed(_ r: Runnable, _ ms: Int) -> Bool {
        let id = ObjectIdentifier(r)
        var w: DispatchWorkItem? = nil
        w = DispatchWorkItem { [weak self] in
            if let w { self?.items[id]?.removeAll { $0 === w } }
            r.run()
        }
        items[id, default: []].append(w!)
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(max(0, ms)), execute: w!)
        return true
    }
    func removeCallbacks(_ r: Runnable) {
        let id = ObjectIdentifier(r)
        items[id]?.forEach { $0.cancel() }
        items[id] = nil
    }
    func removeCallbacksAndMessages(_ token: Any?) {
        items.values.forEach { $0.forEach { $0.cancel() } }
        items.removeAll()
    }
}

// MARK: - MotionEvent

final class MotionEvent {
    static let ACTION_DOWN = 0, ACTION_UP = 1, ACTION_MOVE = 2, ACTION_CANCEL = 3, ACTION_POINTER_DOWN = 5, ACTION_POINTER_UP = 6
    let action: Int
    let x: CGFloat, y: CGFloat
    let rawX: CGFloat, rawY: CGFloat
    let time: Int
    init(_ action: Int, _ x: CGFloat, _ y: CGFloat, _ rawX: CGFloat, _ rawY: CGFloat) {
        self.action = action; self.x = x; self.y = y; self.rawX = rawX; self.rawY = rawY
        time = SystemClock.uptimeMillis()
    }
    func getAction() -> Int { action }
    func getActionMasked() -> Int { action }
    func getX() -> CGFloat { x }
    func getY() -> CGFloat { y }
    func getRawX() -> CGFloat { rawX }
    func getRawY() -> CGFloat { rawY }
    func getPointerCount() -> Int { 1 }
    func getEventTime() -> Int { time }
}

// MARK: - CanvasView (Android View + onDraw)

/// Java'daki `extends View` sınıflarının tabanı. onDraw, onTouchEvent, invalidate,
/// postInvalidateOnAnimation Android'deki gibi çalışır. Birim: nokta.
class CanvasView: UIView {
    private var link: CADisplayLink?
    private var wantsFrame = false
    private var lastSize: CGSize = .zero
    var onClick: (() -> Void)?
    var onLongClick: (() -> Void)?
    private var longTimer: DispatchWorkItem?

    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }
    convenience init() { self.init(frame: .zero) }

    private func setup() {
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
        isMultipleTouchEnabled = false
    }

    // Alt sınıfların ezdiği Android kancaları
    func onDraw(_ c: Canvas) {}
    func onSizeChanged(_ w: Int, _ h: Int, _ oldw: Int, _ oldh: Int) {}
    func onTouchEvent(_ e: MotionEvent) -> Bool { false }
    func onAttachedToWindow() {}
    func onDetachedFromWindow() {}

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        onDraw(Canvas(ctx, bounds.width, bounds.height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastSize {
            let o = lastSize
            lastSize = bounds.size
            onSizeChanged(ji(bounds.width), ji(bounds.height), ji(o.width), ji(o.height))
            setNeedsDisplay()
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            if link == nil {
                let l = CADisplayLink(target: LinkProxy(self), selector: #selector(LinkProxy.tick))
                l.add(to: .main, forMode: .common)
                link = l
            }
            onAttachedToWindow()
        } else {
            link?.invalidate(); link = nil
            onDetachedFromWindow()
        }
    }

    fileprivate func displayTick() {
        if wantsFrame { wantsFrame = false; setNeedsDisplay() }
    }

    func invalidate() { setNeedsDisplay() }
    func postInvalidate() { DispatchQueue.main.async { [weak self] in self?.setNeedsDisplay() } }
    func postInvalidateOnAnimation() { wantsFrame = true }
    func postInvalidateDelayed(_ ms: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(ms)) { [weak self] in self?.setNeedsDisplay() }
    }
    func post(_ f: @escaping () -> Void) { DispatchQueue.main.async(execute: f) }
    func postDelayed(_ f: @escaping () -> Void, _ ms: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(max(0, ms)), execute: f)
    }
    func getWidth() -> Int { ji(bounds.width) }
    func getHeight() -> Int { ji(bounds.height) }
    func isShown() -> Bool { window != nil && !isHidden }
    func setOnClickListener(_ f: (() -> Void)?) { onClick = f }
    func setOnLongClickListener(_ f: (() -> Void)?) { onLongClick = f }
    @discardableResult func performClick() -> Bool { onClick?(); return onClick != nil }
    func performHapticFeedback(_ k: Int) { UIImpactFeedbackGenerator(style: .light).impactOccurred() }

    // Dokunuş → MotionEvent
    private var downAt: CGPoint = .zero
    private func send(_ t: Set<UITouch>, _ a: Int) {
        guard let touch = t.first else { return }
        let p = touch.location(in: self), r = touch.location(in: nil)
        let handled = onTouchEvent(MotionEvent(a, p.x, p.y, r.x, r.y))
        if a == MotionEvent.ACTION_DOWN {
            downAt = p
            if onLongClick != nil {
                let w = DispatchWorkItem { [weak self] in self?.onLongClick?(); self?.longTimer = nil }
                longTimer = w
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: w)
            }
        } else if a == MotionEvent.ACTION_MOVE {
            if hypot(p.x - downAt.x, p.y - downAt.y) > 10 { longTimer?.cancel(); longTimer = nil }
        } else {
            let wasLong = longTimer == nil && onLongClick != nil
            longTimer?.cancel(); longTimer = nil
            if a == MotionEvent.ACTION_UP && !handled && !wasLong && bounds.contains(p) { onClick?() }
        }
    }
    override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { send(t, MotionEvent.ACTION_DOWN) }
    override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) { send(t, MotionEvent.ACTION_MOVE) }
    override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) { send(t, MotionEvent.ACTION_UP) }
    override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) { send(t, MotionEvent.ACTION_CANCEL) }
}

private final class LinkProxy: NSObject {
    weak var view: CanvasView?
    init(_ v: CanvasView) { view = v }
    @objc func tick() { view?.displayTick() }
}

import UIKit

/// Büyük, canlı hayvan sahnesi (panel ve önizleme için). mode 0: durur, 1: yerinde yürür (Android StageView.java)
final class StageView: CanvasView {
    let t0 = JSys.currentTimeMillis(); let g = Paint(Paint.ANTI_ALIAS_FLAG); var mode = 0; var hop: CGFloat = -9; var floor = true

    init(_ mode: Int) {
        self.mode = mode
        super.init(frame: .zero)
        setup()
    }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }
    private func setup() {
        setOnClickListener { [weak self] in
            guard let self else { return }
            self.hop = self.sec(); Needs.pet(); self.performHapticFeedback(4) // 4: CLOCK_TICK
        }
    }

    func sec() -> CGFloat { CGFloat(JSys.currentTimeMillis() - t0) / 1000 }

    private static func fm(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a.truncatingRemainder(dividingBy: b) }

    override func onDraw(_ c: Canvas) {
        let t = sec(), W = CGFloat(getWidth()), H = CGFloat(getHeight()); let st = Mood.get()
        if floor { g.setColor(0x14FFFFFF); c.drawOval(W * 0.18, H * 0.86, W * 0.82, H * 0.98, g) }
        let eye = Mood.asleep(st) ? 1 : st == 5 ? 2 : (st == 3 || t - hop < 1.2) ? 3 : (StageView.fm(t, 3.5) < 0.15 ? 1 : 0)
        let lq = ji(t / 1.6) % 4
        let lk = lq == 1 ? -1 : lq == 3 ? 1 : 0
        let mouth = (st == 2 && ji(t * 5) % 2 == 0) || st == 4 ? 1 : 0
        let ps = Toon.pose(t, eye, mouth, CGFloat(eye == 1 ? 0 : lk)); ps.lie = Mood.asleep(st)
        if mode == 1 || st == 3 { ps.walk = t * 2.4 }
        ps.face = 1
        let j: CGFloat = t - hop < 0.6 ? sin((t - hop) / 0.6 * .pi) * H * 0.12 : 0
        if Pet.pixel() && mode == 0 && !ps.lie { ps.head = true }
        Pet.draw(c, W / 2, H * 0.93 - j, H * (Pet.pixel() ? 0.86 : 0.8), ps, self)
        if t - hop < 1.4 {
            g.setColor(0xFFD98C8C); let k = (t - hop) / 1.4; g.setAlpha(ji(255 * (1 - k))); g.setTextSize(H * 0.12)
            c.drawText("♥", W * 0.62, H * (0.35 - k * 0.2), g); c.drawText("♥", W * 0.32, H * (0.42 - k * 0.25), g); g.setAlpha(255)
        }
        if ps.lie {
            g.setColor(0xFFA8B8D0)
            for i in 0..<3 {
                let k = StageView.fm(t * 0.5 + CGFloat(i) * 0.33, 1)
                g.setAlpha(ji(255 * (1 - k))); g.setTextSize(H * (0.08 + k * 0.06)); c.drawText("z", W * 0.62 + k * W * 0.08, H * (0.45 - k * 0.25), g)
            }
            g.setAlpha(255)
        }
        postInvalidateOnAnimation()
    }
}

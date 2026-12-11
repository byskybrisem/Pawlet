import Foundation

/// `java.util.Random` ve `Collections.shuffle` birebir kopyası.
/// Günlük görevler Android ile aynı çıksın diye (game-data.json > quests.selection).
public struct JavaRandom {
    private static let multiplier: UInt64 = 0x5DEECE66D
    private static let mask: UInt64 = (1 << 48) - 1
    private var seed: UInt64

    public init(seed: Int64) {
        self.seed = (UInt64(bitPattern: seed) ^ Self.multiplier) & Self.mask
    }

    /// Java: new Random(seed). Uygulama çizim kodu için kısa yol.
    public init(_ seed: Int) { self.init(seed: Int64(truncatingIfNeeded: seed)) }

    public mutating func setSeed(_ seed: Int) {
        self.seed = (UInt64(bitPattern: Int64(truncatingIfNeeded: seed)) ^ Self.multiplier) & Self.mask
    }

    mutating func next(_ bits: Int) -> Int32 {
        seed = (seed &* Self.multiplier &+ 0xB) & Self.mask
        return Int32(truncatingIfNeeded: seed >> UInt64(48 - bits))
    }

    public mutating func nextInt(_ bound: Int32) -> Int32 {
        precondition(bound > 0)
        if bound & -bound == bound {
            return Int32(truncatingIfNeeded: (Int64(bound) * Int64(next(31))) >> 31)
        }
        var bits: Int32
        var value: Int32
        repeat {
            bits = next(31)
            value = bits % bound
        } while bits &- value &+ (bound - 1) < 0
        return value
    }

    /// Java: for (i = size; i > 1; i--) swap(list, i - 1, rnd.nextInt(i))
    public mutating func shuffle<T>(_ list: inout [T]) {
        var i = list.count
        while i > 1 {
            list.swapAt(i - 1, Int(nextInt(Int32(i))))
            i -= 1
        }
    }

    /// Java nextInt(): tüm int aralığı.
    public mutating func nextInt() -> Int { Int(next(32)) }
    /// Java nextInt(bound), Int ile.
    public mutating func nextInt(_ bound: Int) -> Int { Int(nextInt(Int32(truncatingIfNeeded: bound))) }
    /// Java nextFloat(): [0,1)
    public mutating func nextFloat() -> CGFloat { CGFloat(Float(next(24)) / Float(1 << 24)) }
    public mutating func nextDouble() -> Double {
        Double((Int64(next(26)) << 27) + Int64(next(27))) * 0x1.0p-53
    }
    public mutating func nextBoolean() -> Bool { next(1) != 0 }
}

/// `java.util.Random` ve `Collections.shuffle` birebir kopyası.
/// Günlük görevler Android ile aynı çıksın diye (game-data.json > quests.selection).
public struct JavaRandom {
    private static let multiplier: UInt64 = 0x5DEECE66D
    private static let mask: UInt64 = (1 << 48) - 1
    private var seed: UInt64

    public init(seed: Int64) {
        self.seed = (UInt64(bitPattern: seed) ^ Self.multiplier) & Self.mask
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
}

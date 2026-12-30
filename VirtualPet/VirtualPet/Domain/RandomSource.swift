import Foundation

nonisolated protocol RandomSource: AnyObject {
    /// 在闭区间内返回均匀整数（需保证 lowerBound <= upperBound）
    func nextInt(in range: ClosedRange<Int>) -> Int
}

nonisolated final class SystemRandomSource: RandomSource {
    func nextInt(in range: ClosedRange<Int>) -> Int {
        Int.random(in: range)
    }
}

/// 恒返回区间下限的确定性随机源（预约队列模拟校验用）
nonisolated final class MinimumRandomSource: RandomSource {
    func nextInt(in range: ClosedRange<Int>) -> Int {
        range.lowerBound
    }
}

/// 确定性伪随机源（SplitMix64），用于测试与同种子复现
nonisolated final class SeededRandomSource: RandomSource {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    func nextInt(in range: ClosedRange<Int>) -> Int {
        guard range.lowerBound < range.upperBound else { return range.lowerBound }
        let span = UInt64(range.upperBound - range.lowerBound + 1)
        return range.lowerBound + Int(nextUInt64() % span)
    }

    private func nextUInt64() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

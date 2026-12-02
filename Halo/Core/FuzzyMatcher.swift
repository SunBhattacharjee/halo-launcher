import Foundation

enum MatchPolicy {
    case title
    case keyword
}

enum FuzzyMatcher {
    static let shortQueryLength = 3

    static func score(_ query: [UInt8], _ key: SearchKey, policy: MatchPolicy = .title) -> Double? {
        let target = key.bytes
        guard !query.isEmpty, query.count <= target.count else { return nil }
        if target == query { return 1000 }
        if target.starts(with: query) { return 900 - min(50, Double(target.count - query.count)) }
        if key.initials.count >= query.count, key.initials.starts(with: query) {
            return 850 - Double(key.initials.count - query.count)
        }
        for start in key.wordStarts where start > 0 && matches(query, in: target, at: start) {
            return 760 - min(60, Double(start))
        }
        if let index = firstIndex(of: query, in: target) { return 600 - min(100, Double(index)) }
        guard policy == .title else { return nil }
        return subsequenceScore(query, target, wordStarts: key.wordStarts)
    }

    static func contains(_ query: [UInt8], in target: [UInt8]) -> Bool {
        firstIndex(of: query, in: target) != nil
    }

    private static func matches(_ query: [UInt8], in target: [UInt8], at offset: Int) -> Bool {
        guard offset + query.count <= target.count else { return false }
        for index in 0..<query.count where target[offset + index] != query[index] {
            return false
        }
        return true
    }

    private static func firstIndex(of query: [UInt8], in target: [UInt8]) -> Int? {
        guard !query.isEmpty, query.count <= target.count else { return nil }
        for offset in 0...(target.count - query.count) where matches(query, in: target, at: offset) {
            return offset
        }
        return nil
    }

    private static func subsequenceScore(_ query: [UInt8], _ target: [UInt8], wordStarts: [Int]) -> Double? {
        guard query.count <= shortQueryLength else {
            return subsequenceScore(query, target, wordStarts: wordStarts, from: 0)
        }
        return wordStarts
            .filter { target[$0] == query[0] }
            .compactMap { subsequenceScore(query, target, wordStarts: wordStarts, from: $0) }
            .max()
    }

    private static func subsequenceScore(_ query: [UInt8], _ target: [UInt8], wordStarts: [Int], from start: Int) -> Double? {
        var bonus = 0.0
        var queryIndex = 0
        var firstMatch = -1
        var lastMatch = -2
        var targetIndex = start
        while targetIndex < target.count && queryIndex < query.count {
            if target[targetIndex] == query[queryIndex] {
                if firstMatch < 0 { firstMatch = targetIndex }
                if lastMatch == targetIndex - 1 { bonus += 15 }
                if wordStarts.contains(targetIndex) { bonus += 20 }
                lastMatch = targetIndex
                queryIndex += 1
            }
            targetIndex += 1
        }
        guard queryIndex == query.count else { return nil }
        let gaps = Double(lastMatch - firstMatch + 1 - query.count)
        guard gaps <= Double(query.count * 6) else { return nil }
        return max(1, min(499, 250 + bonus - gaps * 2 - Double(firstMatch)))
    }
}

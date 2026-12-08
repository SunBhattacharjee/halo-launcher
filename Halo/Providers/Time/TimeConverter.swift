import Foundation

enum TimeConverter {
    struct Conversion: Equatable {
        let instant: Date
        let from: TimeZone
        let to: TimeZone
        let toIsBase: Bool
    }

    enum Clock: Equatable {
        case now
        case time(hour: Int, minute: Int, isBareNumber: Bool)
    }

    private static let clockPattern = TextPattern.make(
        #"^(now|time|noon|midnight|(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?)(?:\s+(.+))?$"#
    )
    private static let zoneTimePattern = TextPattern.make(#"^(.+) time$"#)
    private static let separators: Set<String> = ["to", "in", "as", "into"]

    static func convert(_ text: String, now: Date, base: TimeZone) -> Conversion? {
        let input = TextPattern.normalize(text)
        if let groups = TextPattern.groups(zoneTimePattern, in: input), let name = groups[1],
           let zone = TimeZoneResolver.zone(named: name) {
            return Conversion(instant: now, from: base, to: zone, toIsBase: false)
        }
        guard let parsed = parseClock(input), let rest = parsed.rest, let zones = splitZones(rest) else { return nil }
        let clock = parsed.clock
        let sourceName = zones.source
        let targetName = zones.target
        let source = sourceName.map(TimeZoneResolver.zone(named:))
        let target = targetName.map(TimeZoneResolver.zone(named:))
        if case .some(.none) = source { return nil }
        if case .some(.none) = target { return nil }
        let from = source.flatMap { $0 } ?? base
        let to = target.flatMap { $0 } ?? base
        if targetName == nil, case .time(_, _, true) = clock { return nil }
        guard let instant = instant(for: clock, in: from, now: now) else { return nil }
        if targetName == nil, from.secondsFromGMT(for: instant) == base.secondsFromGMT(for: instant) { return nil }
        return Conversion(instant: instant, from: from, to: to, toIsBase: targetName == nil)
    }

    static func parseClock(_ input: String) -> (clock: Clock, rest: String?)? {
        guard let groups = TextPattern.groups(clockPattern, in: input), let token = groups[1] else { return nil }
        let rest = groups[5]
        switch token {
        case "now", "time": return (.now, rest)
        case "noon": return (.time(hour: 12, minute: 0, isBareNumber: false), rest)
        case "midnight": return (.time(hour: 0, minute: 0, isBareNumber: false), rest)
        default: break
        }
        guard let hourText = groups[2], let hour = Int(hourText) else { return nil }
        let minute = groups[3].flatMap { Int($0) } ?? 0
        guard minute < 60 else { return nil }
        guard let meridiem = groups[4]?.replacingOccurrences(of: ".", with: "") else {
            guard hour < 24 else { return nil }
            return (.time(hour: hour, minute: minute, isBareNumber: groups[3] == nil), rest)
        }
        guard (1...12).contains(hour) else { return nil }
        let hour24 = meridiem == "pm" ? hour % 12 + 12 : hour % 12
        return (.time(hour: hour24, minute: minute, isBareNumber: false), rest)
    }

    static func dayOffset(of instant: Date, from: TimeZone, to: TimeZone) -> Int {
        let fromDay = dayNumber(of: instant, in: from)
        let toDay = dayNumber(of: instant, in: to)
        return toDay - fromDay
    }

    private static func splitZones(_ rest: String) -> (source: String?, target: String?)? {
        let words = rest.split(separator: " ").map(String.init)
        if let first = words.first, separators.contains(first) {
            guard words.count > 1 else { return nil }
            return (nil, words.dropFirst().joined(separator: " "))
        }
        guard let index = words.indices.dropFirst().first(where: { separators.contains(words[$0]) }) else {
            return (rest, nil)
        }
        guard index < words.count - 1 else { return nil }
        return (words[..<index].joined(separator: " "), words[(index + 1)...].joined(separator: " "))
    }

    private static func instant(for clock: Clock, in zone: TimeZone, now: Date) -> Date? {
        guard case let .time(hour, minute, _) = clock else { return now }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components)
    }

    private static func dayNumber(of instant: Date, in zone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: instant)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? zone
        guard let day = utc.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day)) else { return 0 }
        return Int(day.timeIntervalSince1970 / 86_400)
    }
}

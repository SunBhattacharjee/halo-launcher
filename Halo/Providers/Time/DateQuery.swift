import Foundation

enum DateQuery {
    enum Answer: Equatable {
        case countdown(days: Int, target: Date, inWeeks: Bool)
        case date(Date)
    }

    private static let countdownPattern = TextPattern.make(
        #"^(?:how many )?(days|weeks)(?: are there| left)? (until|till|til|to|before|since|from) (.+?)\??$"#
    )
    private static let offsetPattern = TextPattern.make(
        #"^(\d{1,4}) (day|days|week|weeks|month|months|year|years) (from now|from today|later|ago|before today)$"#
    )
    private static let inPattern = TextPattern.make(#"^in (\d{1,4}) (day|days|week|weeks|month|months|year|years)$"#)
    private static let isoPattern = TextPattern.make(#"^(\d{4})-(\d{1,2})-(\d{1,2})$"#)
    private static let monthFirstPattern = TextPattern.make(#"^([a-z]+)\.? (\d{1,2})(?:st|nd|rd|th)?(?:,? (\d{4}))?$"#)
    private static let dayFirstPattern = TextPattern.make(#"^(\d{1,2})(?:st|nd|rd|th)? (?:of )?([a-z]+)\.?(?:,? (\d{4}))?$"#)

    private static let months = [
        "january", "february", "march", "april", "may", "june",
        "july", "august", "september", "october", "november", "december"
    ]

    private static let holidays: [String: (month: Int, day: Int)] = [
        "christmas": (12, 25), "xmas": (12, 25), "christmas day": (12, 25),
        "christmas eve": (12, 24), "new year's eve": (12, 31), "new years eve": (12, 31), "nye": (12, 31),
        "new year": (1, 1), "new years": (1, 1), "new year's": (1, 1), "new year's day": (1, 1), "new years day": (1, 1),
        "valentine's day": (2, 14), "valentines day": (2, 14), "valentines": (2, 14), "halloween": (10, 31)
    ]

    static func evaluate(_ text: String, now: Date, calendar: Calendar) -> Answer? {
        let input = TextPattern.normalize(text.replacingOccurrences(of: "’", with: "'"))
        let today = calendar.startOfDay(for: now)
        if let groups = TextPattern.groups(countdownPattern, in: input),
           let unit = groups[1], let direction = groups[2], let dateText = groups[3] {
            let isPast = direction == "since" || direction == "from"
            guard let target = date(from: dateText, today: today, preferFuture: !isPast, calendar: calendar),
                  let days = calendar.dateComponents([.day], from: today, to: target).day else { return nil }
            return .countdown(days: days, target: target, inWeeks: unit == "weeks")
        }
        if let groups = TextPattern.groups(offsetPattern, in: input),
           let amountText = groups[1], let amount = Int(amountText), let unit = groups[2], let direction = groups[3] {
            let sign = direction == "ago" || direction == "before today" ? -1 : 1
            return shifted(today, by: amount * sign, unit: unit, calendar: calendar).map(Answer.date)
        }
        if let groups = TextPattern.groups(inPattern, in: input),
           let amountText = groups[1], let amount = Int(amountText), let unit = groups[2] {
            return shifted(today, by: amount, unit: unit, calendar: calendar).map(Answer.date)
        }
        return nil
    }

    static func date(from text: String, today: Date, preferFuture: Bool, calendar: Calendar) -> Date? {
        switch text {
        case "today", "now": return today
        case "tomorrow": return calendar.date(byAdding: .day, value: 1, to: today)
        case "yesterday": return calendar.date(byAdding: .day, value: -1, to: today)
        default: break
        }
        if let holiday = holidays[text] {
            return resolve(year: nil, month: holiday.month, day: holiday.day, today: today, preferFuture: preferFuture, calendar: calendar)
        }
        if let groups = TextPattern.groups(isoPattern, in: text),
           let year = groups[1].flatMap({ Int($0) }), let month = groups[2].flatMap({ Int($0) }), let day = groups[3].flatMap({ Int($0) }) {
            return resolve(year: year, month: month, day: day, today: today, preferFuture: preferFuture, calendar: calendar)
        }
        if let groups = TextPattern.groups(monthFirstPattern, in: text),
           let month = groups[1].flatMap(monthNumber), let day = groups[2].flatMap({ Int($0) }) {
            return resolve(year: groups[3].flatMap { Int($0) }, month: month, day: day, today: today, preferFuture: preferFuture, calendar: calendar)
        }
        if let groups = TextPattern.groups(dayFirstPattern, in: text),
           let day = groups[1].flatMap({ Int($0) }), let month = groups[2].flatMap(monthNumber) {
            return resolve(year: groups[3].flatMap { Int($0) }, month: month, day: day, today: today, preferFuture: preferFuture, calendar: calendar)
        }
        return nil
    }

    static func monthNumber(_ name: String) -> Int? {
        guard name.count >= 3 else { return nil }
        return months.firstIndex(where: { $0.hasPrefix(name) }).map { $0 + 1 }
    }

    private static func resolve(year: Int?, month: Int, day: Int, today: Date, preferFuture: Bool, calendar: Calendar) -> Date? {
        guard let year else {
            let current = calendar.component(.year, from: today)
            guard let candidate = make(year: current, month: month, day: day, calendar: calendar) else {
                return make(year: current + (preferFuture ? 1 : -1), month: month, day: day, calendar: calendar)
            }
            if preferFuture, candidate < today {
                return make(year: current + 1, month: month, day: day, calendar: calendar)
            }
            if !preferFuture, candidate > today {
                return make(year: current - 1, month: month, day: day, calendar: calendar)
            }
            return candidate
        }
        return make(year: year, month: month, day: day, calendar: calendar)
    }

    private static func make(year: Int, month: Int, day: Int, calendar: Calendar) -> Date? {
        guard (1...12).contains(month), (1...31).contains(day),
              let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year, check.month == month, check.day == day else { return nil }
        return date
    }

    private static func shifted(_ today: Date, by amount: Int, unit: String, calendar: Calendar) -> Date? {
        let component: Calendar.Component
        switch unit {
        case "day", "days": component = .day
        case "week", "weeks": component = .weekOfYear
        case "month", "months": component = .month
        default: component = .year
        }
        return calendar.date(byAdding: component, value: amount, to: today)
    }
}

import Foundation

enum TimeFormatting {
    struct Answer: Equatable {
        let title: String
        let subtitle: String
    }

    static func describe(_ conversion: TimeConverter.Conversion, locale: Locale = .current) -> Answer {
        let instant = conversion.instant
        let toLabel = TimeZoneResolver.label(for: conversion.to, at: instant)
        let fromLabel = TimeZoneResolver.label(for: conversion.from, at: instant)
        var title = "\(clock(instant, in: conversion.to, locale: locale)) \(toLabel)"
        let shift = TimeConverter.dayOffset(of: instant, from: conversion.from, to: conversion.to)
        if shift != 0 {
            title += shift > 0 ? " (+\(shift) day)" : " (\(shift) day)"
        }
        var subtitle = "\(clock(instant, in: conversion.from, locale: locale)) \(fromLabel) · \(day(instant, in: conversion.to, locale: locale))"
        if conversion.toIsBase {
            subtitle += " · your base time zone"
        }
        return Answer(title: title, subtitle: subtitle)
    }

    static func describe(_ answer: DateQuery.Answer, query: String, now: Date, calendar: Calendar, locale: Locale = .current) -> Answer {
        switch answer {
        case let .countdown(days, target, inWeeks):
            let dateText = fullDate(target, calendar: calendar, locale: locale)
            if days == 0 {
                return Answer(title: "Today", subtitle: dateText)
            }
            let span = inWeeks ? weeksText(abs(days)) : count(abs(days), "day")
            return Answer(title: span, subtitle: (days > 0 ? "until " : "since ") + dateText)
        case let .date(date):
            return Answer(title: fullDate(date, calendar: calendar, locale: locale), subtitle: query)
        }
    }

    static func weeksText(_ days: Int) -> String {
        let weeks = days / 7
        let rest = days % 7
        guard weeks > 0 else { return count(rest, "day") }
        return rest == 0 ? count(weeks, "week") : "\(count(weeks, "week")), \(count(rest, "day"))"
    }

    static func count(_ value: Int, _ unit: String) -> String {
        "\(value) \(unit)\(value == 1 ? "" : "s")"
    }

    private static func clock(_ date: Date, in zone: TimeZone, locale: Locale) -> String {
        format(date, template: "jmm", zone: zone, locale: locale)
    }

    private static func day(_ date: Date, in zone: TimeZone, locale: Locale) -> String {
        format(date, template: "EEEMMMd", zone: zone, locale: locale)
    }

    private static func fullDate(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .full
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private static func format(_ date: Date, template: String, zone: TimeZone, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = zone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
    }
}

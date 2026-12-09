import Foundation

enum TimeZoneResolver {
    private struct Abbreviation {
        let names: [String]
        let identifier: String
        let standard: String
        let daylight: String
    }

    private static let abbreviations: [Abbreviation] = [
        Abbreviation(names: ["utc", "gmt", "z", "zulu"], identifier: "GMT", standard: "UTC", daylight: "UTC"),
        Abbreviation(names: ["ist"], identifier: "Asia/Kolkata", standard: "IST", daylight: "IST"),
        Abbreviation(names: ["est", "edt", "et", "eastern"], identifier: "America/New_York", standard: "EST", daylight: "EDT"),
        Abbreviation(names: ["cst", "cdt", "ct", "central"], identifier: "America/Chicago", standard: "CST", daylight: "CDT"),
        Abbreviation(names: ["mst", "mdt", "mt", "mountain"], identifier: "America/Denver", standard: "MST", daylight: "MDT"),
        Abbreviation(names: ["pst", "pdt", "pt", "pacific"], identifier: "America/Los_Angeles", standard: "PST", daylight: "PDT"),
        Abbreviation(names: ["akst", "akdt"], identifier: "America/Anchorage", standard: "AKST", daylight: "AKDT"),
        Abbreviation(names: ["hst"], identifier: "Pacific/Honolulu", standard: "HST", daylight: "HST"),
        Abbreviation(names: ["ast", "adt"], identifier: "America/Halifax", standard: "AST", daylight: "ADT"),
        Abbreviation(names: ["nst", "ndt"], identifier: "America/St_Johns", standard: "NST", daylight: "NDT"),
        Abbreviation(names: ["brt"], identifier: "America/Sao_Paulo", standard: "BRT", daylight: "BRT"),
        Abbreviation(names: ["bst"], identifier: "Europe/London", standard: "GMT", daylight: "BST"),
        Abbreviation(names: ["wet", "west"], identifier: "Europe/Lisbon", standard: "WET", daylight: "WEST"),
        Abbreviation(names: ["cet", "cest"], identifier: "Europe/Paris", standard: "CET", daylight: "CEST"),
        Abbreviation(names: ["eet", "eest"], identifier: "Europe/Athens", standard: "EET", daylight: "EEST"),
        Abbreviation(names: ["msk"], identifier: "Europe/Moscow", standard: "MSK", daylight: "MSK"),
        Abbreviation(names: ["sast"], identifier: "Africa/Johannesburg", standard: "SAST", daylight: "SAST"),
        Abbreviation(names: ["wat"], identifier: "Africa/Lagos", standard: "WAT", daylight: "WAT"),
        Abbreviation(names: ["eat"], identifier: "Africa/Nairobi", standard: "EAT", daylight: "EAT"),
        Abbreviation(names: ["gst"], identifier: "Asia/Dubai", standard: "GST", daylight: "GST"),
        Abbreviation(names: ["pkt"], identifier: "Asia/Karachi", standard: "PKT", daylight: "PKT"),
        Abbreviation(names: ["npt"], identifier: "Asia/Kathmandu", standard: "NPT", daylight: "NPT"),
        Abbreviation(names: ["ict"], identifier: "Asia/Bangkok", standard: "ICT", daylight: "ICT"),
        Abbreviation(names: ["wib"], identifier: "Asia/Jakarta", standard: "WIB", daylight: "WIB"),
        Abbreviation(names: ["sgt"], identifier: "Asia/Singapore", standard: "SGT", daylight: "SGT"),
        Abbreviation(names: ["hkt"], identifier: "Asia/Hong_Kong", standard: "HKT", daylight: "HKT"),
        Abbreviation(names: ["pht"], identifier: "Asia/Manila", standard: "PHT", daylight: "PHT"),
        Abbreviation(names: ["jst"], identifier: "Asia/Tokyo", standard: "JST", daylight: "JST"),
        Abbreviation(names: ["kst"], identifier: "Asia/Seoul", standard: "KST", daylight: "KST"),
        Abbreviation(names: ["awst"], identifier: "Australia/Perth", standard: "AWST", daylight: "AWST"),
        Abbreviation(names: ["acst", "acdt"], identifier: "Australia/Adelaide", standard: "ACST", daylight: "ACDT"),
        Abbreviation(names: ["aest", "aedt"], identifier: "Australia/Sydney", standard: "AEST", daylight: "AEDT"),
        Abbreviation(names: ["nzst", "nzdt"], identifier: "Pacific/Auckland", standard: "NZST", daylight: "NZDT")
    ]

    private static let places: [String: String] = [
        "india": "Asia/Kolkata", "delhi": "Asia/Kolkata", "new delhi": "Asia/Kolkata", "mumbai": "Asia/Kolkata",
        "bombay": "Asia/Kolkata", "bangalore": "Asia/Kolkata", "bengaluru": "Asia/Kolkata", "chennai": "Asia/Kolkata",
        "hyderabad": "Asia/Kolkata", "pune": "Asia/Kolkata", "calcutta": "Asia/Kolkata",
        "nyc": "America/New_York", "ny": "America/New_York", "boston": "America/New_York", "miami": "America/New_York",
        "atlanta": "America/New_York", "washington": "America/New_York", "dc": "America/New_York",
        "dallas": "America/Chicago", "houston": "America/Chicago", "austin": "America/Chicago",
        "sf": "America/Los_Angeles", "san francisco": "America/Los_Angeles", "la": "America/Los_Angeles",
        "seattle": "America/Los_Angeles", "san jose": "America/Los_Angeles", "silicon valley": "America/Los_Angeles",
        "uk": "Europe/London", "england": "Europe/London", "germany": "Europe/Berlin", "france": "Europe/Paris",
        "spain": "Europe/Madrid", "italy": "Europe/Rome", "netherlands": "Europe/Amsterdam",
        "uae": "Asia/Dubai", "abu dhabi": "Asia/Dubai", "china": "Asia/Shanghai", "beijing": "Asia/Shanghai",
        "japan": "Asia/Tokyo", "korea": "Asia/Seoul", "nepal": "Asia/Kathmandu", "bangladesh": "Asia/Dhaka",
        "pakistan": "Asia/Karachi", "sri lanka": "Asia/Colombo", "new zealand": "Pacific/Auckland"
    ]

    private static let identifiersByName: [String: String] = {
        var table: [String: String] = [:]
        for identifier in TimeZone.knownTimeZoneIdentifiers {
            table[identifier.lowercased().replacingOccurrences(of: "_", with: " ")] = identifier
            if let city = identifier.split(separator: "/").last {
                let name = city.replacingOccurrences(of: "_", with: " ").lowercased()
                if table[name] == nil { table[name] = identifier }
            }
        }
        for (name, identifier) in places { table[name] = identifier }
        for entry in abbreviations {
            for name in entry.names { table[name] = entry.identifier }
        }
        return table
    }()

    private static let abbreviationsByIdentifier: [String: Abbreviation] = {
        var table: [String: Abbreviation] = [:]
        for entry in abbreviations {
            let key = TimeZone(identifier: entry.identifier)?.identifier ?? entry.identifier
            if table[key] == nil { table[key] = entry }
        }
        return table
    }()

    private static let offsetPattern = TextPattern.make(#"^(?:utc|gmt)\s*([+-])\s*(\d{1,2})(?::?(\d{2}))?$"#)

    static func zone(named raw: String) -> TimeZone? {
        let name = TextPattern.normalize(raw.replacingOccurrences(of: "_", with: " "))
        guard !name.isEmpty else { return nil }
        if let offset = offsetZone(name) { return offset }
        if let identifier = identifiersByName[name] { return TimeZone(identifier: identifier) }
        if name.hasSuffix(" time") {
            return zone(named: String(name.dropLast(" time".count)))
        }
        return nil
    }

    static func label(for zone: TimeZone, at date: Date) -> String {
        if let entry = abbreviationsByIdentifier[zone.identifier] {
            return zone.isDaylightSavingTime(for: date) ? entry.daylight : entry.standard
        }
        if zone.identifier.hasPrefix("GMT") {
            return offsetLabel(zone.secondsFromGMT(for: date))
        }
        return cityName(for: zone)
    }

    static func cityName(for zone: TimeZone) -> String {
        let city = zone.identifier.split(separator: "/").last.map(String.init) ?? zone.identifier
        return city.replacingOccurrences(of: "_", with: " ")
    }

    static func offsetLabel(_ seconds: Int) -> String {
        guard seconds != 0 else { return "UTC" }
        let sign = seconds < 0 ? "-" : "+"
        let hours = abs(seconds) / 3600
        let minutes = abs(seconds) % 3600 / 60
        return minutes == 0 ? "UTC\(sign)\(hours)" : String(format: "UTC%@%d:%02d", sign, hours, minutes)
    }

    private static func offsetZone(_ name: String) -> TimeZone? {
        guard let groups = TextPattern.groups(offsetPattern, in: name),
              let sign = groups[1], let hourText = groups[2], let hours = Int(hourText) else { return nil }
        let minutes = groups[3].flatMap { Int($0) } ?? 0
        guard hours <= 14, minutes < 60 else { return nil }
        let seconds = (hours * 3600 + minutes * 60) * (sign == "-" ? -1 : 1)
        return TimeZone(secondsFromGMT: seconds)
    }
}

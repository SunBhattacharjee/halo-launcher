import Foundation

struct SearchKey {
    let bytes: [UInt8]
    let initials: [UInt8]
    let wordStarts: [Int]

    init(_ string: String) {
        var bytes: [UInt8] = []
        var initials: [UInt8] = []
        var wordStarts: [Int] = []
        bytes.reserveCapacity(string.utf8.count)
        var previous: Character = " "
        for character in string {
            let folded = SearchKey.fold(character)
            if !folded.isEmpty {
                if SearchKey.startsWord(character, after: previous) {
                    initials.append(folded[0])
                    wordStarts.append(bytes.count)
                }
                bytes.append(contentsOf: folded)
            }
            previous = character
        }
        self.bytes = bytes
        self.initials = initials
        self.wordStarts = wordStarts
    }

    static func fold(_ string: String) -> [UInt8] {
        Array(string.lowercased().folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).utf8)
    }

    private static func fold(_ character: Character) -> [UInt8] {
        if let ascii = character.asciiValue {
            return [ascii >= 65 && ascii <= 90 ? ascii + 32 : ascii]
        }
        return fold(String(character))
    }

    private static func startsWord(_ character: Character, after previous: Character) -> Bool {
        if isSeparator(character) { return false }
        if isSeparator(previous) { return true }
        if character.isUppercase && previous.isLowercase { return true }
        return character.isNumber && !previous.isNumber
    }

    private static func isSeparator(_ character: Character) -> Bool {
        character.isWhitespace || "-_./()[]:,+&".contains(character)
    }
}

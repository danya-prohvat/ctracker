import Foundation

/// Text normalisation for the food search: case-, diacritic- and
/// width-insensitive, the same for the query and for every indexed name.
enum FoodSearchText {
    /// "Crème brûlée, RAW" → ["creme", "brulee", "raw"]. Punctuation and
    /// symbols separate words ("Milk, 2%" → ["milk", "2"]).
    static func words(_ text: String) -> [String] {
        fold(text)
            .split(whereSeparator: { !($0.isLetter || $0.isNumber) })
            .map(String.init)
    }

    /// Folded words joined by single spaces — the form names are compared in.
    static func key(_ text: String) -> String {
        words(text).joined(separator: " ")
    }

    private static func fold(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                  locale: nil)
        return replacingLooseLetters(in: droppingSemiticMarks(from: folded))
    }

    /// Foundation folds Latin, Cyrillic and Greek marks but leaves Arabic
    /// and Hebrew ones, so "أرز" would not find "ارز" and vowel points
    /// would matter. Drop those marks (and the tatweel) by hand.
    private static func droppingSemiticMarks(from folded: String) -> String {
        guard folded.unicodeScalars.contains(where: { semitic.contains($0.value) }) else { return folded }
        var scalars = String.UnicodeScalarView()
        for scalar in folded.decomposedStringWithCanonicalMapping.unicodeScalars where !isSemiticMark(scalar) {
            scalars.append(scalar)
        }
        return String(scalars)
    }

    /// Letters that are not "a base letter plus a mark", so folding keeps
    /// them, although people type the plain one: Vietnamese đ, Turkish ı,
    /// Polish ł, Nordic ø/æ, German ß; Arabic ة/ه and ى/ي; the Persian and
    /// Urdu keyboard forms of ي and ك.
    private static let looseLetters: [Character: String] = [
        "đ": "d", "ı": "i", "ł": "l", "ø": "o", "æ": "ae", "œ": "oe", "ß": "ss",
        "ة": "ه", "ى": "ي", "ی": "ي", "ک": "ك",
    ]

    private static func replacingLooseLetters(in text: String) -> String {
        guard text.contains(where: { looseLetters[$0] != nil }) else { return text }
        var result = ""
        for character in text { result += looseLetters[character] ?? String(character) }
        return result
    }

    /// The Hebrew and Arabic Unicode blocks.
    private static let semitic: ClosedRange<UInt32> = 0x0590...0x06FF
    private static let tatweel: UInt32 = 0x0640

    private static func isSemiticMark(_ scalar: Unicode.Scalar) -> Bool {
        guard semitic.contains(scalar.value) else { return false }
        return scalar.value == tatweel || scalar.properties.generalCategory == .nonspacingMark
    }
}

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
        var options: String.CompareOptions = [.caseInsensitive, .widthInsensitive]
        if !text.unicodeScalars.contains(where: { indicOrThai.contains($0.value) }) {
            options.insert(.diacriticInsensitive)
        }
        let folded = text.folding(options: options, locale: nil)
        return replacingLooseLetters(in: katakana(from: droppingSemiticMarks(from: folded)))
    }

    /// Devanagari, Bengali … Thai. Their marks are vowels and tones, not accents,
    /// and the diacritic folding moves the Bengali and Hindi nukta behind the
    /// vowel sign, so "বিয়ার" (beer) typed with the one-piece "য়" was not found.
    private static let indicOrThai: ClosedRange<UInt32> = 0x0900...0x0E7F

    /// Japanese food names are mostly katakana, but people often type hiragana
    /// ("ばなな" for "バナナ"). The two blocks run in parallel, 0x60 apart.
    private static func katakana(from text: String) -> String {
        guard text.unicodeScalars.contains(where: { hiragana.contains($0.value) }) else { return text }
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            let twin = hiragana.contains(scalar.value) ? Unicode.Scalar(scalar.value + 0x60) : nil
            scalars.append(twin ?? scalar)
        }
        return String(scalars)
    }

    /// The hiragana letters, ぁ to ゖ.
    private static let hiragana: ClosedRange<UInt32> = 0x3041...0x3096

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

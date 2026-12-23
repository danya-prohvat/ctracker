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
        // Foundation folds Latin, Cyrillic and Greek marks but leaves Arabic
        // and Hebrew ones, so "أرز" would not find "ارز" and vowel points
        // would matter. Drop those marks (and the tatweel) by hand.
        guard folded.unicodeScalars.contains(where: { semitic.contains($0.value) }) else { return folded }
        var scalars = String.UnicodeScalarView()
        for scalar in folded.decomposedStringWithCanonicalMapping.unicodeScalars where !isSemiticMark(scalar) {
            scalars.append(scalar)
        }
        return String(scalars)
    }

    /// The Hebrew and Arabic Unicode blocks.
    private static let semitic: ClosedRange<UInt32> = 0x0590...0x06FF
    private static let tatweel: UInt32 = 0x0640

    private static func isSemiticMark(_ scalar: Unicode.Scalar) -> Bool {
        guard semitic.contains(scalar.value) else { return false }
        return scalar.value == tatweel || scalar.properties.generalCategory == .nonspacingMark
    }
}

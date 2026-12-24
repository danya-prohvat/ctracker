import SwiftUI

/// Key handling of the quantity keypad and the string it starts from.
extension QuantityEditor {
    func handleKey(_ key: QuantityKey) {
        Haptics.tap()
        var s = text
        let separator = Locale.current.decimalSeparator ?? "."
        switch key {
        case .backspace:
            s = s.count > 1 ? String(s.dropLast()) : "0"
        case .separator:
            if !s.contains(separator) { s += separator }
        case .digit(let digit):
            if isSuggestion {
                s = "\(digit)"
            } else if let sepRange = s.range(of: separator) {
                // One decimal place only (user decision 2026-07-16).
                if s[sepRange.upperBound...].isEmpty { s += "\(digit)" }
            } else if s == "0" {
                s = "\(digit)"
            } else if s.count < Self.maxDigits {
                s += "\(digit)"
            }
        }
        text = s
        isSuggestion = false
    }

    /// Same global sanity cap as `numericInputLimit`: 4 integer digits
    /// (9999 g / ml) plus at most one decimal place.
    static let maxDigits = 4

    /// Keypad string for a canonical amount, clamped to the cap.
    static func inputString(fromCanonical canonical: Double, unit: FoodUnit) -> String {
        let s = NumericInput.limited(Format.editable(canonical / unit.toCanonical), maxDigits: maxDigits)
        return s.isEmpty ? "0" : s
    }
}

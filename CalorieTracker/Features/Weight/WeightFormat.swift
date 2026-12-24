import Foundation

/// Body weight at the display boundary: kilograms in storage, kg or lbs on
/// screen by the user's unit system (`BodyUnits`), always one decimal. The
/// "%@ kg" / "%@ lbs" texts are the ones the onboarding already uses.
enum WeightFormat {
    /// Plausible body weight, kilograms — what the log sheet accepts.
    static let validKg: ClosedRange<Double> = 20...400

    /// Kilograms → the number shown (kg or lbs), rounded to one decimal.
    static func display(_ kg: Double, unitSystem: UnitSystem) -> Double {
        Format.round1(unitSystem == .us ? BodyUnits.lbs(fromKg: kg) : kg)
    }

    /// A number typed in the user's units → kilograms.
    static func kilograms(fromDisplay value: Double, unitSystem: UnitSystem) -> Double {
        unitSystem == .us ? BodyUnits.kg(fromLbs: value) : value
    }

    /// "82.4" — the bare number in the user's units.
    static func number(_ kg: Double, unitSystem: UnitSystem) -> String {
        Format.amount(display(kg, unitSystem: unitSystem))
    }

    /// "kg" / "lbs" in the app language.
    static func unit(_ unitSystem: UnitSystem) -> String {
        unitSystem == .us
            ? String(localized: "lbs", bundle: AppLanguage.current)
            : String(localized: "kg", bundle: AppLanguage.current)
    }

    /// "82.4 kg" / "181.7 lbs".
    static func text(_ kg: Double, unitSystem: UnitSystem) -> String {
        text(display: display(kg, unitSystem: unitSystem), unitSystem: unitSystem)
    }

    /// The same for a number that is already in the user's units.
    static func text(display value: Double, unitSystem: UnitSystem) -> String {
        let number = Format.amount(value)
        return unitSystem == .us
            ? String(localized: "\(number) lbs", bundle: AppLanguage.current)
            : String(localized: "\(number) kg", bundle: AppLanguage.current)
    }

    /// Difference between two weights as the user sees it: the difference of
    /// the two *shown* numbers, so "86.9 → 82.4" is always exactly "4.5".
    static func delta(from startKg: Double, to endKg: Double, unitSystem: UnitSystem) -> Double {
        Format.round1(display(endKg, unitSystem: unitSystem) - display(startKg, unitSystem: unitSystem))
    }

    /// "23 Dec" — with the year once it is not the current one. Compact
    /// places: the Today card, chart labels, the list of weigh-ins.
    static func shortDate(_ date: Date, locale: Locale, calendar: Calendar = .current) -> String {
        let sameYear = calendar.isDate(date, equalTo: Date(), toGranularity: .year)
        let style: Date.FormatStyle = sameYear
            ? .dateTime.day().month(.abbreviated)
            : .dateTime.day().month(.abbreviated).year()
        return date.formatted(style.locale(locale))
    }

    /// "Wed, 23 Dec" — a row of the weigh-in list.
    static func rowDate(_ date: Date, locale: Locale, calendar: Calendar = .current) -> String {
        let sameYear = calendar.isDate(date, equalTo: Date(), toGranularity: .year)
        let style: Date.FormatStyle = sameYear
            ? .dateTime.weekday(.abbreviated).day().month(.abbreviated)
            : .dateTime.day().month(.abbreviated).year()
        return date.formatted(style.locale(locale))
    }
}

extension Array where Element == WeightEntry {
    /// One weigh-in per day (the newest log wins), oldest day first.
    /// `WeightStore` keeps days unique on one device; an iCloud merge can
    /// still bring a twin for the same day, and a chart must not zig-zag on it.
    var onePerDay: [WeightEntry] {
        var newest: [String: WeightEntry] = [:]
        for entry in self {
            if let kept = newest[entry.dayKey], kept.loggedAt >= entry.loggedAt { continue }
            newest[entry.dayKey] = entry
        }
        return newest.values.sorted { $0.dayKey < $1.dayKey }
    }
}

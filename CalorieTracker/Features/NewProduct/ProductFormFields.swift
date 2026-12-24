import Foundation

/// The product form's editable field state plus every derivation on it
/// (parsing, per-100 normalization). A plain value held in a single `@State`,
/// so `NewProductForm` stays about layout, routing and persistence. Equatable
/// so the form can detect real edits by comparing against the state captured
/// right after the initial load (blank, prefilled or loaded product alike).
struct ProductFormFields: Equatable {
    var name = ""
    var basis: Basis = .per100g
    var perAmountText = "100"
    var caloriesText = ""
    var proteinText = ""
    var fatText = ""
    var carbsText = ""
    var microTexts: [String: String] = [:]

    var caloriesValue: Double? { Format.parse(caloriesText) }

    /// Editable "Per" base amount; the nutrition fields mean "per this many
    /// g/ml". nil while empty/zero — submit stays disabled.
    var perAmount: Double? {
        guard let value = Format.parse(perAmountText), value > 0 else { return nil }
        return value
    }

    /// Storage is canonical per-100 (spec §3): entered values are multiplied
    /// by this on save.
    var per100Factor: Double { 100 / (perAmount ?? 100) }

    var canSubmit: Bool {
        !trimmedName.isEmpty && caloriesValue != nil && perAmount != nil
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    /// Parse the micro fields into per-100 values, dropping empty/invalid input.
    func parsedMicros() -> [String: Double] {
        var out: [String: Double] = [:]
        for (id, text) in microTexts {
            if let value = Format.parse(text), value > 0 { out[id] = value * per100Factor }
        }
        return out
    }

    /// Macro values normalized to per-100.
    func macroValues() -> (cals: Double, p: Double, f: Double, c: Double) {
        ((caloriesValue ?? 0) * per100Factor,
         (Format.parse(proteinText) ?? 0) * per100Factor,
         (Format.parse(fatText) ?? 0) * per100Factor,
         (Format.parse(carbsText) ?? 0) * per100Factor)
    }

    // MARK: - Saving an edit

    /// Writes an edit back to the product. The fields show one decimal, so a
    /// value the user left alone keeps the stored number instead of being
    /// re-parsed: 0.049 mg would come back as "0" and disappear. `loaded` is
    /// the state right after `load(product:)`. A changed "Per" amount gives
    /// an untouched field a new meaning — "20" under "Per 50 g" instead of
    /// "Per 100 g" is 40 per 100 — so its stored number is rescaled, exactly.
    func apply(to product: Product, loaded: ProductFormFields) {
        let rescale = (loaded.perAmount ?? 100) / (perAmount ?? 100)
        func kept(_ stored: Double) -> Double { rescale == 1 ? stored : stored * rescale }
        func isUntouched(_ field: KeyPath<ProductFormFields, String>) -> Bool {
            self[keyPath: field] == loaded[keyPath: field]
        }
        let v = macroValues()
        product.calories = isUntouched(\.caloriesText) ? kept(product.calories) : v.cals
        product.protein = isUntouched(\.proteinText) ? kept(product.protein) : v.p
        product.fat = isUntouched(\.fatText) ? kept(product.fat) : v.f
        product.carbs = isUntouched(\.carbsText) ? kept(product.carbs) : v.c

        var micros = parsedMicros()
        for (id, stored) in product.micros where (microTexts[id] ?? "") == (loaded.microTexts[id] ?? "") {
            micros[id] = kept(stored)
        }
        product.micros = micros
        product.name = trimmedName
        product.basis = basis
        product.servingAmount = perAmount
    }

    // MARK: - Loading

    /// 0 → empty text: fields are never pre-filled with zeros (spec §5).
    private static func text(_ value: Double) -> String {
        value == 0 ? "" : Format.editable(value)
    }

    /// Editing shows the product the way it was entered: "Per" = the saved
    /// serving amount and every value scaled from per-100 back to it, so a
    /// "per 30 g · 150 kcal" bar does not reopen as "per 100 g · 500 kcal".
    /// Products without a serving amount (legacy / scanned) load as per-100.
    mutating func load(product: Product) {
        let serving = product.servingAmount ?? 100
        let scale = serving / 100
        name = product.name
        basis = product.basis
        perAmountText = Format.editable(serving)
        caloriesText = Self.text(product.calories * scale)
        proteinText = Self.text(product.protein * scale)
        fatText = Self.text(product.fat * scale)
        carbsText = Self.text(product.carbs * scale)
        microTexts = product.micros.mapValues { Format.editable($0 * scale) }
    }

    mutating func load(prefill: LoggableFood) {
        name = prefill.name
        basis = prefill.basis
        caloriesText = Self.text(prefill.per100Calories)
        proteinText = Self.text(prefill.per100Protein)
        fatText = Self.text(prefill.per100Fat)
        carbsText = Self.text(prefill.per100Carbs)
        microTexts = prefill.per100Micros.mapValues { Format.editable($0) }
    }
}

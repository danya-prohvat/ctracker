import Foundation

/// Reads one `food-names-<language>.json` from the bundle (see
/// `Tools/foods/README.md`): a flat object, food id → name, or food id →
/// `[name, alias, …]` where the aliases are only searched, never shown.
enum FoodNames {
    /// Food id → `[name, alias, …]`. Empty when the app has no names file for
    /// that language yet — every food then falls back to English.
    static func load(language code: String) -> [String: [String]] {
        guard let url = Bundle.main.url(forResource: "food-names-\(code)", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        var table: [String: [String]] = [:]
        table.reserveCapacity(object.count)
        for (id, value) in object {
            let labels = (value as? [String]) ?? (value as? String).map { [$0] } ?? []
            let trimmed = labels.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            // No usable name → leave the food out, so it falls back to English.
            guard let name = trimmed.first, !name.isEmpty else { continue }
            table[id] = trimmed.filter { !$0.isEmpty }
        }
        return table
    }
}

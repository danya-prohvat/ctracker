import Foundation
import os

/// The loaded food database: the records of `foods.json` (read once, on first
/// use) plus the name index of the language the app shows right now.
/// Thread-safe; `FoodCatalog` is the only caller.
final class FoodCatalogStore: Sendable {
    static let shared = FoodCatalogStore()

    /// In popularity order — the position is the rank.
    let records: [FoodRecord]
    private let rankByID: [String: Int]
    private let english: [String: [String]]
    /// One language at a time: switching the app language builds the index of
    /// the new one on the next call (a few milliseconds).
    private let current = OSAllocatedUnfairLock<Localized?>(initialState: nil)

    private struct Localized: Sendable {
        let code: String
        let index: FoodSearchIndex
    }

    private init() {
        records = FoodRecord.loadAll()
        var ranks: [String: Int] = [:]
        ranks.reserveCapacity(records.count)
        for (rank, record) in records.enumerated() { ranks[record.id] = rank }
        rankByID = ranks
        english = FoodNames.load(language: Self.english)
    }

    func rank(of id: String) -> Int? {
        rankByID[id]
    }

    /// Names in `code` ("uk", "pt-BR", …) with English standing in for every
    /// food that language does not name yet.
    func index(for code: String) -> FoodSearchIndex {
        current.withLock { slot in
            if let slot, slot.code == code { return slot.index }
            let ids = records.map(\.id)
            let index = code == Self.english
                ? FoodSearchIndex(ids: ids, names: english, fallback: [:])
                : FoodSearchIndex(ids: ids, names: FoodNames.load(language: code), fallback: english)
            slot = Localized(code: code, index: index)
            return index
        }
    }

    private static let english = "en"
}

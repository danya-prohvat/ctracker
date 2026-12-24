import Foundation

/// What the Add food page lists for the current search text (release 1.1):
/// the user's own products first, then foods of the built-in database. A
/// catalog food the user already has as a product (`Product.catalogFoodID`)
/// shows once — as their product, in "My products".
struct AddFoodResults {
    /// The search text without surrounding spaces; empty = nothing typed.
    let query: String
    /// "My products": everything when nothing is typed, the matches otherwise.
    let myProducts: [Product]
    /// Database foods: search hits for a query, popular foods without one.
    let database: [CatalogFood]

    var isSearching: Bool { !query.isEmpty }
    var isEmpty: Bool { myProducts.isEmpty && database.isEmpty }

    /// Database rows under a search.
    static let hitLimit = 25
    /// Asked from the catalog on top of the visible rows, so that foods the
    /// user already owns can drop out without emptying the group.
    static let fetchLimit = 40

    /// - Parameters:
    ///   - hits: `FoodCatalog.search` results for `query`.
    ///   - popular: `FoodCatalog.suggestions`, shown while nothing is typed.
    init(query: String, products: [Product], hits: [CatalogFood], popular: [CatalogFood]) {
        let query = query.trimmingCharacters(in: .whitespaces)
        self.query = query
        let owned = Set(products.compactMap(\.catalogFoodID))
        let ordered = products.byRecentActivity
        guard !query.isEmpty else {
            myProducts = ordered
            // A newcomer gets a full list instead of an empty page; once
            // there are own products the block shrinks to a short pointer at
            // the database below them, so it never buries "My products".
            let cap = products.isEmpty ? 12 : 6
            database = Array(popular.lazy.filter { !owned.contains($0.id) }.prefix(cap))
            return
        }
        // A product saved from a database food also answers to that food's
        // names: the catalog matches in the app language and in English,
        // while the product keeps the name it was saved (or renamed) with.
        let hitIDs = Set(hits.map(\.id))
        // Own names follow the database's rules too: accents and word order
        // don't matter ("creme" finds "Crème maison").
        let words = FoodSearchText.words(query)
        myProducts = ordered.filter { product in
            product.name.localizedCaseInsensitiveContains(query)
                || product.catalogFoodID.map(hitIDs.contains) == true
                || Self.name(product.name, containsAll: words)
        }
        database = Array(hits.lazy.filter { !owned.contains($0.id) }.prefix(Self.hitLimit))
    }

    private static func name(_ name: String, containsAll words: [String]) -> Bool {
        guard !words.isEmpty else { return false }
        let key = FoodSearchText.key(name)
        return words.allSatisfy(key.contains)
    }
}

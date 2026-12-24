import Foundation

/// The searchable names of every catalog food in ONE language. Built once per
/// language (a few milliseconds for the whole catalog) and then only read, so
/// a search is a plain scan — fast enough to run on every keystroke.
struct FoodSearchIndex: Sendable {
    private struct Entry: Sendable {
        /// Shown to the user.
        let name: String
        /// Folded names, e.g. "chicken breast cooked": the name in the app
        /// language and, when that is not English, the English one as well.
        let nameKeys: [String]
        let nameWords: [String]
        /// Folded aliases, in the app language and in English.
        let aliasKeys: [String]
        /// Every word of the names and the aliases.
        let allWords: [String]
    }

    /// Same order as the catalog's records: the position is the popularity rank.
    private let entries: [Entry]

    /// `names` and `fallback` map a food id to `[name, alias, …]`. A food that
    /// `names` does not cover is shown under its `fallback` name; every food
    /// is found by both (so English works in any language).
    init(ids: [String], names: [String: [String]], fallback: [String: [String]]) {
        entries = ids.map { id in
            let own = names[id] ?? []
            let base = fallback[id] ?? []
            var nameKeys: [String] = []
            var nameWords: [String] = []
            for label in [own.first, base.first].compactMap({ $0 }) {
                let words = FoodSearchText.words(label)
                Self.add(words.joined(separator: " "), to: &nameKeys)
                for word in words { Self.add(word, to: &nameWords) }
            }
            var aliasKeys: [String] = []
            var allWords = nameWords
            for label in own.dropFirst() + base.dropFirst() {
                let words = FoodSearchText.words(label)
                let key = words.joined(separator: " ")
                if !nameKeys.contains(key) { Self.add(key, to: &aliasKeys) }
                for word in words { Self.add(word, to: &allWords) }
            }
            return Entry(name: own.first ?? base.first ?? id, nameKeys: nameKeys,
                         nameWords: nameWords, aliasKeys: aliasKeys, allWords: allWords)
        }
    }

    func name(at rank: Int) -> String {
        entries.indices.contains(rank) ? entries[rank].name : ""
    }

    /// Ranks of the matching foods, best first. Every word of the query has to
    /// match, in any order. Order: exact name (then exact alias — "aubergine"
    /// is Eggplant), name prefix, word prefix, substring; from the prefix step
    /// on, a match in the food's name comes before one that needs an alias,
    /// and among equals the more common food is first.
    func search(_ query: String, limit: Int) -> [Int] {
        let tokens = FoodSearchText.words(query)
        guard !tokens.isEmpty, limit > 0 else { return [] }
        let key = tokens.joined(separator: " ")
        var hits: [(score: Int, rank: Int)] = []
        for (rank, entry) in entries.enumerated() {
            if let score = Self.score(entry, key: key, tokens: tokens) { hits.append((score, rank)) }
        }
        if hits.isEmpty { hits = looseHits(tokens) }
        hits.sort { ($0.score, $0.rank) < ($1.score, $1.rank) }
        return hits.prefix(limit).map(\.rank)
    }

    private static func score(_ entry: Entry, key: String, tokens: [String]) -> Int? {
        if entry.nameKeys.contains(key) { return 0 }
        if entry.aliasKeys.contains(key) { return 1 }
        if entry.nameKeys.contains(where: { $0.hasPrefix(key) }) { return 2 }
        if tokens.allSatisfy({ token in entry.nameWords.contains { $0.hasPrefix(token) } }) { return 3 }
        if entry.aliasKeys.contains(where: { $0.hasPrefix(key) }) { return 4 }
        if tokens.allSatisfy({ token in entry.allWords.contains { $0.hasPrefix(token) } }) { return 5 }
        if tokens.allSatisfy({ token in entry.nameWords.contains { $0.contains(token) } }) { return 6 }
        if tokens.allSatisfy({ token in entry.allWords.contains { $0.contains(token) } }) { return 7 }
        return nil
    }

    /// Only when nothing matched: forgive a word ending ("apples" → "Apple",
    /// "яблоки" → "Яблоко") by dropping up to three trailing letters. Keeps
    /// just the closest foods, so "beers" finds beer and not also beef.
    private func looseHits(_ tokens: [String]) -> [(score: Int, rank: Int)] {
        var hits: [(score: Int, rank: Int)] = []
        for (rank, entry) in entries.enumerated() {
            var dropped = 0
            var matches = true
            for token in tokens where !entry.allWords.contains(where: { $0.contains(token) }) {
                guard let count = Self.droppedLetters(token, toFitIn: entry.allWords) else {
                    matches = false
                    break
                }
                dropped += count
            }
            if matches { hits.append((dropped, rank)) }
        }
        guard let closest = hits.map(\.score).min() else { return [] }
        return hits.filter { $0.score == closest }
    }

    /// The cost of fitting `token` to one of `words` by dropping up to three
    /// trailing letters, or nil when it never fits. Two thirds of the token
    /// and at least three letters are kept, or "panda" would find pancakes. A
    /// three-letter stem only fits a word that is the stem plus a short ending
    /// ("рибу" → "риба", "hams" → "ham"). The fewer letters the word adds to
    /// the stem, the lower the cost: "воды" is water, not vodka.
    private static func droppedLetters(_ token: String, toFitIn words: [String]) -> Int? {
        let letters = Array(token)
        let shortestStem = max(3, (letters.count * 2 + 2) / 3)
        guard letters.count > shortestStem else { return nil }
        for count in 1...min(3, letters.count - shortestStem) {
            let stem = String(letters.dropLast(count))
            let longest = stem.count >= 4 ? Int.max : stem.count + 2
            let added = words.filter { $0.hasPrefix(stem) && $0.count <= longest }
                .map { $0.count - stem.count }.min()
            if let added { return count * 4 + min(added, 3) }
        }
        return nil
    }

    private static func add(_ text: String, to list: inout [String]) {
        if !text.isEmpty, !list.contains(text) { list.append(text) }
    }
}

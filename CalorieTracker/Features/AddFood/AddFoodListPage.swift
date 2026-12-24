import SwiftUI

/// The list page of the add flow (split out of AddFoodSheet.swift): the
/// search over the user's products and the built-in food database (release
/// 1.1), and what the page lists before anything is typed.
extension AddFoodSheet {
    var listPage: some View {
        listContent
            .searchable(
                text: searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text("Search foods")
            )
            .detailNavBar(
                title: Text("Add food"),
                onBack: { dismiss() }
            )
            .onAppear(perform: loadPopularFoods)
    }

    /// The search field's text. The database is queried in the same update
    /// that changes the text — once per query, and the list never renders a
    /// new query against the previous query's hits.
    private var searchText: Binding<String> {
        Binding(get: { search }, set: { updateSearch($0) })
    }

    func updateSearch(_ text: String) {
        guard text != search else { return }
        search = text
        catalogHits = FoodCatalog.search(text, limit: AddFoodResults.fetchLimit)
    }

    private func loadPopularFoods() {
        guard popularFoods.isEmpty else { return }
        popularFoods = FoodCatalog.suggestions(limit: AddFoodResults.fetchLimit)
    }

    private var listContent: some View {
        let results = AddFoodResults(query: search, products: products,
                                     hits: catalogHits, popular: popularFoods)
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if results.isSearching {
                    searchResults(results)
                } else {
                    browsing(results)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 40)
            // Recents stay full-bleed within the column: on iPad the chips
            // clip at the column edge instead of the screen edge.
            .contentColumn()
        }
        // Results sit under the keyboard while typing; a scroll reveals them.
        .scrollDismissesKeyboard(.immediately)
    }

    /// Nothing typed: the page as it always was — Recent, the action cards,
    /// saved meals, "My products" — plus "Popular foods" from the database,
    /// always below the user's own list.
    @ViewBuilder
    private func browsing(_ results: AddFoodResults) -> some View {
        let recents = products.recentlyLogged
        if !recents.isEmpty {
            // Full-bleed so the chips clip at the screen edge (and peek)
            // instead of at the 20 pt margin; the row insets itself to align.
            AddFoodRecentsRow(products: recents, unitSystem: unitSystem) { log($0) }
                .padding(.bottom, 16)
        }
        VStack(alignment: .leading, spacing: 0) {
            actionCards
                .padding(.bottom, 16)
            AddFoodMealsSection(dayKey: dayKey, unitSystem: unitSystem,
                                paywallClosed: mealsPaywallClosed,
                                onPaywall: { showingMealsPaywall = true },
                                onLogged: logFinished)
            // A newcomer has no products: "Popular foods" stands in for the
            // empty "My products" card, which stays only as the fallback for
            // a page with nothing else to list.
            if !results.myProducts.isEmpty || results.database.isEmpty {
                productList(results.myProducts)
            }
            if !results.database.isEmpty {
                AddFoodCatalogList(title: "Popular foods", foods: results.database,
                                   unitSystem: unitSystem) { log($0) }
                    .padding(.top, results.myProducts.isEmpty ? 0 : 22)
            }
        }
        .padding(.horizontal, 20)
    }

    /// A query: the matches come first, right under the search field — own
    /// products, then the food database — and the New product / Scan cards
    /// follow as the ways out (straight under the "no match" card when
    /// nothing was found anywhere).
    private func searchResults(_ results: AddFoodResults) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            if !results.myProducts.isEmpty {
                productList(results.myProducts)
            }
            if !results.database.isEmpty {
                AddFoodCatalogList(title: "Food database", foods: results.database,
                                   unitSystem: unitSystem) { log($0) }
            }
            if results.isEmpty {
                AddFoodNoMatchCard(query: results.query)
            }
            actionCards
        }
        .padding(.horizontal, 20)
    }

    private var actionCards: some View {
        AddFoodActionCards(
            onNewProduct: {
                // The form starts with what was searched for: "No foods match
                // quinoa" → New product → the name is already "quinoa".
                let typed = search.trimmingCharacters(in: .whitespaces)
                addSheet = AddSheet(kind: .newProduct(NewProductRoute(name: typed.isEmpty ? nil : typed)))
            },
            onScan: startScan
        )
    }

    private func productList(_ products: [Product]) -> some View {
        AddFoodProductList(
            products: products,
            unitSystem: unitSystem,
            onSelect: { log($0) },
            onEdit: { editingProduct = $0 },
            onDelete: { productToDelete = $0 },
            onCreate: { creatingProduct = true }
        )
    }
}

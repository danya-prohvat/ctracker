import SwiftUI

/// "MY PRODUCTS" caption + one glass card listing the user's products.
/// Rows reveal Edit + Delete on a swipe (Mail-style) and keep an edit/delete
/// context menu; the trailing "+" saves a product without logging it (spec §5).
/// The page shows the block only when it has rows (or as the "No products
/// yet" fallback when there is nothing else to list) — see AddFoodListPage.
struct AddFoodProductList: View {
    let products: [Product]
    let unitSystem: UnitSystem
    let onSelect: (Product) -> Void
    let onEdit: (Product) -> Void
    let onDelete: (Product) -> Void
    let onCreate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            caption
            card
        }
    }

    private var caption: some View {
        HStack {
            AddFoodCaption(title: "My products")
            Spacer()
            Button(action: onCreate) {
                Image(systemName: "plus")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accentLabel)
            }
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            if products.isEmpty {
                emptyRow
            } else {
                ForEach(products) { product in
                    SwipeToDeleteRow(
                        onTap: { onSelect(product) },
                        onDelete: { onDelete(product) },
                        onEdit: { onEdit(product) },
                        deleteAccessibilityLabel: "Delete product",
                        editAccessibilityLabel: "Edit product"
                    ) {
                        AddFoodRow(product: product, unitSystem: unitSystem)
                    }
                    // Rounded lifted preview — same fix as DiaryRow.
                    .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .contextMenu {
                        Button {
                            onEdit(product)
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            onDelete(product)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                    if product.id != products.last?.id {
                        Rectangle()
                            .fill(Theme.separator)
                            .frame(height: 1)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .glassCard(cornerRadius: 14)
    }

    private var emptyRow: some View {
        Text("No products yet")
            .font(.subheadline)
            .foregroundStyle(Theme.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(28)
    }
}

#Preview {
    ZStack {
        AppBackground()
        AddFoodProductList(products: [], unitSystem: .metric,
                           onSelect: { _ in }, onEdit: { _ in },
                           onDelete: { _ in }, onCreate: {})
            .padding(20)
    }
    .modelContainer(PreviewData.container)
}

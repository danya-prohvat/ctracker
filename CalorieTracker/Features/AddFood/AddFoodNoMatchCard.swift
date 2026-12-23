import SwiftUI

/// Search found nothing — neither in "My products" nor in the food database.
/// Says so and points at the two ways out; the New product / Scan cards sit
/// right under it (see AddFoodListPage).
struct AddFoodNoMatchCard: View {
    let query: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.title2)
                .foregroundStyle(Theme.emptyCircleRingMuted)
                .padding(.bottom, 6)
            Text("No foods match “\(query)”.")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            Text("Add it as a new product or scan its barcode.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 24)
        .glassCard(cornerRadius: 14)
    }
}

#Preview {
    ZStack {
        AppBackground()
        AddFoodNoMatchCard(query: "kiwi")
            .padding(20)
    }
}

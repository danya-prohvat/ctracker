import SwiftUI

/// "Name" field card shared by the save-as-meal form and the meal's own
/// page — same row as the product form's name field. The text is capped at
/// `MealStore.maxNameLength` while typing.
struct MealNameCard: View {
    @Binding var name: String
    var focused: FocusState<Bool>.Binding
    var onSubmit: () -> Void = {}

    var body: some View {
        HStack(spacing: 12) {
            Text("Name")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            TextField("e.g. My breakfast", text: $name)
                .font(.callout)
                .foregroundStyle(Theme.textPrimary)
                .submitLabel(.done)
                .focused(focused)
                .onSubmit(onSubmit)
                .onChange(of: name) { _, value in
                    if value.count > MealStore.maxNameLength {
                        name = String(value.prefix(MealStore.maxNameLength))
                    }
                }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .glassCard(cornerRadius: Theme.cornerRadius)
    }
}

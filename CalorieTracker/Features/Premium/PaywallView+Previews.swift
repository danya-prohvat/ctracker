import SwiftUI
import SwiftData

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            PaywallView()
        }
        .modelContainer(PreviewData.container)
}

#Preview("Dark") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            PaywallView()
        }
        .modelContainer(PreviewData.container)
        .preferredColorScheme(.dark)
}

#Preview("RTL ar") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            PaywallView()
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
        }
        .modelContainer(PreviewData.container)
}

#if DEBUG
// Post-onboarding cover: personalised headline and first value row, X button.
#Preview("Post-onboarding") {
    PaywallView(showsCloseButton: true, context: .sample)
        .modelContainer(PreviewData.container)
}

#Preview("Post-onboarding, German") {
    PaywallView(showsCloseButton: true, context: .sample)
        .environment(\.locale, Locale(identifier: "de"))
        .modelContainer(PreviewData.container)
}
#endif

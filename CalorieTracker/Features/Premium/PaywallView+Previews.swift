import SwiftUI
import SwiftData

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            PaywallView(placement: nil)
        }
        .modelContainer(PreviewData.container)
}

#Preview("Dark") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            PaywallView(placement: nil)
        }
        .modelContainer(PreviewData.container)
        .preferredColorScheme(.dark)
}

#Preview("RTL ar") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            PaywallView(placement: nil)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
        }
        .modelContainer(PreviewData.container)
}

#if DEBUG
// Post-onboarding cover: personalised headline and first value row.
#Preview("Post-onboarding") {
    PaywallView(placement: nil, context: .sample)
        .modelContainer(PreviewData.container)
}

#Preview("Post-onboarding, German") {
    PaywallView(placement: nil, context: .sample)
        .environment(\.locale, Locale(identifier: "de"))
        .modelContainer(PreviewData.container)
}
#endif

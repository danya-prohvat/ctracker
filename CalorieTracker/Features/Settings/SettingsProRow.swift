import SwiftUI
import SwiftData
import StoreKit

/// The Pro block on the Settings root (owner's requirement 2026-12-24,
/// replaces the Premium card): one settings-style row in its own card and,
/// under it, a small centred text link.
///
/// - Free → the row opens the paywall; link "Restore purchases".
/// - Trial, subscription, cancelled subscription → the row and the link
///   "Manage subscription" both open the system sheet over the app (StoreKit,
///   not a link out to the App Store — user decision 2026-09-29).
/// - Lifetime → plain content, not a button, and no link.
/// - Status unknown → nothing at all, so someone who has paid never sees an
///   offer to buy.
///
/// The status lives in `ProStatusCenter`; this view only asks for a refresh
/// when something may have changed and draws what the center holds.
struct SettingsProRow: View {
    let settings: UserSettings
    let onUpgrade: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    /// What is drawn; nil hides the block. A mirror of `known`, changed
    /// inside `withAnimation` so the cards below slide instead of jumping.
    @State private var shown: ProStatus?
    @State private var showingManageSubscriptions = false
    @State private var isRestoring = false
    @State private var alert: PurchaseFlowAlert?

    init(settings: UserSettings, onUpgrade: @escaping () -> Void) {
        self.settings = settings
        self.onUpgrade = onUpgrade
        // Already known when the tab opens: there from the first frame.
        _shown = State(initialValue: Self.known(for: settings))
    }

    private var isPremium: Bool { PremiumGate.isPremium(settings: settings) }

    /// The center's status, minus an offer to someone the app already treats
    /// as Pro — the moment between Pro switching on and the refresh after it.
    private static func known(for settings: UserSettings) -> ProStatus? {
        guard let status = ProStatusCenter.shared.status else { return nil }
        return status.isPro || !PremiumGate.isPremium(settings: settings) ? status : nil
    }

    var body: some View {
        VStack(spacing: 0) {
            // Keeps the container (and its tasks) alive while hidden.
            Color.clear.frame(height: 0)
            if let shown {
                VStack(spacing: 2) {
                    row(shown)
                        .glassCard(cornerRadius: Theme.cornerRadius)
                    link(shown)
                }
                .padding(.bottom, 12)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .onChange(of: Self.known(for: settings), initial: true) { _, known in
            withAnimation(.easeInOut(duration: 0.25)) { shown = known }
        }
        .manageSubscriptionsSheet(isPresented: $showingManageSubscriptions)
        .purchaseFlowAlert($alert)
        .task { refresh() }
        // Renewal, cancellation, expiry and plan changes while Settings is open.
        .task {
            // `StoreKit.Product`: the app has a model named `Product`.
            for await _ in StoreKit.Product.SubscriptionInfo.Status.updates { refresh() }
        }
        .onChange(of: isPremium) { refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .onChange(of: showingManageSubscriptions) { _, isOpen in
            guard !isOpen else { return }
            refresh()
            // StoreKit can learn of a cancel a moment after the sheet closes.
            Task {
                try? await Task.sleep(for: .seconds(2))
                refresh()
            }
        }
    }

    // MARK: - Pieces

    @ViewBuilder
    private func row(_ status: ProStatus) -> some View {
        switch status {
        case .free:
            Button(action: onUpgrade) { SettingsProRowLabel(status: status) }
                .buttonStyle(.plain)
        case .trial, .subscribed, .cancelled:
            Button { showingManageSubscriptions = true } label: {
                SettingsProRowLabel(status: status)
            }
            .buttonStyle(.plain)
        case .lifetime:
            SettingsProRowLabel(status: status)
        }
    }

    @ViewBuilder
    private func link(_ status: ProStatus) -> some View {
        switch status {
        case .free:
            SettingsProLink(title: "Restore purchases", isWorking: isRestoring, action: restore)
        case .trial, .subscribed, .cancelled:
            SettingsProLink(title: "Manage subscription") { showingManageSubscriptions = true }
        case .lifetime:
            EmptyView()
        }
    }

    // MARK: - Actions

    private func refresh() {
        ProStatusCenter.shared.refresh(settings: settings)
    }

    /// The paywall's Restore, with the same alerts — plus one for success:
    /// here no closing paywall says that it worked. Backing out of the App
    /// Store sign-in stays silent.
    private func restore() {
        guard !isRestoring else { return }
        isRestoring = true
        Task {
            defer { isRestoring = false }
            do {
                try await PurchaseServices.make(settings: settings)
                    .restoreOrReportNothing(settings: settings)
                try? context.save()
                alert = .restored
            } catch {
                if !PurchaseFlowError.isUserCancellation(error) {
                    alert = PurchaseFlowAlert(error, phase: .restore)
                }
            }
            refresh()
        }
    }
}

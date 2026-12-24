import SwiftUI
import SwiftData

/// Soft paywall (spec §9): value proposition, compact radio-style plan rows,
/// single "Continue" CTA. Presented as a sheet (swipe-down closes, no close
/// button — user decision 2026-09-27) or, after onboarding, as a full-screen
/// cover that can't be swiped away, so only that caller asks for the X.
///
/// Plan names and prices come from the store via `PurchaseService.quotes()`
/// (RevenueCat when wired), rendered instantly from `PaywallQuotesCache`
/// (warmed at scene activation) — skeletons only appear on a cold cache.
struct PaywallView: View {
    /// True only for the post-onboarding full-screen cover.
    var showsCloseButton = false
    /// Personalisation from onboarding (Stage 3); nil = generic copy.
    var context: PaywallContext? = nil

    // Internal (not private): the chrome extension (PaywallView+Chrome.swift)
    // draws the CTA, footer and close button from this state.
    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [UserSettings]

    @State var selected: PaywallPlan = .yearly
    /// nil = quotes are still loading (rows show skeletons). Starts from the
    /// warm cache, so the first frame already has its final height.
    @State var quotes: [PaywallPlan: PaywallPlanQuote]? = PaywallQuotesCache.cached
    @State var isWorking = false
    @State var closeVisible = false
    @State var legal: PaywallLegalPage?
    @State private var alert: PurchaseFlowAlert?

    /// Store-confirmed trial length of the selected plan, nil without one.
    var selectedTrialDays: Int? { quotes?[selected]?.trialDays }

    private var currentSettings: UserSettings {
        settingsList.first ?? UserSettings.current(in: modelContext)
    }

    var body: some View {
        // The first screen — headline, value list, plans, main button — is
        // laid out in the airiest density that fits the visible height, so
        // nothing above the button needs a scroll from an iPhone SE up. The
        // trial timeline and the legal links follow below it.
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    PaywallFirstScreenLayout(height: proxy.size.height - 8) {
                        ViewThatFits(in: .vertical) {
                            firstScreen(.airy)
                            firstScreen(.snug)
                            firstScreen(.compact)
                            firstScreen(.dense)
                            // Nothing fits (very large text): the page
                            // scrolls anyway, so it may as well breathe.
                            firstScreen(.compact)
                        }
                    }
                    if let days = selectedTrialDays {
                        PaywallTrialTimeline(trialDays: days)
                    }
                    legalLinks
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
                .contentColumn()
            }
            .paywallDebugScrollAnchor()
        }
        .background(AppBackground())
        // Presented as a sheet from several places — the grabber lives here
        // so every call site gets it. Ignored by the onboarding cover.
        .presentationDragIndicator(.visible)
        .overlay(alignment: .topTrailing) {
            if showsCloseButton { closeButton }
        }
        .task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            withAnimation(.easeInOut(duration: 0.3)) { closeVisible = true }
        }
        .task {
            quotes = PaywallQuotesCache.cached
            quotes = await PaywallQuotesCache.load(settings: currentSettings)
        }
        .adaptiveSheet(item: $legal) { page in
            SafariWebView(url: page.url)
                .ignoresSafeArea()
                .presentationDragIndicator(.visible)
        }
        .purchaseFlowAlert($alert)
        .paywallDebugHooks(isCover: showsCloseButton, selected: $selected)
        // Premium that lands later — an approved Ask to Buy, a transfer that
        // completes after "Nothing to restore" — closes the paywall too.
        .onChange(of: currentSettings.isPremium) { _, premium in
            if premium { dismiss() }
        }
        .onDisappear { ReviewPromptService.paywallClosed(in: modelContext) }
    }

    // MARK: - Sections

    private func firstScreen(_ metrics: PaywallMetrics) -> some View {
        VStack(spacing: metrics.sectionSpacing) {
            PaywallHeader(context: shownContext, metrics: metrics)
            PaywallFeatureList(context: shownContext, metrics: metrics)
            planList(metrics)
            ctaButton(height: metrics.ctaHeight)
        }
        .padding(.top, metrics.topPadding(isCover: showsCloseButton))
        // Always its own height: the fallback page must overflow and scroll,
        // not squeeze its texts into the height on offer.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func planList(_ metrics: PaywallMetrics) -> some View {
        VStack(spacing: metrics.planSpacing) {
            ForEach(PaywallPlan.allCases) { plan in
                PaywallPlanRow(plan: plan,
                               quote: quotes?[plan],
                               isLoadingQuotes: quotes == nil,
                               isSelected: selected == plan,
                               verticalPadding: metrics.planRowPadding) {
                    selected = plan
                }
            }
        }
    }

    // MARK: - Actions

    func buy() {
        // Captured before the purchase: a successful trial purchase schedules
        // the "ends tomorrow" reminder (only if notifications are allowed).
        let trialDays = selectedTrialDays
        run(phase: .purchase) { service in
            try await service.purchase(selected)
            // Rating request once the paywall has closed (user decision
            // 2026-12-20); a cancelled or failed purchase throws above.
            ReviewPromptService.notePurchase()
            if let trialDays {
                TrialReminderService.schedule(trialDays: trialDays,
                                              languageCode: currentSettings.languageCode)
            }
        }
    }

    func restore() {
        run(phase: .restore) { service in
            try await service.restore()
            // Restore "succeeded" but found nothing — say so instead of
            // leaving the user tapping a button that does nothing.
            guard currentSettings.isPremium else { throw PurchaseFlowError.nothingToRestore }
        }
    }

    /// Shared plumbing for both store actions: in-flight guard + spinner, save
    /// and dismiss on success, alert on failure (user cancellation stays silent).
    private func run(phase: PurchaseFlowPhase,
                     _ action: @escaping (PurchaseService) async throws -> Void) {
        guard !isWorking else { return }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await action(PurchaseServices.make(settings: currentSettings))
                try? modelContext.save()
                dismiss()
            } catch {
                guard !PurchaseFlowError.isUserCancellation(error) else { return }
                alert = PurchaseFlowAlert(error, phase: phase)
            }
        }
    }
}

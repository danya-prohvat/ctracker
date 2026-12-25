import SwiftUI
import SwiftData

/// Soft paywall (spec §9): value proposition, compact radio-style plan rows,
/// single "Continue" CTA. Presented as a sheet (swipe-down closes) or, after
/// onboarding, as a full-screen cover. Both carry an X in the top corner that
/// fades in after 1.5 s (owner decision 2026-12-25: people did not realise a
/// sheet closes with a swipe). Every showing is reported to RevenueCat once,
/// under the caller's `placement` (`PaywallImpressions`).
///
/// Plan names and prices come from the store via `PurchaseService.quotes()`
/// (RevenueCat when wired), rendered instantly from `PaywallQuotesCache`
/// (warmed at scene activation) — skeletons only appear on a cold cache.
struct PaywallView: View {
    /// Where it is shown from — the `paywallId` of the impression. Required:
    /// nil only for previews and debug-only paywalls, which report nothing.
    let placement: PaywallPlacement?
    /// Personalisation from onboarding (Stage 3); nil = generic copy.
    var context: PaywallContext? = nil
    /// Opened from a scan past the free daily one: the scanner leads the
    /// value list.
    var scannerFirst = false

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
        // legal links follow below it.
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    PaywallFirstScreenLayout(height: proxy.size.height - 8) {
                        ViewThatFits(in: .vertical) {
                            firstScreen(.airy)
                            firstScreen(.snug)
                            firstScreen(.compact)
                            firstScreen(.dense)
                            firstScreen(.packed)
                            // Nothing fits (very large text): the page
                            // scrolls anyway, so it may as well breathe.
                            firstScreen(.compact)
                        }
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
        .background(PaywallImpressionProbe(placement: placement))
        // Presented as a sheet from several places — the grabber lives here
        // so every call site gets it. Ignored by the onboarding cover.
        .presentationDragIndicator(.visible)
        .overlay(alignment: .topTrailing) { closeButton }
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
        .paywallDebugHooks(selected: $selected)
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
            PaywallFeatureList(context: shownContext, metrics: metrics,
                               scannerFirst: scannerFirst)
            planList(metrics)
            ctaButton(height: metrics.ctaHeight)
        }
        .padding(.top, metrics.top)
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
        run(phase: .purchase) { service in
            try await service.purchase(selected)
            // Rating request once the paywall has closed (user decision
            // 2026-12-20); a cancelled or failed purchase throws above.
            ReviewPromptService.notePurchase()
        }
    }

    func restore() {
        // Found nothing = an alert, not silence (`restoreOrReportNothing`).
        run(phase: .restore) { service in
            try await service.restoreOrReportNothing(settings: currentSettings)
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

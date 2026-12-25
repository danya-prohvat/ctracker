import SwiftUI
import SwiftData

/// New / edit product form (spec §5), styled after the prototype's frosted
/// sheet: custom header, glass field cards and a pinned bottom CTA.
/// Nutrition is entered per 100 g / 100 ml; fields are empty with a gray "0"
/// placeholder (never pre-filled zeros). Actions are the last block of the
/// scroll, not a pinned bar (user decision 2026-09-27). Field state and
/// parsing live in `ProductFormFields`; this view is routing and persistence.
struct NewProductForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let mode: ProductFormMode
    var prefill: LoggableFood? = nil          // e.g. from a barcode scan result
    var prefillBarcode: String? = nil         // barcode to attach (scan flow)
    var prefillName: String? = nil            // the search text the form was opened from
    var dayKey: String? = nil                 // logging target day; nil = today
    var onContinue: (LoggableFood) -> Void = { _ in }
    /// Logging mode only: called after Save instead of dismissing, when the
    /// form is shown in place (lead step of the add flow) rather than as a sheet.
    var onSaved: (() -> Void)? = nil
    /// A scan past today's free one (`ScanAllowance`): the form shows what
    /// was found, but Save and Log once call `onScanLocked` instead of
    /// writing — the host shows the paywall, this form stays underneath.
    var scanLocked = false
    var onScanLocked: () -> Void = {}

    /// "Today" as state, refreshed via `onPossibleDayChange` — the CTA copy
    /// must stay honest if the form sits open across midnight.
    @State private var todayKey = DayKey.today

    @State private var fields = ProductFormFields()
    // Snapshot taken right after the initial load — "dirty" means the user
    // actually changed something, not "the form has content" (in editing mode
    // every field starts filled, so the latter would always be true).
    @State private var loadedFields = ProductFormFields()
    @State private var barcode: String? = nil

    @State private var didLoad = false
    @State private var showDiscard = false

    private var isDirty: Bool { fields != loadedFields }

    private var isLogging: Bool { if case .logging = mode { return true }; return false }
    private var isEditing: Bool { if case .editing = mode { return true }; return false }

    /// The scanner matched a product whose card lacks the name and/or has no
    /// nutrition values at all (a half-filled OFF entry) — worth telling the
    /// user why fields are empty.
    private var scanMissingData: ScanMissingData? {
        guard let prefill, prefill.wasScanned else { return nil }
        let nutritionMissing = prefill.per100Calories == 0 && prefill.per100Protein == 0
            && prefill.per100Fat == 0 && prefill.per100Carbs == 0
            && prefill.per100Micros.isEmpty
        let nameMissing = prefill.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return ScanMissingData(nameMissing: nameMissing, nutritionMissing: nutritionMissing)
    }

    private var primaryTitle: LocalizedStringKey {
        switch mode {
        case .logging: return "Save to My products"
        case .saving, .editing: return "Save"
        }
    }

    /// Secondary CTA in logging mode (two explicit buttons replaced the
    /// save toggle, user decision 2026-09-27). Day-aware: log-once into a
    /// past day from the calendar must not promise "today" (fix 2026-09-08,
    /// same rule as QuantityLogView).
    private var logOnceTitle: LocalizedStringKey {
        (dayKey ?? todayKey) == todayKey ? "Log today only" : "Log once"
    }

    var body: some View {
        ProductFormContent(name: $fields.name,
                           basis: $fields.basis,
                           perAmountText: $fields.perAmountText,
                           perAmount: fields.perAmount,
                           caloriesText: $fields.caloriesText,
                           proteinText: $fields.proteinText,
                           fatText: $fields.fatText,
                           carbsText: $fields.carbsText,
                           microTexts: $fields.microTexts,
                           barcode: barcode,
                           scanMissingData: scanMissingData,
                           primaryTitle: primaryTitle,
                           secondaryTitle: isLogging ? logOnceTitle : nil,
                           canSubmit: fields.canSubmit,
                           scanLocked: scanLocked,
                           onPrimary: submit,
                           onSecondary: logOnce)
            .background(AppBackground())
            .detailNavBar(
                title: isEditing ? Text("Edit product") : Text("New product"),
                onBack: { if isDirty { showDiscard = true } else { cancel() } }
            )
            // Unsaved edits must not be lost to a swipe-down, backdrop tap or
            // grabber flick: on iPhone this disables interactive dismiss, on
            // iPad PadSheetChrome routes close attempts to the discard alert.
            .adaptiveSheetDismissGuard(isDirty) { showDiscard = true }
            .alert("Discard changes?", isPresented: $showDiscard) {
                Button("Keep editing", role: .cancel) {}
                Button("Discard", role: .destructive) { cancel() }
            } message: {
                Text("What you've entered won't be saved.")
            }
            .onPossibleDayChange { todayKey = DayKey.today }
            .onAppear(perform: loadOnce)
    }

    private func loadOnce() {
        guard !didLoad else { return }
        didLoad = true
        if case .editing(let product) = mode {
            fields.load(product: product)
            barcode = product.barcode
        } else if let prefill {
            fields.load(prefill: prefill)
        } else if let prefillName {
            fields.name = prefillName
        }
        if let prefillBarcode { barcode = prefillBarcode }
        loadedFields = fields
    }

    private func submit() {
        if scanLocked { return onScanLocked() }
        let v = fields.macroValues()
        let micros = fields.parsedMicros()
        let trimmedName = fields.trimmedName

        switch mode {
        case .editing(let product):
            fields.apply(to: product, loaded: loadedFields)
            try? context.save()
            dismiss()

        case .saving:
            // Upsert by barcode — scanning the same product twice must never
            // create a twin (CloudKit rules forbid a unique constraint).
            _ = ProductStore.upsert(name: trimmedName, basis: fields.basis,
                                    calories: v.cals, protein: v.p, fat: v.f, carbs: v.c,
                                    micros: micros, barcode: barcode,
                                    servingAmount: fields.perAmount, in: context)
            dismiss()

        case .logging:
            // Save only (user decision 2026-07-14): no immediate quantity
            // step — the product lands in My products and is logged by
            // tapping it in the list. Log-once is the secondary button.
            _ = ProductStore.upsert(name: trimmedName, basis: fields.basis,
                                    calories: v.cals, protein: v.p, fat: v.f, carbs: v.c,
                                    micros: micros, barcode: barcode,
                                    servingAmount: fields.perAmount, in: context)
            if let onSaved { onSaved() } else { dismiss() }
        }
    }

    /// Secondary action in logging mode: write the entry without creating a
    /// product. lastQuantity = the entered base amount, so the log-once
    /// writes exactly the values the user typed.
    private func logOnce() {
        if scanLocked { return onScanLocked() }
        let v = fields.macroValues()
        let food = LoggableFood(
            productID: nil, name: fields.trimmedName, basis: fields.basis,
            per100Calories: v.cals, per100Protein: v.p,
            per100Fat: v.f, per100Carbs: v.c,
            per100Micros: fields.parsedMicros(), lastQuantity: fields.perAmount,
            wasScanned: barcode?.isEmpty == false
        )
        onContinue(food)
    }

    private func cancel() {
        // In logging mode this pops back to the Add-food list; when presented
        // modally (saving/editing) it dismisses the sheet.
        dismiss()
    }
}

#Preview("Logging") {
    NavigationStack {
        NewProductForm(mode: .logging)
    }
    .modelContainer(PreviewData.container)
}

#Preview("With barcode") {
    NavigationStack {
        NewProductForm(mode: .logging, prefillBarcode: "4820000123456")
    }
    .modelContainer(PreviewData.container)
}

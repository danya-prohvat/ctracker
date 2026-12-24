import SwiftUI
import UIKit

extension View {
    /// Typing into a prefilled number replaces it: the decimal field that
    /// starts editing under this view gets its whole text selected. Without
    /// it a prefilled "82.4" swallowed every key — the one-decimal limit
    /// rejects each appended digit — and the field looked dead until the old
    /// number was deleted by hand (weight sheet, 2026-12-24). For screens
    /// whose number fields are all prefilled; other keyboards are left alone.
    func selectsNumberOnFocus() -> some View {
        onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { note in
            guard let field = note.object as? UITextField, field.keyboardType == .decimalPad else { return }
            // Next turn of the main actor: UIKit places the caret right after
            // this notification and would drop a selection made inside it.
            Task { @MainActor in
                field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument)
            }
        }
    }
}

import Foundation

/// In-app notice board for data changes (release 1.1). The writers post, and
/// side systems that mirror the data elsewhere (Apple Health) listen — so a
/// writer never has to know who is listening.
@MainActor
enum DataEvents {
    enum Event {
        case entryLogged(DiaryEntry)
        /// The entry's quantity changed (its per-100 snapshot never does).
        case entryChanged(DiaryEntry)
        case entryDeleted(id: UUID, dayKey: String)
        /// A weigh-in typed in the app was logged or corrected. A reading
        /// taken from Apple Health (`ImportedWeighIn`) posts nothing.
        case weightLogged(WeightEntry)
        /// A weigh-in typed in the app was deleted.
        case weightDeleted(id: UUID)
        /// "Delete all data" ran.
        case allDataDeleted
    }

    private static var observers: [(Event) -> Void] = []

    static func observe(_ handler: @escaping (Event) -> Void) {
        observers.append(handler)
    }

    static func post(_ event: Event) {
        observers.forEach { $0(event) }
    }
}

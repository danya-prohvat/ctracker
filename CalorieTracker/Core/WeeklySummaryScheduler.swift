import SwiftData

/// The one-a-week "your summary is ready" notification (release 1.1) —
/// placeholder; the real implementation replaces this file. Already called
/// from every place the other notification series are planned or cancelled.
enum WeeklySummaryScheduler {
    @MainActor
    static func reschedule(in context: ModelContext) {}

    static func cancelAll() {}
}

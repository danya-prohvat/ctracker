import Foundation

/// Screens pushed from the Today tab root besides a day (`String` day key).
/// The destinations are registered once, on the stack root in `TodayView` —
/// a destination declared deeper in the stack jams it.
enum TodayRoute: Hashable {
    /// `WeightProgressView`, opened from the weight card.
    case weight
}

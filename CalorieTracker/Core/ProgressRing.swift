import SwiftUI

/// Circular progress ring used across Today, Calendar and Goals:
/// a light track plus a round-capped arc starting at 12 o'clock.
/// The arc springs in from zero on first appearance (Fitness-style fill-in);
/// `fillDelay` postpones that first fill so it can start after a surrounding
/// transition finishes (the calendar grid slide) instead of during it.
/// Deliberately NOT mirrored under RTL: the fill starts at 12 o'clock and
/// runs clockwise everywhere, like Apple's Fitness/Activity rings. The ring
/// pins its own layout direction for that: under RTL the −90° turn was
/// applied the other way and the arc started at 6 o'clock (seen in Arabic,
/// iOS 26, 2026-12-24) — same pin as `MacroSplitRing`, don't remove it.
struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat
    var color: Color = Theme.accent
    var trackColor: Color = Theme.ringTrack
    /// Seconds to wait before the first fill-in starts. Live updates after
    /// that (progress changes while on screen) animate immediately.
    var fillDelay: TimeInterval = 0

    @State private var appeared = false

    private var clamped: Double { min(max(progress, 0), 1) }
    private var shown: Double { appeared ? clamped : 0 }

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .environment(\.layoutDirection, .leftToRight)
        .animation(.snappy(duration: 0.5), value: shown)
        .task {
            if fillDelay > 0 {
                try? await Task.sleep(for: .seconds(fillDelay))
                guard !Task.isCancelled else { return }
            }
            appeared = true
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 30) {
            ProgressRing(progress: 0.72, lineWidth: 12)
                .frame(width: 132, height: 132)
            HStack(spacing: 24) {
                ProgressRing(progress: 0.5, lineWidth: 6, color: Theme.protein)
                    .frame(width: 68, height: 68)
                ProgressRing(progress: 0.8, lineWidth: 6, color: Theme.fat)
                    .frame(width: 68, height: 68)
                ProgressRing(progress: 0.3, lineWidth: 6, color: Theme.carbs)
                    .frame(width: 68, height: 68)
            }
        }
    }
}

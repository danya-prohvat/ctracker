import SwiftUI

/// Horizontal "no" wiggle for a refused tap (e.g. a fourth focus when three
/// are already picked). Drive it by bumping an integer inside `withAnimation`:
/// each unit of `animatableData` is `shakes` full oscillations.
struct ShakeEffect: GeometryEffect {
    var amount: CGFloat = 5
    var shakes: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(
            translationX: amount * sin(animatableData * .pi * shakes * 2), y: 0
        ))
    }
}

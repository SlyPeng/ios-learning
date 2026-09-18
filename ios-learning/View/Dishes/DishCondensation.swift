import SwiftUI

/// Keep the editor's layout intact while its entire surface gathers into a plate.
struct DishCondensation: AnimatableModifier {
    var progress: CGFloat
    let size: CGSize
    let origin: CGPoint
    let destination: CGRect?
    let dish: Dish?
    let reduceMotion: Bool

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let p = min(max(progress, 0), 1)
        let gather = smooth(p / 0.68)
        let fall = smooth((p - 0.68) / 0.32)
        let reveal = smooth((p - 0.3) / 0.38)
        let start = CGRect(origin: .zero, size: size)
        let end = destination?.offsetBy(dx: -origin.x, dy: -origin.y) ?? start
        let diameter = max(end.width * 1.35, 140)
        let centerY = max(diameter / 2, min(size.height * 0.4, end.midY - 80))
        let gathered = CGRect(x: size.width / 2 - diameter / 2, y: centerY - diameter / 2,
                              width: diameter, height: diameter)
        let rect = reduceMotion ? start : interpolate(interpolate(start, gathered, gather), end, fall)

        content
            .frame(width: size.width, height: size.height)
            .scaleEffect(x: rect.width / max(size.width, 1), y: rect.height / max(size.height, 1))
            .frame(width: rect.width, height: rect.height)
            .overlay {
                if let dish, !reduceMotion {
                    DishArtwork(artwork: dish.artwork, photo: dish.photo)
                        .frame(width: rect.width, height: rect.height)
                        .opacity(reveal)
                        .accessibilityHidden(true)
                }
            }
            .clipShape(.rect(cornerRadius: min(rect.width, rect.height) / 2 * gather))
            .position(x: rect.midX, y: rect.midY)
            .opacity(reduceMotion ? 1 - p : 1)
    }

    private func smooth(_ value: CGFloat) -> CGFloat {
        let t = min(max(value, 0), 1)
        return t * t * (3 - 2 * t)
    }

    private func interpolate(_ a: CGRect, _ b: CGRect, _ t: CGFloat) -> CGRect {
        CGRect(x: a.minX + (b.minX - a.minX) * t, y: a.minY + (b.minY - a.minY) * t,
               width: a.width + (b.width - a.width) * t, height: a.height + (b.height - a.height) * t)
    }
}
